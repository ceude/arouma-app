#include "tree_art.h"
#include <algorithm>
namespace ar::tree {
using namespace kit; using U32 = std::u32string;
static const char *NM = "NewMadina.otf", *RK = "ReemKufi.ttf";
static U32 u32(const Str& s) { U32 o; for (size_t i = 0; i < s.size();) { uint8_t c = uint8_t(s[i]); int n = c < 0x80 ? 1 : c < 0xE0 ? 2 : c < 0xF0 ? 3 : 4; uint32_t u = n == 1 ? c : c & (0xFFu >> (n + 1)); for (int k = 1; k < n && i + size_t(k) < s.size(); k++) u = (u << 6) | (uint8_t(s[i + size_t(k)]) & 0x3Fu); o += char32_t(u); i += size_t(n); } return o; }
static Str u8(const U32& c) { Str s; for (char32_t u : c) { if (u < 0x80) s += char(u); else if (u < 0x800) { s += char(0xC0 | (u >> 6)); s += char(0x80 | (u & 63)); } else if (u < 0x10000) { s += char(0xE0 | (u >> 12)); s += char(0x80 | ((u >> 6) & 63)); s += char(0x80 | (u & 63)); } else { s += char(0xF0 | (u >> 18)); s += char(0x80 | ((u >> 12) & 63)); s += char(0x80 | ((u >> 6) & 63)); s += char(0x80 | (u & 63)); } } return s; }
static std::vector<U32> words(const Str& t) { std::vector<U32> o; U32 c; for (char32_t u : u32(t)) if (u == ' ' || u == 0xA0) { if (!c.empty()) o.push_back(c); c.clear(); } else c += u; if (!c.empty()) o.push_back(c); return o; }
static bool mark(char32_t c) { return (c >= 0x64B && c <= 0x65F) || c == 0x670 || c == 0x640; }
static int last_letter(const U32& w) { int i = int(w.size()) - 1; while (i > 0 && mark(w[size_t(i)])) i--; return i; }
static Path centred(const Path& p, double x, double y) { auto b = tight(p); return moved(p, x - (b.left() + b.right()) / 2, y - (b.top() + b.bottom()) / 2); }
static double fitted(const SkRect& ink, const TitleBox& b, double refw) {   // letter size for ink measured at size 1
    double e = b.em; if (ink.width() * e < refw) e = std::min(b.em * b.grow, refw / ink.width()); return std::min({e, b.w / ink.width(), b.h / ink.height()});
}
// ---- Naskh
static Path yeh_dots() {   // the two points this face leaves out under a last yeh
    Region d; double best = 1e300; for (auto& g : Region::from(shape("ب", NM).path).parts()) if (g.area() < best) best = g.area(), d = g; V2 c = d.centroid(); double w = d.bounds().w(); return unite({d.moved(-c.x - w * .47, -c.y - w * .08).path(), d.moved(-c.x + w * .47, -c.y + w * .08).path()});
}
static Path word(const U32& w, bool sweep) {
    static const U32 LONG = U"بتثفقنسشصضيىك"; int i = last_letter(w); char32_t z = w[size_t(i)]; bool s = sweep && LONG.find(z) != U32::npos; Feats f; if (s) f.push_back({"cv01", {i, i + 1}, 5}); Path p = shape(u8(w), NM, f).path; if (z != U'ي') return p;
    Path d = yeh_dots(); auto b = tight(p); auto db = tight(d); double cx = b.left() + (s ? .44 : .25), half = db.width() / 2 + .02, low = -1e9; Region r = Region::from(p); for (double x : linspace(cx - half, cx + half, 9)) for (auto& g : r.r) for (size_t k = 0; k < g.size(); k++) { V2 a = g[k], e = g[(k + 1) % g.size()]; if ((a.x > x) != (e.x > x)) low = std::max(low, a.y + (e.y - a.y) * (x - a.x) / (e.x - a.x)); }
    if (low < -1e8) return p; PB q(p); q.addPath(moved(d, cx, low + .045 + db.height() / 2)); return q.detach();
}
static Path line_of(const std::vector<U32>& W, bool sweep) { PB q; double cur = 0; for (size_t i = 0; i < W.size(); i++) { Path p = word(W[i], sweep && i + 1 == W.size()); auto b = tight(p); q.addPath(moved(p, cur - b.right(), 0)); cur -= b.width() + .30; } return q.detach(); }
static Path plain(const Str& t, double x, double y, const TitleBox& b, const Str& font) { TextOpt o; o.size = 1; auto k = tight(text_path(t, font, o)); o.size = std::min({b.em, b.w / k.width(), b.h / k.height()}); o.cx = x; o.cy = y; return text_path(t, font, o); }
Path brush_title(const Str& t, double x, double y, const TitleBox& b, double weight, double latin_em) {
    if (words(t).empty()) return Path(); if (!has_arabic(t)) { Str f = face(t, "Fondamento-Regular.ttf"); TextOpt o; o.size = 1; auto k = tight(text_path(t, f, o)); o.size = fitted(k, {latin_em, b.w, b.h, b.grow}, latin_em * 4.95); o.cx = x; o.cy = y; return text_path(t, f, o); }
    if (!font_covers(t, NM)) return bold(plain(t, x, y, {b.em * .95, b.w, b.h}, "Amiri-Bold.ttf"), weight * .5);
    auto W = words(t); Path p = line_of(W, true); double e = fitted(tight(p), b, b.em * 3.46); Path q = line_of(W, false); double e2 = fitted(tight(q), b, b.em * 3.46); if (e < e2 * .88 && e < b.em * .95) p = q, e = e2;   // the long stroke only if the letters stay large
    return bold(centred(xform(p, Mat::Scale(SkScalar(e), SkScalar(e))), x, y), weight);
}
// ---- Kufi for plaster
static Path sturdy(const Path& p) {   // hamza and madda are cut as strongly as the letters, hair cracks are closed
    std::vector<Region> o; for (auto& g : Region::from(p).parts()) { double a = g.area(), r = g.bounds().w() / 2; if (a < .02 && std::abs(a - M_PI * r * r) > .12 * M_PI * r * r) { V2 c = g.centroid(); g = g.scaled(1.18, 1.18, c).buffer(.012); } o.push_back(g); } return Region::unite(o).buffer(.012).buffer(-.012).path();
}
Path slab_title(const Str& t, double x, double y, const TitleBox& b, double latin_em) {
    auto W = words(t); if (W.empty()) return Path(); if (!has_arabic(t)) { Str f = face(t, "Fondamento-Regular.ttf"); TextOpt o; o.size = 1; auto k = tight(text_path(t, f, o)); o.size = fitted(k, {latin_em, b.w, b.h, 1.1}, latin_em * 4.95); o.cx = x; o.cy = y + 2; return text_path(t, f, o); }
    if (!font_covers(t, RK)) return bold(plain(t, x, y, {b.em, b.w, b.h}, "Amiri-Bold.ttf"), 2.4);
    static const U32 OPEN = U"اأإآٱدذرزوؤةىء"; const FontVar V{{"wght", 700}}; PB q; double cur = 0; bool first = true;
    for (auto& w : W) {   // letters that do not join are set one by one with open joints
        std::vector<U32> S(1); for (size_t i = 0; i < w.size(); i++) { S.back() += w[i]; if (OPEN.find(w[i]) != U32::npos && i + 1 < w.size() && !mark(w[i + 1])) S.emplace_back(); } bool start = true;
        for (auto& s : S) {
            if (s.empty()) continue; bool madda = s == U"آ"; if (madda) s = U"ا"; Feats f; for (size_t i = 0; i < s.size(); i++) if (U32(U"ةهم").find(s[i]) != U32::npos) f.push_back({"cv01", {int(i), int(i) + 1}, 1});
            Path p = sturdy(shape(u8(s), RK, f, V).path); auto k = tight(p); cur -= first ? 0 : start ? .40 : s[0] == U'ل' ? .17 : s[0] == U'ف' ? .15 : .135; double x1 = cur, x0 = cur - k.width(); q.addPath(moved(p, cur - k.right(), 0));
            if (madda) { double cx = (x0 + x1) / 2, h = .118 * .62, yy = k.top() - .10; q.addPath(poly({{cx - .15, yy}, {cx - .12, yy - h}, {cx + .15, yy - h * 1.25}, {cx + .12, yy - h * .25}})); }   // a plain thick bar
            cur = x0; first = start = false;
        }
    }
    Path p = q.detach(); double e = fitted(tight(p), b, b.em * 3.3); return bold(centred(xform(p, Mat::Scale(SkScalar(e), SkScalar(e))), x, y), 1.2);
}
}  // namespace ar::tree
