#include "kit.h"
#include <algorithm>
#include <array>
#include <map>
#include <mutex>
namespace ar::kit {
// ---- the recorded scene
static const std::set<Str>& golds() { static const std::set<Str> G{"#7d5a1e", "#c79a45", "#f3dc9b", "#b98a35", "#8a6421", "#cda553", "#d2ac5f", "#e9cb84", "#f0cf86", "#f6dc9c", "#d4ac5a"}; return G; }
static constexpr const char* GFLAT = "#b98a3a";
static uint32_t flow_col(double a, double r) { return 0xFF000000u | uint32_t(int(127.5 + 127 * std::cos(2 * a))) << 16 | uint32_t(int(127.5 + 127 * std::sin(2 * a))) << 8 | uint32_t(int(20 + 215 * pymod(r, 1))); }
void Rec::add(const Path& p0, const Str& col, double a, double w, uint8_t mask, uint8_t kind, bool butt) {
    if (p0.isEmpty()) return; Scene::Op o{}; Path p = p0; o.mtx = -1; o.width = float(w);
    if (!m.isIdentity()) { if (w > 0 && !m.isSimilarity()) { o.mtx = int(S.mtx.size()); if (!S.mtx.empty() && S.mtx.back() == m) o.mtx--; else S.mtx.push_back(m); } else { p = xform(p0, m); if (w > 0) o.width = float(w * std::sqrt(std::abs(m.getScaleX() * m.getScaleY() - m.getSkewX() * m.getSkewY()))); } }
    o.box = p.getBounds(); if (!p.isFinite()) return; if (w > 0) o.box.outset(o.width, o.width); if (o.mtx >= 0) o.box = m.mapRect(o.box);
    o.pt = uint32_t(S.pts.size()); o.verb = uint32_t(S.verbs.size()); o.conic = uint32_t(S.conics.size()); auto P = p.points(); auto V = p.verbs(); auto C = p.conicWeights();
    S.pts.insert(S.pts.end(), P.begin(), P.end()); o.npt = uint32_t(P.size()); bool plain = V.size() == P.size() + 1 && V[0] == SkPathVerb::kMove && V.back() == SkPathVerb::kClose; if (plain) for (size_t i = 1; i + 1 < V.size(); i++) if (V[i] != SkPathVerb::kLine) { plain = false; break; }
    if (!plain) { S.verbs.insert(S.verbs.end(), V.begin(), V.end()); o.nverb = uint32_t(V.size()); S.conics.insert(S.conics.end(), C.begin(), C.end()); o.nconic = uint32_t(C.size()); }   // no verbs: a closed polygon
    o.ft = uint8_t(p.getFillType()); o.gold = golds().count(col); o.col = rgb(o.gold && kind == Scene::Paint ? GFLAT : col); o.alpha = float(a); o.flow = flow_col(ang, rid); o.h = uint8_t(255 * hh); o.clip = cl; o.kind = kind; o.mask = mask; o.butt = butt; S.ops.push_back(o);
}
void Rec::save() { st.push_back({m, cl}); }
void Rec::restore() { m = st.back().m; cl = st.back().clip; st.pop_back(); }
void Rec::translate(double x, double y) { m.preTranslate(SkScalar(x), SkScalar(y)); }
void Rec::rotate(double d) { m.preRotate(SkScalar(d)); }
void Rec::scale(double x, double y) { m.preScale(SkScalar(x), SkScalar(y)); }
void Rec::clip(const Path& p, bool minus) { S.clips.push_back({cl, xform(p, m), minus}); cl = int(S.clips.size()) - 1; }
void Rec::fill(const Path& p, const Str& c, double a, uint8_t k) { add(p, c, a, 0, k, Scene::Paint, false); }
void Rec::stroke(const Path& p, const Str& c, double w, double a, uint8_t k, bool rc) { add(p, c, a, w, k, Scene::Paint, !rc); }
void Rec::circle(double x, double y, double r, const Str& c) { fill(Path::Circle(SkScalar(x), SkScalar(y), SkScalar(r)), c); }
void Rec::circle_line(double x, double y, double r, const Str& c, double w, double a) { stroke(Path::Circle(SkScalar(x), SkScalar(y), SkScalar(r)), c, w, a); }
void Rec::rect(double a, double b, double c, double d, const Str& col) { fill(Path::Rect(SkRect::MakeLTRB(SkScalar(a), SkScalar(b), SkScalar(c), SkScalar(d)).makeSorted()), col); }
void Rec::letter(const Path& p, const Str& c, bool gold) { if (gold) add(p, GFLAT, 1, 0, InColor | InFoil, Scene::GoldLetter, false); else add(p, c, 1, 0, InText, Scene::Letter, false); }
size_t Scene::bytes() const { return ops.capacity() * sizeof(Op) + pts.capacity() * sizeof(SkPoint) + verbs.capacity() + conics.capacity() * 4; }
Path Scene::path(const Op& o) const {
    SkSpan<const SkPoint> P(&pts[o.pt], o.npt); auto ft = SkPathFillType(o.ft); if (!o.nverb) return Path::Polygon(P, true, ft, true);
    return Path::Raw(P, {&verbs[o.verb], o.nverb}, {o.nconic ? &conics[o.conic] : nullptr, o.nconic}, ft, true);
}
void Scene::play(Canvas& c, Pass ps) const {
    const uint8_t bit = uint8_t(1u << int(ps)); const int base = c.save(); SkRect see; if (!c.getLocalClipBounds(&see)) { c.restoreToCount(base); return; } int cur = -1; SkPaint q; q.setAntiAlias(true);
    for (auto& o : ops) {
        if (!(o.mask & bit) || !SkRect::Intersects(see, o.box) ) continue; float a = 1; SkColor col = 0;
        switch (ps) {
            case Pass::Color: col = o.col; a = o.alpha; break;
            case Pass::Text: if (o.kind != Letter) continue; col = o.col; break;
            case Pass::Foil: if (o.kind == GoldLetter) col = SkColorSetRGB(255, 0, 0); else { if (!o.gold && o.alpha <= .5f) continue; col = o.gold ? SK_ColorWHITE : SK_ColorBLACK; a = o.alpha; } break;   // red marks lettering: no wear there
            case Pass::Flow: if (o.width > 0 || o.alpha <= .45f) continue; col = o.flow; break;
            case Pass::Relief: if (o.alpha <= .45f) continue; col = SkColorSetRGB(o.h, o.h, o.h); break;
        }
        if (o.clip != cur) { c.restoreToCount(base); c.save(); std::vector<int> k; for (int i = o.clip; i >= 0; i = clips[size_t(i)].parent) k.push_back(i); for (size_t i = k.size(); i-- > 0;) c.clipPath(clips[size_t(k[i])].path, clips[size_t(k[i])].minus ? SkClipOp::kDifference : SkClipOp::kIntersect, true); cur = o.clip; }
        q.setColor(SkColorSetA(col, U8CPU(std::lround(255 * a)))); if (o.width > 0) { q.setStyle(SkPaint::kStroke_Style); q.setStrokeWidth(o.width); q.setStrokeCap(o.butt ? SkPaint::kButt_Cap : SkPaint::kRound_Cap); q.setStrokeJoin(SkPaint::kRound_Join); } else q.setStyle(SkPaint::kFill_Style);
        if (o.mtx >= 0) { c.save(); c.concat(mtx[size_t(o.mtx)]); c.drawPath(path(o), q); c.restore(); } else c.drawPath(path(o), q);
    }
    c.restoreToCount(base);
}
// ---- colours, rules
Str ramp(const Cols& c, double t) { t = std::max(0.0, std::min(.9999, t)) * double(c.size() - 1); int i = int(t); return mix(c[size_t(i)], c[size_t(i) + 1], t - i); }
static SkRect rc(double x, double y, double w, double h) { return SkRect::MakeXYWH(SkScalar(x), SkScalar(y), SkScalar(w), SkScalar(h)); }
Path ring_shape(double x, double y, double w, double h, double t) { PB p; p.setFillType(SkPathFillType::kEvenOdd); p.addRect(rc(x, y, w, h)); p.addRect(rc(x + t, y + t, w - 2 * t, h - 2 * t)); return p.detach(); }
void ring(Rec& c, double x, double y, double w, double h, double t, const Str& col) { c.fill(ring_shape(x, y, w, h, t), col); }
void hrule(Rec& c, double x, double y, double w, double h, double t, const Str& line, double lw) { ring(c, x - lw, y - lw, w + 2 * lw, h + 2 * lw, t + 2 * lw, line); ring(c, x, y, w, h, t, "#c79a45"); }
Path bold(const Path& p, double w) { SkPaint s; s.setStyle(SkPaint::kStroke_Style); s.setStrokeWidth(SkScalar(w)); s.setStrokeJoin(SkPaint::kRound_Join); auto r = op(p, outline(p, s), kUnion_SkPathOp); return r ? *r : p; }
// ---- lettering
Str face(const Str& t, const Str& pref) {
    if (font_covers(t, pref)) return pref;
    for (auto f : {"Amiri-Bold.ttf", "Amiri-Regular.ttf", "Fondamento-Regular.ttf"}) if (font_covers(t, f)) return f;
    return pref;
}
/// The two points the Madina faces leave out under a last yeh.
static Path yeh_dots(const Str& font) {
    Region d; double best = 1e300; for (auto& g : Region::from(shape("ب", font).path).parts()) if (g.area() < best) best = g.area(), d = g; V2 c = d.centroid(); double w = d.bounds().w(); return unite({d.moved(-c.x - w * .47, -c.y - w * .08).path(), d.moved(-c.x + w * .47, -c.y + w * .08).path()});
}
Path naskh_word(const Str& word, const Str& font, bool sweep) {
    static const std::u32string LONG = U"بتثفقنسشصضيىك"; auto w = code_points(word); if (w.empty()) return Path(); auto mark = [](uint32_t c) { return (c >= 0x64B && c <= 0x65F) || c == 0x670 || c == 0x640; }; int i = int(w.size()) - 1; while (i > 0 && mark(w[size_t(i)])) i--; char32_t z = w[size_t(i)]; bool s = sweep && LONG.find(z) != std::u32string::npos; Feats f; if (s) f.push_back({"cv01", {i, i + 1}, 5}); Path p = shape(word, font, f).path; if (z != U'ي') return p;
    Path d = yeh_dots(font); auto b = tight(p); auto db = tight(d); double cx = b.left() + (s ? .44 : .25), half = db.width() / 2 + .02, low = -1e9; Region r = Region::from(p); for (double x : linspace(cx - half, cx + half, 9)) for (auto& g : r.r) for (size_t k = 0; k < g.size(); k++) { V2 a = g[k], e = g[(k + 1) % g.size()]; if ((a.x > x) != (e.x > x)) low = std::max(low, a.y + (e.y - a.y) * (x - a.x) / (e.x - a.x)); }
    if (low < -1e8) return p; PB q(p); q.addPath(moved(d, cx, low + .045 + db.height() / 2)); return q.detach();
}
Str phrase_face(const Str& t) { return face(t, has_arabic(t) ? "Amiri-Bold.ttf" : "Fondamento-Regular.ttf"); }
static Shaped inked(const Str& t, const Str& f) {   // ink at letter size 1, as text_path draws it; a long pen line is written word by word (a number stays with a word, alone it would run from right to left)
    if (!has_latin(t) || has_arabic(t)) return shape(t, f); if (t.size() < 34) return pen(t, f); PB q; Shaped z = shape(t, f);
    for (size_t i = 0; i < t.size();) { size_t j = std::min(t.find(' ', i), t.size()); while (j < t.size()) { size_t k = std::min(t.find(' ', j + 1), t.size()); if (has_latin(t.substr(i, j - i)) && has_latin(t.substr(j, k - j))) break; j = k; } if (j > i) q.addPath(moved(pen(t.substr(i, j - i), f).path, i ? shape(t.substr(0, i), f).advance : 0, 0)); i = j + 1; } z.path = q.detach(); z.box = tight(z.path); return z;
}
static SkRect box1(const Str& t, const Str& f) { return inked(t, f).box; }
double em_for_width(const Str& t, const Str& f, double w) { return t.empty() ? 0 : w / std::max(1e-6f, box1(t, f).width()); }
std::vector<Line> fit_lines(const Str& t, const Str& f, double em, double mw, int nl, double ms) {
    auto one = [&](const Str& s, double e) { auto b = box1(s, f); return Line{s, e, b.width() * e, b.height() * e}; }; if (t.empty()) return {}; Line a = one(t, em); if (a.w <= mw) return {a}; if (a.w * ms <= mw) return {one(t, em * mw / a.w)};
    std::vector<Str> W; for (size_t i = 0; i < t.size();) { size_t j = std::min(t.find(' ', i), t.size()); if (j > i) W.push_back(t.substr(i, j - i)); i = j + 1; } const size_t n = W.size(); nl = std::min({nl, 3, int(n)}); if (nl < 2) return {one(t, em * mw / a.w)};
    const double gap = shape(" ", f).advance * em; Vec at{0}; for (auto& q : W) at.push_back(at.back() + shape(q, f, {}, {}, false).advance * em + gap);   // the search needs only the widths of the words
    auto width = [&](size_t i, size_t j) { return at[j] - at[i] - gap - .12 * em; }; auto comma = [&](size_t j) { auto& q = W[j - 1]; return q.back() == ',' || q.back() == '.' || (q.size() > 1 && q.compare(q.size() - 2, 2, "،") == 0); };
    size_t half = 0; for (size_t i = 1; i + 1 < n; i++) if (W[i] == "*") { half = i + 1; break; }      // the star stands between two half verses: there the line is broken, and the star goes
    std::vector<size_t> best; double bs = 1e300; auto rate = [&](const std::vector<size_t>& cut) {   // break at a comma if there is one, long line first
        if (half && cut.size() > 2 && std::find(cut.begin(), cut.end(), half) == cut.end()) return;
        double m = 0, cost = 0, last = 0; for (size_t k = 0; k + 1 < cut.size(); k++) m = std::max(m, width(cut[k], cut[k + 1]));
        for (size_t k = 0; k + 1 < cut.size(); k++) { double w = width(cut[k], cut[k + 1]); cost += (m - w) * .5; if (k) cost += std::max(0.0, w - last) * .5; last = w; if (k + 2 < cut.size() && !comma(cut[k + 1])) cost += m * .9; }
        cost += m * 1.5 + std::max(0.0, m * ms - mw) * 50; if (cost < bs) bs = cost, best = cut;
    };
    rate({0, n}); for (size_t i = 1; i < n; i++) { rate({0, i, n}); if (nl > 2) for (size_t j = i + 1; j < n; j++) rate({0, i, j, n}); }
    std::vector<Line> o; double m = 0; for (size_t k = 0; k + 1 < best.size(); k++) { Str q; for (size_t i = best[k]; i < best[k + 1]; i++) if (i + 1 != half || best[k + 1] != half) q += (q.empty() ? "" : " ") + W[i]; o.push_back(one(q, em)); m = std::max(m, o.back().w); }
    if (m > mw) for (auto& l : o) l = one(l.text, em * mw / m); return o;
}
double lines(Rec& c, const std::vector<Line>& L, const Str& f, double x, double y, const Str& col, double step) {
    double w = 0; for (size_t i = 0; i < L.size(); i++) { Shaped z = inked(L[i].text, f); double yy = y + (double(i) - (double(L.size()) - 1) / 2) * L[i].em * step; Mat m = Mat::Translate(SkScalar(x), SkScalar(yy)); m.preScale(SkScalar(L[i].em), SkScalar(L[i].em)); m.preTranslate(-z.box.centerX(), -z.box.centerY()); c.letter(xform(z.path, m), col); w = std::max(w, L[i].w); } return w;
}
static const Vec& half_table(double L, double W) {
    static std::mutex mx; static std::map<std::pair<double, double>, Vec> T; std::lock_guard<std::mutex> g(mx); auto k = std::make_pair(round_n(L, 3), round_n(W, 3)); auto i = T.find(k); if (i != T.end()) return i->second;
    Vec v; for (double x : linspace(-k.first / 2, k.first / 2, 121)) v.push_back(half_width(x, k.first, k.second)); return T[k] = v;
}
Path seat(const Path& t, double L, double W, double lim) {
    Pts P = control_points(t); const Vec H = half_table(L, W), g = linspace(-L / 2, L / 2, 121); Vec D = linspace(-.09, .09, 19); for (auto& d : D) d *= L; std::stable_sort(D.begin(), D.end(), [](double a, double b) { return std::abs(a) < std::abs(b); });
    for (double sc : arange(1, .70, -.02)) for (double dx : D) for (double dy : {0.0, .03 * W, -.03 * W, .07 * W, -.07 * W}) {
        bool ok = true; for (V2 p : P) { double X = p.x * sc + dx, Y = p.y * sc + dy; if (std::abs(X) >= L * .47 || std::abs(Y) > interp(X, g, H) * lim) { ok = false; break; } }
        if (ok) { Mat m = Mat::Translate(SkScalar(dx), SkScalar(dy)); m.preScale(SkScalar(sc), SkScalar(sc)); return xform(t, m); }
    }
    return t;
}
double plate_scale(const Str& name, const Str& font, double em, double w, double h, double inset) {
    Pts Q = along(toranj(w - inset * h, h - inset * h), 400), u; for (V2 q : Q) if (q.y <= 0) u.push_back(q); std::stable_sort(u.begin(), u.end(), [](V2 a, V2 b) { return a.x < b.x; }); Vec X, Y; for (V2 q : u) { X.push_back(q.x); Y.push_back(-q.y); }
    TextOpt o; o.size = em; Pts P = control_points(text_path(name, font, o)); for (double sc : arange(1, .72, -.02)) { bool ok = true; for (V2 p : P) { double x = p.x * sc, y = p.y * sc, lim = x < X.front() || x > X.back() ? 0 : interp(x, X, Y); if (std::abs(y) > lim) { ok = false; break; } } if (ok) return sc; }
    return .74;
}
// ---- the small line below a name
double Two::body() const { return em2 * (font2 == "Amiri-Bold.ttf" ? .42 : .50); }   // a letter without stem, measured in both fonts
Two two_lines(const Str& name, const Str& font, double em, const Str& note, const std::function<double(double)>& half, double slide) {
    Two t; t.font2 = face(note, has_arabic(note) ? "Amiri-Bold.ttf" : "Fondamento-Regular.ttf"); TextOpt o; o.size = 1; const Path A = text_path(name, font, o), B = text_path(note, t.font2, o); const Pts P = control_points(A), Q = control_points(B); const double ha = tight(A).height(), hb = tight(B).height(), H = 2 * half(0), least = 2.65 / (t.font2 == "Amiri-Bold.ttf" ? .42 : .50);
    auto fits = [&](const Pts& C, double e, double y, double& x) { for (double s : {0., 1., -1., 2., -2.}) { x = s * slide; bool ok = true; for (V2 c : C) if (std::abs(c.y * e + y) > half(c.x * e + x)) { ok = false; break; } if (ok) return true; if (slide == 0) break; } x = 0; return false; };
    double e2 = std::max(least, std::min(.50 * em, .32 * H / hb)); auto stack = [&] { const double a = t.em * ha, b = t.em2 * hb, g = clip((H - a - b) / 3, .10 * H * .5, .16 * H), all = a + g + b; t.y = (a - all) / 2; t.y2 = (all - b) / 2; };
    t.em = std::min(em, .62 * H / ha); for (int i = 0; i < 24; i++, t.em *= .97) { t.em2 = std::min(e2, .56 * t.em); if (t.em2 < least) t.em2 = std::min(least, .72 * t.em); stack(); if (fits(P, t.em, t.y, t.x)) break; }
    for (int i = 0; i < 24 && !fits(Q, t.em2, t.y2, t.x2); i++) { t.em2 *= .97; stack(); } fits(P, t.em, t.y, t.x); return t;
}
Two cart_lines(const Person& p, const Str& font, double inset) {
    Pts u; for (V2 q : along(toranj(p.w - inset * p.r, p.r - inset * p.r), 400)) if (q.y <= 0) u.push_back(q); std::stable_sort(u.begin(), u.end(), [](V2 a, V2 b) { return a.x < b.x; }); Vec X, Y; for (V2 q : u) { X.push_back(q.x); Y.push_back(-q.y); }
    return two_lines(p.name, font, p.mem, p.note, [&](double x) { return x < X.front() || x > X.back() ? 0 : interp(x, X, Y); });
}
Two leaf_lines(const Person& p, const Str& font) { const double sg = std::cos(p.ang) < 0 ? -1 : 1; return two_lines(p.name, font, p.em, p.note, [&](double x) { return std::abs(x) >= p.L * .47 ? 0 : half_width(sg * x, p.L, p.W) * .92; }, p.L * .03); }
static void write(Rec& c, const Two& t, const Str& name, const Str& font, const Str& note, V2 at, double a, const Str& ink) {   // a: turn of the plate, radians
    TextOpt o; o.size = t.em; V2 q = at + V2{t.x * std::cos(a) - t.y * std::sin(a), t.x * std::sin(a) + t.y * std::cos(a)}; o.cx = q.x; o.cy = q.y; o.angle = deg(a); c.letter(text_path(name, font, o), ink); o.size = t.em2; q = at + V2{t.x2 * std::cos(a) - t.y2 * std::sin(a), t.x2 * std::sin(a) + t.y2 * std::cos(a)}; o.cx = q.x; o.cy = q.y; c.letter(text_path(note, t.font2, o), ink);
}
// ---- leaves and plates
static const V2 LIGHT{-.55 / std::sqrt(.55 * .55 + .62 * .62 + .56 * .56), -.62 / std::sqrt(.55 * .55 + .62 * .62 + .56 * .56)};
void hleaf(Rec& c, double x, double y, double ang, double L, double W, const Str& col, const LeafLook& k, const Str& name, const Str& font, double em, const Str& note) {
    PyRandom r(k.seed * 7919 + 13); Str dark = k.dark.empty() ? mix(col, "#06120c", .42) : k.dark, light = k.light.empty() ? mix(col, "#e9e2a8", .30) : k.light, line = k.line.empty() ? mix(col, "#050d08", .68) : k.line; const int veins = k.veins;
    double kb = r.uniform(-1, 1) * .0022 * 34 / L; auto b = [kb](V2 p) { return V2{p.x - kb * 2 * p.x * p.y * .9, p.y + kb * (p.x * p.x)}; }; L *= r.uniform(.985, 1.015); W *= r.uniform(.97, 1.02); auto [A, B, Wh] = leaf_shape(L, W, r.uniform(-.09, -.01));
    c.save(); c.translate(x, y); c.rotate(deg(ang)); c.setdir(ang, r.random()); double ca = std::cos(ang), sa = std::sin(ang); bool up = sa * LIGHT.x - ca * LIGHT.y > 0; const Path& shd = up ? B : A; int sg = up ? -1 : 1; Path body = warp(Wh, b);
    c.fill(body, col); c.setdir(ang, r.random()); c.fill(warp(shd, b), mix(col, dark, .50)); auto V = [](double a, double q) { return SkPoint{SkScalar(a), SkScalar(q)}; };
    if (k.strokes) for (int i = 0; i < veins * 2; i++) for (int s : {-1, 1}) {
        double x0 = -L / 2 + L * (.05 + .80 * (i + r.random() * .7) / (veins * 2)), hw = half_width(x0 + L * .08, L, W) * r.uniform(.70, .95), w = r.uniform(.35, 1.0) * W / 16, x1 = x0 + L * r.uniform(.07, .12); PB q;
        q.moveTo(V(x0, s * .15)); q.quadTo(V(x0 + L * .03 - w, s * hw * .55), V(x1, s * hw)); q.quadTo(V(x0 + L * .03 + w, s * hw * .5), V(x0 + w * .8, s * .15)); q.close(); c.fill(warp(q.detach(), b), s == sg ? light : dark, r.uniform(.10, .30), InColor);
    }
    for (int i = 1; i <= veins; i++) { double x0 = -L / 2 + L * (.09 + .77 * (i - .5) / veins) + r.uniform(-.3, .3); for (int s : {-1, 1}) { double hw = half_width(x0 + L * .07, L, W) * r.uniform(.74, .90); PB q; q.moveTo(V(x0, 0)); q.quadTo(V(x0 + L * .035, s * hw * .55), V(x0 + L * .10, s * hw)); c.stroke(warp(q.detach(), b), light, r.uniform(.10, .17), .50, InColor); } }
    auto rib = [&](double a, double e) { PB q; q.moveTo(V(a, 0)); q.lineTo(V((a + e) / 2, 0)); q.lineTo(V(e, 0)); c.stroke(warp(q.detach(), b), light, .30, .85, InColor); }; if (name.empty()) rib(-L / 2, L * .46); else { rib(-L / 2, -L * .34); rib(L * .34, L * .47); }
    double o = .10 + r.random() * .10; if (auto q = op(warp(scale_about(Wh, 0, 0, 1 + .5 / L, 1 + .62 / W), b), moved(body, -o * (.6 * ca + .7 * sa), -o * (-.6 * sa + .7 * ca)), kDifference_SkPathOp)) c.fill(*q, line);   // uneven outline: two contours slightly apart
    if (!note.empty()) { Person q; q.name = name; q.note = note; q.L = L; q.W = W; q.em = em; q.ang = ang; const Two t = leaf_lines(q, font); for (int i : {0, 1}) { TextOpt o_; o_.size = i ? t.em2 : t.em; o_.cx = i ? t.x2 : t.x; o_.cy = i ? t.y2 : t.y; Path p = text_path(i ? note : name, i ? t.font2 : font, o_); if (ca < 0) p = rotated(p, 180); c.letter(warp(p, b), k.ink); } }
    else if (!name.empty()) { TextOpt t; t.size = em; Path p = text_path(name, font, t); if (ca < 0) p = rotated(p, 180); c.letter(warp(seat(p, L, W), b), k.ink); }
    c.restore();
}
void hcart(Rec& c, const Person& p, const Str& font, const Str& col, double rim, const Str& ink, const Str& line) {
    PyRandom r(int64_t(p.id) * 31); double w = p.w, h = p.r, tw = w * r.uniform(.99, 1.015), th = h * r.uniform(.985, 1.015); Path T = toranj(tw, th); double a = r.uniform(-.012, .012); Mat m = Mat::Translate(SkScalar(p.x), SkScalar(p.y)); m.preRotate(SkScalar(deg(a)));
    auto Q = [&](double sx, double sy) { return xform(scale_about(T, 0, 0, sx, sy), m); }; c.setdir(0, r.random()); c.fill(Q(1 + .45 / w, 1 + .45 / h), line); c.fill(Q(1, 1), "#c79a45"); c.fill(Q(1 - h * rim / w * 1.05, 1 - rim), line);
    { double d = r.uniform(-.1, .1); c.setdir(d, r.random()); } c.fill(Q(1 - h * (rim + .035) / w, 1 - (rim + .035)), col); c.stroke(Q(1 - h * (rim + .13) / w, 1 - (rim + .13)), "#e9cb84", .20);
    if (!p.note.empty()) return write(c, cart_lines(p, font, rim + .16), p.name, font, p.note, p.pos(), a, ink); TextOpt o; o.size = p.mem * plate_scale(p.name, font, p.mem, w, h, rim + .10); o.cx = p.x; o.cy = p.y; o.angle = deg(a); c.letter(text_path(p.name, font, o), ink);
}
void latecart(Rec& c, const Person& p, const Str& font, const Str& body, const Str& ink, const Str& band, const Str& line, double rim) {
    PyRandom r(int64_t(p.id) * 31); double w = p.w, h = p.r; Path T = toranj(w, h); auto Q = [&](double d) { return scale_about(T, p.x, p.y, 1 - d / w, 1 - d / h); }; c.setdir(0, r.random()); c.fill(Q(-.45), line); c.fill(Q(0), "#c79a45"); double d = h * rim * .8; c.fill(Q(d), line); d += .35;
    if (!band.empty()) { c.setdir(0, r.random()); c.fill(Q(d), band); d += h * .10; c.fill(Q(d), line); d += .3; }
    c.setdir(0, r.random()); c.fill(Q(d), body); if (!p.note.empty()) return write(c, cart_lines(p, font, (d + (band.empty() ? .45 : 1.3)) / h), p.name, font, p.note, p.pos(), 0, ink); TextOpt o; o.size = p.mem * plate_scale(p.name, font, p.mem, w, h, (d + (band.empty() ? .45 : 1.3)) / h); o.cx = p.x; o.cy = p.y; c.letter(text_path(p.name, font, o), ink);
}
// ---- scroll ornament
static void cb(PB& p, double a, double b, double c, double d, double e, double f) { p.cubicTo(SkScalar(a), SkScalar(b), SkScalar(c), SkScalar(d), SkScalar(e), SkScalar(f)); }
Path rumi(double L, double W, int f) { PB p; p.moveTo(0, 0); cb(p, .10 * L, -.42 * W * f, .34 * L, -.74 * W * f, .56 * L, -.50 * W * f); cb(p, .70 * L, -.34 * W * f, .80 * L, -.30 * W * f, L, -.62 * W * f); cb(p, 1.02 * L, -.10 * W * f, .84 * L, .20 * W * f, .60 * L, .26 * W * f); cb(p, .36 * L, .32 * W * f, .14 * L, .20 * W * f, 0, 0); p.close(); return p.detach(); }
Path rumi_vein(double L, double W, int f) { PB p; p.moveTo(SkScalar(.08 * L), SkScalar(-.05 * W * f)); cb(p, .24 * L, -.30 * W * f, .44 * L, -.26 * W * f, .56 * L, -.10 * W * f); cb(p, .66 * L, .02 * W * f, .80 * L, -.04 * W * f, .90 * L, -.24 * W * f); return p.detach(); }
Path petal(double L, double W) { PB p; p.moveTo(0, 0); cb(p, .18 * L, -.62 * W, .70 * L, -.62 * W, L, 0); cb(p, .70 * L, .62 * W, .18 * L, .62 * W, 0, 0); p.close(); return p.detach(); }
void Orn::paint(const Path& p, const Str& col) { c.fill(p, col.empty() ? body() : col); if (!motif.empty()) c.stroke(p, line, .12); else if (lw > 0) c.stroke(p, line, lw * r.uniform(.7, 1.5), .95); }
void Orn::leaf(double x, double y, double a, double L, double W, int f, const Str& col) {
    c.setdir(a, r.random()); x += r.gauss(0, .012 * L); y += r.gauss(0, .012 * L); a += r.gauss(0, .06); double l = L * r.gauss(1, .055), w = W * r.gauss(1, .07); Str k; if (!col.empty()) { const char* t = r.random() < .5 ? "#ffffff" : "#20301f"; k = mix(col, t, r.random() * .10); }
    c.save(); c.translate(x, y); c.rotate(deg(a)); paint(rumi(l, w, f), k); c.stroke(rumi_vein(l, w, f), line, lw * .9, .6); c.restore();
}
void Orn::palmette(double x, double y, double a, double R, const Cols& cols, int n) {
    c.setdir(a, r.random()); a += r.gauss(0, .06); R *= r.gauss(1, .04); size_t N = cols.empty() ? 1 : cols.size(); auto K = [&](int i) { return cols.empty() ? Str() : cols[size_t(i) % N]; }; c.save(); c.translate(x, y); c.rotate(deg(a));
    for (int i = n; i > 0; i--) for (int sg : {-1, 1}) { c.save(); c.rotate(sg * (28 + 34 * (i - 1) + 4)); paint(petal(R * (1.0 - .13 * i), R * .40), K(i)); c.restore(); }
    paint(petal(R * 1.12, R * .46), K(0)); c.save(); c.translate(R * .16, 0); paint(petal(R * .62, R * .20), K(1)); c.restore(); c.circle(0, 0, R * .17, motif.empty() ? "#f3dc9b" : motif); c.circle_line(0, 0, R * .17, line, lw, .75); c.restore();
}
void Orn::rosette(double x, double y, double R, int n, const Str& col, const Str& core) { for (int i = 0; i < n; i++) { Mat m = Mat::Translate(SkScalar(x), SkScalar(y)); m.preRotate(SkScalar(360.0 * i / n)); Path q = xform(petal(R, R * .86), m); c.fill(q, col); c.stroke(q, line, lw * .8, .7); } c.circle(x, y, R * .28, core); c.circle_line(x, y, R * .28, line, lw * .8, .7); }
void Orn::stem(const Pts& P, double w0, double w1) {
    if (!motif.empty()) { Pts q; for (size_t i = 0; i < P.size(); i += 3) q.push_back(P[i]); c.stroke(smooth(q), motif, w0 * .9); return; }
    Pts d = gradient(P), N; for (V2 v : d) { v = v / (v.len() + 1e-9); N.push_back({-v.y, v.x}); } Vec w = linspace(w0, w1 >= 0 ? w1 : w0, int(P.size())), z(P.size(), 0.0), o = w, t = w; for (auto& v : o) v *= .18; for (auto& v : t) v *= .32;
    c.fill(ribbon(P, N, z, w), "#c79a45"); if (lw > 0) c.fill(ribbon(P, N, o, t), "#f3dc9b", .9);
}
static Pts arc(double cx, double cy, double r0, double r1, double a0, double a1, int n) { Vec a = linspace(a0, a1, n), r = linspace(r0, r1, n); Pts o; for (int i = 0; i < n; i++) o.push_back({cx + r[size_t(i)] * std::cos(a[size_t(i)]), cy + r[size_t(i)] * std::sin(a[size_t(i)])}); return o; }
void rinceau(Orn& o, double L, double H, int n, const std::vector<Cols>& bloom, const Str& accent, double w) {
    double q = L / n, R = std::min(q / 2, H * .455), kx = q / 2 / R; Rec& c = o.c; c.save(); if (std::abs(kx - 1) > 1e-3) c.scale(kx, 1); q = 2 * R; double W = H * w;
    for (int i = 0; i < n; i++) { int s = i % 2 == 0 ? 1 : -1; double cx = (i + .5) * q; o.stem(arc(cx, 0, R, R, M_PI, M_PI + s * M_PI, 30), W * 1.15); }
    struct K { double f; int side; double k; bool acc; }; static const K T[] = {{.13, -1, .62, false}, {.24, 1, .50, true}, {.40, -1, .58, false}, {.55, 1, .46, false}, {.70, -1, .46, true}, {.86, 1, .36, false}};
    for (int i = 0; i < n; i++) {
        int s = i % 2 == 0 ? 1 : -1; double cx = (i + .5) * q, tot = 2 * M_PI * .98; Pts sp_ = arc(cx, 0, R, R * .44, 0, s * tot, 64); o.stem(sp_, W * 1.1, W * .75);
        for (auto& t : T) { int j = int(t.f * 63); V2 d = sp_[size_t(std::min(63, j + 1))] - sp_[size_t(std::max(0, j - 1))]; o.leaf(sp_[size_t(j)].x, sp_[size_t(j)].y, d.ang() + t.side * s * .55, R * t.k * 1.06, R * t.k * .56, t.side * s, t.acc ? accent : Str()); }
        V2 e = sp_.back(); double a2 = (V2{cx, 0} - e).ang() + s * .30; Pts z; for (double t : linspace(0, 1, 6)) z.push_back(e * (1 - t) + (e + polar(a2) * R * .12) * t); o.stem(z, W * .75); o.palmette(e.x + std::cos(a2) * R * .12, e.y + std::sin(a2) * R * .12, a2, R * .60, bloom.empty() ? Cols{} : bloom[size_t(i) % bloom.size()]);
    }
    for (int i = 0; i <= n; i++) {
        double x = i * q; for (int sg : {-1, 1}) for (auto [da, k] : {std::pair{-.62, .40}, {.62, .40}, {0.0, .52}}) { double a = sg * M_PI / 2 + da; o.leaf(x + std::cos(a) * .6, sg * R * .10, a, R * k * 1.45, R * k * .62, da != 0 ? (da > 0 ? 1 : -1) * sg : sg, da == 0 ? accent : Str()); }
        c.circle(x, 0, R * .085, o.motif.empty() ? "#f3dc9b" : o.motif); c.circle_line(x, 0, R * .085, o.line, o.lw, .7);
    }
    c.restore();
}
void corner_star(Orn& o, double s) {
    Rec& c = o.c; double r = s * .47; for (double rot : {0.0, M_PI / 4}) { Pts q; for (int k = 0; k < 4; k++) q.push_back(polar(rot + k * M_PI / 2 + M_PI / 4, r)); c.stroke(poly(q), "#c79a45", s * .045); c.stroke(poly(q), "#f3dc9b", s * .014); }
    for (int k = 0; k < 8; k++) { double a = k * M_PI / 4 + M_PI / 8; o.leaf(std::cos(a) * r * .18, std::sin(a) * r * .18, a, r * .58, r * .30, 1); } o.rosette(0, 0, r * .34, 8, "#f7efdc", "#c9583b");
}
// ---- one composed scroll for a corner: a big curl first, smaller ones run on into the narrow ends; nothing is cut by the edge
std::vector<Curl> pack_circles(const Region& area, double Rmax, double Rmin, int n, V2 start, double inset, double step) {
    Region P = area.buffer(-inset); Box b = P.bounds(); Inside in(P); Pts pts; for (double y : arange(b.y0, b.y1, step)) for (double x : arange(b.x0, b.x1, step)) if (in({x, y})) pts.push_back({x, y}); Vec d; for (V2 p : pts) d.push_back(P.edge_dist(p)); std::vector<Curl> out; Vec near(pts.size(), 1e300);
    for (int i = 0; i < n; i++) {
        Vec r(pts.size()); double m = 0; for (size_t j = 0; j < pts.size(); j++) { r[j] = std::min(d[j], Rmax); if (i) { r[j] = std::min(r[j], near[j]); if (r[j] < near[j] - .9) r[j] = 0; } m = std::max(m, r[j]); }   // each touches an earlier one
        if (!i) for (size_t j = 0; j < pts.size(); j++) if ((pts[j] - start).len() >= m * 1.2) r[j] = 0;
        size_t j = size_t(std::max_element(r.begin(), r.end()) - r.begin()); if (pts.empty() || r[j] < Rmin) break; int q = -1; double best = 1e300; for (size_t k = 0; k < out.size(); k++) { double e = std::abs((pts[j] - V2{out[k].x, out[k].y}).len() - out[k].R - r[j]); if (e < best) best = e, q = int(k); }
        out.push_back({pts[j].x, pts[j].y, r[j], q}); for (size_t k = 0; k < pts.size(); k++) near[k] = std::min(near[k], (pts[k] - pts[j]).len() - r[j]);
    }
    return out;
}
struct LeafAt { PyRandom st; double x, y, a, L, W; int flip; Str col; };
/// One curl of the vine: enters on the circle at angle a0, winds inward and opens into a flower. Keeps its coloured leaves in `keep`.
static Pts volute(Orn& o, double cx, double cy, double R, double a0, int s, const Cols& bloom, const Str& accent, bool small, std::vector<LeafAt>& keep) {
    const int n = 64; Pts sp_; for (double f : linspace(0, 1, n)) { double a = a0 + s * f * 1.93 * M_PI, r = R * (1 - .54 * std::pow(f, 1.05)); sp_.push_back({cx + r * std::cos(a), cy + r * std::sin(a)}); } double W = std::max(.9, R * .075); o.stem(sp_, W * 1.1, W * .72);
    struct K { double q; int side; double k; bool acc; }; static const std::vector<K> A{{.07, -1, .40, false}, {.15, 1, .50, true}, {.24, -1, .42, false}, {.33, 1, .48, false}, {.42, -1, .38, true}, {.52, 1, .44, false}, {.61, -1, .34, false}, {.70, 1, .38, true}, {.80, -1, .28, false}, {.88, 1, .30, false}}, B{{.15, 1, .46, true}, {.42, -1, .34, false}, {.65, 1, .34, false}};
    for (auto& t : small ? B : A) { int j = int(t.q * (n - 1)); V2 d = sp_[size_t(std::min(n - 1, j + 1))] - sp_[size_t(std::max(0, j - 1))]; LeafAt v{o.r, sp_[size_t(j)].x, sp_[size_t(j)].y, d.ang() + t.side * s * .50, R * t.k * (t.side < 0 ? .80 : 1), R * t.k * .50, t.side * s, t.acc ? accent : Str()}; if (t.acc) keep.push_back(v); o.leaf(v.x, v.y, v.a, v.L, v.W, v.flip, v.col); }
    V2 e = sp_.back(); double g = (V2{cx, cy} - e).ang() + s * .10; o.palmette(e.x + std::cos(g) * R * .03, e.y + std::sin(g) * R * .03, g, R * .80, bloom); return sp_;
}
void vine(Orn& o, const Region& area, const std::vector<Curl>& C, double inset, const std::vector<Cols>& blooms, const Str& accent, int64_t seed) {
    struct Done { int s; Pts sp; std::vector<LeafAt> keep; }; std::vector<Done> S; PyRandom rr(seed);
    for (size_t i = 0; i < C.size(); i++) {
        auto [x, y, R, q] = C[i]; double a0; int s;
        if (q < 0) { a0 = rad(225); s = 1; o.palmette(x + R * .965 * std::cos(a0), y + R * .965 * std::sin(a0), a0, std::min(14.0, R * .36), blooms[1]); }
        else {
            auto& Q = C[size_t(q)]; auto& D = S[size_t(q)]; a0 = std::atan2(Q.y - y, Q.x - x); s = -D.s; double ang = std::atan2(y - Q.y, x - Q.x), best = 1e300; int k = 0; for (int j = 0; j < 56; j++) { double e = std::abs(pymod(std::atan2(D.sp[size_t(j)].y - Q.y, D.sp[size_t(j)].x - Q.x) - ang + M_PI, 2 * M_PI) - M_PI); if (e < best) best = e, k = j; }
            int k0 = std::max(0, k - 6); V2 d = D.sp[size_t(std::min(63, k0 + 1))] - D.sp[size_t(std::max(0, k0 - 1))]; d = d / d.len(); V2 E{x + R * .965 * std::cos(a0), y + R * .965 * std::sin(a0)}, t = V2{-std::sin(a0), std::cos(a0)} * s, A = D.sp[size_t(k0)]; double L = (E - A).len(); Pts B; for (double u : linspace(0, 1, 24)) { double v = 1 - u; B.push_back(A * (v * v * v) + (A + d * L * .42) * (3 * v * v * u) + (E - t * L * .42) * (3 * v * u * u) + E * (u * u * u)); }
            o.stem(B, std::max(.9, Q.R * .07), std::max(.9, R * .08));
            for (auto& v : D.keep) { Mat m = Mat::Translate(SkScalar(v.x), SkScalar(v.y)); m.preRotate(SkScalar(deg(v.a))); if (!Region::from(along(xform(rumi(v.L, v.W, v.flip), m), 40)).buffer(Q.R * .07 * .45).contains(A)) continue; PyRandom now = o.r; o.r = v.st; o.leaf(v.x, v.y, v.a, v.L, v.W, v.flip, v.col); o.r = now; break; }   // a shoot that starts on a coloured leaf comes out from under it
        }
        Done n; n.s = s; n.sp = volute(o, x, y, R * .965, a0, s, blooms[i % blooms.size()], accent, R < 13, n.keep); S.push_back(std::move(n));
    }
    Region P = area.buffer(-inset * .8), U = P; { std::vector<Region> v; for (auto& k : C) v.push_back(Region::circle({k.x, k.y}, k.R)); U = P - Region::unite(v); } Box b = P.bounds(); Inside in(U); Pts pts; Vec dd;   // little sprays only where they fit whole
    for (double y : arange(b.y0, b.y1, 1)) for (double x : arange(b.x0, b.x1, 1)) if (in({x, y})) { pts.push_back({x, y}); dd.push_back(U.edge_dist({x, y})); } std::vector<size_t> I(pts.size()); for (size_t i = 0; i < I.size(); i++) I[i] = i; std::stable_sort(I.begin(), I.end(), [&](size_t a, size_t e) { return dd[a] > dd[e]; });
    struct G { V2 p; double r; }; std::vector<G> got;
    for (size_t j : I) {
        if (dd[j] < 2.6 || got.size() > 40) break; bool bad = false; for (auto& g : got) if ((pts[j] - g.p).len() < dd[j] + g.r + .8) { bad = true; break; } if (bad) continue; got.push_back({pts[j], dd[j]}); const Curl* near = &C[0]; double nb = 1e300; for (auto& k : C) { double e = std::abs((pts[j] - V2{k.x, k.y}).len() - k.R); if (e < nb) nb = e, near = &k; }
        double a = (pts[j] - V2{near->x, near->y}).ang(), r = dd[j]; V2 u = polar(a), s0 = V2{near->x, near->y} + u * near->R * .93, s1 = pts[j] - u * r * .8; if ((s1 - s0).len() < 26) { Pts z; for (double t : linspace(0, 1, 8)) z.push_back(s0 * (1 - t) + s1 * t + V2{-u.y, u.x} * std::sin(t * M_PI) * (s1 - s0).len() * .12); o.stem(z, .8, .6); }
        V2 p = pts[j] - u * r * .95; int f = rr.random() < .5 ? 1 : -1; o.leaf(p.x, p.y, a, r * 1.75, r * .95, f, got.size() % 2 ? accent : Str()); if (r > 4.2) { o.leaf(p.x, p.y, a + .75, r * 1.25, r * .62, 1); o.leaf(p.x, p.y, a - .75, r * 1.25, r * .62, -1); }
    }
}
// ---- many points against one area
Inside::Inside(const Region& r) {
    Box b = r.bounds(); size_t m = 0; for (auto& g : r.r) m += g.size(); if (!m) return; n = int(clip(double(m) / 2, 1, 4000)); y0 = b.y0; q = n / std::max(1e-9, b.h()); B.resize(size_t(n));
    for (auto& g : r.r) for (size_t i = 0; i < g.size(); i++) { V2 u = g[i], v = g[(i + 1) % g.size()]; if (u.y == v.y) continue; int a = std::clamp(int((std::min(u.y, v.y) - y0) * q), 0, n - 1), e = std::clamp(int((std::max(u.y, v.y) - y0) * q), 0, n - 1); for (int j = a; j <= e; j++) B[size_t(j)].push_back({u, v}); }
}
bool Inside::operator()(V2 p) const { double f = (p.y - y0) * q; if (!n || f < 0 || f > n) return false; bool in = false; for (auto& [u, v] : B[size_t(std::min(n - 1, int(f)))]) if ((u.y > p.y) != (v.y > p.y) && p.x < (v.x - u.x) * (p.y - u.y) / (v.y - u.y) + u.x) in = !in; return in; }
}  // namespace ar::kit
