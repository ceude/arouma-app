#include "paint.h"
#include "image.h"
#include "rng.h"
#include "include/core/SkBBHFactory.h"
#include "include/core/SkPicture.h"
#include "include/core/SkPictureRecorder.h"
#include <array>
#include <cstring>
#include <mutex>
namespace ar {
Paper paper(const std::string& n) {
    if (n == "pearl") return {"#efe9dd", "#d9cbb2", .026, .030, .040, .10};
    if (n == "clay") return {"#c79d74", "#a87449", .030, .05, .10, .14};
    if (n == "night") return {"#16211d", "#0c1512", .020, .030, .10, .22};
    if (n == "ivory" || n.empty()) return {};
    throw std::runtime_error("unknown paper: " + n);
}
namespace {
constexpr int CELL = 512, STREAKS = 12, FIBRE = 1536;                     // the sheet is always cut into the same cells of about 512 px
constexpr double FINEST = 2.4;                                            // below this scale the sheet is painted larger and shrunk: grain must not grow

// ---- noise of one scale
template <class T, int ONE> struct Tile {                                 // periodic, NOISE x NOISE, value * ONE
    std::vector<T> v; float top = 0;
    void from(const Plane& p) { v.resize(p.v.size()); const int m = std::numeric_limits<T>::max(); for (size_t i = 0; i < v.size(); i++) { float x = p.v[i]; top = std::max(top, std::fabs(x)); v[i] = T(clampf(std::nearbyintf(x * ONE), float(-m), float(m))); } }
    float at(int x, int y) const { return float(v[size_t(y & (NOISE - 1)) * NOISE + size_t(x & (NOISE - 1))]) * (1.f / ONE); }
    void row(int x0, int y, int n, float* o) const {
        const T* r = v.data() + size_t(y & (NOISE - 1)) * NOISE;
        for (int i = 0; i < n;) { int a = (x0 + i) & (NOISE - 1), m = std::min(n - i, NOISE - a); const T* s = r + a; float* q = o + i; for (int j = 0; j < m; j++) q[j] = float(s[j]) * (1.f / ONE); i += m; }
    }
};
using Fine = Tile<int16_t, 4096>; using Hair = Tile<int8_t, 24>;
struct Noise {
    double k = 0; int seed = 0; Fine fine, gran, mid, blot, big, wx, wy, wx2, wy2, crack; std::array<Hair, STREAKS> thin, wide; std::vector<int8_t> fibre; float fibre_one = 1;
    void fibres(uint64_t sd) {                                            // short curved paper fibres, light and dark, on a periodic field
        NpRandom r(sd); const double n = FIBRE; int m = 2600; if (k < 8) m = int(2600 * (n / k / 192) * (n / k / 192)); m = std::min(m, 9000); Plane acc(FIBRE, FIBRE), tmp;
        for (int s = 0; s < 2; s++) {
            auto sf = SkSurfaces::Raster(SkImageInfo::MakeN32Premul(FIBRE, FIBRE)); auto* c = sf->getCanvas(); c->clear(SK_ColorBLACK);
            for (int i = 0; i < m; i++) {
                double x = r.uniform(0, n), y = r.uniform(0, n), a = r.uniform(0, 6.28), L = r.uniform(.6, 4.2) * k, b = r.normal(0, .5); PB p; SkRect box = SkRect::MakeEmpty();
                for (int j = 0; j < 7; j++) { double t = j / 6., u = std::nearbyint((x + std::cos(a + b * t) * L * t) * 16) / 16 + .5, v = std::nearbyint((y + std::sin(a + b * t) * L * t) * 16) / 16 + .5; SkPoint q{float(u), float(v)}; if (j) p.lineTo(q); else p.moveTo(q); if (j) box.join(SkRect::MakeLTRB(q.x(), q.y(), q.x() + .01f, q.y() + .01f)); else box = SkRect::MakeLTRB(q.x(), q.y(), q.x() + .01f, q.y() + .01f); }
                int g = int(r.uniform(60, 255)); SkPaint P; P.setAntiAlias(true); P.setStyle(SkPaint::kStroke_Style); P.setStrokeWidth(1.25f); P.setColor(SkColorSetRGB(g, g, g)); Path h = p.detach(); box.outset(2, 2);
                for (int dy = -1; dy <= 1; dy++) for (int dx = -1; dx <= 1; dx++) if (box.makeOffset(dx * FIBRE, dy * FIBRE).intersects(SkRect::MakeWH(FIBRE, FIBRE))) { c->save(); c->translate(float(dx * FIBRE), float(dy * FIBRE)); c->drawPath(h, P); c->restore(); }
            }
            SkPixmap pm; sf->peekPixels(&pm); for (int y = 0; y < FIBRE; y++) { const uint32_t* q = pm.addr32(0, y); float* o = acc.row(y); for (int x = 0; x < FIBRE; x++) o[x] += (s ? -1.f : 1.f) * float(q[x] >> 8 & 255); }
        }
        gauss_blur(acc, acc, std::max(.4, .05 * k), tmp); float top = 1; for (float v : acc.v) top = std::max(top, std::fabs(v)); fibre_one = top / 127.f / 160.f;
        fibre.resize(acc.v.size()); for (size_t i = 0; i < fibre.size(); i++) fibre[i] = int8_t(std::nearbyintf(acc.v[i] * 127.f / top));
    }
    Noise(double k_, int sd, int threads) : k(k_), seed(sd) {
        auto px = [&](double mm) { return std::max(.35, mm * k); }; struct J { uint64_t s; Spectrum f; std::function<void(const Plane&)> put; }; std::vector<J> L;
        auto add = [&](int s, Spectrum f, auto& t) { L.push_back({uint64_t(sd + s), std::move(f), [&t](const Plane& p) { t.from(p); }}); };
        add(1, iso(px(.05), px(.25)), fine); add(2, iso(px(.10), px(.45)), gran); add(3, iso(px(.5), px(2.2)), mid); add(4, iso(px(1.6), px(6)), blot); add(5, fbm(700), big);
        add(6, iso(24, 90), wx); add(7, iso(24, 90), wy); add(8, iso(px(.9), px(3)), wx2); add(9, iso(px(.9), px(3)), wy2); add(12, iso(px(.55), px(2.0)), crack);
        for (int i = 0; i < STREAKS; i++) { L.push_back({uint64_t(50 + i), ar::streaks(px(.075), px(3.6), M_PI * i / STREAKS), [this, i](const Plane& p) { thin[size_t(i)].from(p); }}); L.push_back({uint64_t(90 + i), ar::streaks(px(.22), px(7), M_PI * i / STREAKS), [this, i](const Plane& p) { wide[size_t(i)].from(p); }}); }
        int pairs = int(L.size() + 1) / 2; std::vector<Plane> A(static_cast<size_t>(threads)), B(static_cast<size_t>(threads));
        run_parallel(pairs + 1, threads, [&](int i, int t) {
            if (i == 0) { fibres(uint64_t(sd + 10)); return; }
            size_t a = size_t(i - 1) * 2; bool two = a + 1 < L.size(); std::vector<NoiseJob> J{{L[a].s, L[a].f, &A[size_t(t)]}}; if (two) J.push_back({L[a + 1].s, L[a + 1].f, &B[size_t(t)]});
            make_noise(J, 1); L[a].put(A[size_t(t)]); if (two) L[a + 1].put(B[size_t(t)]);
        });
    }
};
/// A noise tile stretched to its own size in millimetres: positions and weights of one row are kept.
struct Stretch {
    const Fine* t; double sc; std::vector<int> i0, i1; std::vector<float> f;
    void setup(const Fine& tile, double scale, int x0, int n) { t = &tile; sc = scale; i0.resize(size_t(n)); i1.resize(size_t(n)); f.resize(size_t(n)); for (int i = 0; i < n; i++) { double u = (x0 + i) * sc, a = std::floor(u); i0[size_t(i)] = int(int64_t(a) & (NOISE - 1)); i1[size_t(i)] = (i0[size_t(i)] + 1) & (NOISE - 1); f[size_t(i)] = float(u - a); } }
    void row(int y, int n, float* o) const {
        double u = y * sc, a = std::floor(u); float g = float(u - a); const int16_t *p = t->v.data() + size_t(int64_t(a) & (NOISE - 1)) * NOISE, *q = t->v.data() + size_t((int64_t(a) + 1) & (NOISE - 1)) * NOISE; const int *I = i0.data(), *J = i1.data(); const float* F = f.data();
        for (int i = 0; i < n; i++) { float c = float(p[I[i]]) + float(p[J[i]] - p[I[i]]) * F[i], d = float(q[I[i]]) + float(q[J[i]] - q[I[i]]) * F[i]; o[i] = (c + (d - c) * g) * (1.f / 4096); }
    }
};

// ---- tables
struct Tables {
    float ln[256], ln_text[256], unit[256]; std::vector<float> dir;       // dir: brush direction in steps of 180/12 degrees for the two colour values of a flow pixel
    Tables() : dir(65536) {
        for (int i = 0; i < 256; i++) { double v = i / 255.; unit[i] = float(v); ln[i] = float(std::log(clip(v, .012, .985))); ln_text[i] = float(std::log(clip(v, .01, 1))); }
        for (int g = 0; g < 256; g++) for (int r = 0; r < 256; r++) dir[size_t(g) * 256 + size_t(r)] = float(pymod(std::atan2(g - 127.5, r - 127.5) / 2, M_PI) / M_PI * STREAKS);
    }
};
const Tables& tables() { static const Tables t; return t; }

struct Rect { int x, y, w, h; };
struct Raster { int x0 = 0, y0 = 0; Grid<uint32_t> px; bool empty = true; };   // bytes r, g, b, a; colours not multiplied by alpha
inline int R8(uint32_t p) { return int(p & 255); } inline int G8(uint32_t p) { return int(p >> 8 & 255); } inline int B8(uint32_t p) { return int(p >> 16 & 255); } inline int A8(uint32_t p) { return int(p >> 24); }

/// Memory of one thread.
struct Work {
    sk_sp<SkSurface> surf; Raster C, Fm, F, T, R; Grid<uint32_t> c, fm, f, t, r; Plane al, s1, s2, dist, gm, gh, rim, hgt, cov, so, wide, cast, ta, tmp, tmp2; Bytes id, fa, edge, gold, broad; std::vector<std::vector<float>> rows; std::vector<int> qx, qy; std::vector<float> rgb;
    Stretch big, wx, wy;
    float* row(size_t i, int n) { if (rows.size() <= i) rows.resize(i + 1); if (rows[i].size() < size_t(n)) rows[i].resize(size_t(n)); return rows[i].data(); }
};
int floordiv(int a, int b) { int q = a / b; return q * b > a ? q - 1 : q; }
}  // namespace

struct Painter::Impl {
    Sheet S; float base[3], warm[3]; std::vector<std::array<float, 3>> gold;
    std::once_flag recorded; sk_sp<SkPicture> pic[5]; bool open[4] = {};  // open: something is drawn beyond this side (left, top, right, bottom)
    std::mutex mx; std::vector<std::shared_ptr<const Noise>> noises;      // the last two scales
    enum { COLOR, FOIL, FLOW, TEXT, RELIEF };

