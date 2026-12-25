#include "tree_art.h"
#include <algorithm>
#include <map>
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
/// How far the ink of a path reaches at every height (or, across, at every place of its width): left/right or top/bottom edge in bands of `step`.
struct Edges { Vec lo, hi; double from, step; };
static Edges edges(const Path& p, bool across, double from, double to, double step) {
    const int n = int((to - from) / step) + 1; Edges e{Vec(size_t(n), 1e9), Vec(size_t(n), -1e9), from, step}; for (auto& g : rings(p)) for (size_t i = 0; i < g.size(); i++) { V2 a = g[i], b = g[(i + 1) % g.size()]; if (across) a = {a.y, a.x}, b = {b.y, b.x}; const int m = int(std::abs(b.y - a.y) / step * 2) + 1; for (int k = 0; k <= m; k++) { V2 q = a + (b - a) * (double(k) / m); const int j = int((q.y - from) / step); if (j >= 0 && j < n) e.lo[size_t(j)] = std::min(e.lo[size_t(j)], q.x), e.hi[size_t(j)] = std::max(e.hi[size_t(j)], q.x); } } return e;
}
static double word_gap(const Path& right, const Path& left) {   // the white between two words as the eye measures it (left set flush at x 0): a tail below the line does not count as a wall
    const Edges a = edges(right, false, -1.3, .9, .06), b = edges(left, false, -1.3, .9, .06); double sum = 0, least = 1e9; int n = 0; for (size_t i = 0; i < a.lo.size(); i++) if (a.lo[i] < 1e8 && b.hi[i] > -1e8) { const double d = a.lo[i] - b.hi[i]; sum += std::min(d, .7); least = std::min(least, d); n++; } return n ? .5 * (least + sum / n) : .30;
}
static Path line_of(const std::vector<U32>& W, bool sweep) {
    PB q; double cur = 0; Path last; for (size_t i = 0; i < W.size(); i++) { Path p = word(W[i], sweep && i + 1 == W.size()); auto b = tight(p); p = moved(p, -b.right(), 0); if (i) cur -= clip(.54 - word_gap(last, p), .16, .50); p = moved(p, cur, 0); q.addPath(p); last = moved(p, -(cur - b.width()), 0); cur -= b.width(); } return q.detach();
}
double row_drop(const Path& p, const Path& q, double near) {
    const auto A = tight(p), B = tight(q); const double w0 = std::min(A.left(), B.left()) - near, w1 = std::max(A.right(), B.right()) + near, st = std::max(near * .5, (w1 - w0) / 240); const Edges e = edges(p, true, w0, w1, st), f = edges(q, true, w0, w1, st); double drop = -1e9; const int n = int(e.lo.size()), m = int(std::ceil(near / st)); for (int i = 0; i < n; i++) for (int j = std::max(0, i - m); j <= std::min(n - 1, i + m); j++) if (e.hi[size_t(i)] > -1e8 && f.lo[size_t(j)] < 1e8) drop = std::max(drop, e.hi[size_t(i)] - f.lo[size_t(j)]); return drop < -1e8 ? A.bottom() - B.top() : drop;
}
/// Two lines centred on each other, as close as their ink allows.
static Path stacked(const Path& a, const Path& b) {
    auto A = tight(a), B = tight(b); const Path p = moved(a, -A.centerX(), 0), q = moved(b, -B.centerX(), 0); PB o(p); o.addPath(moved(q, 0, row_drop(p, q, .10) + .12)); return o.detach();
}
/// A long name on two balanced lines, if that makes its letters clearly larger than one line does (size e): the line is broken before «بن», never behind it.
static bool two_rows(const std::vector<U32>& W, const std::function<Path(const std::vector<U32>&, bool)>& set, const TitleBox& b, double usual, double& e, Path& out) {
    if (W.size() < 2 || e > usual * .66) return false; double best = 1e300; size_t cut = 0; Vec at{0}; for (auto& w : W) at.push_back(at.back() + tight(set({w}, false)).width() + .3);
    for (size_t i = 1; i < W.size(); i++) { const U32& z = W[i - 1]; double c = std::max(at[i], at.back() - at[i]); if (z == U"بن" || z == U"ابن" || z == U"بنت" || z == U"آل" || z == U"ال") c += 1.5; if (c < best) best = c, cut = i; }
    const Path p = stacked(set({W.begin(), W.begin() + long(cut)}, false), set({W.begin() + long(cut), W.end()}, false)); auto k = tight(p); const double e2 = std::min({usual, b.w / k.width(), b.h * 1.06 / k.height()}); if (e2 < e * 1.12) return false; e = e2; out = p; return true;
}
static Path latin_row(const std::vector<U32>& W, const Str& f) { Str t; for (auto& w : W) t += (t.empty() ? "" : " ") + u8(w); TextOpt o; o.size = 1; return text_path(t, f, o); }
static Path plain(const Str& t, double x, double y, const TitleBox& b, const Str& font) { TextOpt o; o.size = 1; auto k = tight(text_path(t, font, o)); o.size = std::min({b.em, b.w / k.width(), b.h / k.height()}); o.cx = x; o.cy = y; return text_path(t, font, o); }
Path brush_title(const Str& t, double x, double y, const TitleBox& b, double weight, double latin_em) {
    if (words(t).empty()) return Path(); if (!has_arabic(t)) { Str f = face(t, "Fondamento-Regular.ttf"); TextOpt o; o.size = 1; auto k = tight(text_path(t, f, o)); o.size = fitted(k, {latin_em, b.w, b.h, b.grow}, latin_em * 4.95); if (Path two; two_rows(words(t), [&](auto& W, bool) { return latin_row(W, f); }, b, latin_em, o.size, two)) return centred(xform(two, Mat::Scale(SkScalar(o.size), SkScalar(o.size))), x, y); o.cx = x; o.cy = y; return text_path(t, f, o); }
    if (!font_covers(t, NM)) return bold(plain(t, x, y, {b.em * .95, b.w, b.h}, "Amiri-Bold.ttf"), weight * .5);
    auto W = words(t); Path p = line_of(W, true); double e = fitted(tight(p), b, b.em * 3.46); Path q = line_of(W, false); double e2 = fitted(tight(q), b, b.em * 3.46); if (e < e2 * .88 && e < b.em * .95) p = q, e = e2;   // the long stroke only if the letters stay large
    two_rows(W, line_of, b, b.em, e, p);
    return bold(centred(xform(p, Mat::Scale(SkScalar(e), SkScalar(e))), x, y), weight);
}
// ---- Kufi for plaster
static Path sturdy(const Path& p) {   // hamza and madda are cut as strongly as the letters, hair cracks are closed
    std::vector<Region> o; for (auto& g : Region::from(p).parts()) { double a = g.area(), r = g.bounds().w() / 2; if (a < .02 && std::abs(a - M_PI * r * r) > .12 * M_PI * r * r) { V2 c = g.centroid(); g = g.scaled(1.18, 1.18, c).buffer(.012); } o.push_back(g); } return Region::unite(o).buffer(.012).buffer(-.012).path();
}
/// Letters thickened one by one: joining all of a long title in one go takes many times as long, and letters that stand apart do not need it.
static Path bold_apart(const Path& p, double w) {
    struct Piece { PB path; SkRect box; }; std::vector<Piece> v; PB c; auto end = [&] { Path q = c.detach(); if (q.isEmpty()) return; SkRect k = tight(q); k.outset(SkScalar(w), SkScalar(w)); Piece n{PB(), k};
        for (bool again = true; again;) { again = false; for (size_t i = 0; i < v.size(); i++) if (SkRect::Intersects(v[i].box, n.box)) { n.path.addPath(v[i].path.detach()); n.box.join(v[i].box); v.erase(v.begin() + long(i)); again = true; break; } } n.path.addPath(q); v.push_back(std::move(n)); };
    SkPathIter it = p.iter(); while (auto r = it.next()) { auto& P = r->fPoints; switch (r->fVerb) { case SkPathVerb::kMove: end(); c.moveTo(P[0]); break; case SkPathVerb::kLine: c.lineTo(P[1]); break; case SkPathVerb::kQuad: c.quadTo(P[1], P[2]); break; case SkPathVerb::kConic: c.conicTo(P[1], P[2], r->conicWeight()); break; case SkPathVerb::kCubic: c.cubicTo(P[1], P[2], P[3]); break; case SkPathVerb::kClose: c.close(); break; } } end();
    PB o; o.setFillType(SkPathFillType::kEvenOdd); for (auto& q : v) { q.path.setFillType(p.getFillType()); o.addPath(bold(q.path.detach(), w)); } return o.detach();
}
Path slab_title(const Str& t, double x, double y, const TitleBox& b, double latin_em) {
    auto W = words(t); if (W.empty()) return Path(); if (!has_arabic(t)) { Str f = face(t, "Fondamento-Regular.ttf"); TextOpt o; o.size = 1; auto k = tight(text_path(t, f, o)); o.size = fitted(k, {latin_em, b.w, b.h, 1.1}, latin_em * 4.95); if (Path two; two_rows(words(t), [&](auto& W, bool) { return latin_row(W, f); }, b, latin_em, o.size, two)) return centred(xform(two, Mat::Scale(SkScalar(o.size), SkScalar(o.size))), x, y + 2); o.cx = x; o.cy = y + 2; return text_path(t, f, o); }
    if (!font_covers(t, RK)) return bold(plain(t, x, y, {b.em, b.w, b.h}, "Amiri-Bold.ttf"), 2.4);
    static const U32 OPEN = U"اأإآٱدذرزوؤةىء"; const FontVar V{{"wght", 700}}; std::map<Str, Path> cut;   // every group of letters is cut once, however often the lines are tried
    auto row = [&](const std::vector<U32>& R, bool) { PB q; double cur = 0; bool first = true;
    for (auto& w : R) {   // letters that do not join are set one by one with open joints
        std::vector<U32> S(1); for (size_t i = 0; i < w.size(); i++) { S.back() += w[i]; if (OPEN.find(w[i]) != U32::npos && i + 1 < w.size() && !mark(w[i + 1])) S.emplace_back(); } bool start = true;
        for (auto& s : S) {
            if (s.empty()) continue; bool madda = s == U"آ"; if (madda) s = U"ا"; Feats f; for (size_t i = 0; i < s.size(); i++) if (U32(U"ةهم").find(s[i]) != U32::npos) f.push_back({"cv01", {int(i), int(i) + 1}, 1});
            const Str key = u8(s); auto had = cut.find(key); if (had == cut.end()) had = cut.emplace(key, sturdy(shape(key, RK, f, V).path)).first; const Path& p = had->second; auto k = tight(p); cur -= first ? 0 : start ? .40 : s[0] == U'ل' ? .17 : s[0] == U'ف' ? .15 : .135; double x1 = cur, x0 = cur - k.width(); q.addPath(moved(p, cur - k.right(), 0));
            if (madda) { double cx = (x0 + x1) / 2, h = .118 * .62, yy = k.top() - .10; q.addPath(poly({{cx - .15, yy}, {cx - .12, yy - h}, {cx + .15, yy - h * 1.25}, {cx + .12, yy - h * .25}})); }   // a plain thick bar
            cur = x0; first = start = false;
        }
    }
    return q.detach(); };
    Path p = row(W, false); double e = fitted(tight(p), b, b.em * 3.3); two_rows(W, row, b, b.em, e, p); return bold_apart(centred(xform(p, Mat::Scale(SkScalar(e), SkScalar(e))), x, y), 1.2);
}
}  // namespace ar::tree
