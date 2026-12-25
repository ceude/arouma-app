// Pixels of the finished cloth: every yarn float with its twist and fibres, wool cords of the family name, plaited tassels, stitched letters, light, stray hairs.
// Everything is a function of the place on the sheet, so any split into rectangles gives the same picture.
#include "sadu.h"
#include "rng.h"
#include <algorithm>
#include <atomic>
#include <cfloat>
#include <mutex>
#include <thread>
namespace ar::sadu {
namespace {
constexpr int TN = 1024; using Tex = std::vector<float>;
inline int ifl(float x) { int i = int(x); return i - (x < float(i)); }
inline float cl01(float x) { return x < 0 ? 0 : x > 1 ? 1 : x; }
/// Wrapping noise tile: white noise through a Gaussian, scaled to variance 1.
Tex noise(double sx, uint64_t seed, double sy) {
    NpRandom r(seed); Tex a(size_t(TN) * TN); for (auto& v : a) v = float(r.normal(0, 1));
    auto kernel = [](double s) { std::vector<double> c(TN); for (int i = 0; i < TN; i++) c[size_t(i)] = std::cos(2 * M_PI * i / TN); std::vector<float> k; for (int n = 0; n <= TN / 2; n++) { double v = 0; for (int f = 0; f < TN; f++) { double q = double(f < TN / 2 ? f : f - TN) / TN; v += std::exp(-2 * M_PI * M_PI * q * q * s * s) * c[size_t((long(f) * n) % TN)]; } k.push_back(float(v / TN)); if (n > 5 * s + 2 && std::abs(v / TN) < 1e-6) break; } return k; };
    auto kx = kernel(sx), ky = kernel(sy); Tex b(a.size()); std::vector<float> ln(size_t(TN) * 3); int rx = int(kx.size()) - 1, ry = int(ky.size()) - 1;
    for (int y = 0; y < TN; y++) { const float* s = &a[size_t(y) * TN]; for (int q = 0; q < 3; q++) std::copy(s, s + TN, &ln[size_t(q) * TN]); const float* c = &ln[TN]; float* d = &b[size_t(y) * TN]; for (int x = 0; x < TN; x++) d[x] = kx[0] * c[x]; for (int i = 1; i <= rx; i++) { float k = kx[size_t(i)]; const float *p = c + i, *m = c - i; for (int x = 0; x < TN; x++) d[x] += k * (p[x] + m[x]); } }
    for (int y = 0; y < TN; y++) { float* d = &a[size_t(y) * TN]; const float* c = &b[size_t(y) * TN]; for (int x = 0; x < TN; x++) d[x] = ky[0] * c[x]; for (int i = 1; i <= ry; i++) { float k = ky[size_t(i)]; const float *p = &b[size_t((y + i) % TN) * TN], *m = &b[size_t((y - i + TN) % TN) * TN]; for (int x = 0; x < TN; x++) d[x] += k * (p[x] + m[x]); } }
    double m = 0, v = 0; for (float q : a) m += q; m /= double(a.size()); for (float q : a) v += (q - m) * (q - m); v = 1 / std::sqrt(v / double(a.size())); for (auto& q : a) q = float((q - m) * v); return a;
}
inline float samp(const Tex& T, float x, float y) { int xi = ifl(x), yi = ifl(y); float fx = x - float(xi), fy = y - float(yi); int x0 = xi & (TN - 1), x1 = (xi + 1) & (TN - 1), y0 = (yi & (TN - 1)) * TN, y1 = ((yi + 1) & (TN - 1)) * TN; const float* t = T.data(); float a = t[y0 + x0] + (t[y0 + x1] - t[y0 + x0]) * fx, b = t[y1 + x0] + (t[y1 + x1] - t[y1 + x0]) * fx; return a + (b - a) * fy; }
/// Function table on 0…1, linear in between.
struct Curve { static constexpr int N = 1024; float t[N + 2]; template <class F> explicit Curve(F f) { for (int i = 0; i <= N; i++) t[i] = float(f(double(i) / N)); t[N + 1] = t[N]; } float operator()(float x) const { float q = x * N; int i = int(q); return t[i] + (t[i + 1] - t[i]) * (q - float(i)); } };
struct Tables {
    Tex N1 = noise(1, 1, 1), N12 = noise(12, 3, 12), FIB = noise(.75, 4, 7), N40 = noise(40, 5, 40); Curve ply{[](double x) { return std::pow(std::sin(M_PI * x), .7); }}, as{[](double x) { return std::asin(x); }}, taper{[](double v) { return 1 / std::sqrt(clip(1 - .55 * v * v * v, .05, 1)); }}, dip{[](double v) { return 1 - .75 * std::pow(v, 3.6); }}, ao{[](double h) { return .30 + .70 * std::pow(h, .75); }}, p8{[](double a) { return std::pow(a, .8); }}, toS{[](double x) { x *= x; return x <= .0031308 ? 12.92 * x : 1.055 * std::pow(x, 1 / 2.4) - .055; }};
};
const Tables& tables() { static const Tables t; return t; }
double s2l(double c) { return c <= .04045 ? c / 12.92 : std::pow((c + .055) / 1.055, 2.4); }
struct RGB { float c[3]; }; RGB linear(uint32_t v) { return {{float(s2l(((v >> 16) & 255) / 255.)), float(s2l(((v >> 8) & 255) / 255.)), float(s2l((v & 255) / 255.))}}; }
uint32_t hexv(const char* s) { return uint32_t(strtoul(s + 1, nullptr, 16)); }
/// Spun two-ply wool lying along `y`: u across (-1…1), depth and pitch in mm.
struct Yarn { float h, ply, a, f; };
inline Yarn yarn(const Tables& T, float uu, float y, float rs, float depth, float inv_pitch, float dip = 1) {
    float c = uu < -1 ? -1 : uu > 1 ? 1 : uu, a = std::sqrt(1 - c * c), th = c < 0 ? -T.as(-c) : T.as(c), ph = y * inv_pitch + th * float(1.25 / M_PI) + rs, g = T.ply(ph - float(ifl(ph))), ac = (y * .80f + th * .26f) * 34 + rs * 211, al = (th * .9f - y * .55f) * 9 + rs * 77, f = samp(T.FIB, ac, al), f2 = samp(T.N1, ac * 1.7f + 91, al * 2.3f); return {depth * a * dip * (.74f + .26f * g) + (.0085f * f + .004f * f2) * a, g, a, f};
}
void warp_at(const Tables& T, float X, float Y, float& dx, float& dy) { dx = .16f * samp(T.N40, X * 1.7f + 155, Y * 1.1f) + .05f * samp(T.N12, X * 3 + 5, Y * 2.2f); dy = .55f * samp(T.N40, X * 1.2f + 400, Y * .6f + 450) + .10f * samp(T.N12, X * 5, Y * 4 + 300); }   // tiny misalignments of the hand loom
/// Columns of the loom: each yarn a little thicker or thinner than its neighbour.
struct Loom {
    static constexpr int n = Grid::w; std::vector<float> e, off, dye, tw;
    explicit Loom(const std::vector<uint8_t>& flat) { NpRandom r(5); double x0 = -BX * PW; auto d = r.normal(0, .05, n - 1); for (int i = 0; i <= n; i++) e.push_back(float(x0 + PW * i + (i && i < n ? d[size_t(i - 1)] : 0))); auto o = r.normal(0, .045, n + 1); for (int i = 0; i <= n; i++) off.push_back(float((i % 2) * .5 - .25 + o[size_t(i)])); for (double v : r.normal(0, 1, n + 1)) dye.push_back(float(v)); for (double v : r.uniform(0, 1, n + 1)) tw.push_back(float(v)); for (int i = 0; i < n && i < int(flat.size()); i++) if (flat[size_t(i)]) off[size_t(i)] = 0; }
    int col(float x) const { int c = std::clamp(int((x + BX * float(PW)) * float(1 / PW)), 0, n - 1); if (x < e[size_t(c)]) { if (c) c--; } else if (c + 1 < n && x >= e[size_t(c) + 1]) c++; return c; }
};
using Plane = std::vector<float>;
std::vector<float> gauss(double s) { int r = std::max(1, int(std::nearbyint(s * 8 + 1) - 1) / 2); std::vector<float> k; double t = 0; for (int i = 0; i <= r; i++) { double v = std::exp(-i * i / (2 * s * s)); k.push_back(float(v)); t += i ? 2 * v : v; } for (auto& v : k) v = float(v / t); return k; }
void blur(const Plane& a, Plane& o, Plane& tmp, int W, int H, const std::vector<float>& k) {
    int r = int(k.size()) - 1; tmp.resize(a.size()); o.resize(a.size()); std::vector<float> ln(size_t(W + 2 * r));
    for (int y = 0; y < H; y++) { const float* s = &a[size_t(y) * size_t(W)]; for (int i = 0; i < r; i++) ln[size_t(i)] = s[0], ln[size_t(W + r + i)] = s[W - 1]; std::copy(s, s + W, &ln[size_t(r)]); const float* c = &ln[size_t(r)]; float* d = &tmp[size_t(y) * size_t(W)]; for (int x = 0; x < W; x++) d[x] = k[0] * c[x]; for (int i = 1; i <= r; i++) { float q = k[size_t(i)]; for (int x = 0; x < W; x++) d[x] += q * (c[x + i] + c[x - i]); } }
    for (int y = 0; y < H; y++) { float* d = &o[size_t(y) * size_t(W)]; const float* c = &tmp[size_t(y) * size_t(W)]; for (int x = 0; x < W; x++) d[x] = k[0] * c[x]; for (int i = 1; i <= r; i++) { float q = k[size_t(i)]; const float *p = &tmp[size_t(std::min(H - 1, y + i)) * size_t(W)], *m = &tmp[size_t(std::max(0, y - i)) * size_t(W)]; for (int x = 0; x < W; x++) d[x] += q * (p[x] + m[x]); } }
}
/// a moved by (dx,dy) pixels, linear in between, 0 outside.
void shifted(const Plane& a, Plane& o, int W, int H, float dx, float dy) { o.assign(a.size(), 0); int ix = ifl(-dx), iy = ifl(-dy); float fx = -dx - float(ix), fy = -dy - float(iy); for (int y = 0; y < H; y++) { int y0 = y + iy; if (y0 < 0 || y0 + 1 >= H) continue; const float *p = &a[size_t(y0) * size_t(W)], *q = p + W; float* d = &o[size_t(y) * size_t(W)]; for (int x = std::max(0, -ix); x < W && x + ix + 1 < W; x++) { int i = x + ix; float u = p[i] + (p[i + 1] - p[i]) * fx, v = q[i] + (q[i + 1] - q[i]) * fx; d[x] = u + (v - u) * fy; } } }
/// Distance in pixels from every inside cell to the nearest outside one, exact up to `cap`.
void edt(const std::vector<uint8_t>& in, Plane& d, int W, int H, float cap) {
    std::vector<float> g(size_t(W) * size_t(H)); for (int x = 0; x < W; x++) { float v = cap; for (int y = 0; y < H; y++) { size_t i = size_t(y) * size_t(W) + size_t(x); v = in[i] ? std::min(cap, v + 1) : 0; g[i] = v; } v = cap; for (int y = H; y-- > 0;) { size_t i = size_t(y) * size_t(W) + size_t(x); v = in[i] ? std::min(cap, v + 1) : 0; g[i] = std::min(g[i], v); } }
    d.resize(g.size()); int R = int(std::ceil(cap)); for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) { size_t i = size_t(y) * size_t(W) + size_t(x); if (!in[i]) { d[i] = 0; continue; } float b = g[i] * g[i]; for (int k = 1; k <= R && float(k * k) < b; k++) { if (x >= k) { float q = g[i - size_t(k)]; b = std::min(b, q * q + float(k * k)); } if (x + k < W) { float q = g[i + size_t(k)]; b = std::min(b, q * q + float(k * k)); } } d[i] = std::sqrt(b); }
}
uint32_t tuple_seed(long a, long b, long c) {                          // seed of one 20 mm block of hairs
    const uint64_t P1 = 11400714785074694791ull, P2 = 14029467366897019727ull, P5 = 2870177450012600261ull; uint64_t h = P5; for (long v : {a, b, c}) { h += uint64_t(v == -1 ? -2 : v) * P2; h = (h << 31) | (h >> 33); h *= P1; } h += 3 ^ (P5 ^ 3527539ull); int64_t s = int64_t(h); return uint32_t(uint64_t(s < 0 ? -s : s));
}
/// Stray wool fibres, a 90 mm tile that repeats.
struct Hair { double K = 0; int n = 0; std::vector<uint8_t> a; };
std::shared_ptr<const Hair> hairs(double K) {
    auto o = std::make_shared<Hair>(); o->K = K; o->n = std::max(8, int(90 * K)); int n = o->n; auto s = SkSurfaces::Raster(SkImageInfo::MakeN32Premul(n, n)); auto* cv = s->getCanvas(); cv->clear(SK_ColorBLACK); cv->scale(float(K), float(K));
    for (int bx = -1; bx < 5; bx++) for (int by = -1; by < 5; by++) { NpRandom r(tuple_seed(bx, by, 3)); const size_t m = 300; std::vector<double> P; for (size_t i = 0; i < 2 * m; i++) P.push_back(r.uniform(0, 20)); auto A = r.normal(M_PI / 2, .75, int(m)), L = r.uniform(1.2, 4.2, int(m)), Q = r.normal(0, .55, int(m)), w = r.uniform(.022, .05, int(m)), g = r.uniform(60, 210, int(m));
        for (size_t i = 0; i < m; i++) { V2 p{P[2 * i] + bx * 20, P[2 * i + 1] + by * 20}; double a = A[i], l = L[i] / 3, a1 = a + Q[i], a2 = a1 + Q[i] * 1.3; V2 q1 = p + polar(a, l), q2 = q1 + polar(a1, l), q3 = q2 + polar(a2, l); PB b; b.moveTo(sp(p)); b.cubicTo(sp(q1), sp(q2), sp(q3)); SkPaint pt; pt.setAntiAlias(true); U8CPU v = U8CPU(g[i]); pt.setColor(SkColorSetRGB(v, v, v)); pt.setStyle(SkPaint::kStroke_Style); pt.setStrokeWidth(float(w[i])); pt.setBlendMode(SkBlendMode::kLighten); cv->drawPath(b.detach(), pt); } }
    SkPixmap pm; s->peekPixels(&pm); o->a.resize(size_t(n) * size_t(n)); for (int y = 0; y < n; y++) for (int x = 0; x < n; x++) o->a[size_t(y) * size_t(n) + size_t(x)] = uint8_t((*pm.addr32(x, y) >> 8) & 255); return o;
}
constexpr double HQ = 10, HT = 1.16; constexpr float HMEAN = .062f;   // cords of the family name: px per mm of its map, width of a cord; ground height under the thread
}  // namespace
struct Cloth::Imp {
    ClothSpec s; Loom loom; RGB pal[NCOL]; int hx = 0, hy = 0, hw = 0, hh = 0, mw = 0, mh = 0; std::vector<uint16_t> D; std::vector<int8_t> GX, GY; std::vector<SkRect> tb; mutable std::mutex mx; mutable std::shared_ptr<const Hair> hair;
    explicit Imp(ClothSpec q) : s(std::move(q)), loom(s.grid->flat) {
        for (int i = 0; i < NCOL; i++) pal[i] = linear(hexv(PALH[i])); for (auto& t : s.thread) tb.push_back(t.path.getBounds()); if (s.head.isEmpty()) return;
        auto b = tight(s.head); hx = int(b.left()) - 6; hy = int(b.top()) - 6; hw = int(b.width()) + 13; hh = int(b.height()) + 13; mw = int(hw * HQ); mh = int(hh * HQ); auto sf = SkSurfaces::Raster(SkImageInfo::MakeA8(mw, mh)); auto* c = sf->getCanvas(); c->clear(SK_ColorTRANSPARENT); c->scale(HQ, HQ); c->translate(float(-hx), float(-hy)); SkPaint f; f.setAntiAlias(false); c->drawPath(s.head, f); SkPixmap pm; sf->peekPixels(&pm); std::vector<uint8_t> in(size_t(mw) * size_t(mh)); for (int y = 0; y < mh; y++) for (int x = 0; x < mw; x++) in[size_t(y) * size_t(mw) + size_t(x)] = *pm.addr8(x, y) > 127;
        Plane d, g, t; edt(in, d, mw, mh, 160); blur(d, g, t, mw, mh, gauss(3)); D.resize(d.size()); GX.assign(d.size(), 0); GY.assign(d.size(), 0); for (size_t i = 0; i < d.size(); i++) D[i] = uint16_t(std::min(65535.f, d[i] * 256));
        for (int y = 1; y + 1 < mh; y++) for (int x = 1; x + 1 < mw; x++) { size_t i = size_t(y) * size_t(mw) + size_t(x), u = i - size_t(mw), v = i + size_t(mw); float gx = g[u + 1] + 2 * g[i + 1] + g[v + 1] - g[u - 1] - 2 * g[i - 1] - g[v - 1], gy = g[v - 1] + 2 * g[v] + g[v + 1] - g[u - 1] - 2 * g[u] - g[u + 1], n = std::sqrt(gx * gx + gy * gy) + 1e-6f; GX[i] = int8_t(std::nearbyint(gx / n * 127)); GY[i] = int8_t(std::nearbyint(gy / n * 127)); }
    }
    std::shared_ptr<const Hair> hair_for(double K) const { std::lock_guard<std::mutex> L(mx); if (!hair || hair->K != K) hair = hairs(K); return hair; }
    /// Work planes of one thread.
    struct Buf { int W = 0, H = 0; Plane h, c[3], tone, ao, shade, cover, al, a, b, t; std::vector<uint8_t> in, id; };
    void lay(Buf& B, size_t i, float hh_, const RGB& c, float tn, float ao_, float lift) const { B.h[i] = lift + hh_; for (int q = 0; q < 3; q++) B.c[q][i] = c.c[q]; B.tone[i] = tn; B.ao[i] = ao_; B.cover[i] = 1; }
    /// Internal pixels gx0…gx0+tw at K px per mm, written as bytes (rgb) into out.
    void tile(double K, int gx0, int gy0, int tw, int th, Buf& B, const Hair& hr, const std::vector<float>& kc, const std::vector<float>& ks, std::vector<float>& out) const {
        const Tables& T = tables(); const double X0 = gx0 / K, Y0 = gy0 / K, X1 = (gx0 + tw) / K, Y1 = (gy0 + th) / K; auto near = [&](double x0, double y0, double x1, double y1, double g) { return !(x1 < X0 - g || x0 > X1 + g || y1 < Y0 - g || y0 > Y1 + g); }; bool heads = !D.empty() && near(hx, hy, hx + hw, hy + hh, 3), braids = false, text = false;
        for (auto& b : s.braid) braids = braids || near(b.a.x - 8, b.a.y - 4, b.b.x + 8, b.b.y + 20, 3); std::vector<size_t> items; for (size_t i = 0; i < tb.size(); i++) if (near(tb[i].left(), tb[i].top(), tb[i].right(), tb[i].bottom(), 2.2)) items.push_back(i); text = !items.empty();
        const int m = int(std::ceil((heads || braids ? 2.9 : text ? 1.8 : 1.3) * K)) + 2, W = tw + 2 * m, H = th + 2 * m; const int gx = gx0 - m, gy = gy0 - m; const size_t N = size_t(W) * size_t(H); if (B.h.size() < N) { for (Plane* p : {&B.h, &B.c[0], &B.c[1], &B.c[2], &B.tone, &B.ao}) p->resize(N); } B.shade.assign(N, 1); B.cover.assign(N, 0); B.W = W; B.H = H;
        // slow noises on a coarse grid that is fixed on the sheet
        const int G = std::max(2, int(.5 * K)); auto fdiv = [](int a, int b) { return a >= 0 ? a / b : -((-a + b - 1) / b); }; const int cx0 = fdiv(gx, G), cy0 = fdiv(gy, G), cw = fdiv(gx + W, G) + 2 - cx0, ch = fdiv(gy + H, G) + 2 - cy0; std::vector<std::array<float, 4>> C(size_t(cw) * size_t(ch));
        for (int j = 0; j < ch; j++) for (int i = 0; i < cw; i++) { float X = float(((cx0 + i) * G + .5) / K), Y = float(((cy0 + j) * G + .5) / K), dx, dy; warp_at(T, X, Y, dx, dy); float Xw = X + dx, Yw = Y + dy; C[size_t(j * cw + i)] = {dx, dy, samp(T.N12, Xw * 2, Yw * 3), 1 + .030f * samp(T.N40, Xw * .25f + 90, Yw * .9f)}; }
        const auto& A = s.grid->A;
        for (int y = 0; y < H; y++) {
            const int py = gy + y, cj = fdiv(py, G); const float fy = float(py - cj * G) / float(G), Y = float((py + .5) / K); const auto* r0 = &C[size_t(cj - cy0) * size_t(cw)]; const auto* r1 = r0 + cw; int lc = -1, lk = INT_MIN, lab = 0; float rs = 0, fl = 0; size_t o = size_t(y) * size_t(W);
            for (int x = 0; x < W; x++, o++) {
                const int px = gx + x, ci = fdiv(px, G); const float fx = float(px - ci * G) / float(G); const auto &a0 = r0[ci - cx0], &a1 = r0[ci - cx0 + 1], &b0 = r1[ci - cx0], &b1 = r1[ci - cx0 + 1]; float v4[4]; for (int q = 0; q < 4; q++) { float u = a0[size_t(q)] + (a1[size_t(q)] - a0[size_t(q)]) * fx, v = b0[size_t(q)] + (b1[size_t(q)] - b0[size_t(q)]) * fx; v4[q] = u + (v - u) * fy; }
                const float Xw = float((px + .5) / K) + v4[0], Yw = Y + v4[1]; const int c = loom.col(Xw); const float e0 = loom.e[size_t(c)], u = (Xw - e0) / (loom.e[size_t(c) + 1] - e0) * 2 - 1, t = Yw * float(1 / PH) + loom.off[size_t(c)]; const int k = ifl(t); const float v = (t - float(k)) * 2 - 1, av = std::min(1.f, std::abs(v));
                if (c != lc || k != lk) { lc = c; lk = k; lab = A[size_t(std::clamp(k + BY, 0, Grid::h - 1)) * Grid::w + size_t(c)]; rs = samp(T.N1, float(c) * 7 + 3, float(k) * 5 + 11); fl = samp(T.N1, float(c) * 3.7f + 41, float(k) * 2.9f + 7); }
                const bool g0 = lab == 0; Yarn w = yarn(T, u * T.taper(av), Yw, loom.tw[size_t(c)], .30f, float(1 / .62), T.dip(av)); float tn = 1 + .045f * loom.dye[size_t(c)] + .075f * w.f + .045f * rs + (g0 ? .022f : .05f) * v4[2] + (g0 ? .020f : .085f) * samp(T.N40, float(c) * .9f, Yw * 3.2f); if (g0) { if (fl > 2.15f) tn *= .84f; tn *= v4[3]; }
                float h = w.h * (1 + .16f * std::clamp(samp(T.N12, float(c) * 1.9f + 17, Yw * 1.3f) - 1.f, 0.f, 1.5f)); B.h[o] = h; B.ao[o] = T.ao(cl01(h * 4)) * (.80f + .20f * w.ply); B.tone[o] = tn; for (int q = 0; q < 3; q++) B.c[q][o] = pal[lab].c[q];
            }
        }
        auto win = [&](double x0, double y0, double x1, double y1, auto&& f) { int xa = std::max(0, int(std::floor(x0 * K)) - gx), xb = std::min(W, int(std::ceil(x1 * K)) - gx), ya = std::max(0, int(std::floor(y0 * K)) - gy), yb = std::min(H, int(std::ceil(y1 * K)) - gy); for (int y = ya; y < yb; y++) for (int x = xa; x < xb; x++) f(float((gx + x + .5) / K), float((gy + y + .5) / K), size_t(y) * size_t(W) + size_t(x)); };
        if (heads) win(hx, hy, hx + hw, hy + hh, [&](float x, float y, size_t i) {      // wool cords laid side by side along the outline of the letters
            float wa = .16f * samp(T.N40, x * 1.6f, y * 1.6f) + .07f * samp(T.N12, x * 2.5f, y * 2.5f + 70), wb = .16f * samp(T.N40, x * 1.6f + 400, y * 1.6f) + .07f * samp(T.N12, x * 2.5f + 90, y * 2.5f), u = (x - float(hx) + wa) * float(HQ), v = (y - float(hy) + wb) * float(HQ); int a = ifl(u), b = ifl(v); if (a < 0 || b < 0 || a + 1 >= mw || b + 1 >= mh) return; float fx = u - float(a), fy = v - float(b); size_t j = size_t(b) * size_t(mw) + size_t(a); auto bil = [&](const auto& M) { float p = float(M[j]) + (float(M[j + 1]) - float(M[j])) * fx, q = float(M[j + size_t(mw)]) + (float(M[j + size_t(mw) + 1]) - float(M[j + size_t(mw)])) * fx; return p + (q - p) * fy; };
            float d = bil(D) * float(1 / (256 * HQ)); if (d <= .08f) return; float nx = bil(GX) / 127, ny = bil(GY) / 127, q = d * float(1 / HT), ti = float(ifl(q)), sv = -x * ny + y * nx; Yarn w = yarn(T, (q - ti) * 2 - 1, sv, ti * .37f, .42f, float(1 / 1.15)); RGB c; float r3 = .18f * samp(T.N1, ti * 5.3f + 3, 9); for (int z = 0; z < 3; z++) c.c[z] = ti == 0 ? pal[MADDER].c[z] * 1.12f : pal[BLACK].c[z] * .55f + pal[BLACK2].c[z] * (.45f + r3);
            lay(B, i, w.h, c, 1 + .10f * w.f + .06f * samp(T.N12, sv * 1.3f, ti * 6), (.42f + .70f * T.p8(w.a)) * (.72f + .34f * w.ply), .30f); });
        if (braids) for (auto& br : s.braid) if (near(br.a.x - 8, br.a.y - 4, br.b.x + 8, br.b.y + 20, 3)) tassel(T, br, win, B);
        if (heads || braids) {                                          // soft contact shadow of everything laid on top
            blur(B.cover, B.a, B.t, W, H, gauss(.55 * K)); shifted(B.a, B.b, W, H, float(.45 * K), float(.55 * K)); for (size_t i = 0; i < N; i++) B.shade[i] *= 1 - .42f * cl01(B.b[i] - B.cover[i]);
        }
        if (text) stitch(K, gx, gy, items, B, T);
        // ---- light, stray hairs, colour out
        const float gs = float(K / 32); const double ln = std::sqrt(.52 * .52 + .58 * .58 + .63 * .63); const float L0 = float(-.52 / ln), L1 = float(-.58 / ln), L2 = float(.63 / ln);
        const int hsx = std::max(1, int(.10 * K)), hsy = std::max(1, int(.12 * K)), hn = hr.n; auto wrap = [&](int v) { v %= hn; return v < 0 ? v + hn : v; }; B.a.resize(N); for (int y = 0; y < H; y++) { const uint8_t* p = &hr.a[size_t(wrap(gy + y)) * size_t(hn)]; int q = wrap(gx); size_t o = size_t(y) * size_t(W); for (int x = 0; x < W; x++, o++) { B.a[o] = float(p[q]) * (1 / 255.f) * (1 - .75f * B.cover[o]); if (++q == hn) q = 0; } }
        blur(B.a, B.b, B.t, W, H, kc); Plane base[3]; for (int q = 0; q < 3; q++) { Plane src(B.c[q].begin(), B.c[q].begin() + long(N)); blur(src, base[q], B.t, W, H, ks); }
        out.resize(size_t(tw) * size_t(th) * 3); float* dst = out.data();
        for (int y = m; y < H - m; y++) for (int x = m; x < W - m; x++) {
            size_t i = size_t(y) * size_t(W) + size_t(x); const float *h = &B.h[i], *u = h - W, *d = h + W; float gx_ = (3 * (u[1] - u[-1]) + 10 * (h[1] - h[-1]) + 3 * (d[1] - d[-1])) * gs, gy_ = (3 * (d[-1] - u[-1]) + 10 * (d[0] - u[0]) + 3 * (d[1] - u[1])) * gs, li = std::max(0.f, -gx_ * L0 - gy_ * L1 + L2) / std::sqrt(gx_ * gx_ + gy_ * gy_ + 1) / L2, S = .34f + .66f * std::min(li, 1.75f), k = std::clamp(B.tone[i], .5f, 1.6f) * B.ao[i] * S * B.shade[i] * 1.27f * (1 - .28f * B.b[i - size_t(hsy) * size_t(W) - size_t(hsx)]), f = B.a[i] * .45f;
            for (int q = 0; q < 3; q++) { float v = B.c[q][i] * k; v += (base[q][i] * 1.35f + .02f - v) * f; *dst++ = T.toS(std::sqrt(cl01(v))); }
        }
    }
    /// One plaited tassel: three strands, a wrapped knot, loose ends.
    template <class Win> void tassel(const Tables& T, const Braid& br, Win&& win, Buf& B) const {
        const float w = float(br.w), sd = float(br.id); V2 P[3] = {br.a, {br.a.x + (br.b.x - br.a.x) * .35, br.a.y + (br.b.y - br.a.y) * .5}, br.b}, t0 = (P[1] - P[0]).unit(), t1 = (P[2] - P[1]).unit(), tm = (t0 + t1).unit(); double l0 = (P[1] - P[0]).len(), LL = l0 + (P[2] - P[1]).len(); const float endz = float(LL - 1.5), per = 6.4f; const RGB pk[3] = {pal[br.col], br.col != BLACK ? pal[BLACK] : pal[RED], pal[IVORY]};
        for (int g = 0; g < 2; g++) {
            V2 p0 = P[g], p1 = P[g + 1], t = g ? t1 : t0, n = t.perp(), b0 = g ? tm : t0, b1 = g ? t1 : tm; bool last = g == 1; double s0 = g ? l0 : 0, e = w * 1.6;
            win(std::min(p0.x, p1.x) - e, p0.y - e, std::max(p0.x, p1.x) + e, p1.y + e + (last ? 16 : 0), [&](float x, float y, size_t i) {
                const float rx = x - float(p0.x), ry = y - float(p0.y), off = rx * float(n.x) + ry * float(n.y) + .12f * samp(T.N40, x * 2 + sd * 7, y * 2), sv = rx * float(t.x) + ry * float(t.y) + float(s0);
                if (rx * float(b0.x) + ry * float(b0.y) >= -.02f && (last || (x - float(p1.x)) * float(b1.x) + (y - float(p1.y)) * float(b1.y) <= .02f) && y >= float(P[0].y) && sv < endz) {
                    float best = -1, bu = 0, bt = 0; int bi = 0; for (int j = 0; j < 3; j++) { float ph = float(2 * M_PI) * (sv / per + float(j) / 3), wj = w * .27f, ds = std::cos(ph) * wj * float(2 * M_PI) / per, uu = (off - wj * std::sin(ph)) / (wj * std::sqrt(1 + ds * ds)); if (std::abs(uu) >= 1) continue; float hz = std::sqrt(1 - uu * uu) * .85f + .175f * std::cos(2 * ph) + .45f; if (hz > best) best = hz, bi = j, bu = uu, bt = sv + uu * ds * wj; }
                    if (best > 0) { float q = (bu * .5f + .5f) * 4, ti = std::clamp(float(ifl(q)), 0.f, 3.f); Yarn a = yarn(T, (q - ti) * 2 - 1, bt, ti * .31f + float(bi) * .2f + sd, .22f, float(1 / 1.1)); lay(B, i, a.h + best * .75f, pk[bi], 1 + .08f * a.f + .05f * samp(T.N1, ti * 5 + float(bi) * 9, sd), (.40f + .60f * T.p8(a.a)) * (.45f + .55f * cl01(best / 1.2f)), .15f); }
                }
                if (!last) return; float z = sv - endz; if (z < 0) return;
                if (z < 3) { if (std::abs(off) >= w * .44f) return; float q = z / .55f, ti = float(ifl(q)); Yarn a = yarn(T, (q - ti) * 2 - 1, off + 20, ti * .4f + sd, .25f, 1.25f); float r = off / (w * .44f), cr = std::sqrt(cl01(1 - r * r)); lay(B, i, a.h + cr, pal[IVORY], 1 + .08f * a.f, (.4f + .6f * a.a) * (.5f + .5f * cr), .15f); return; }
                float z2 = z - 3, fl = w * (.40f + .055f * z2); if (std::abs(off) >= fl) return; float r = off / std::max(fl, .1f); if (z2 >= 9 + 1.4f * samp(T.N1, float(ifl((r + 1) * 7)) * 7.7f + sd * 3, 3)) return; float q = (r * .5f + .5f) * 14 + .35f * samp(T.N12, off * 3 + sd * 30, z2 * 2), ti = std::clamp(float(ifl(q)), 0.f, 13.f); Yarn a = yarn(T, (q - ti) * 2 - 1, z2, ti * .37f + sd, .28f, float(1 / .9)); float cr = std::sqrt(cl01(1 - r * r)), r3 = samp(T.N1, ti * 7.1f + sd * 5, 2); lay(B, i, a.h + cr * .6f, r3 > .75f ? pal[IVORY] : pal[br.col], 1 + .10f * r3 + .08f * a.f, (.35f + .65f * a.a) * (.6f + .4f * cr), .1f);
            });
        }
    }
    /// Letters sewn over the cloth: slanted threads, raised in the middle of each stroke.
    void stitch(double K, int gx, int gy, const std::vector<size_t>& items, Buf& B, const Tables& T) const {
        const int W = B.W, H = B.H; const size_t N = size_t(W) * size_t(H); Plane raw(N, 0); std::vector<uint32_t> cols; std::vector<uint8_t> id(N, 255); int ya = H, yb = 0, xa = W, xb = 0;
        for (size_t it : items) {
            const auto& b = tb[it]; const int bx = int(std::floor(b.left() * K)) - 1, by = int(std::floor(b.top() * K)) - 1, bw = int(std::ceil(b.right() * K)) + 2 - bx, bh = int(std::ceil(b.bottom() * K)) + 2 - by; int x0 = std::max(bx, gx), x1 = std::min(bx + bw, gx + W), y0 = std::max(by, gy), y1 = std::min(by + bh, gy + H); if (x0 >= x1 || y0 >= y1) continue;
            auto s_ = SkSurfaces::Raster(SkImageInfo::MakeA8(bw, bh)); auto* c = s_->getCanvas(); c->clear(SK_ColorTRANSPARENT); c->translate(float(-bx), float(-by)); c->scale(float(K), float(K)); SkPaint p; p.setAntiAlias(true); c->drawPath(s.thread[it].path, p); SkPixmap pm; s_->peekPixels(&pm); uint32_t rgb_ = s.thread[it].rgb; size_t ci = size_t(std::find(cols.begin(), cols.end(), rgb_) - cols.begin()); if (ci == cols.size()) cols.push_back(rgb_);
            for (int y = y0; y < y1; y++) { const uint8_t* p8 = pm.addr8(0, y - by); for (int x = x0; x < x1; x++) if (uint8_t v = p8[x - bx]) { size_t i = size_t(y - gy) * size_t(W) + size_t(x - gx); raw[i] = std::max(raw[i], v / 255.f); id[i] = uint8_t(ci); } } ya = std::min(ya, y0 - gy); yb = std::max(yb, y1 - gy); xa = std::min(xa, x0 - gx); xb = std::max(xb, x1 - gx);
        }
        if (ya >= yb) return; ya = std::max(1, ya - 2); yb = std::min(H - 1, yb + 2); xa = std::max(1, xa - 2); xb = std::min(W - 1, xb + 2); std::vector<RGB> lc; for (uint32_t c : cols) lc.push_back(linear(c)); const float ct = float(std::cos(rad(64))), st = float(std::sin(rad(64))), pit = .34f; std::vector<uint8_t> own(N, 255); Plane &al = B.al; al.assign(N, 0); B.in.assign(N, 0);
        for (int y = ya; y < yb; y++) { float Y = float((gy + y + .5) / K); for (int x = xa; x < xb; x++) { float X = float((gx + x + .5) / K), ti = float(ifl((X * st - Y * ct) / pit)), j = .055f * samp(T.N1, ti * 3.7f + 1, 5) * float(K), u = j * ct, v = j * st, fu = float(ifl(u)), fv = float(ifl(v)); int a = x + int(fu), b = y + int(fv); if (a < 0 || b < 0 || a + 1 >= W || b + 1 >= H) continue; float fx = u - fu, fy = v - fv; size_t q = size_t(b) * size_t(W) + size_t(a); float p0 = raw[q] + (raw[q + 1] - raw[q]) * fx, p1 = raw[q + size_t(W)] + (raw[q + size_t(W) + 1] - raw[q + size_t(W)]) * fx; size_t i = size_t(y) * size_t(W) + size_t(x); al[i] = p0 + (p1 - p0) * fy; B.in[i] = al[i] > .5f; own[i] = id[i]; for (size_t z : {q, q + 1, q + size_t(W), q + size_t(W) + 1}) if (own[i] == 255) own[i] = id[z]; } }
        Plane dt; edt(B.in, dt, W, H, float(.55 * K) + 1); blur(al, B.a, B.t, W, H, gauss(.28 * K)); shifted(B.a, B.b, W, H, float(.25 * K), float(.32 * K));
        for (size_t i = 0; i < N; i++) if (al[i] == 0 && B.b[i] > 0) B.shade[i] *= 1 - .55f * cl01(B.b[i]);
        for (int y = ya; y < yb; y++) { float Y = float((gy + y + .5) / K); for (int x = xa; x < xb; x++) {
            size_t i = size_t(y) * size_t(W) + size_t(x); float a = al[i]; if (a == 0) continue; float a2 = cl01((a - .5f) * 1.6f + .5f); B.shade[i] *= 1 - .55f * cl01(B.b[i] - a2); if (a2 <= 0) continue; const uint8_t c = own[i] == 255 ? 0 : own[i];
            float X = float((gx + x + .5) / K), tt = (X * st - Y * ct) / pit, ti = float(ifl(tt)), uu = (tt - ti) * 2 - 1, av = std::sqrt(cl01(1 - uu * uu)), sl = samp(T.FIB, tt * 2.3f, (X * ct + Y * st) * 2), d = 1 - cl01(dt[i] / float(.55 * K)), dome = 1 - d * d;
            B.h[i] = B.h[i] * (1 - a2) + (HMEAN + .20f + .22f * dome + .105f * av + .008f * sl) * a2; for (int q = 0; q < 3; q++) B.c[q][i] += (lc[c].c[q] - B.c[q][i]) * a2; B.tone[i] = B.tone[i] * (1 - a2) + (1 + .035f * sl + .04f * samp(T.N1, ti * 1.7f, 9)) * a2; B.ao[i] = B.ao[i] * (1 - a2) + (.52f + .48f * av) * (.80f + .20f * dome) * 1.06f * a2; B.cover[i] = std::max(B.cover[i], a2); } }
    }
};
Cloth::Cloth(ClothSpec s) : d(std::make_unique<Imp>(std::move(s))) {}
Cloth::~Cloth() = default;
V2 Cloth::seat(double x, double y, const Grid&) { const Tables& T = tables(); float X = float(x), Y = float(y); for (int i = 0; i < 3; i++) { float dx, dy; warp_at(T, X, Y, dx, dy); X += float(x) - (X + dx); Y += float(y) - (Y + dy); } return {X, Y}; }
void Cloth::paint(double k, int x, int y, int w, int h, uint8_t* rgba, size_t stride, int threads) const {
    if (w <= 0 || h <= 0 || !(k > 0)) return; const int ss = std::max(1, int(std::ceil((k < 2 ? 6 : 8) / k - 1e-6))); const double K = k * ss; auto hr = d->hair_for(K); auto kc = gauss(.08 * K), ks = gauss(.3 * K); const int step = std::max(1, 288 / ss), nx = (w + step - 1) / step, ny = (h + step - 1) / step; std::atomic<int> next{0}; std::mutex mx; std::string err;
    auto work = [&] { Imp::Buf B; std::vector<float> o; try { for (int i; (i = next++) < nx * ny;) { int tx = (i % nx) * step, ty = (i / nx) * step, tw = std::min(step, w - tx), th = std::min(step, h - ty); d->tile(K, (x + tx) * ss, (y + ty) * ss, tw * ss, th * ss, B, *hr, kc, ks, o);
        for (int r = 0; r < th; r++) { uint8_t* q = rgba + size_t(ty + r) * stride + size_t(tx) * 4; for (int c = 0; c < tw; c++, q += 4) { float v[3] = {0, 0, 0}; for (int j = 0; j < ss; j++) { const float* p = &o[(size_t(r * ss + j) * size_t(tw * ss) + size_t(c * ss)) * 3]; for (int e = 0; e < ss; e++, p += 3) v[0] += p[0], v[1] += p[1], v[2] += p[2]; } const float n = 255.f / float(ss * ss); for (int e = 0; e < 3; e++) q[e] = uint8_t(std::min(255.f, v[e] * n + .5f)); q[3] = 255; } } } } catch (const std::exception& e) { std::lock_guard<std::mutex> L(mx); err = e.what(); next = nx * ny; } };
    int nt = std::clamp(threads, 1, std::max(1, nx * ny)); std::vector<std::thread> T; for (int i = 1; i < nt; i++) T.emplace_back(work); work(); for (auto& t : T) t.join(); if (!err.empty()) throw std::runtime_error(err);
}
}  // namespace ar::sadu
