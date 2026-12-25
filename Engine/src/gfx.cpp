#include "gfx.h"
#include "geom.h"
#include "rng.h"
#include "include/core/SkPathUtils.h"
#include "include/effects/SkGradient.h"
#include <hb.h>
#include <hb-ot.h>
#include <algorithm>
#include <map>
#include <mutex>
#include <numeric>
namespace ar {
// ---- numeric
Vec linspace(double a, double b, int n, bool e) { Vec v(static_cast<size_t>(n)); double d = e ? std::max(1, n - 1) : n, st = (b - a) / d; for (int i = 0; i < n; i++) v[size_t(i)] = a + st * i; if (e && n > 1) v.back() = b; return v; }
Vec arange(double a, double b, double s) { int n = std::max(0, int(std::ceil((b - a) / s))); Vec v(static_cast<size_t>(n)); for (int i = 0; i < n; i++) v[size_t(i)] = a + s * i; return v; }
double interp(double x, const Vec& X, const Vec& F) { if (x <= X.front()) return F.front(); if (x >= X.back()) return F.back(); size_t j = size_t(std::upper_bound(X.begin(), X.end(), x) - X.begin()) - 1; double d = X[j + 1] - X[j]; return d == 0 ? F[j] : F[j] + (F[j + 1] - F[j]) * (x - X[j]) / d; }
Vec interp(const Vec& x, const Vec& X, const Vec& F) { Vec o(x.size()); for (size_t i = 0; i < x.size(); i++) o[i] = interp(x[i], X, F); return o; }
template <class T> static std::vector<T> grad(const std::vector<T>& f) { size_t n = f.size(); std::vector<T> g(n); if (n < 2) return g; g[0] = f[1] - f[0]; g[n - 1] = f[n - 1] - f[n - 2]; for (size_t i = 1; i + 1 < n; i++) g[i] = (f[i + 1] - f[i - 1]) / 2.0; return g; }
Vec gradient(const Vec& f) { return grad(f); }
Pts gradient(const Pts& f) { return grad(f); }
Vec cumsum(const Vec& v) { Vec o(v.size()); std::partial_sum(v.begin(), v.end(), o.begin()); return o; }
double sum(const Vec& v) { return std::accumulate(v.begin(), v.end(), 0.0); }
double percentile(Vec v, double q) { if (v.empty()) return 0; std::sort(v.begin(), v.end()); double p = q / 100 * double(v.size() - 1); size_t i = size_t(p); return i + 1 < v.size() ? v[i] + (v[i + 1] - v[i]) * (p - double(i)) : v[i]; }
double median(Vec v) { return percentile(std::move(v), 50); }
double round_n(double x, int n) { double k = std::pow(10, n); return std::nearbyint(x * k) / k; }
std::pair<Pts, double> resample(const Pts& c, int n) { Vec s{0}; for (size_t i = 1; i < c.size(); i++) s.push_back(s.back() + (c[i] - c[i - 1]).len()); Vec X, Y; for (auto p : c) X.push_back(p.x), Y.push_back(p.y); Pts o; for (double t : linspace(0, s.back(), n)) o.push_back({interp(t, s, X), interp(t, s, Y)}); return {o, s.back()}; }
// ---- colours
static int hx(char c) { return c <= '9' ? c - '0' : (c | 32) - 'a' + 10; }
static void parse(const std::string& h, int o[3]) { size_t k = h[0] == '#'; for (int i = 0; i < 3; i++) o[i] = hx(h[k + size_t(2 * i)]) * 16 + hx(h[k + size_t(2 * i) + 1]); }
SkColor rgb(const std::string& h, double a) { int c[3]; parse(h, c); return SkColorSetARGB(U8CPU(std::nearbyint(255 * a)), U8CPU(c[0]), U8CPU(c[1]), U8CPU(c[2])); }
std::string mix(const std::string& a, const std::string& b, double t) { int A[3], B[3]; parse(a, A); parse(b, B); char s[8]; int o[3]; for (int i = 0; i < 3; i++) o[i] = int(clip(std::nearbyint(A[i] + (B[i] - A[i]) * t), 0, 255)); snprintf(s, sizeof s, "#%02x%02x%02x", o[0], o[1], o[2]); return s; }
// ---- paints
SkPaint fill(const std::string& c, double a, sk_sp<SkShader> sh) { SkPaint p; p.setAntiAlias(true); p.setColor(rgb(c, a)); if (sh) p.setShader(std::move(sh)); return p; }
SkPaint stroke(const std::string& c, double w, double a, sk_sp<SkShader> sh, bool rc) { SkPaint p = fill(c, a, std::move(sh)); p.setStyle(SkPaint::kStroke_Style); p.setStrokeWidth(SkScalar(w)); p.setStrokeCap(rc ? SkPaint::kRound_Cap : SkPaint::kButt_Cap); p.setStrokeJoin(SkPaint::kRound_Join); return p; }
static SkGradient grd(const std::vector<std::string>& c, const Vec& pos, std::vector<SkColor4f>& C, std::vector<float>& P) { for (auto& s : c) C.push_back(SkColor4f::FromColor(rgb(s))); for (double p : pos) P.push_back(float(p)); return SkGradient(SkGradient::Colors(SkSpan<const SkColor4f>(C), SkSpan<const float>(P), SkTileMode::kClamp), {}); }
sk_sp<SkShader> lin(V2 a, V2 b, const std::vector<std::string>& c, const Vec& pos) { std::vector<SkColor4f> C; std::vector<float> P; SkPoint p[2] = {sp(a), sp(b)}; return SkShaders::LinearGradient(p, grd(c, pos, C, P)); }
sk_sp<SkShader> radial(V2 o, double r, const std::vector<std::string>& c, const Vec& pos) { std::vector<SkColor4f> C; std::vector<float> P; return SkShaders::RadialGradient(sp(o), float(r), grd(c, pos, C, P)); }
sk_sp<SkShader> sweep(V2 o, const std::vector<std::string>& c, const Vec& pos) { std::vector<SkColor4f> C; std::vector<float> P; return SkShaders::SweepGradient(sp(o), grd(c, pos, C, P)); }
// ---- paths
Path poly(const Pts& p, bool close) { PB b; if (p.empty()) return b.detach(); b.moveTo(sp(p[0])); for (size_t i = 1; i < p.size(); i++) b.lineTo(sp(p[i])); if (close) b.close(); return b.detach(); }
Path smooth(const Pts& P, bool close) { int n = int(P.size()); PB b; if (!n) return b.detach(); b.moveTo(sp(P[0])); auto g = [&](int i) { return close ? P[size_t(((i % n) + n) % n)] : P[size_t(std::max(0, std::min(n - 1, i)))]; }; for (int i = 0; i < (close ? n : n - 1); i++) { V2 a = g(i - 1), q = g(i), c = g(i + 1), d = g(i + 2); b.cubicTo(sp(q + (c - a) / 6), sp(c - (d - q) / 6), sp(c)); } if (close) b.close(); return b.detach(); }
Path xform(const Path& p, const Mat& m) { return p.makeTransform(m); }
Path moved(const Path& p, double x, double y) { return xform(p, Mat::Translate(SkScalar(x), SkScalar(y))); }
Path place(const Path& p, double x, double y, double s) { Mat m = Mat::Translate(SkScalar(x), SkScalar(y)); m.preScale(SkScalar(s), SkScalar(s)); return xform(p, m); }
Path scale_about(const Path& p, double x, double y, double sx, double sy) { Mat m = Mat::Translate(SkScalar(x), SkScalar(y)); m.preScale(SkScalar(sx), SkScalar(sy)); return xform(p, m); }
Path rotated(const Path& p, double d) { return xform(p, Mat::RotateDeg(SkScalar(d))); }
Path mirrored(const Path& p) { return xform(p, Mat::Scale(-1, 1)); }
std::optional<Path> op(const Path& a, const Path& b, SkPathOp o) { auto r = Op(a, b, o); if (r && !r->isEmpty()) return r; return std::nullopt; }
Path unite(const std::vector<Path>& v) { SkOpBuilder b; for (auto& p : v) b.add(p, kUnion_SkPathOp); if (auto r = b.resolve(); r && !r->isEmpty()) return *r; PB q; for (auto& p : v) q.addPath(p); return q.detach(); }
Path outline(const Path& p, const SkPaint& s) { return skpathutils::FillPathWithPaint(p, s); }
Path warp(const Path& p, const std::function<V2(V2)>& fn) {
    PB q; auto f = [&](SkPoint a) { return sp(fn({a.x(), a.y()})); }; SkPathIter it = p.iter();
    while (auto r = it.next()) { auto& P = r->fPoints; switch (r->fVerb) { case SkPathVerb::kMove: q.moveTo(f(P[0])); break; case SkPathVerb::kLine: q.lineTo(f(P[1])); break; case SkPathVerb::kQuad: case SkPathVerb::kConic: q.quadTo(f(P[1]), f(P[2])); break; case SkPathVerb::kCubic: q.cubicTo(f(P[1]), f(P[2]), f(P[3])); break; case SkPathVerb::kClose: q.close(); break; } }
    q.setFillType(p.getFillType()); return q.detach();
}
Pts control_points(const Path& p) { Pts o; SkPathIter it = p.iter(); while (auto r = it.next()) if (r->fVerb != SkPathVerb::kClose) for (auto& a : r->fPoints) o.push_back({a.x(), a.y()}); else if (!r->fPoints.empty()) for (auto& a : r->fPoints) o.push_back({a.x(), a.y()}); return o; }
Pts along(const Path& p, int n, bool cs) { SkPathMeasure m(p, false); double L = m.getLength(); Pts o; for (int i = 0; i < n; i++) { SkPoint a; if (m.getPosTan(SkScalar(L * i / (cs ? n : std::max(1, n - 1))), &a, nullptr)) o.push_back({a.x(), a.y()}); } return o; }
std::vector<Pts> rings(const Path& p, int nq, int nc) {
    std::vector<Pts> R; Pts c; auto end = [&] { if (c.size() > 2) R.push_back(c); c.clear(); }; auto v = [](SkPoint a) { return V2{a.x(), a.y()}; }; SkPathIter it = p.iter();
    while (auto r = it.next()) { auto& P = r->fPoints; switch (r->fVerb) {
        case SkPathVerb::kMove: end(); c.push_back(v(P[0])); break; case SkPathVerb::kLine: c.push_back(v(P[1])); break;
        case SkPathVerb::kQuad: for (int i = 1; i <= nq; i++) { double t = double(i) / nq; c.push_back(v(P[0]) * ((1 - t) * (1 - t)) + v(P[1]) * (2 * t * (1 - t)) + v(P[2]) * (t * t)); } break;
        case SkPathVerb::kConic: { double w = r->conicWeight(); for (int i = 1; i <= nq; i++) { double t = double(i) / nq, a = (1 - t) * (1 - t), b = 2 * t * (1 - t) * w, d = t * t; c.push_back((v(P[0]) * a + v(P[1]) * b + v(P[2]) * d) / (a + b + d)); } break; }
        case SkPathVerb::kCubic: for (int i = 1; i <= nc; i++) { double t = double(i) / nc, s = 1 - t; c.push_back(v(P[0]) * (s * s * s) + v(P[1]) * (3 * t * s * s) + v(P[2]) * (3 * t * t * s) + v(P[3]) * (t * t * t)); } break; case SkPathVerb::kClose: break; } }
    end(); return R;
}
Path ring_path(const std::vector<Pts>& R, SkPathFillType ft) { PB b; b.setFillType(ft); for (auto& r : R) if (r.size() > 2) { b.moveTo(sp(r[0])); for (size_t i = 1; i < r.size(); i++) b.lineTo(sp(r[i])); b.close(); } return b.detach(); }
SkRect tight(const Path& p) { return p.computeTightBounds(); }
// ---- lettering
static std::string FD;
void set_font_dir(const std::string& d) { FD = d; if (!FD.empty() && FD.back() != '/') FD += '/'; }
const std::string& font_dir() { return FD; }
std::vector<uint32_t> code_points(const std::string& s) { std::vector<uint32_t> o; for (size_t i = 0; i < s.size();) { uint8_t c = uint8_t(s[i]); int n = c < 0x80 ? 1 : c < 0xE0 ? 2 : c < 0xF0 ? 3 : 4; uint32_t u = n == 1 ? c : c & (0xFF >> (n + 1)); for (int k = 1; k < n && i + size_t(k) < s.size(); k++) u = (u << 6) | (uint8_t(s[i + size_t(k)]) & 0x3F); o.push_back(u); i += size_t(n); } return o; }
static bool latin(uint32_t c) { return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= 0xC0 && c <= 0x24F); }
bool has_latin(const std::string& t) { for (auto c : code_points(t)) if (latin(c)) return true; return false; }
bool has_arabic_letter(const std::string& t) { for (auto c : code_points(t)) if ((c >= 0x620 && c <= 0x64A && c != 0x640) || (c >= 0x66E && c <= 0x6D5) || (c >= 0x6EE && c <= 0x6EF) || (c >= 0x6FA && c <= 0x6FF) || (c >= 0x750 && c <= 0x77F)) return true; return false; }
bool has_arabic(const std::string& t) { for (auto c : code_points(t)) if (c >= 0x600 && c <= 0x6FF) return true; return false; }
struct Fnt { hb_font_t* f = nullptr; unsigned upem = 1000; };
static std::recursive_mutex MX;
static Fnt font(const std::string& n, const FontVar& v) {
    static std::map<std::string, Fnt> C; std::string key = FD + n; for (auto& a : v) key += "|" + a.first + std::to_string(a.second); auto i = C.find(key); if (i != C.end()) return i->second;
    hb_blob_t* b = hb_blob_create_from_file_or_fail((FD + n).c_str()); if (!b) throw std::runtime_error("font not found: " + n); hb_face_t* fc = hb_face_create(b, 0); hb_blob_destroy(b); Fnt F; F.f = hb_font_create(fc); F.upem = hb_face_get_upem(fc); hb_face_destroy(fc);
    if (!v.empty()) { std::vector<hb_variation_t> V; for (auto& a : v) V.push_back({hb_tag_from_string(a.first.c_str(), -1), float(a.second)}); hb_font_set_variations(F.f, V.data(), unsigned(V.size())); } C[key] = F; return F;
}
static Path glyph(hb_font_t* f, hb_codepoint_t g) {
    static hb_draw_funcs_t* D = [] { auto* d = hb_draw_funcs_create(); hb_draw_funcs_set_move_to_func(d, [](hb_draw_funcs_t*, void* p, hb_draw_state_t*, float x, float y, void*) { static_cast<PB*>(p)->moveTo(x, -y); }, nullptr, nullptr); hb_draw_funcs_set_line_to_func(d, [](hb_draw_funcs_t*, void* p, hb_draw_state_t*, float x, float y, void*) { static_cast<PB*>(p)->lineTo(x, -y); }, nullptr, nullptr);
        hb_draw_funcs_set_quadratic_to_func(d, [](hb_draw_funcs_t*, void* p, hb_draw_state_t*, float a, float b, float x, float y, void*) { static_cast<PB*>(p)->quadTo(a, -b, x, -y); }, nullptr, nullptr); hb_draw_funcs_set_cubic_to_func(d, [](hb_draw_funcs_t*, void* p, hb_draw_state_t*, float a, float b, float c, float e, float x, float y, void*) { static_cast<PB*>(p)->cubicTo(a, -b, c, -e, x, -y); }, nullptr, nullptr);
        hb_draw_funcs_set_close_path_func(d, [](hb_draw_funcs_t*, void* p, hb_draw_state_t*, void*) { static_cast<PB*>(p)->close(); }, nullptr, nullptr); hb_draw_funcs_make_immutable(d); return d; }();
    PB b; hb_font_draw_glyph(f, g, D, &b); return b.detach();
}
std::string to_utf8(const std::vector<uint32_t>& c) { std::string s; for (uint32_t u : c) { if (u < 0x80) s += char(u); else if (u < 0x800) { s += char(0xC0 | (u >> 6)); s += char(0x80 | (u & 63)); } else if (u < 0x10000) { s += char(0xE0 | (u >> 12)); s += char(0x80 | ((u >> 6) & 63)); s += char(0x80 | (u & 63)); } else { s += char(0xF0 | (u >> 18)); s += char(0x80 | ((u >> 12) & 63)); s += char(0x80 | ((u >> 6) & 63)); s += char(0x80 | (u & 63)); } } return s; }
bool font_covers(const std::string& t, const std::string& fn) { std::lock_guard<std::recursive_mutex> L(MX); auto F = font(fn, {}); for (auto c : code_points(t)) { hb_codepoint_t g; if (c != 0x200C && c != 0x200D && c != 0x200F && c != 0x200E && !hb_font_get_nominal_glyph(F.f, c, &g)) return false; } return true; }
/// In a line that runs from right to left, numbers and Latin words still read from left to right.
static void turn_words(std::vector<uint32_t>& cp) {
    auto dig = [](uint32_t c) { return (c >= '0' && c <= '9') || (c >= 0x660 && c <= 0x669) || (c >= 0x6F0 && c <= 0x6F9); }; auto sep = [](uint32_t c) { return c == '.' || c == ',' || c == ':' || c == '/' || c == 0x66B || c == 0x66C; }; auto link = [](uint32_t c) { return c == ' ' || c == '.' || c == ',' || c == '-' || c == '&' || c == '\'' || c == 0x2019 || c == 0x2013; }; const size_t n = cp.size();
    for (size_t i = 0; i < n;) {
        if (!dig(cp[i]) && !latin(cp[i])) { i++; continue; } size_t j = i; bool word = false;
        while (j < n) { if (dig(cp[j]) || latin(cp[j])) { word |= latin(cp[j]); j++; } else if (sep(cp[j]) && j + 1 < n && dig(cp[j + 1])) j++; else { size_t k = j; while (word && k < n && link(cp[k])) k++; if (k > j && k < n && (dig(cp[k]) || latin(cp[k]))) j = k; else break; } }
        std::reverse(cp.begin() + long(i), cp.begin() + long(j)); i = j;
    }
}
/// A line of letters with their places, in font units (y upwards).
struct Run { struct G { hb_codepoint_t g; double x, y; }; std::vector<G> g; double advance = 0; Fnt F; };
static Run run(const std::string& text, const std::string& fn, const Feats& ft, const FontVar& var) {
    auto cp = code_points(text); bool ltr = !has_arabic(text) && has_latin(text); if (!ltr) turn_words(cp);
    auto F = font(fn, var); hb_buffer_t* b = hb_buffer_create(); hb_buffer_add_utf32(b, cp.data(), int(cp.size()), 0, int(cp.size())); hb_buffer_set_direction(b, ltr ? HB_DIRECTION_LTR : HB_DIRECTION_RTL); hb_buffer_set_script(b, ltr ? HB_SCRIPT_LATIN : HB_SCRIPT_ARABIC); hb_buffer_set_language(b, hb_language_from_string(ltr ? "tr" : "ar", -1));
    std::vector<hb_feature_t> H; auto add = [&](const std::string& g, unsigned v, unsigned s, unsigned e) { H.push_back({hb_tag_from_string(g.c_str(), -1), v, s, e}); }; for (auto& a : ft) add(a.tag, unsigned(a.value), a.at.empty() ? 0 : unsigned(a.at[0]), a.at.empty() ? unsigned(-1) : unsigned(a.at[1])); if (ltr) for (auto g : {"liga", "clig", "dlig"}) add(g, 0, 0, unsigned(-1));
    hb_shape(F.f, b, H.data(), unsigned(H.size())); unsigned n; auto* I = hb_buffer_get_glyph_infos(b, &n); auto* P = hb_buffer_get_glyph_positions(b, &n); Run o; o.F = F; double x = 0, y = 0;
    for (unsigned i = 0; i < n; i++) {
        if (!I[i].codepoint) continue;   // no such letter in this font: see face() and printable()
        o.g.push_back({I[i].codepoint, x + P[i].x_offset, y + P[i].y_offset}); x += P[i].x_advance; y += P[i].y_advance;
        if (ltr) { size_t c = I[i].cluster; if (c + 1 < cp.size() && cp[c] == 'f' && (cp[c + 1] == 'i' || cp[c + 1] == 0xEE)) x += F.upem * .10; }   // the hook of f must not hide the dot of i
    }
    hb_buffer_destroy(b); o.advance = x; return o;
}
Shaped shape(const std::string& text, const std::string& fn, const Feats& ft, const FontVar& var, bool un) {
    std::lock_guard<std::recursive_mutex> L(MX); static std::map<std::string, Shaped> C; std::string key = FD + fn + "\x01" + text + (un ? "\x01u" : "\x01n"); for (auto& a : ft) { key += "|" + a.tag + std::to_string(a.value); for (int i : a.at) key += "," + std::to_string(i); } for (auto& a : var) key += "~" + a.first + std::to_string(a.second);
    if (auto i = C.find(key); i != C.end()) return i->second;
    Run q = run(text, fn, ft, var); PB out; SkOpBuilder ob; bool any = false; for (auto& a : q.g) { Path g = moved(glyph(q.F.f, a.g), a.x, -a.y); if (!g.isEmpty()) { ob.add(g, kUnion_SkPathOp); out.addPath(g); any = true; } }
    Path o = out.detach(); if (un && any) if (auto r = ob.resolve(); r && !r->isEmpty()) o = *r; Shaped s; float k = 1.f / float(q.F.upem); s.path = xform(o, Mat::Scale(k, k)); s.advance = q.advance / q.F.upem; s.box = tight(s.path); if (C.size() > 6000) C.clear(); C[key] = s; return s;
}
/// One letter of the pen hand at letter size 1, standing on the origin: corners rounded, strokes `grow` stronger. Kept, because this is the slow part.
static const Region& pen_letter(const Fnt& F, hb_codepoint_t g, double lift, double grow) {
    static std::map<std::tuple<hb_font_t*, hb_codepoint_t, double, double>, Region> C; auto key = std::make_tuple(F.f, g, lift, grow); if (auto i = C.find(key); i != C.end()) return i->second;
    const float k = 1.f / float(F.upem); auto R = rings(xform(moved(glyph(F.f, g), 0, -lift), Mat::Scale(k, k)), 8, 12); size_t bi = 0; for (size_t i = 0; i < R.size(); i++) if (std::abs(area(R[i])) > std::abs(area(R[bi]))) bi = i; double sg = R.empty() ? 1 : area(R[bi]) > 0 ? 1 : -1;
    std::vector<Region> A, B; for (auto& r : R) (area(r) * sg > 0 ? A : B).push_back(Region::from(r)); Region out = Region::unite(A); for (auto& r : B) out = out - r;
    const double xh = .47; std::vector<Region> parts; for (auto& g : out.parts()) { auto b = g.bounds(); if (g.area() < .02 && b.y1 < -xh + .03) { V2 c = g.centroid(); g = g.map([&](V2 p) { return V2{c.x + (p.x - c.x) * 1.22, c.y + (p.y - c.y) * 1.22 - .055}; }); } parts.push_back(g); }   // dots of i, ü, ö and İ never melt into the stem
    return C[key] = Region::unite(parts).buffer(-.004).buffer(.004 + grow);
}
Shaped pen(const std::string& text, const std::string& fn, double grow, double wob) {
    std::lock_guard<std::recursive_mutex> L(MX); static std::map<std::string, Shaped> C; std::string key = FD + fn + "\x01" + text + "\x01" + std::to_string(grow) + "," + std::to_string(wob); if (auto i = C.find(key); i != C.end()) return i->second;
    const Run q = run(text, fn, {}, {}); std::vector<Region> parts; for (auto& a : q.g) if (const Region& g = pen_letter(q.F, a.g, a.y, grow); !g.empty()) parts.push_back(g.moved(a.x / q.F.upem, 0));
    Region out = Region::unite(parts); PyRandom rnd(text); double f[4]; for (auto& v : f) v = rnd.uniform(0, 6.28); std::vector<Pts> O;
    for (auto g : out.parts()) { g = g.segmentize(.03); double a = rad(rnd.uniform(-1.5, 1.5) * wob); V2 c = g.centroid(); g = g.map([&](V2 p) { V2 d = p - c; return V2{c.x + d.x * std::cos(a) - d.y * std::sin(a), c.y + d.x * std::sin(a) + d.y * std::cos(a)}; }); double sx = 1 + rnd.uniform(-.02, .02) * wob, sy = 1 + rnd.uniform(-.025, .025) * wob; c = g.centroid();
        g = g.map([&](V2 p) { V2 q{c.x + (p.x - c.x) * sx, c.y + (p.y - c.y) * sy}; return V2{q.x + wob * .008 * std::sin(q.y * 7 + f[0]), q.y + wob * (.013 * std::sin(q.x * 3.4 + f[1]) + .005 * std::sin(q.x * 9.5 + f[2]))}; }); for (auto& r : g.r) O.push_back(r); }
    Shaped z; z.path = ring_path(O); z.advance = q.advance / q.F.upem; if (C.size() > 6000) C.clear(); z.box = tight(z.path); C[key] = z; return z;
}
Path text_path(const std::string& t, const std::string& f, const TextOpt& o) {
    Shaped z = has_latin(t) && !has_arabic(t) ? pen(t, f) : shape(t, f, o.feats, o.var); double s = o.size > 0 ? o.size : 1e9; if (o.width > 0) s = std::min(s, o.width / z.box.width()); if (o.height > 0) s = std::min(s, o.height / z.box.height());
    Mat m = Mat::Translate(SkScalar(o.cx), SkScalar(o.cy)); if (o.angle != 0) m.preRotate(SkScalar(o.angle)); m.preScale(SkScalar(s), SkScalar(s)); m.preTranslate(-(z.box.left() + z.box.right()) / 2, o.baseline ? 0 : -(z.box.top() + z.box.bottom()) / 2); return xform(z.path, m);
}
SkRect ink(const std::string& t, const std::string& f, const Feats& ft) { return shape(t, f, ft).box; }
}  // namespace ar