    explicit Impl(Sheet s) : S(std::move(s)) {
        hex_rgb(S.paper.base, base); hex_rgb(S.paper.warm, warm); auto G = S.gold_ramp; if (G.size() < 2) G = {"#3d250b", "#7a5119", "#a97a2c", "#cfa24c", "#ecd08a", "#fff3cd"};
        for (auto& g : G) { std::array<float, 3> c; hex_rgb(g, c.data()); gold.push_back(c); }
    }
    // The drawing code runs once per pass; the tiles replay the record, which knows what lies where.
    void record() {
        const Draw* D[5] = {&S.color, &S.foil, &S.flow, &S.text, &S.relief}; const float B = 60;
        run_parallel(5, default_threads(), [&](int i, int) { if (!*D[i]) return; SkPictureRecorder r; SkRTreeFactory tree; auto* c = r.beginRecording(SkRect::MakeLTRB(-B, -B, float(S.W) + B, float(S.H) + B), &tree); (*D[i])(*c); pic[i] = r.finishRecordingAsPicture(); });
        const float W = float(S.W), H = float(S.H), m = 6, e = .5f; const SkRect out[4] = {SkRect::MakeLTRB(-m, -m, -e, H + m), SkRect::MakeLTRB(-m, -m, W + m, -e), SkRect::MakeLTRB(W + e, -m, W + m, H + m), SkRect::MakeLTRB(-m, H + e, W + m, H + m)};
        for (int s = 0; s < 4; s++) for (int i : {COLOR, FOIL, RELIEF}) if (pic[i] && !open[s]) {
            auto info = SkImageInfo::MakeA8(int(std::ceil(out[s].width())), int(std::ceil(out[s].height()))); auto f = SkSurfaces::Raster(info); if (!f) continue; auto* c = f->getCanvas(); c->clear(0); c->clipRect(out[s].makeOffset(-out[s].left(), -out[s].top())); c->translate(-out[s].left(), -out[s].top()); pic[i]->playback(c);
            SkPixmap pm; if (f->peekPixels(&pm)) for (int y = 0; y < info.height() && !open[s]; y++) for (int x = 0; x < info.width(); x++) if (*pm.addr8(x, y) > 8) { open[s] = true; break; }
        }
    }
    std::shared_ptr<const Noise> noise(double k) {
        std::lock_guard<std::mutex> l(mx); for (size_t i = 0; i < noises.size(); i++) if (noises[i]->k == k) { auto n = noises[i]; noises.erase(noises.begin() + ptrdiff_t(i)); noises.push_back(n); return n; }
        if (noises.size() > 1) noises.erase(noises.begin()); auto n = std::make_shared<const Noise>(k, S.seed, default_threads()); noises.push_back(n); return n;
    }
    struct Margins { int reach, pad; };                                   // reach: how far the finish looks; pad: more for the wobble of the edges
    Margins margins(double k, const Noise& n) const {
        int g = gauss_reach(std::max(.4, .045 * k)) + 2, broad = int(std::ceil(1.5 * k / .955)) + int(std::ceil(1.5 * k)) + g, brush = int(std::ceil(3 * k / .955)) + 2, rel = S.relief ? gauss_reach(std::max(.8, .75 * k)) + int(std::ceil(1.5 * k)) + 3 : 0;
        int reach = std::max({broad, brush, rel, g + gauss_reach(std::max(.6, .16 * k)) + 2}) + 1; double warp = std::max({n.wx.top, n.wy.top}) * .115 + std::max(n.wx2.top, n.wy2.top) * .030; return {reach, reach + int(std::ceil(warp * k * std::max(S.wob, 1.))) + 3};
    }
    void draw(int pass, double k, int x0, int y0, int n, Work& w, Raster& R) const {
        R.x0 = x0; R.y0 = y0; R.empty = true; if (!pic[pass]) return;
        SkRect box = SkRect::MakeLTRB(float(x0 / k), float(y0 / k), float((x0 + n) / k), float((y0 + n) / k)); if (!pic[pass]->cullRect().intersects(box)) return;
        auto info = SkImageInfo::MakeN32Premul(n, n); if (!w.surf || w.surf->width() != n) { w.surf = SkSurfaces::Raster(info); if (!w.surf) throw std::bad_alloc(); }
        auto* c = w.surf->getCanvas(); c->clear(0); c->save(); c->translate(float(-x0), float(-y0)); c->scale(float(k), float(k)); pic[pass]->playback(c); c->restore();
        R.px.resize(n, n); SkPixmap src; w.surf->peekPixels(&src); SkPixmap dst(SkImageInfo::Make(n, n, kRGBA_8888_SkColorType, kUnpremul_SkAlphaType), R.px.v.data(), size_t(n) * 4); src.readPixels(dst);
        uint32_t any = 0; const uint32_t* p = R.px.v.data(); for (size_t i = 0, m = size_t(n) * size_t(n); i < m; i++) any |= p[i]; R.empty = (any >> 24) == 0;
    }
    static void pick(const Raster& R, const int* qx, const int* qy, int w, uint32_t* o) {   // bilinear, 1/32 pixel
        if (R.empty) { std::memset(o, 0, size_t(w) * 4); return; }
        const int W = R.px.w, H = R.px.h; const uint32_t* P = R.px.v.data();
        for (int i = 0; i < w; i++) {
            int x = (qx[i] >> 5) - R.x0, y = (qy[i] >> 5) - R.y0; uint32_t fx = uint32_t(qx[i] & 31), fy = uint32_t(qy[i] & 31); x = std::clamp(x, 0, W - 2); y = std::clamp(y, 0, H - 2);
            const uint32_t* a = P + size_t(y) * size_t(W) + size_t(x); uint32_t p = a[0], q = a[1], r = a[W], s = a[W + 1]; if (!(p | q | r | s)) { o[i] = 0; continue; } if (p == q && p == r && p == s) { o[i] = p; continue; }
            uint32_t w1 = fx * (32 - fy), w2 = (32 - fx) * fy, w3 = fx * fy, w0 = 1024 - w1 - w2 - w3; auto ch = [&](int b) { return (((p >> b & 255) * w0 + (q >> b & 255) * w1 + (r >> b & 255) * w2 + (s >> b & 255) * w3 + 512) >> 10) << b; };
            o[i] = ch(0) | ch(8) | ch(16) | ch(24);
        }
    }
    void cell(double k, int cx, int cy, int C, Rect need, const Noise& N, Margins M, Work& w, float* out) const;   // need: absolute pixels inside the cell; out: rgb 0…255
    bool render(double k, int x, int y, int w, int h, uint8_t* rgba, size_t stride, const Progress& pr);
};

void Painter::Impl::cell(double k, int cx, int cy, int C, Rect need, const Noise& N, Margins M, Work& W, float* out) const {
    const Tables& TB = tables(); const int p = M.pad, n = C + 2 * p, X0 = need.x - M.reach, Y0 = need.y - M.reach, w = need.w + 2 * M.reach, h = need.h + 2 * M.reach; const float K = float(k); const bool crisp = k > 4, flow = bool(pic[FLOW]);
    draw(COLOR, k, cx * C - p, cy * C - p, n, W, W.C); draw(FOIL, k, cx * C - p, cy * C - p, n, W, W.F); draw(FLOW, k, cx * C - p, cy * C - p, n, W, W.Fm); draw(TEXT, k, cx * C - p, cy * C - p, n, W, W.T); draw(RELIEF, k, cx * C - p, cy * C - p, n, W, W.R);
    const bool paint = !W.C.empty, foil = !W.F.empty, text = !W.T.empty, relief = !W.R.empty; const float f = float(std::pow(std::max(k / 8, .55), .8)), rough = float(S.rough), wob = float(S.wob);
    W.big.setup(N.big, 1 / (k * 1.1), X0, w); W.wx.setup(N.wx, 1 / (k * .30), X0, w); W.wy.setup(N.wy, 1 / (k * .30), X0, w);
    enum { FI, GR, MI, BL, BG, AX, AY, BX, BY, FB, RD, GN, BU, E1, E2, E3, SH, TX, TY }; auto row = [&](size_t i) { return W.row(i, w + 2); };

    // 1. fetch the passes through a wandering map, so that no edge is ruler straight
    if (paint || foil || relief || text) {
        W.qx.resize(size_t(w)); W.qy.resize(size_t(w)); if (paint) W.c.resize(w, h); if (flow) W.fm.resize(w, h); if (foil) W.f.resize(w, h); if (relief) W.r.resize(w, h); if (text) W.t.resize(w, h);
        const int lx = open[0] ? INT32_MIN : 0, ly = open[1] ? INT32_MIN : 0, hx = open[2] ? INT32_MAX : (int(std::floor(S.W * k + 1e-6)) - 1) * 32, hy = open[3] ? INT32_MAX : (int(std::floor(S.H * k + 1e-6)) - 1) * 32;
        float *ax = row(AX), *ay = row(AY), *bx = row(BX), *by = row(BY); int *qx = W.qx.data(), *qy = W.qy.data();
        for (int y = 0; y < h; y++) {
            W.wx.row(Y0 + y, w, ax); W.wy.row(Y0 + y, w, ay); N.wx2.row(X0, Y0 + y, w, bx); N.wy2.row(X0, Y0 + y, w, by);
            auto map = [&](float a, float b) { const float s = 32 * K; for (int i = 0; i < w; i++) { float u = (ax[i] * .115f * wob + bx[i] * b * a) * s, v = (ay[i] * .115f * wob + by[i] * b * a) * s; qx[i] = (X0 + i) * 32 + int(u + 4096.5f) - 4096; qy[i] = (Y0 + y) * 32 + int(v + 4096.5f) - 4096; } };
            if (text) { map(1, .013f); pick(W.T, qx, qy, w, W.t.row(y)); }
            if (paint || foil || relief) {
                map(wob, .030f); for (int i = 0; i < w; i++) { qx[i] = std::clamp(qx[i], lx, hx); qy[i] = std::clamp(qy[i], ly, hy); }
                if (paint) pick(W.C, qx, qy, w, W.c.row(y)); if (flow) pick(W.Fm, qx, qy, w, W.fm.row(y)); if (foil) pick(W.F, qx, qy, w, W.f.row(y)); if (relief) pick(W.R, qx, qy, w, W.r.row(y));
            }
        }
    }
    // 2. contour of the paint: a hair of blur, then a noisy threshold
    if (paint) {
        W.al.resize(w, h); for (int y = 0; y < h; y++) { const uint32_t* c = W.c.row(y); float* a = W.al.row(y); for (int x = 0; x < w; x++) a[x] = TB.unit[A8(c[x])]; }
        if (crisp) {
            gauss_blur(W.al, W.tmp2, std::max(.4, .045 * k), W.tmp); float *fi = row(FI), *mi = row(MI);
            for (int y = 0; y < h; y++) { N.fine.row(X0, Y0 + y, w, fi); N.mid.row(X0, Y0 + y, w, mi); float* a = W.al.row(y); const float* b = W.tmp2.row(y); for (int x = 0; x < w; x++) { float s = clamp01((b[x] + .10f * rough * (fi[x] * .6f + mi[x] * .5f) - .5f) * 3.2f + .5f); a[x] = a[x] > .02f ? std::min(1.f, s * clamp01(a[x] * 1.15f)) : 0.f; } }
        }
    }
    // 3. hairs of the brush along the direction of each shape, distance to the edge of the stroke
    if (paint || foil) {
        W.s1.resize(w, h); W.s2.resize(w, h); W.dist.resize(w, h); W.id.resize(w, h);
        if (flow) {
            W.fa.resize(w, h);
            for (int y = 0; y < h; y++) {
                const uint32_t* m = W.fm.row(y); float *a = W.s1.row(y), *b = W.s2.row(y); uint8_t *id = W.id.row(y), *fa = W.fa.row(y);
                for (int x = 0; x < w; x++) {
                    uint32_t v = m[x]; int c = B8(v); id[x] = uint8_t(c); fa[x] = uint8_t(A8(v)); float q = TB.dir[v & 0xffff]; int i = int(q); float fr = q - float(i); size_t i0 = size_t(i % STREAKS), i1 = (i0 + 1) % STREAKS;
                    size_t at = size_t((Y0 + y + c * 37) & (NOISE - 1)) * NOISE + size_t((X0 + x + c * 91) & (NOISE - 1)); a[x] = (float(N.thin[i0].v[at]) * (1 - fr) + float(N.thin[i1].v[at]) * fr) * (1.f / 24); b[x] = (float(N.wide[i0].v[at]) * (1 - fr) + float(N.wide[i1].v[at]) * fr) * (1.f / 24);
                }
            }
            edge_mask(W.id, 5, W.edge, false); edge_mask(W.fa, 90, W.edge, true); for (size_t i = 0, m = size_t(w) * size_t(h); i < m; i++) W.edge.v[i] ^= 1;
            distance_to_zero(W.edge, W.dist, 3 * K); for (size_t i = 0, m = size_t(w) * size_t(h); i < m; i++) W.dist.v[i] /= K;
        } else { W.dist.set(9); W.id.set(0); for (int y = 0; y < h; y++) { N.gran.row(X0, Y0 + y, w, W.s1.row(y)); N.mid.row(X0, Y0 + y, w, W.s2.row(y)); } }
    }
    // 4. gold: coverage, swelling of the leaf, dark rim, places wide enough to crack
    if (foil) {
        W.gm.resize(w, h); for (int y = 0; y < h; y++) { const uint32_t* c = W.f.row(y); float* g = W.gm.row(y); for (int x = 0; x < w; x++) g[x] = TB.unit[R8(c[x])] * TB.unit[A8(c[x])]; }
        if (crisp) {
            gauss_blur(W.gm, W.tmp2, std::max(.4, .04 * k), W.tmp); float *fi = row(FI), *mi = row(MI);
            for (int y = 0; y < h; y++) { N.fine.row(X0, Y0 + y, w, fi); N.mid.row(X0, Y0 + y, w, mi); float* g = W.gm.row(y); const float* b = W.tmp2.row(y); for (int x = 0; x < w; x++) g[x] = b[x] > .001f ? clamp01((b[x] + .09f * rough * (fi[x] * .6f + mi[x] * .4f) - .5f) * 3.f + .5f) : 0.f; }
        }
        gauss_blur(W.gm, W.gh, std::max(.6, .16 * k), W.tmp); gauss_blur(W.gm, W.rim, std::max(.5, .10 * k), W.tmp); float *gr = row(GR), *mi = row(MI), *bl = row(BL);
        for (int y = 0; y < h; y++) { N.gran.row(X0, Y0 + y, w, gr); N.mid.row(X0, Y0 + y, w, mi); N.blot.row(X0, Y0 + y, w, bl); float* g = W.gh.row(y); for (int x = 0; x < w; x++) g[x] = (g[x] * 2.1f + (.34f * mi[x] + .10f * gr[x] + .45f * bl[x]) * .16f) * (K / 8); }
        W.gold.resize(w, h); for (size_t i = 0, m = size_t(w) * size_t(h); i < m; i++) W.gold.v[i] = W.gm.v[i] > .5f;
        distance_to_zero(W.gold, W.tmp2, 1.5f * K + 1); for (size_t i = 0, m = size_t(w) * size_t(h); i < m; i++) W.gold.v[i] = W.tmp2.v[i] > 1.5f * K; dilate(W.gold, W.broad, (int(3 * k) | 1) / 2);
    }
    // 5. height of the surface: tooth of the paper, ridges of the paint; dry brush breaks thin places
    W.hgt.resize(w, h); if (paint) W.cov.resize(w, h);
    { float *fi = row(FI), *gr = row(GR), *mi = row(MI); const float tooth = float(S.paper.tooth) * 3.f;
      for (int y = 0; y < h; y++) {
          N.fine.row(X0, Y0 + y, w, fi); N.gran.row(X0, Y0 + y, w, gr); N.mid.row(X0, Y0 + y, w, mi); float* H = W.hgt.row(y);
          if (foil) { const float* g = W.gm.row(y); for (int x = 0; x < w; x++) H[x] = (.55f * gr[x] + .35f * fi[x] + .25f * mi[x]) * tooth * (1 - g[x] * .8f); } else for (int x = 0; x < w; x++) H[x] = (.55f * gr[x] + .35f * fi[x] + .25f * mi[x]) * tooth;
          if (paint) { const float *a = W.al.row(y), *s1 = W.s1.row(y), *s2 = W.s2.row(y); float* cv = W.cov.row(y); for (int x = 0; x < w; x++) { float dry = clamp01((-s2[x] * .55f - (.55f * gr[x] + .45f * mi[x]) * .5f - .95f) * 1.6f); cv[x] = a[x] * (1 - .38f * dry); H[x] += cv[x] * (.07f * s1[x] + .09f * s2[x]) * .75f; } }
      } }
    if (relief) {
        Plane& hr = W.tmp2; hr.resize(w, h); for (int y = 0; y < h; y++) { const uint32_t* c = W.r.row(y); float* g = hr.row(y); for (int x = 0; x < w; x++) g[x] = TB.unit[R8(c[x])] * TB.unit[A8(c[x])]; }
        gauss_blur(hr, W.so, std::max(.6, .20 * k), W.tmp); gauss_blur(hr, W.wide, std::max(.8, .75 * k), W.tmp); shift(W.wide, W.cast, 1.05 * k, 1.5 * k);
    }
    if (text) {
        W.ta.resize(w, h); for (int y = 0; y < h; y++) { const uint32_t* c = W.t.row(y); float* a = W.ta.row(y); for (int x = 0; x < w; x++) a[x] = TB.unit[A8(c[x])]; }
        if (k > 5) { gauss_blur(W.ta, W.ta, std::max(.35, .022 * k), W.tmp); float* fi = row(FI); for (int y = 0; y < h; y++) { N.fine.row(X0, Y0 + y, w, fi); float* a = W.ta.row(y); for (int x = 0; x < w; x++) a[x] = a[x] > .001f ? clamp01((a[x] + .05f * fi[x] - .5f) * 3 + .5f) : 0.f; } }
    }
    // 6. put everything together
    const int R = M.reach, m = need.w, sw = int(std::lround(S.W * k)), sh_ = int(std::lround(S.H * k)); const float strk = float(S.streak), mott = float(S.paper.mottle), edge = float(S.paper.edge), fibr = float(S.paper.fibre) * 1.6f * N.fibre_one, tooth = float(S.paper.tooth) * .18f;
    float *fi = row(FI), *gr = row(GR), *mi = row(MI), *bl = row(BL), *bg = row(BG), *fb = row(FB), *r = row(RD), *g = row(GN), *b = row(BU), *e1 = row(E1), *e2 = row(E2), *e3 = row(E3), *sh = row(SH), *tx = row(TX), *ty = row(TY); float* ch[3] = {r, g, b}; const float bole[3] = {0x5b / 255.f, 0x3a / 255.f, 0x1c / 255.f}; const int ng = int(gold.size()) - 1;
    W.big.setup(N.big, 1 / (k * 1.1), need.x, m);
    for (int j = 0; j < need.h; j++) {
        const int y = j + R, Y = need.y + j; N.fine.row(need.x, Y, m, fi); N.gran.row(need.x, Y, m, gr); N.mid.row(need.x, Y, m, mi); N.blot.row(need.x, Y, m, bl); W.big.row(Y, m, bg);
        { int fy = ((Y % FIBRE) + FIBRE) % FIBRE, fx = ((need.x % FIBRE) + FIBRE) % FIBRE; const int8_t* q = N.fibre.data() + size_t(fy) * FIBRE; for (int i = 0; i < m; i++) { fb[i] = q[fx]; if (++fx == FIBRE) fx = 0; } }
        // paper, warmer towards the edges
        const int ey = std::min(Y, sh_ - Y);
        for (int i = 0; i < m; i++) { int X = need.x + i, e = std::min(std::min(X, sw - X), ey); float ed = fexp(-float(std::max(e, 0)) / K * (1.f / 46)) * edge, mot = clamp01(.5f + .5f * ftanh(bg[i] * .55f)), t = clamp01(mot * mott * 4 + ed + bl[i] * mott * .22f), q = 1 + (fb[i] * fibr + fi[i] * tooth); r[i] = (base[0] + (warm[0] - base[0]) * t) * q; g[i] = (base[1] + (warm[1] - base[1]) * t) * q; b[i] = (base[2] + (warm[2] - base[2]) * t) * q; }
        // gouache: more pigment in the hairs, at the edge of the stroke and in the puddles
        if (paint) {
            const float *cv = W.cov.row(y) + R, *s1 = W.s1.row(y) + R, *s2 = W.s2.row(y) + R, *ds = W.dist.row(y) + R; const uint32_t* c = W.c.row(y) + R; const uint8_t* id = W.id.row(y) + R; const float idn = flow ? 1.f : 0.f; float any = 0; for (int i = 0; i < m; i++) any = std::max(any, cv[i]);
            if (any > 0) {
                float* D = tx; for (int i = 0; i < m; i++) { float d = ds[i], u = (d - .9f) * (1 / .55f), pool = fexp(d * (-1 / .28f)) - .45f * fexp(-u * u); D[i] = clampf(1 + strk * (.070f * s1[i] + .085f * s2[i]) + .11f * bl[i] + .060f * gr[i] + .26f * pool + .16f * (float(id[i]) * (1 / 255.f) - .5f) * idn, .42f, 1.75f); }
                for (int i = 0; i < m; i++) { uint32_t v = c[i]; int R_ = R8(v), G_ = G8(v), B_ = B8(v); if (R_ + G_ + B_ > 474) D[i] = 1 + (D[i] - 1) * .55f; e1[i] = TB.ln[R_]; e2[i] = TB.ln[G_]; e3[i] = TB.ln[B_]; }   // 474 = .62 * 255 * 3
                for (int i = 0; i < m; i++) { float a = cv[i]; r[i] += (fexp(e1[i] * D[i]) - r[i]) * a; g[i] += (fexp(e2[i] * D[i]) - g[i]) * a; b[i] += (fexp(e3[i] * D[i]) - b[i]) * a; }
            }
        }
        const float *H = W.hgt.row(y) + R, *Hu = W.hgt.row(y - 1) + R, *Hd = W.hgt.row(y + 1) + R; const float* gm = foil ? W.gm.row(y) + R : nullptr;
        // gold leaf over red bole
        if (foil) {
            const float *q = W.gh.row(y) + R, *qu = W.gh.row(y - 1) + R, *qd = W.gh.row(y + 1) + R, *rm = W.rim.row(y) + R, *s2 = W.s2.row(y) + R; const uint32_t* c = W.f.row(y) + R; const uint8_t *id = W.id.row(y) + R, *br = W.broad.row(y) + R; float any = 0; for (int i = 0; i < m; i++) any = std::max(any, gm[i]);
            for (int i = 0; i < m; i++) { float d = 1 - .42f * clamp01(rm[i] - gm[i]); r[i] *= d; g[i] *= d; b[i] *= d; }
            if (any > 0) {
                float* env = tx; for (int i = 0; i < m; i++) { float gx = (q[i + 1] - q[i - 1]) * .5f, gy = (qd[i] - qu[i]) * .5f, nl = (-gx * .62f - gy * .78f) / f; env[i] = clampf(.60f + .40f * ftanh(nl * 1.5f) + .15f * ftanh(bg[i] * 1.3f) + .045f * s2[i] + .04f * gr[i] + .05f * bl[i], 0, .9999f) * float(ng); }
                for (int i = 0; i < m; i++) if (gm[i] > 0) {
                    int n0 = std::min(int(env[i]), ng - 1); float fr = env[i] - float(n0), G[3]; for (int z = 0; z < 3; z++) G[z] = gold[size_t(n0)][size_t(z)] + (gold[size_t(n0) + 1][size_t(z)] - gold[size_t(n0)][size_t(z)]) * fr;
                    if (br[i]) {                                          // wear, but never on lettering (red in the foil pass)
                        int X = need.x + i + id[i] * 91, Z = Y + id[i] * 37; float keep = 1 - clamp01(float(R8(c[i]) - G8(c[i])) * (1 / 255.f)), bs = N.blot.at(X, Z), crack = clamp01((.030f - std::fabs(N.crack.at(X + 333, Z))) * 26) * clamp01(bs * .9f - .25f) * keep, loss = clamp01((N.gran.at(X, Z) * .6f + bs * .8f - 2.75f) * 2.2f) * keep, mx_ = clampf(crack * .6f + loss, 0, .80f);
                        for (int z = 0; z < 3; z++) G[z] += (bole[z] - G[z]) * mx_;
                    }
                    for (int z = 0; z < 3; z++) ch[z][i] += (G[z] - ch[z][i]) * gm[i];
                }
            }
        }
        // light from the upper left on tooth and ridges
        for (int i = 0; i < m; i++) { float gx = (H[i + 1] - H[i - 1]) * .5f, gy = (Hd[i] - Hu[i]) * .5f; sh[i] = -(gx * .55f + gy * .80f) * .62f / f; }
        if (foil) for (int i = 0; i < m; i++) sh[i] *= 1 - gm[i] * .7f;
        for (int i = 0; i < m; i++) { sh[i] = clampf(1 + sh[i], .72f, 1.30f); r[i] *= sh[i]; g[i] *= sh[i]; b[i] *= sh[i]; }
        if (relief) {                                                     // carved plaster: bevel and a soft cast shadow
            const float *s = W.so.row(y) + R, *su = W.so.row(y - 1) + R, *sd = W.so.row(y + 1) + R, *ca = W.cast.row(y) + R;
            for (int i = 0; i < m; i++) { float v = clampf(1 + ((s[i + 1] - s[i - 1]) * .5f * .60f + (sd[i] - su[i]) * .5f * .80f) * .30f * K, .62f, 1.32f), cs = clamp01(ca[i] - s[i]); r[i] *= v * (1 - cs * .50f); g[i] *= v * (1 - cs * .56f); b[i] *= v * (1 - cs * .62f); }
        }
        if (text) {                                                       // ink
            const float* ta = W.ta.row(y) + R; const uint32_t* c = W.t.row(y) + R; float any = 0; for (int i = 0; i < m; i++) any = std::max(any, ta[i]);
            if (any > 0) {
                for (int i = 0; i < m; i++) { tx[i] = 1 + .10f * bl[i] + .07f * gr[i] + .05f * mi[i]; ty[i] = clampf(1 + (sh[i] - 1) * .6f, .8f, 1.2f); }
                for (int i = 0; i < m; i++) if (ta[i] > 0) {
                    uint32_t v = c[i]; int V[3] = {R8(v), G8(v), B8(v)}; bool light = V[0] + V[1] + V[2] > 382; float d = tx[i], e = clampf(d, .6f, 1.4f);   // 382 = half of 255 * 3
                    for (int z = 0; z < 3; z++) { float q = light ? clamp01(TB.unit[V[z]] * (1 + (d - 1) * .45f)) : fexp(TB.ln_text[V[z]] * e); ch[z][i] += (q * ty[i] - ch[z][i]) * ta[i]; }
                }
            }
        }
        float* o = out + size_t(j) * size_t(m) * 3; for (int i = 0; i < m; i++) { o[3 * i] = r[i] * 255; o[3 * i + 1] = g[i] * 255; o[3 * i + 2] = b[i] * 255; }
    }
}

static int shrink_of(double k) { return k >= FINEST - 1e-6 ? 1 : std::min(32, int(std::ceil(FINEST / k - 1e-9))); }
int Painter::strip(double k) { return std::max(1, CELL / shrink_of(k)); }

bool Painter::Impl::render(double k, int x, int y, int w, int h, uint8_t* rgba, size_t stride, const Progress& pr) {
    if (w <= 0 || h <= 0) return true;
    if (!(k > 0)) throw std::runtime_error("scale must be positive");
    if (pr && !pr(0)) return false;
    std::call_once(recorded, [&] { record(); });
    const int s = shrink_of(k), c = Painter::strip(k), C = c * s; const double K = k * s; auto N = noise(K); const Margins M = margins(K, *N);
    const int cx0 = floordiv(x, c), cx1 = floordiv(x + w - 1, c), cy0 = floordiv(y, c), cy1 = floordiv(y + h - 1, c), nx = cx1 - cx0 + 1, total = nx * (cy1 - cy0 + 1), T = std::min(default_threads(), total); std::vector<std::unique_ptr<Work>> works(static_cast<size_t>(T)); std::atomic<bool> stop{false}; std::atomic<int64_t> done{0}; std::mutex pm; const double all = double(w) * h;
    run_parallel(total, T, [&](int i, int t) {
        auto& W = works[size_t(t)]; if (!W) W = std::make_unique<Work>();
        const int cx = cx0 + i % nx, cy = cy0 + i / nx, ax = std::max(x, cx * c), ay = std::max(y, cy * c), bx = std::min(x + w, cx * c + c), by = std::min(y + h, cy * c + c), iw = bx - ax, ih = by - ay; const Rect need{ax * s, ay * s, iw * s, ih * s};
        W->rgb.resize(size_t(need.w) * size_t(need.h) * 3); cell(K, cx, cy, C, need, *N, M, *W, W->rgb.data()); const float q = 1.f / float(s * s); std::vector<float> line(size_t(iw) * 3);
        for (int j = 0; j < ih; j++) {
            const float* L; if (s == 1) L = W->rgb.data() + size_t(j) * size_t(iw) * 3; else {
                std::fill(line.begin(), line.end(), 0.f);
                for (int v = 0; v < s; v++) { const float* a = W->rgb.data() + size_t(j * s + v) * size_t(need.w) * 3; for (int u = 0; u < iw; u++) for (int z = 0; z < s; z++, a += 3) { line[size_t(u) * 3] += a[0]; line[size_t(u) * 3 + 1] += a[1]; line[size_t(u) * 3 + 2] += a[2]; } }
                for (float& v : line) v *= q; L = line.data();
            }
            uint8_t* o = rgba + size_t(ay + j - y) * stride + size_t(ax - x) * 4;
            for (int u = 0; u < iw; u++) {                                // a fixed grain of half a step hides the rounding
                uint32_t e = uint32_t(ax + u) * 0x9E3779B1u ^ uint32_t(ay + j) * 0x85EBCA77u; e ^= e >> 15; e *= 0x2C1B3C6Du; e ^= e >> 12; e *= 0x297A2D39u; e ^= e >> 15; float d = float(e >> 16) * (1 / 65536.f) - .5f;
                for (int z = 0; z < 3; z++) o[4 * u + z] = uint8_t(clampf(L[3 * u + z] + d, 0.f, 255.f)); o[4 * u + 3] = 255;
            }
        }
        double f = double(done += int64_t(iw) * ih) / all; if (pr) { std::lock_guard<std::mutex> l(pm); if (!stop && !pr(f)) stop = true; }
    }, &stop);
    return !stop;
}
Painter::Painter(Sheet s) : d(std::make_unique<Impl>(std::move(s))) {}
Painter::~Painter() = default;
const Sheet& Painter::sheet() const { return d->S; }
bool Painter::render(double k, int x, int y, int w, int h, uint8_t* o, size_t st, const Progress& p) { return d->render(k, x, y, w, h, o, st, p); }
}  // namespace ar
