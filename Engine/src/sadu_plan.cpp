// The lineage laid out in yarns and picks: trunk stripe -> limb band -> father's plate standing on the band -> his sons, edge to edge, either side of a warp stem.
// A household whose sons have households of their own gets cross arms on its stem, and they stand on those.
#include "sadu.h"
#include "rng.h"
#include <algorithm>
#include <atomic>
#include <climits>
#include <cstring>
#include <mutex>
#include <thread>
#include <tuple>
namespace ar::sadu {
struct Size::Units { std::mutex mx; std::map<std::tuple<const Person*, int, int>, std::shared_ptr<void>> m; };   // households already arranged at this size
namespace {
int ev(double v) { return int(std::nearbyint(v)); }
int nk(const Person* p) { return int(p->kids.size()); }
bool grand(const Person* p) { for (auto* k : p->kids) if (!k->kids.empty()) return true; return false; }          // has grandchildren
bool grand2(const Person* p) { for (auto* k : p->kids) if (grand(k)) return true; return false; }                 // has great-grandchildren
constexpr int NB = NC / 64 + 1; using Bits = std::array<uint64_t, NB>;
void set_range(Bits& b, int x0, int x1) { x0 = std::max(0, x0); x1 = std::min(NC, x1); if (x0 >= x1) return; int i = x0 >> 6, j = (x1 - 1) >> 6; uint64_t lo = ~0ull << (x0 & 63), hi = ~0ull >> (63 - ((x1 - 1) & 63)); if (i == j) { b[size_t(i)] |= lo & hi; return; } b[size_t(i)] |= lo; for (int q = i + 1; q < j; q++) b[size_t(q)] = ~0ull; b[size_t(j)] |= hi; }
bool hits(const Bits& a, const Bits& b) { uint64_t v = 0; for (int i = 0; i < NB; i++) v |= a[size_t(i)] & b[size_t(i)]; return v; }
/// Taken cloth, row by row.
struct Occ { std::vector<Bits> r = std::vector<Bits>(NR + 2 * OFFR, Bits{}); Bits& at(int row) { return r[size_t(std::clamp(row + OFFR, 0, int(r.size()) - 1))]; } const Bits& at(int row) const { return r[size_t(std::clamp(row + OFFR, 0, int(r.size()) - 1))]; } };
std::vector<double> dirichlet(NpRandom& g, double a, int n) { std::vector<double> v; double s = 0; for (int i = 0; i < n; i++) { v.push_back(g.gamma(a)); s += v.back(); } s = 1 / s; for (auto& x : v) x *= s; return v; }
constexpr double K0[5] = {1, 1, 1.16, 1.45, 1};
constexpr double GAPV = PH + .30;                                       // Latin letters in framed plates: free height to the white line (a full pick and the stagger of the yarns)
}  // namespace
Prof profile(const Path& p) {
    const int q = 10; auto b = tight(p); double x0 = std::floor(b.left()) - 1, y0 = std::floor(b.top()) - 1; int w = int((b.width() + 4) * q), h = int((b.height() + 4) * q); auto s = SkSurfaces::Raster(SkImageInfo::MakeA8(w, h)); auto* c = s->getCanvas(); c->clear(SK_ColorTRANSPARENT); c->scale(q, q); c->translate(float(-x0), float(-y0)); SkPaint f; f.setAntiAlias(false); f.setColor(SK_ColorWHITE); c->drawPath(p, f);
    SkPixmap pm; s->peekPixels(&pm); Prof o; for (int j = 0; j < h; j++) { const uint8_t* a = pm.addr8(0, j); int i = 0, e = w; while (i < w && a[i] < 128) i++; if (i == w) continue; while (a[e - 1] < 128) e--; o.y.push_back(y0 + (j + .5) / q); o.l.push_back(x0 + double(i) / q); o.r.push_back(x0 + double(e) / q); } return o;
}
// ---------------------------------------------------------------- sizes
void Size::set(double z_, int ng, int root_rows, bool lat) {
    z = z_; latin = lat; F.clear(); units = std::make_shared<Units>(); bool big = z >= 1.45; double g = std::pow(z, -.22); int r1 = big ? 2 : 1; const double k_[5] = {1.0 * z, 1.0 * z, 1.16 * z * g, 1.45 * z * g * g, 1}; const int rg[5] = {r1, 2 * r1, 2 * r1, big ? 5 : 3, 5}; const double v[5] = {-.35 * r1, latin ? .15 : .3, .3, .5, .5}; const int need[4] = {8, 8, 11, 13};
    for (int i = 0; i < 5; i++) { K[i] = k_[i]; ring[i] = rg[i]; vm[i] = v[i]; if (i < 4) H[i] = ev(need[i] * (K[i] / K0[i])) + 2 * ring[i]; } H[Root] = root_rows; if (latin) for (int i : {G4, G3, G2}) H[i] += z < .6 ? 2 : 3;   // dots and tails keep a full dark row to the white line
    int t[2] = {z < 1.3 ? 2 : z < 1.9 ? 3 : 4, z < 1.3 ? 3 : z < 1.9 ? 5 : 6}; for (int i : {Leaf, G4, G3, G2}) { tooth[i][0] = i == G2 && !big ? 2 : t[0]; tooth[i][1] = i == G2 && !big ? 3 : t[1]; } tooth[Root][0] = 3; tooth[Root][1] = 5; const int ts[5] = {1, 2, 2, 1, 2}, tb[5] = {2, 2, 2, 3, 2}; for (int i = 0; i < 5; i++) tip[i] = big ? tb[i] : ts[i];
    double f = std::pow(z, .75); SW = ng > 33 ? 3 : ng > 26 ? 4 : int(clip(std::nearbyint(105. / std::max(1, ng)), 5, 13)); STEM = std::max(2, 2 * ev(2 * f)); TG = 2; GAPR = z < 1.5 ? 1 : 2; CH = std::max(1, ev(2.4 * f)); CV = std::max(1, ev(2 * f)); DEP = 2 * ev(3 * f); TH[0] = ev(8 * f); TH[1] = std::max(3, ev(7 * f)); TH[2] = std::max(3, ev(6 * f)); ARM = std::max(4, ev(5 * f));
}
int Size::inset(int k, int h, int i) const { double m = (h - 1) / 2.; return tooth[k][1] * std::max(0, int(std::ceil((std::abs(i - m) - tip[k]) / tooth[k][0]))); }
double Size::alif() const { return 6.73; }
/// Rows of the plate of a man between the founder and the first who has several sons.
int Size::chain_rows(const Person* p) const { return H[G2] + 6 + (p->note.empty() ? 0 : ev(6.4 / PH)); }
Path Size::name(const std::string& t, int kind, double k, double cx, double cy) const {
    if (!has_arabic(t)) return cell_path(cells(t, turkish), K[kind] * k, cx, cy);
    static const double A0 = shape("ا", "ReemKufi.ttf", {}, {{"wght", 560}}).box.height(); return thread_text(t, alif() / A0 * K[kind] * k, cx, cy);
}
Path Words::all() const { if (note.isEmpty()) return name; PB b; b.addPath(name); b.addPath(note); return b.detach(); }
/// The small line keeps one size on the whole sheet: about half a leaf's name, never so small that it cannot be read.
Words Size::words(const Person* p, int kind, double k, double cx, double cy) const {
    Words o; o.name = name(p->name, kind, k, 0, 0); if (p->note.empty()) { o.name = moved(o.name, cx, cy); return o; } const bool ar_ = has_arabic(p->note); const double tall_ = (ar_ ? alif() : 10 * .62) * K[Leaf], h = ar_ ? std::max(std::min(.42 * tall_, 5.8), std::min(3.7, .76 * tall_)) : std::max(std::min(.40 * tall_, 4.6), std::min(3., .7 * tall_));
    static const double A0 = shape("ا", "ReemKufi.ttf", {}, {{"wght", 560}}).box.height(); Path n = ar_ ? thread_text(p->note, h / A0, 0, 0) : latin_line(p->note, turkish, 0, 0, h / .56); auto a = tight(o.name), b = tight(n); if (b.width() > 118) n = fit_box(n, 0, 0, 118, 0), b = tight(n);
    const double at = a.bottom() + .30 * h, end = at + b.height(), mid = (a.top() + end) / 2; o.up = -mid; o.note = moved(n, cx - (b.left() + b.right()) / 2, cy + at - b.top() - mid); o.name = moved(o.name, cx, cy - mid); return o;
}
/// Smallest even plate length that holds the name with air all round, and the seat of the name.
const Fit& Size::fit(const Person* who, int kind) const {
    const std::string& t = who->name; auto key = std::make_tuple(t, who->note, kind); if (auto i = F.find(key); i != F.end()) return i->second; bool tall = !has_arabic(t) && kind != Leaf && latin; const double clr = kind == Leaf ? .6 : kind == G2 ? 1.6 : kind == Root ? .75 : 1.1, vc = tall ? std::max(vm[kind], GAPV) : vm[kind], rv = tall ? std::max(clr * .7, GAPV) : clr * .7; const int rg = ring[kind]; int h = H[kind]; if (!who->note.empty()) { auto w = words(who, kind, 1, 0, 0); h += int(std::ceil((tight(w.note).bottom() - tight(w.name).bottom()) / PH - .25)); } Vec ins; ins.reserve(size_t(h));
    for (int i = 0; i < h; i++) { int m = 0; for (int d = -rg; d <= rg; d++) m = std::max(m, i + d >= 0 && i + d < h ? inset(kind, h, i + d) : kind == Leaf ? 0 : 999); ins.push_back(std::min(m, 400) * PW); }   // what the woven border leaves free, row by row
    bool have = false; std::array<double, 5> best{}; const int l0 = kind == Leaf ? 0 : rg;
    for (double k : {1., .97, .94, .91, .88, .84, .80, .75, .70, .64, .58, .52, .46, .40}) {
        Prof p = profile(words(who, kind, k, 0, 0).all()); if (p.y.empty()) throw std::runtime_error("empty name in the family"); double dy0 = tall ? clip(-.35 * (p.y.front() + p.y.back()), -PH / 2, PH / 2) : 0;
        for (int s = 0; s < 61; s++) {
            double dy = -3 + s * .1; double a = p.y.front() + dy + h * PH / 2, b = p.y.back() + dy + h * PH / 2; if (a < rg * PH + vc || b > (h - rg) * PH - vc) continue; double R = -1e9, Lq = -1e9;
            for (size_t i = 0; i < p.y.size(); i++) { double yy = p.y[i] + dy + h * PH / 2, m = 0; for (double d : {-rv, rv, 0.}) m = std::max(m, ins[size_t(std::clamp(int((yy + d) / PH), l0, h - 1 - l0))]); R = std::max(R, p.r[i] + m); Lq = std::max(Lq, -p.l[i] + m); }
            double L = R + Lq + 2 * (rg * PW + clr); std::array<double, 5> c{L + .35 * std::abs(dy - dy0), L, -(R - Lq) / 2, dy, k}; if (!have || c < best) best = c, have = true;
        }
        if (have && (best[1] <= 200 || k <= .40)) break; have = false;   // a very long name gets smaller letters: its plate must stay inside the field
    }
    if (!have) throw std::runtime_error("name too tall for its plate: " + t); static const double ml[5] = {28, 32, 44, 60, 0}; Fit f; f.H = h; f.L = std::max(2 * int(std::ceil(best[1] / PW / 2)), 2 * ev(ml[kind] * K[kind] / K0[kind] / 2)); f.dx = best[2]; f.dy = best[3]; f.k = best[4]; return F[key] = f;
}
// ---------------------------------------------------------------- households
namespace {
struct Unit { std::vector<Pat> pat; std::vector<Bar> bar; int top = 0; };
struct Ext { std::map<int, std::pair<int, int>> r; void add(int row, int a, int b) { auto [i, n] = r.insert({row, {a, b}}); if (!n) { i->second.first = std::min(i->second.first, a); i->second.second = std::max(i->second.second, b); } } };
/// Row by row extent of a household, `v` rows and `c` columns of air included.
Ext extent(const Unit& u, const Size& s, int v = 0) { Ext e; for (auto& p : u.pat) for (int i = 0; i < p.H; i++) { int q = s.inset(p.kind, p.H, i); for (int d = -v; d <= v; d++) e.add(p.r + i + d, p.x + q, p.x + p.L - q); } for (auto& b : u.bar) if (b.solid) for (int i = -v; i < b.h + v; i++) e.add(b.r + i, b.x, b.x + b.w); return e; }
void shift(Unit& u, int dx, int dy) { for (auto& p : u.pat) p.x += dx, p.r += dy; for (auto& b : u.bar) b.x += dx, b.r += dy; u.top += dy; }
constexpr int NARROW[9] = {340, 272, 218, 174, 139, 111, 89, 71, 57};    // widest row of inner households, for the classes 5…13
Unit tight_unit(const Person* u, const Size& s, int i, int kind0);
/// Household in sheet columns (right = +), column 0 = first yarn of its stem, row -1 touches what it stands on. w: 0 = one wide row of inner households … 4 = one above the other; 5…13: the lowest arrangement that keeps to a width (NARROW), found by trying every width for the inner households. from, lim: used while trying.
Unit unit(const Person* u, const Size& s, int w, int kind0 = -1, int from = -1, int lim = 0) {
    if (w >= 5 && from < 0) return tight_unit(u, s, std::min(w, 13) - 5, kind0);
    Unit o; int k = kind0 >= 0 ? kind0 : u->kids.empty() ? Leaf : G4, L = s.fit(u, k).L, H = s.fit(u, k).H, S = s.STEM, h = s.H[Leaf]; o.pat.push_back({u, k, S / 2 - L / 2, -H, L, H}); int y = -H; std::vector<const Person*> lf, hv; for (auto* q : u->kids) (q->kids.empty() ? lf : hv).push_back(q); int n = int(lf.size()); bool deep = !hv.empty();
    for (int i = 0; i < n / 2; i++) { auto *a = lf[size_t(2 * i)], *b = lf[size_t(2 * i + 1)]; auto &fa = s.fit(a, Leaf), &fb = s.fit(b, Leaf); h = std::max(fa.H, fb.H); y -= s.GAPR + h; o.pat.push_back({a, Leaf, S, y + (h - fa.H) / 2, fa.L, fa.H}); o.pat.push_back({b, Leaf, -fb.L, y + (h - fb.H) / 2, fb.L, fb.H}); }
    if (n % 2) { auto* a = lf.back(); h = s.fit(a, Leaf).H; y -= s.GAPR + h; int la = s.fit(a, Leaf).L; o.pat.push_back({a, Leaf, deep ? S : S / 2 - la / 2, y, la, h}); }
    if (!deep) { if (n) o.bar.push_back({u, 0, n % 2 ? y + h : y + h / 2 - 1, S, 0, false, false}), o.bar.back().h = -H - o.bar.back().r; o.top = y; return o; }
    int foot = -H; auto inner = [&](const Person* q) { return w >= 5 ? tight_unit(q, s, from, -1) : unit(q, s, w); }; if (hv.size() == 1) { Unit b = inner(hv[0]); y -= n ? s.GAPR + 1 : std::max(3, s.CV + 1); shift(b, 0, y); o.bar.push_back({u, 0, y, S, foot - y, false, true}); o.pat.insert(o.pat.end(), b.pat.begin(), b.pat.end()); o.bar.insert(o.bar.end(), b.bar.begin(), b.bar.end()); o.top = b.top; return o; }
    std::vector<Unit> B; for (auto* q : hv) B.push_back(inner(q)); static const int cap[5] = {99, 4, 3, 2, 1}; size_t per = size_t(cap[std::clamp(w, 0, 4)]); int m = int((B.size() + per - 1) / per), at = 0, tot = int(B.size());
    std::vector<int> group; int ys[2] = {y, y}, bar = foot, side = 0;   // free top left and right of the stem, last arm, side of a household that stands alone on its arm
    if (w >= 5) { int wd = 0; for (auto& b : B) { int a0 = INT_MAX, a1 = INT_MIN; for (auto& p : b.pat) a0 = std::min(a0, p.x), a1 = std::max(a1, p.x + p.L); for (auto& q : b.bar) a0 = std::min(a0, q.x), a1 = std::max(a1, q.x + q.w); int v = a1 - a0 + s.CH; if (group.empty() || wd + v > lim) group.push_back(1), wd = v; else group.back()++, wd += v; } m = int(group.size()); }
    for (int l = 0; l < m; l++) {
        int c = group.empty() ? (tot - at + (m - l) - 1) / (m - l) : group[size_t(l)]; const bool last = l == m - 1, lone = !group.empty() && c == 1 && !last; side = ys[1] >= ys[0] ? 1 : 0; y = group.empty() ? y : lone ? std::min(ys[side], bar) : std::min(ys[0], ys[1]); y -= std::max(2, s.GAPR + 1) + s.ARM; std::vector<Unit> R(B.begin() + at, B.begin() + at + c); at += c; std::vector<int> cx; std::map<int, int> prof;   // from right to left, each as close as it goes
        int half = last ? -1 : (c + 1) / 2;
        for (int i = 0; i < c; i++) { Ext e = extent(R[size_t(i)], s, s.CV); int sh = 0; bool any = false; for (auto& [r, ab] : e.r) if (auto p = prof.find(r); p != prof.end()) { int v = p->second - s.CH - ab.second; sh = any ? std::min(sh, v) : v; any = true; } if (i && !any) sh = cx.back() - 2 * S; if (i) sh = std::min(sh, cx.back() - S - s.CH);
            if (i == half) { int need = INT_MAX; for (auto& [r, ab] : e.r) need = std::min(need, -s.CH - ab.second); int over = INT_MIN; for (int j = 0; j < i; j++) for (auto& [r, ab] : extent(R[size_t(j)], s, 0).r) over = std::max(over, S + s.CH - ab.first - cx[size_t(j)]); for (int j = 0; j < i; j++) cx[size_t(j)] += over; for (auto& [r, v] : prof) v += over; sh = std::min(sh + over, need); }   // the stem goes on between them
            cx.push_back(sh); for (auto& [r, ab] : e.r) { auto [p, nw] = prof.insert({r, ab.first + sh}); if (!nw) p->second = std::min(p->second, ab.first + sh); } }
        if (last) { int mid = c % 2 ? cx[size_t(c / 2)] : (cx[size_t(c / 2 - 1)] + cx[size_t(c / 2)]) / 2; for (auto& v : cx) v -= mid; }
        else if (lone && side == 0) { int over = INT_MAX; for (auto& [r, ab] : extent(R[0], s, 0).r) over = std::min(over, -s.CH - ab.second); cx[0] = over; }
        else if (c == 1) { int over = INT_MIN; for (auto& [r, ab] : extent(R[0], s, 0).r) over = std::max(over, S + s.CH - ab.first); cx[0] = over; }
        int a0 = 0, a1 = S, tp = y; for (int i = 0; i < c; i++) { auto& p0 = R[size_t(i)].pat[0]; int in = s.inset(p0.kind, p0.H, 0); a0 = std::min(a0, cx[size_t(i)] + p0.x + in); a1 = std::max(a1, cx[size_t(i)] + p0.x + p0.L - in); shift(R[size_t(i)], cx[size_t(i)], y); tp = std::min(tp, R[size_t(i)].top); }
        o.bar.push_back({u, a0, y, a1 - a0, s.ARM, true, true}); if (foot > y) o.bar.push_back({u, 0, y, S, foot - y, false, true}); foot = y; bar = y; if (lone) ys[side] = std::min(ys[side], tp); else ys[0] = ys[1] = tp; for (auto& b : R) { o.pat.insert(o.pat.end(), b.pat.begin(), b.pat.end()); o.bar.insert(o.bar.end(), b.bar.begin(), b.bar.end()); } y = std::min({tp, ys[0], ys[1]});
    }
    o.top = y; return o;
}
Unit tight_unit(const Person* u, const Size& s, int i, int kind0) {
    auto key = std::make_tuple(u, i, kind0); { std::lock_guard<std::mutex> L(s.units->mx); if (auto f = s.units->m.find(key); f != s.units->m.end()) return *std::static_pointer_cast<Unit>(f->second); }
    int heavy = 0; for (auto* q : u->kids) heavy += !q->kids.empty(); std::shared_ptr<Unit> best; double bc = 0;
    for (int j = i; j < 9; j++) { auto o = std::make_shared<Unit>(unit(u, s, 5 + i, kind0, j, NARROW[i])); int a = INT_MAX, b = INT_MIN; for (auto& p : o->pat) a = std::min(a, p.x), b = std::max(b, p.x + p.L); double c = 3. * std::max(0, b - a - NARROW[i]) - o->top + .05 * (b - a); if (!best || c < bc) best = o, bc = c; if (!heavy) break; }
    std::lock_guard<std::mutex> L(s.units->mx); s.units->m.emplace(key, best); return *best;
}
/// The same in outward columns.
Unit place_unit(const Person* u, const Size& s, int sg, int w, int kind0 = -1) { Unit o = unit(u, s, w, kind0); if (sg < 0) { for (auto& p : o.pat) p.x = s.STEM - p.x - p.L; for (auto& b : o.bar) b.x = s.STEM - b.x - b.w; } return o; }
int thick(const Size& s, int n) { return n >= 4 ? s.TH[0] : n >= 2 ? s.TH[1] : s.TH[2]; }
constexpr int OF = 1000, TOO_FAR = 1 << 20; using Row = std::vector<int>;
void addp(Row& prof, const Size& s, const Pat& q) { for (int i = 0; i < q.H; i++) { int z = q.x + q.L - s.inset(q.kind, q.H, i); for (int d = -s.CV; d <= s.CV; d++) { auto& v = prof[size_t(OF + q.r + d + i)]; v = std::max(v, z); } } }
void addb(Row& prof, const Size& s, const Bar& b) { for (int i = -s.CV; i < b.h + s.CV; i++) { auto& v = prof[size_t(OF + b.r + i)]; v = std::max(v, b.x + b.w); } }
/// A grandson whose sons have no sons yet: his plate sits on the end of the band and his sons stand round one warp stem above it. Also the form for limbs too crowded for a band.
Limb bouquet(Limb M, const Size& s, const Try& t, int lead, int L, int H) {
    const Person* g = M.g; int t0 = s.TH[0], T0 = -s.DEP - 2 * (t.st[0] / 2), r = T0 + t0 / 2 - H / 2, S = s.STEM; Unit b = place_unit(g, s, M.sg, t.w, G3); shift(b, 0, r + H); int inner = L / 2 - S / 2; for (size_t i = 1; i < b.pat.size(); i++) inner = std::max(inner, -b.pat[i].x); for (auto& q : b.bar) inner = std::max(inner, -q.x);
    int uc = std::max(lead - s.SW + std::max(s.CH, 3) + inner, lead + L / 2 - S / 2) + t.ex[0]; shift(b, uc, 0); M.pat = b.pat; M.bar = b.bar; M.lev = {{lead, -s.DEP, t0, 0}, {uc + S / 2 - L / 4, T0, t0, uc + S / 2}}; M.end = uc + S / 2; M.far = 0; for (auto& p : M.pat) M.far = std::max(M.far, p.x + p.L); for (auto& q : M.bar) if (q.solid) M.far = std::max(M.far, q.x + q.w); return M;
}
int fdiv2(int a) { return a >> 1; }                                     // half, rounded down
Limb build(const Person* g, int son, int sg, const Size& s, const Try& t, int lead) {
    Limb M; M.g = g; M.son = son; M.sg = sg; int n = nk(g), L = s.fit(g, G3).L, H = s.fit(g, G3).H; if ((n && !grand(g)) || (n == 0 && !t.ex.empty()) || t.tower) return bouquet(M, s, t, lead, L, H);
    std::vector<const Person*> seq(g->kids.begin(), g->kids.end()); if (sg > 0) std::reverse(seq.begin(), seq.end()); int T = -s.DEP, t0 = thick(s, n); M.pat.push_back({g, G3, lead, T + fdiv2(t0) - H / 2, L, H}); Row prof(OF * 2, 0); addp(prof, s, M.pat[0]); M.lev.push_back({n ? lead + L - 8 : lead + L / 2, T, t0, 0}); int prev = lead + L - 9; const int S = s.STEM;
    for (int j = 0; j < n; j++) {                                      // the others stand on the band, the last household ends it with the plate of its father
        const Person* u = seq[size_t(j)]; const bool last = j == n - 1; int h_ = t.ho.empty() || last ? 0 : t.ho[size_t(j)]; Unit c = place_unit(u, s, sg, t.w); if (last) shift(c, 0, fdiv2(thick(s, 0)) + c.pat[0].H - c.pat[0].H / 2); shift(c, 0, -h_); T -= t.st[size_t(j)]; if (T + c.top < 80 - OF) { M.far = TOO_FAR; return M; } Row lp(OF * 2, 1000000); bool any = false;
        for (auto& p : c.pat) for (int i = 0; i < p.H; i++) { auto& v = lp[size_t(OF + T + p.r + i)]; v = std::min(v, p.x + s.inset(p.kind, p.H, i)); any = true; } for (auto& b : c.bar) if (b.solid) for (int i = 0; i < b.h; i++) { auto& v = lp[size_t(OF + T + b.r + i)]; v = std::min(v, b.x); } if (h_) for (int i = OF + T - h_; i < OF + T; i++) lp[size_t(i)] = std::min(lp[size_t(i)], 0);
        int nd = INT_MIN; if (any) { for (size_t i = 0; i < prof.size(); i++) nd = std::max(nd, prof[i] - lp[i]); nd += s.CH; } else nd = 0; int run = 3 * ((t.st[size_t(j)] + 1) / 2); auto& b0 = c.pat[0]; int in = 0; for (int i = 0; i < b0.H; i++) in = std::max(in, s.inset(b0.kind, b0.H, i)); int half = h_ ? S / 2 + 2 : last ? b0.L / 2 : b0.L / 2 - in;
        int uc = std::max(nd, prev + run + half - S / 2) + t.ex[size_t(j)]; int a = uc + S / 2 - half; prev = last ? uc + S / 2 : uc + S / 2 + half; M.lev.push_back({a, T, j < n - 1 ? thick(s, n - j - 1) : thick(s, 0), prev});
        for (auto q : c.pat) { q.x += uc; q.r += T; M.pat.push_back(q); addp(prof, s, q); } for (auto b : c.bar) { b.x += uc; b.r += T; M.bar.push_back(b); if (b.solid) addb(prof, s, b); }
        if (h_) { M.twig.push_back({uc, T - h_, T}); for (int i = OF + T - h_ - s.CV; i < OF + T; i++) prof[size_t(i)] = std::max(prof[size_t(i)], uc + S); }
    }
    for (auto& p : M.pat) M.far = std::max(M.far, p.x + p.L); for (auto& q : M.bar) if (q.solid) M.far = std::max(M.far, q.x + q.w); M.end = prev; return M;
}
/// Border cells of everything in the limb as one bit row per pick, on the sheet.
struct Shape { int r0 = 0; std::vector<Bits> r; };
Shape outline(const Limb& M, const Size& s, int inner) {
    int lo = INT_MAX, hi = INT_MIN; auto cells_ = band_cells(M); for (auto& p : M.pat) lo = std::min(lo, p.r), hi = std::max(hi, p.r + p.H); for (auto& [u, yt] : cells_) lo = std::min(lo, yt.first), hi = std::max(hi, yt.first + yt.second); for (auto& b : M.bar) if (b.solid) lo = std::min(lo, b.r), hi = std::max(hi, b.r + b.h); for (auto& t : M.twig) lo = std::min(lo, t.a), hi = std::max(hi, t.b);
    Shape o; o.r0 = lo; o.r.assign(size_t(hi - lo), Bits{}); auto put = [&](int row, int u) { int c = M.sg > 0 ? inner + u : inner - 1 - u; if (c >= 0 && c < NC) o.r[size_t(row - lo)][size_t(c >> 6)] |= 1ull << (c & 63); };
    for (auto& p : M.pat) for (int i = 0; i < p.H; i++) { int z = s.inset(p.kind, p.H, i); put(p.r + i, p.x + z); put(p.r + i, p.x + p.L - 1 - z); if (i == 0 || i == p.H - 1) for (int v = p.x + z; v < p.x + p.L - z; v += 2) put(p.r + i, v); }
    for (auto& [u, yt] : cells_) put(yt.first, u), put(yt.first + yt.second - 1, u); for (auto& t : M.twig) for (int r = t.a; r < t.b; r++) put(r, t.u), put(r, t.u + s.STEM - 1);
    for (auto& b : M.bar) if (b.solid) for (int i = 0; i < b.h; i++) for (int v = 0; v < b.w; v += b.arm ? 2 : std::max(1, b.w - 1)) put(b.r + i, b.x + v); return o;
}
void fill_occ(Occ& occ, int inner, const Limb& M, const Size& s, int yb) {
    auto put = [&](int r, int a, int b) { int x1 = M.sg > 0 ? inner + a - s.CH : inner - b - s.CH, x2 = M.sg > 0 ? inner + b + s.CH : inner - a + s.CH; for (int d = -s.CV; d <= s.CV; d++) set_range(occ.at(r + d), x1, x2); };
    for (auto& p : M.pat) for (int i = 0; i < p.H; i++) { int z = s.inset(p.kind, p.H, i); put(yb + p.r + i, p.x + z, p.x + p.L - z); } for (auto& [u, yt] : band_cells(M)) for (int q = 0; q < yt.second; q++) put(yb + yt.first + q, u, u + 1); for (auto& t : M.twig) for (int r = t.a; r < t.b; r++) put(yb + r, t.u, t.u + s.STEM); for (auto& b : M.bar) if (b.solid) for (int i = 0; i < b.h; i++) put(yb + b.r + i, b.x, b.x + b.w);
}
constexpr int NONE = INT_MIN;
int lowest(const Occ& occ, const Shape& P, int start, int lim = 520) { for (int d = 0; d < lim; d++) { bool hit = false; for (size_t i = 0; i < P.r.size() && !hit; i++) hit = hits(P.r[i], occ.at(P.r0 + int(i) + start - d)); if (!hit) return start - d; } return NONE; }
/// Rows a household needs, for sharing the sons between both sides.
double tall(const Person* u) { int l = 0; double m = 0; for (auto* k : u->kids) if (k->kids.empty()) l++; else m = std::max(m, 1.5 + tall(k)); return (l + 1) / 2 + m; }
}  // namespace
std::vector<std::pair<int, std::pair<int, int>>> band_cells(const Limb& M) {
    std::vector<std::pair<int, std::pair<int, int>>> top; auto& lev = M.lev; int t = lev[0].t, y = 0; auto put = [&](int yy, int tt) { top.push_back({int(top.size()), {yy, tt}}); }; auto c = [&] { return int(top.size()); };
    while (y > lev[0].T) { y -= 2; for (int q = 0; q < 3; q++) put(std::max(y, lev[0].T), t); } y = lev[0].T; int end = lev.size() > 1 ? M.end : lev[0].a;   // departure: three yarns to every two picks
    for (size_t j = 1; j < lev.size(); j++) {                          // the rise is spread over the whole run
        int T2 = lev[j].T, t2 = lev[j].t, steps = int(std::ceil((y - T2) / 2.)), a = std::max(lev[j].a, c() + 3 * steps), run = a - c(), z = y;
        for (int q = 0; q < steps; q++) { int s = c() + std::max(0, ev(double(run - 3 * (steps - q)) / (steps - q + 1))); while (c() < s) put(z, t); z = std::max(z - 2, T2); for (int i = 0; i < 3; i++) put(z, q >= steps / 2 ? t2 : t); run = a - c(); }
        while (c() < lev[j].b) put(T2, t2); y = T2; t = t2;
    }
    while (c() < end) put(y, t); return top;
}
// ---------------------------------------------------------------- the sheet
std::vector<const Person*> chain_of(const Person* r) { std::vector<const Person*> c{r}; while (c.back()->kids.size() == 1 && !c.back()->kids[0]->kids.empty()) c.push_back(c.back()->kids[0]); return c; }
bool turkish_text(const Family& f, const Wishes& w) { auto has = [](const std::string& t) { for (const char* c : {"ı", "İ", "ş", "Ş", "ğ", "Ğ"}) if (t.find(c) != std::string::npos) return true; return false; }; for (auto* t : {&w.title, &w.founder, &w.count, &w.late_line}) if (has(*t)) return true; for (const char* q : {" ve soyu", " isim", "Ailesi", "ailesi", "AILESI"}) if (w.title.find(q) != std::string::npos || w.count.find(q) != std::string::npos) return true; for (auto& p : f.all) if (has(p->name)) return true; return false; }
static std::string founder_name(const Person* root, const Wishes& w) { return w.founder.empty() ? root->name : w.founder; }
Path founder_text(const Person* root, const Wishes& w, bool turkish) { const std::string t = founder_name(root, w); return has_arabic(t) ? thread_text(t, 20, 0, 0, 620) : stitches(cells(t, turkish), 1, 0, 0, size_t(std::count_if(t.begin(), t.end(), [](char c) { return (c & 0xC0) != 0x80; }))); }
double founder_height(const Person* root, const Wishes& w) { return root->note.empty() && (!w.on("late") || w.founder_note.empty()) ? 17 : has_arabic(founder_name(root, w)) ? 14.6 : 13.2; }
Planner::Planner(const Family& f, const Wishes& w) : fam(f) {
    root = f.root(); if (!root) throw std::runtime_error("the family is empty"); N = int(f.size()); fr = frame_for(N); chain = chain_of(root); base = chain.back(); strands = 0; for (auto* s : base->kids) strands += std::max(1, nk(s)); strands = std::max(1, strands); turkish = sz.turkish = w.turkish || turkish_text(f, w); sz.latin = w.latin();
    const double RK = (fr.root_rows - 10) / 23.; auto b = tight(founder_text(root, w, turkish)); const double wide = b.isEmpty() ? 0 : b.width() / b.height() * founder_height(root, w);   // length of the name at full height
    fr.topL = wide < 76 ? fr.rootL : clip(int((wide + 44) * RK / PW) / 2 * 2, fr.rootL, std::min(330, NC - 2 * fr.sbw - 80));
}
int Planner::base_row(const Size& s) const { int y = fr.yroot; for (size_t i = 1; i < chain.size(); i++) y -= s.chain_rows(chain[i]) + 6; return y; }
namespace {
/// Shares brothers between both sides: 0 = right, 1 = left, 2 = on top (at most one, only if `crown`). Each side keeps the order of the list, so a reader finds the brothers in order along every side; a brother changes sides for the sake of balance only if that saves more rows than the leap in the order is worth. top: rows of the one on top, L: rows of all others.
std::vector<char> share(const std::vector<double>& L, const std::vector<double>* top) {
    const int n = int(L.size()); double all = 0; for (double v : L) all += v; const double leap = 1.4 + .02 * all; std::vector<char> q(size_t(n), 0), b;
    auto cost = [&](const std::vector<char>& a) {
        double w[2] = {0, 0}, m = 0; int inv = 0, seen[2] = {0, 0}, one = -1; for (int i = 0; i < n; i++) if (a[size_t(i)] == 2) one = i; else w[int(a[size_t(i)])] += L[size_t(i)];
        for (int i = 0; i < n; i++) { if (i == one) { inv += seen[1]; for (int j = i + 1; j < n; j++) inv += a[size_t(j)] == 0; m = (*top)[size_t(i)]; continue; } if (a[size_t(i)] == 0) inv += seen[1]; seen[int(a[size_t(i)])]++; }
        return std::max(w[0], w[1]) + m + .35 * std::abs(w[0] - w[1]) + leap * inv;
    };
    double bc = 0; auto look = [&](const std::vector<char>& a) { const double c = cost(a); if (b.empty() || c < bc - 1e-9) b = a, bc = c; };
    for (int k = (n + 1) / 2, d = 0; d <= n; d++) for (int c : {k - d, k + d}) if (c >= 0 && c <= n) for (int one = -1; one < (top ? n : 0); one++) { for (int i = 0; i < n; i++) q[size_t(i)] = i == one ? 2 : i >= c; look(q); }     // one cut in the list, first at the middle
    if (n <= 9) { for (int bits = 0; bits < 1 << n; bits++) for (int one = -1; one < (top ? n : 0); one++) { for (int i = 0; i < n; i++) q[size_t(i)] = i == one ? 2 : char(bits >> i & 1); look(q); } return b; }
    for (bool go = true; go;) { go = false; const double c0 = bc; const auto s = b; for (int i = 0; i < n; i++) for (char v : {0, 1, 2}) { if (v == 2 && !top) continue; q = s; if (v == 2) for (auto& x : q) if (x == 2) x = 0; q[size_t(i)] = v; look(q); for (int j = i + 1; j < n; j++) if (s[size_t(i)] != s[size_t(j)]) { q = s; std::swap(q[size_t(i)], q[size_t(j)]); look(q); } } go = bc < c0 - 1e-9; }
    return b;
}
double weight(const Person* g) { return 6 + double(walk(const_cast<Person*>(g)).size()); }
double rows_of(const Person* g) { if (!grand(g)) return 2 + (nk(g) + 1) / 2; double m = 0; for (auto* u : g->kids) m = std::max(m, tall(u)); return 4 + m + .5 * nk(g); }
}  // namespace
/// Sons from right to left on the trunk, those of one side in the order of the list. right: how many hang on the right; crown: the next one sits on top and his bands leave to both sides (west: those that leave to the left).
void Planner::pick_order(Plan& q, double area, const std::vector<double>* rows) const {
    const auto& sons = base->kids; const int n = nk(base); q.order.clear(); q.west.clear(); q.right = 0; q.crown = false; double sl = 0, sa = 0; for (auto* s : sons) for (auto* g : s->kids) sl += rows_of(g), sa += weight(g); const double f = sa > 0 ? sl / sa : 1;
    auto band = [&](const Person* g) { return (1 - area) * rows_of(g) + area * f * weight(g); }; std::vector<double> L, top; std::vector<std::vector<int>> west;
    for (int i = 0; i < n; i++) {
        std::vector<double> k; double sum = 1.5; for (auto* g : sons[size_t(i)]->kids) k.push_back(band(g)), sum += k.back(); if (rows && !k.empty()) { const double z = (*rows)[size_t(i)] / sum; for (auto& v : k) v *= z; sum = (*rows)[size_t(i)]; } auto s = share(k, nullptr); double w[2] = {0, 0}; west.push_back({}); for (size_t j = 0; j < k.size(); j++) { w[int(s[j])] += k[j]; if (s[j]) west.back().push_back(int(j)); }
        L.push_back(sum); top.push_back(1.5 + std::max(w[0], w[1]));
    }
    auto s = share(L, &top); for (int side : {0, 2, 1}) for (int i = 0; i < n; i++) if (s[size_t(i)] == side) { q.order.push_back(i); if (side == 0) q.right++; if (side == 2) q.crown = true, q.west = west[size_t(i)]; }
}
bool Planner::solve(Plan& q, uint64_t seed, int K_, const Size& s, const std::map<int, Try>* fixed) const {
    const int lead = s.SW + 3, yroot = base_row(s), n_ = nk(base), reach = fr.reach; NpRandom rng(seed); auto& sons = base->kids; q.yroot = yroot; q.limbs.clear(); q.sons.clear(); q.S.assign(size_t(n_), {}); q.G.clear(); std::map<int, Try> EX;
    { int n = 0; for (auto* p : sons) n += std::max(1, nk(p)); int T = n * s.SW + s.TG * std::max(0, n_ - 1), x = CX + T / 2 + T % 2; for (int i : q.order) { int b = x; auto* p = sons[size_t(i)]; std::vector<const Person*> K; for (int side : {0, 1}) for (size_t j = 0; j < p->kids.size(); j++) if ((q.crown && i == q.order[size_t(q.right)] && std::find(q.west.begin(), q.west.end(), int(j)) != q.west.end()) == bool(side)) K.push_back(p->kids[j]); for (auto* g : K) q.G[g] = {x - s.SW, x}, x -= s.SW; if (p->kids.empty()) x -= s.SW; q.S[size_t(i)] = {x, b}; x -= s.TG; } }
    using SG = std::pair<int, const Person*>; std::vector<SG> Rl, Ll, Tr, Tl; for (int i = 0; i < n_; i++) { int k = q.order[size_t(i)]; if (i < q.right) { if (sons[size_t(k)]->kids.empty()) Rl.push_back({k, nullptr}); for (auto* g : sons[size_t(k)]->kids) Rl.push_back({k, g}); } }
    int mid = q.crown ? q.order[size_t(q.right)] : -1; for (int i = n_ - 1; i >= q.right + (q.crown ? 1 : 0); i--) { int k = q.order[size_t(i)]; auto& v = sons[size_t(k)]->kids; if (v.empty()) Ll.push_back({k, nullptr}); for (size_t j = v.size(); j-- > 0;) Ll.push_back({k, v[j]}); }
    if (mid >= 0) { auto& v = sons[size_t(mid)]->kids; auto left = [&](size_t j) { return std::find(q.west.begin(), q.west.end(), int(j)) != q.west.end(); }; for (size_t j = 0; j < v.size(); j++) if (!left(j)) Tr.push_back({mid, v[j]}); for (size_t j = v.size(); j-- > 0;) if (left(j)) Tl.push_back({mid, v[j]}); }
    Occ occ; int y[2] = {yroot - 3, yroot - 3}; double acc[2] = {0, 0}; const bool small = N <= 120, bigF = N > 200;
    auto son_patch = [&](int k, int sg, int yy) { auto* p = sons[size_t(k)]; auto& f = s.fit(p, G2); const int H2 = f.H; auto [a, b] = q.S[size_t(k)]; int c0 = sg > 0 ? a - 1 : sg < 0 ? b + 1 - f.L : (a + b) / 2 - f.L / 2; Plate z{p, G2, k, c0, 0, f.L, H2, f.dx, f.dy, f.k}; auto clash = [&] { for (int i = 0; i < H2; i++) { int e = s.inset(G2, H2, i); Bits m{}; set_range(m, c0 + e, c0 + f.L - e); if (hits(m, occ.at(yy + i))) return true; } return false; }; while (clash()) if (--yy < -OFFR / 2) break;
        z.r0 = yy; for (int i = 0; i < H2; i++) { int e = s.inset(G2, H2, i); for (int d = -s.CV; d <= s.CV; d++) set_range(occ.at(yy + i + d), c0 + e - s.CH, c0 + f.L - e + s.CH); } q.sons.push_back(z); return yy; };
    auto run = [&](const std::vector<SG>& lst, int sg, int cur0, double ar) {
        int cur = cur0, sd = sg > 0 ? 0 : 1; auto gap = [&] { acc[sd] += ar; int v = int(acc[sd]); acc[sd] -= v; return v; };
        for (auto& [sn, g] : lst) {
            if (sn != cur) { cur = sn; y[sd] = son_patch(sn, sg, y[sd] - s.fit(sons[size_t(sn)], G2).H - (y[sd] < yroot - 3 ? 4 : 2) - gap()); } if (!g) continue;
            auto [a, b] = q.G[g]; int inner = sg > 0 ? a : b, n = nk(g), RT = sg > 0 ? reach - inner : inner - (NC - reach); bool flat = !grand(g), hard = !flat && (n > 6 || grand2(g)); std::vector<Try> cand; const Try* fx = nullptr; if (fixed) if (auto i = fixed->find(g->id); i != fixed->end()) fx = &i->second;
            if (fx) cand = {*fx};
            else if (flat && small) {                                  // small families: limbs of alternating reach
                int f0 = build(g, sn, sg, s, {{0}, {4}, {}}, lead).far, k_ = 0; for (auto& m : q.limbs) k_ += m.sg == sg; static const double fr_[6] = {.12, .82, .45, .95, .3, .7};
                for (int i = 0; i < std::max(6, K_ / 4); i++) { double v = clip(fr_[(k_ + (sg < 0)) % 6] * (n ? 1.0 : .75) + rng.normal(0, .12), 0, 1); int e = int(std::max(0, RT - f0) * v); Try t; t.ex = {e}; t.st = {int(clip(e / 9., 2, 16) + double(rng.integers(0, 5)))}; cand.push_back(t); }
            } else if (s.wide && n) {                                  // crowded sheet: limbs that carry their households far out let the next one pass close to the trunk
                const int smax = std::max(6, s.H[G4]); const bool tow = !flat && (n > 3 || grand2(g)); const int f0 = build(g, sn, sg, s, {std::vector<int>(size_t(n), 0), std::vector<int>(size_t(n), 5), {}}, lead).far;
                for (int c = 0; c < 3 * K_; c++) { const int sm = rng.random() < .4 ? 4 : smax;
                    Try t; t.ex.assign(size_t(n), 0); for (int i = 0; i < n; i++) t.st.push_back(int(rng.integers(2, sm))); t.w = c % 11 < 9 ? 5 + c % 11 : c % 11 == 9 ? 0 : 2; int room = std::max(0, RT - f0);
                    if (tow && rng.random() < .5) t.tower = 1, room = RT; else if (n > 1 && f0 > RT) { int o_ = int(rng.integers(0, 2)); for (int j = 0; j < n; j++) t.ho.push_back((j + o_) % 2 ? int(rng.integers(s.H[G4], 6 * s.H[Leaf])) : 0); }
                    double e0 = rng.random(); if (e0 < .7) t.ex[0] = int(rng.random() * room); else if (e0 < .9 && !t.tower) { double tot = rng.random() * room; auto d = dirichlet(rng, .8, n); for (int j = 0; j < n; j++) t.ex[size_t(j)] = int(d[size_t(j)] * tot); }
                    cand.push_back(t);
                }
            } else {
                cand.push_back({std::vector<int>(size_t(n), 0), std::vector<int>(size_t(n), 4), {}}); int smax = bigF || N > 120 ? std::max(6, s.H[G4] - 2) : s.H[G4]; bool tight_ = n > 1 && s.hoist && build(g, sn, sg, s, {std::vector<int>(size_t(n), 0), std::vector<int>(size_t(n), 6), {}}, lead).far > RT;
                for (int c = 0; n && c < (tight_ ? 2 * K_ : K_); c++) {
                    Try t; for (int i = 0; i < n; i++) t.st.push_back(int(rng.integers(2, smax))); double e0 = rng.random(); t.ex.assign(size_t(n), 0);
                    if (tight_) { int o_ = int(rng.integers(0, 2)); for (int j = 0; j < n; j++) t.ho.push_back((j + o_) % 2 ? int(rng.integers(s.H[G4], 5 * s.H[Leaf])) : 0); }   // crowded limb: every second household stands on a tall twig
                    if (e0 < .75) { double tot = rng.random() * 60 * s.z; auto d = dirichlet(rng, .8, n); for (int j = 0; j < n; j++) t.ex[size_t(j)] = int(d[size_t(j)] * tot); }
                    if (hard) { t.w = int(rng.integers(0, 4)); if (rng.random() < (n > 6 ? .7 : .45)) { t.tower = 1; t.ho.clear(); if (rng.random() < .5) t.ex[0] = int(rng.random() * 120 * s.z); } }
                    cand.push_back(t);
                }
            }
            bool have = false; double bs = 0; Limb bM; Try bt; int byb = 0;
            for (auto& t0 : cand) {
                Try t = t0; Limb M = build(g, sn, sg, s, t, lead); if (M.far >= TOO_FAR) continue;
                if (M.far > RT && !fx) { int sum = 0; for (int e : t.ex) sum += e; if (n == 0 || M.far - RT > sum) continue; int over = M.far - RT; double k = double(sum - over) / std::max(1, sum); for (auto& e : t.ex) e = int(e * k); M = build(g, sn, sg, s, t, lead); if (M.far > RT) continue; }
                Shape P = outline(M, s, inner); int yb = lowest(occ, P, y[sd] - 2); if (yb == NONE) continue; int sky = INT_MAX; for (auto& p : M.pat) sky = std::min(sky, yb + p.r); double sc; if (s.wide) { int near_ = yb + M.lev[0].T; for (auto& p : M.pat) if (p.p != g && p.x < RT * .45) near_ = std::min(near_, yb + p.r); sc = yb + .5 * near_ + .3 * sky + rng.normal(0, 2.0); } else sc = yb * 1.0 + .35 * sky + .02 * M.far + rng.normal(0, 2.0); if (!have || sc > bs) have = true, bs = sc, bM = std::move(M), bt = t, byb = yb;
            }
            if (!have) return false; int yb = byb; if (!q.limbs.empty() && q.limbs.back().sg == sg && q.limbs.back().son == sn) yb -= gap(); yb = lowest(occ, outline(bM, s, inner), yb); if (yb == NONE) return false; bM.yb = yb; bM.inner = inner; EX[g->id] = bt; fill_occ(occ, inner, bM, s, yb); q.limbs.push_back(std::move(bM)); y[sd] = yb;
        }
        return true; };
    if (!run(Rl, 1, -1, q.air[0]) || !run(Ll, -1, -1, q.air[1])) return false; q.ends[0] = y[0]; q.ends[1] = y[1]; q.mid = -1;
    if (mid >= 0) { int z = son_patch(mid, 0, std::min(y[0], y[1]) - s.fit(sons[size_t(mid)], G2).H - 5 - int(q.air[2])); y[0] = y[1] = z; q.mid = z; if (!run(Tr, 1, mid, q.air[2]) || !run(Tl, -1, mid, q.air[2])) return false; }
    q.tR = q.tL = 999; for (auto& m : q.limbs) for (auto& p : m.pat) (m.sg > 0 ? q.tR : q.tL) = std::min(m.sg > 0 ? q.tR : q.tL, m.yb + p.r); for (auto& p : q.sons) { int& v = p.cx() > CX * PW ? q.tR : q.tL; v = std::min(v, p.r0); if (p.kind == G2 && nk(p.p) == 0) continue; } q.top = std::min(q.tR, q.tL); q.ex = std::move(EX); return true;
}
bool Planner::rebuild(Plan& q) { sz.hoist = q.hoist; sz.set(q.z, strands, fr.root_rows, sz.latin); auto ex = q.ex; return solve(q, 0, 0, sz, &ex); }
/// Largest plates that fit, then the spare height is shared out between the limbs. The number of tries is fixed: the same family always gives the same cloth.
Plan Planner::search(const Progress& prog) {
    auto alike = [](const Plan& a, const Plan& b) { return a.order == b.order && a.right == b.right && a.crown == b.crown && a.west == b.west; }; const int tries = N > 200 ? 48 : 40, K_ = N > 200 ? 40 : 30, TOP = fr.top; Plan proto; pick_order(proto); std::vector<Plan> more; /* other ways of sharing the sons between both sides are tried too */ for (double a : {.5, 1.}) { Plan q; pick_order(q, a); auto same = [&](const Plan& o) { return alike(o, q); }; if (!same(proto) && !std::any_of(more.begin(), more.end(), same)) more.push_back(q); } const double z0 = std::min(2.2, 1.04 * std::pow(300. / std::max(N, 1), .47) * (sz.latin ? .93 : 1)); std::vector<double> zs; for (double z = std::nearbyint(z0 * 100) / 100; z > .295; z = std::nearbyint((z - (z > 1.3 ? .06 : z > 1.05 ? .03 : z > .7 ? .01 : .02)) * 100) / 100) zs.push_back(z);
    if (prog && !prog(0)) throw Cancelled(); std::atomic<bool> stop{false}; Plan best; bool have = false;
    auto leaps = [](const Plan& q) { int n = 0; for (size_t i = 0; i < q.order.size(); i++) for (size_t j = i + 1; j < q.order.size(); j++) n += q.order[i] > q.order[j]; return n; };     // brothers out of their order round the trunk
    auto attempt = [&](double z, bool hoist, bool wide, int from, int to, Plan& out) {      // best of the seeds from…to: one that fits, then the order of the list, sides of about one height, highest free top, level ends, the later seed
        Size s = sz; s.hoist = hoist; s.wide = wide; s.set(z, strands, fr.root_rows, sz.latin); for (auto& p : fam.all) for (int k : {p->kids.empty() ? Leaf : G4, p->gen == base->gen + 2 ? G3 : Leaf, p->gen == base->gen + 1 ? G2 : Leaf}) if (k != Leaf || p->kids.empty()) s.fit(p.get(), k);   // measured once, read by all threads
        std::vector<Plan> res(static_cast<size_t>(to - from)); std::vector<char> ok(static_cast<size_t>(to - from), 0); std::atomic<int> nx{0}; std::mutex mx; std::string err; auto work = [&] { for (;;) { int i = nx++; if (i >= to - from || stop) return; try { size_t alt = size_t(from + i) % (1 + more.size()); Plan q = alt ? more[alt - 1] : proto; q.z = z; q.hoist = hoist; ok[size_t(i)] = solve(q, uint64_t(from + i), K_, s, nullptr); res[size_t(i)] = std::move(q); } catch (const std::exception& e) { std::lock_guard<std::mutex> L(mx); err = e.what(); stop = true; } } };
        unsigned nt = std::min(3u, std::max(1u, std::thread::hardware_concurrency())); std::vector<std::thread> T; for (unsigned i = 1; i < nt; i++) T.emplace_back(work); work(); for (auto& t : T) t.join(); if (!err.empty()) throw std::runtime_error(err); int bi = -1; auto key = [&](int i) { auto& q = res[size_t(i)]; return std::array<int, 6>{std::min(q.top, TOP), -leaps(q), -std::abs(q.ends[0] - q.ends[1]) / 20, q.top, -std::abs(q.ends[0] - q.ends[1]), i}; }; for (int i = 0; i < to - from; i++) if (ok[size_t(i)] && (bi < 0 || key(i) > key(bi))) bi = i; if (bi >= 0) out = std::move(res[size_t(bi)]); return bi >= 0; };
    auto better = [&](const Plan& u, const Plan& v) { auto k = [&](const Plan& q) { return std::array<int, 5>{std::min(q.top, TOP), -leaps(q), -std::abs(q.ends[0] - q.ends[1]) / 20, q.top, -std::abs(q.ends[0] - q.ends[1])}; }; return k(u) >= k(v); }; int steps = 0;
    // one size, one way of laying limbs; returns the rows that are missing at the top
    auto learn = [&](const Plan& q) {                                  // the rows every son really took on that try decide how the sons are shared next time
        std::vector<double> L(base->kids.size(), 1.5); std::vector<int> lo(L.size(), INT_MAX); int crown = q.crown ? q.order[size_t(q.right)] : -1, y[2] = {q.yroot, q.yroot}; for (auto& M : q.limbs) lo[size_t(M.son)] = std::min(lo[size_t(M.son)], M.yb); for (auto& z : q.sons) lo[size_t(z.son)] = std::min(lo[size_t(z.son)], z.r0);
        for (int i = 0; i < int(L.size()); i++) { int k = i < q.right ? q.order[size_t(i)] : q.order[L.size() - 1 - size_t(i - q.right)]; if (k == crown || (i >= q.right && int(L.size()) - 1 - (i - q.right) < q.right)) continue; int sd = i < q.right ? 0 : 1; L[size_t(k)] = std::max(.5, (y[sd] - lo[size_t(k)]) / 10.); y[sd] = std::min(y[sd], lo[size_t(k)]); }
        if (crown >= 0) L[size_t(crown)] = std::max(.5, 2 * (std::min(y[0], y[1]) - lo[size_t(crown)]) / 10.); Plan v; pick_order(v, 0, &L); auto same = [&](const Plan& o) { return alike(o, v); }; if (more.size() < 5 && !same(proto) && !std::any_of(more.begin(), more.end(), same)) more.push_back(v);
    };
    auto level = [&](size_t zi, bool hoist, bool wide) {
        if (prog && !prog(.88 * (1 - std::exp(-.12 * steps++)))) throw Cancelled(); Plan q, q2; if (!attempt(zs[zi], hoist, wide, 0, 8, q)) return INT_MAX; if (std::abs(q.ends[0] - q.ends[1]) > 24) learn(q); if (TOP - q.top < 60 && attempt(zs[zi], hoist, wide, 8, tries, q2) && better(q2, q)) q = std::move(q2); int lack = TOP - q.top;
        if (lack > 0 && lack <= 4) for (int from = tries; from < 304 && lack > 0; from += 64) { if (prog && !prog(.88 * (1 - std::exp(-.12 * steps)))) throw Cancelled(); if (attempt(zs[zi], hoist, wide, from, from + 64, q2) && better(q2, q)) q = std::move(q2), lack = TOP - q.top; }   // nearly there: worth more starts
        if (lack <= 0) best = std::move(q), have = true; return lack;
    };
    auto skip = [&](size_t& zi, int lack) { if (lack <= 60) return; double zt = zs[zi] * (1 - (lack == INT_MAX ? .08 : clip((lack - 40) / 1400., 0, .2))); while (zi + 2 < zs.size() && zs[zi + 1] > zt) zi++; };   // far from fitting: go ahead faster
    for (size_t zi = 0; zi < zs.size() && !have && zs[zi] >= zs[0] * .94; zi++) skip(zi, level(zi, false, false));
    for (size_t zi = 0; zi < zs.size() && !have && zs[zi] >= zs[0] * .84; zi++) skip(zi, level(zi, true, false));    // tall twigs only when plates would otherwise have to shrink by more than a twentieth
    int last = -1; for (size_t zi = 0; zi < zs.size() && !have; zi++) {    // crowded or very deep families
        int a = level(zi, true, true); if (!have && zs[zi] < zs[0] * .84) a = std::min(a, level(zi, true, false)); if (!have) { last = int(zi); skip(zi, a); continue; }
        for (int up = int(zi) - 1; up > last; up--) { have = false; level(size_t(up), true, true); if (!have) break; } have = true; break;    // larger sizes that were passed over
    }
    if (!have) throw std::runtime_error("the family does not fit on this sheet"); sz.hoist = best.hoist; sz.set(best.z, strands, fr.root_rows, sz.latin); auto ex = best.ex;
    auto S_ = [&](std::array<double, 3> a, Plan& o) { if (prog && !prog(.92)) throw Cancelled(); o = Plan(); o.order = best.order; o.right = best.right; o.crown = best.crown; o.west = best.west; o.z = best.z; o.hoist = best.hoist; for (int i = 0; i < 3; i++) o.air[i] = a[size_t(i)]; return solve(o, 0, 0, sz, &ex) && o.top >= TOP; }; std::array<double, 3> air{0, 0, 0}; { Plan q0; if (S_(air, q0)) best = q0; } double a = 0;
    while (a < 200) {
        a += .5; std::array<double, 3> t{a, a, a}; Plan v; if (!S_(t, v)) break;
        for (int i_ = 0; i_ < 80; i_++) { int w = std::abs(v.ends[0] - v.ends[1]); if (w <= 2) break; int i = v.ends[0] > v.ends[1] ? 0 : 1; auto t2 = t; t2[size_t(i)] += .5; Plan v2; if (!S_(t2, v2) || std::abs(v2.ends[0] - v2.ends[1]) >= w) break; t = t2; v = v2; }   // both sides reach the crown together
        air = t; best = v;
    }
    for (int i : {0, 1}) for (int k = 0; k < 60; k++) { auto t = air; t[size_t(i)] += .5; Plan v; if (!S_(t, v) || (best.mid >= 0 && v.mid < best.mid)) break; air = t; best = v; }   // and both halves of the crown end level
    if (prog && !prog(1)) throw Cancelled(); return best;
}
std::vector<Plate> Planner::plates(const Plan& q) const {
    std::vector<Plate> o = q.sons; for (auto& M : q.limbs) for (auto& p : M.pat) { auto& f = sz.fit(p.p, p.kind); o.push_back({p.p, p.kind, M.son, M.sg > 0 ? M.inner + p.x : M.inner - p.x - p.L, M.yb + p.r, p.L, p.H, f.dx, f.dy, f.k}); } return o;
}
Plan Planner::face(const Plan& q) const {
    if (!sz.latin) return q; Plan o = q; auto turn = [](Span& s) { s = {NC - s.b, NC - s.a}; }; std::reverse(o.order.begin(), o.order.end()); o.right = int(q.order.size()) - q.right - q.crown; for (auto& s : o.S) turn(s); for (auto& [g, s] : o.G) turn(s);
    for (auto& M : o.limbs) M.sg = -M.sg, M.inner = NC - M.inner; for (auto& p : o.sons) p.c0 = NC - p.c0 - p.L; std::swap(o.tR, o.tL); std::swap(o.ends[0], o.ends[1]); return o;
}
}  // namespace ar::sadu
