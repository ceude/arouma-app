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
namespace ar::sadu {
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
/// Left and right extent of a drawing for every 0.1 mm of height.
struct Prof { std::vector<double> y, l, r; };
Prof profile(const Path& p) {
    const int q = 10; auto b = tight(p); double x0 = std::floor(b.left()) - 1, y0 = std::floor(b.top()) - 1; int w = int((b.width() + 4) * q), h = int((b.height() + 4) * q); auto s = SkSurfaces::Raster(SkImageInfo::MakeA8(w, h)); auto* c = s->getCanvas(); c->clear(SK_ColorTRANSPARENT); c->scale(q, q); c->translate(float(-x0), float(-y0)); SkPaint f; f.setAntiAlias(false); f.setColor(SK_ColorWHITE); c->drawPath(p, f);
    SkPixmap pm; s->peekPixels(&pm); Prof o; for (int j = 0; j < h; j++) { const uint8_t* a = pm.addr8(0, j); int i = 0, e = w; while (i < w && a[i] < 128) i++; if (i == w) continue; while (a[e - 1] < 128) e--; o.y.push_back(y0 + (j + .5) / q); o.l.push_back(x0 + double(i) / q); o.r.push_back(x0 + double(e) / q); } return o;
}
constexpr double K0[5] = {1, 1, 1.16, 1.45, 1};
constexpr double GAPV = PH + .30;                                       // Latin letters in framed plates: free height to the white line (a full pick and the stagger of the yarns)
}  // namespace
// ---------------------------------------------------------------- sizes
void Size::set(double z_, int ng, int root_rows, bool lat) {
    z = z_; latin = lat; F.clear(); bool big = z >= 1.45; double g = std::pow(z, -.22); int r1 = big ? 2 : 1; const double k_[5] = {1.0 * z, 1.0 * z, 1.16 * z * g, 1.45 * z * g * g, 1}; const int rg[5] = {r1, 2 * r1, 2 * r1, big ? 5 : 3, 5}; const double v[5] = {-.35 * r1, latin ? .15 : .3, .3, .5, .5}; const int need[4] = {8, 8, 11, 13};
    for (int i = 0; i < 5; i++) { K[i] = k_[i]; ring[i] = rg[i]; vm[i] = v[i]; if (i < 4) H[i] = ev(need[i] * (K[i] / K0[i])) + 2 * ring[i]; } H[Root] = root_rows; if (latin) for (int i : {G4, G3, G2}) H[i] += 3;   // dots and tails keep a full dark row to the white line
    int t[2] = {z < 1.3 ? 2 : z < 1.9 ? 3 : 4, z < 1.3 ? 3 : z < 1.9 ? 5 : 6}; for (int i : {Leaf, G4, G3, G2}) { tooth[i][0] = i == G2 && !big ? 2 : t[0]; tooth[i][1] = i == G2 && !big ? 3 : t[1]; } tooth[Root][0] = 3; tooth[Root][1] = 5; const int ts[5] = {1, 2, 2, 1, 2}, tb[5] = {2, 2, 2, 3, 2}; for (int i = 0; i < 5; i++) tip[i] = big ? tb[i] : ts[i];
    double f = std::pow(z, .75); SW = ng > 33 ? 3 : ng > 26 ? 4 : int(clip(std::nearbyint(105. / std::max(1, ng)), 5, 13)); STEM = std::max(2, 2 * ev(2 * f)); TG = 2; GAPR = z < 1.5 ? 1 : 2; CH = std::max(1, ev(2.4 * f)); CV = std::max(1, ev(2 * f)); DEP = 2 * ev(3 * f); TH[0] = ev(8 * f); TH[1] = ev(7 * f); TH[2] = ev(6 * f); ARM = std::max(4, ev(5 * f));
}
int Size::inset(int k, int h, int i) const { double m = (h - 1) / 2.; return tooth[k][1] * std::max(0, int(std::ceil((std::abs(i - m) - tip[k]) / tooth[k][0]))); }
double Size::alif() const { return 6.73; }
Path Size::name(const std::string& t, int kind, double k, double cx, double cy) const {
    if (!has_arabic(t)) return cell_path(cells(t, turkish), K[kind] * k, cx, cy);
    static const double A0 = shape("ا", "ReemKufi.ttf", {}, {{"wght", 560}}).box.height(); return thread_text(t, alif() / A0 * K[kind] * k, cx, cy);
}
/// Smallest even plate length that holds the name with air all round, and the seat of the name.
const Fit& Size::fit(const std::string& t, int kind) const {
    auto key = std::make_pair(t, kind); if (auto i = F.find(key); i != F.end()) return i->second; bool tall = !has_arabic(t) && kind != Leaf && latin; const double clr = kind == Leaf ? .6 : kind == G2 ? 1.6 : kind == Root ? .75 : 1.1, vc = tall ? std::max(vm[kind], GAPV) : vm[kind], rv = tall ? std::max(clr * .7, GAPV) : clr * .7; const int h = H[kind], rg = ring[kind]; Vec ins; ins.reserve(size_t(h));
    for (int i = 0; i < h; i++) { int m = 0; for (int d = -rg; d <= rg; d++) m = std::max(m, i + d >= 0 && i + d < h ? inset(kind, h, i + d) : kind == Leaf ? 0 : 999); ins.push_back(std::min(m, 400) * PW); }   // what the woven border leaves free, row by row
    bool have = false; std::array<double, 5> best{}; const int l0 = kind == Leaf ? 0 : rg;
    for (double k : {1., .97, .94, .91, .88, .84, .80, .75, .70}) {
        Prof p = profile(name(t, kind, k, 0, 0)); if (p.y.empty()) throw std::runtime_error("empty name in the family"); double dy0 = tall ? clip(-.35 * (p.y.front() + p.y.back()), -PH / 2, PH / 2) : 0;
        for (int s = 0; s < 61; s++) {
            double dy = -3 + s * .1; double a = p.y.front() + dy + h * PH / 2, b = p.y.back() + dy + h * PH / 2; if (a < rg * PH + vc || b > (h - rg) * PH - vc) continue; double R = -1e9, Lq = -1e9;
            for (size_t i = 0; i < p.y.size(); i++) { double yy = p.y[i] + dy + h * PH / 2, m = 0; for (double d : {-rv, rv, 0.}) m = std::max(m, ins[size_t(std::clamp(int((yy + d) / PH), l0, h - 1 - l0))]); R = std::max(R, p.r[i] + m); Lq = std::max(Lq, -p.l[i] + m); }
            double L = R + Lq + 2 * (rg * PW + clr); std::array<double, 5> c{L + .35 * std::abs(dy - dy0), L, -(R - Lq) / 2, dy, k}; if (!have || c < best) best = c, have = true;
        }
        if (have) break;
    }
    if (!have) throw std::runtime_error("name too tall for its plate: " + t); static const double ml[5] = {28, 32, 44, 60, 0}; Fit f; f.L = std::max(2 * int(std::ceil(best[1] / PW / 2)), 2 * ev(ml[kind] * K[kind] / K0[kind] / 2)); f.dx = best[2]; f.dy = best[3]; f.k = best[4]; return F[key] = f;
}
// ---------------------------------------------------------------- households
namespace {
struct Unit { std::vector<Pat> pat; std::vector<Bar> bar; int top = 0; };
struct Ext { std::map<int, std::pair<int, int>> r; void add(int row, int a, int b) { auto [i, n] = r.insert({row, {a, b}}); if (!n) { i->second.first = std::min(i->second.first, a); i->second.second = std::max(i->second.second, b); } } };
/// Row by row extent of a household, `v` rows and `c` columns of air included.
Ext extent(const Unit& u, const Size& s, int v = 0) { Ext e; for (auto& p : u.pat) for (int i = 0; i < p.H; i++) { int q = s.inset(p.kind, p.H, i); for (int d = -v; d <= v; d++) e.add(p.r + i + d, p.x + q, p.x + p.L - q); } for (auto& b : u.bar) if (b.solid) for (int i = -v; i < b.h + v; i++) e.add(b.r + i, b.x, b.x + b.w); return e; }
void shift(Unit& u, int dx, int dy) { for (auto& p : u.pat) p.x += dx, p.r += dy; for (auto& b : u.bar) b.x += dx, b.r += dy; u.top += dy; }
/// Household in sheet columns (right = +), column 0 = first yarn of its stem, row -1 touches what it stands on. w: 0 = one wide row of inner households … 3 = narrow and tall.
Unit unit(const Person* u, const Size& s, int w, int kind0 = -1) {
    Unit o; int k = kind0 >= 0 ? kind0 : u->kids.empty() ? Leaf : G4, L = s.fit(u->name, k).L, H = s.H[k], S = s.STEM, h = s.H[Leaf]; o.pat.push_back({u, k, S / 2 - L / 2, -H, L, H}); int y = -H; std::vector<const Person*> lf, hv; for (auto* q : u->kids) (q->kids.empty() ? lf : hv).push_back(q); int n = int(lf.size()); bool deep = !hv.empty();
    for (int i = 0; i < n / 2; i++) { y -= s.GAPR + h; auto *a = lf[size_t(2 * i)], *b = lf[size_t(2 * i + 1)]; int la = s.fit(a->name, Leaf).L, lb = s.fit(b->name, Leaf).L; o.pat.push_back({a, Leaf, S, y, la, h}); o.pat.push_back({b, Leaf, -lb, y, lb, h}); }
    if (n % 2) { y -= s.GAPR + h; auto* a = lf.back(); int la = s.fit(a->name, Leaf).L; o.pat.push_back({a, Leaf, deep ? S : S / 2 - la / 2, y, la, h}); }
    if (!deep) { if (n) o.bar.push_back({u, 0, n % 2 ? y + h : y + h / 2 - 1, S, 0, false, false}), o.bar.back().h = -H - o.bar.back().r; o.top = y; return o; }
    int foot = -H; if (hv.size() == 1) { Unit b = unit(hv[0], s, w); y -= n ? s.GAPR + 1 : std::max(3, s.CV + 1); shift(b, 0, y); o.bar.push_back({u, 0, y, S, foot - y, false, true}); o.pat.insert(o.pat.end(), b.pat.begin(), b.pat.end()); o.bar.insert(o.bar.end(), b.bar.begin(), b.bar.end()); o.top = b.top; return o; }
    std::vector<Unit> B; for (auto* q : hv) B.push_back(unit(q, s, w)); static const int cap[4] = {99, 4, 3, 2}; size_t per = size_t(cap[std::clamp(w, 0, 3)]); int m = int((B.size() + per - 1) / per), at = 0, tot = int(B.size());
    for (int l = 0; l < m; l++) {
        int c = (tot - at + (m - l) - 1) / (m - l); bool last = l == m - 1; y -= std::max(2, s.GAPR + 1) + s.ARM; std::vector<Unit> R(B.begin() + at, B.begin() + at + c); at += c; std::vector<int> cx; std::map<int, int> prof;   // from right to left, each as close as it goes
        int half = last ? -1 : (c + 1) / 2;
        for (int i = 0; i < c; i++) { Ext e = extent(R[size_t(i)], s, s.CV); int sh = 0; bool any = false; for (auto& [r, ab] : e.r) if (auto p = prof.find(r); p != prof.end()) { int v = p->second - s.CH - ab.second; sh = any ? std::min(sh, v) : v; any = true; } if (i && !any) sh = cx.back() - 2 * S; if (i) sh = std::min(sh, cx.back() - S - s.CH);
            if (i == half) { int need = INT_MAX; for (auto& [r, ab] : e.r) need = std::min(need, -s.CH - ab.second); int over = INT_MIN; for (int j = 0; j < i; j++) for (auto& [r, ab] : extent(R[size_t(j)], s, 0).r) over = std::max(over, S + s.CH - ab.first - cx[size_t(j)]); for (int j = 0; j < i; j++) cx[size_t(j)] += over; for (auto& [r, v] : prof) v += over; sh = std::min(sh + over, need); }   // the stem goes on between them
            cx.push_back(sh); for (auto& [r, ab] : e.r) { auto [p, nw] = prof.insert({r, ab.first + sh}); if (!nw) p->second = std::min(p->second, ab.first + sh); } }
        if (last) { int mid = c % 2 ? cx[size_t(c / 2)] : (cx[size_t(c / 2 - 1)] + cx[size_t(c / 2)]) / 2; for (auto& v : cx) v -= mid; }
        else if (c == 1) { int over = INT_MIN; for (auto& [r, ab] : extent(R[0], s, 0).r) over = std::max(over, S + s.CH - ab.first); cx[0] = over; }
        int a0 = 0, a1 = S, tp = y; for (int i = 0; i < c; i++) { auto& p0 = R[size_t(i)].pat[0]; int in = s.inset(p0.kind, p0.H, 0); a0 = std::min(a0, cx[size_t(i)] + p0.x + in); a1 = std::max(a1, cx[size_t(i)] + p0.x + p0.L - in); shift(R[size_t(i)], cx[size_t(i)], y); tp = std::min(tp, R[size_t(i)].top); }
        o.bar.push_back({u, a0, y, a1 - a0, s.ARM, true, true}); o.bar.push_back({u, 0, y, S, foot - y, false, true}); foot = y; for (auto& b : R) { o.pat.insert(o.pat.end(), b.pat.begin(), b.pat.end()); o.bar.insert(o.bar.end(), b.bar.begin(), b.bar.end()); } y = tp;
    }
    o.top = y; return o;
}
/// The same in outward columns.
Unit place_unit(const Person* u, const Size& s, int sg, int w, int kind0 = -1) { Unit o = unit(u, s, w, kind0); if (sg < 0) { for (auto& p : o.pat) p.x = s.STEM - p.x - p.L; for (auto& b : o.bar) b.x = s.STEM - b.x - b.w; } return o; }
int thick(const Size& s, int n) { return n >= 4 ? s.TH[0] : n >= 2 ? s.TH[1] : s.TH[2]; }
constexpr int OF = 1000; using Row = std::vector<int>;
void addp(Row& prof, const Size& s, const Pat& q) { for (int i = 0; i < q.H; i++) { int z = q.x + q.L - s.inset(q.kind, q.H, i); for (int d = -s.CV; d <= s.CV; d++) { auto& v = prof[size_t(OF + q.r + d + i)]; v = std::max(v, z); } } }
void addb(Row& prof, const Size& s, const Bar& b) { for (int i = -s.CV; i < b.h + s.CV; i++) { auto& v = prof[size_t(OF + b.r + i)]; v = std::max(v, b.x + b.w); } }
/// A grandson whose sons have no sons yet: his plate sits on the end of the band and his sons stand round one warp stem above it. Also the form for limbs too crowded for a band.
Limb bouquet(Limb M, const Size& s, const Try& t, int lead, int L, int H) {
    const Person* g = M.g; int t0 = s.TH[0], T0 = -s.DEP - 2 * (t.st[0] / 2), r = T0 + t0 / 2 - H / 2, S = s.STEM; Unit b = place_unit(g, s, M.sg, t.w, G3); shift(b, 0, r + H); int inner = L / 2 - S / 2; for (size_t i = 1; i < b.pat.size(); i++) inner = std::max(inner, -b.pat[i].x); for (auto& q : b.bar) inner = std::max(inner, -q.x);
    int uc = std::max(lead - s.SW + std::max(s.CH, 3) + inner, lead + L / 2 - S / 2) + t.ex[0]; shift(b, uc, 0); M.pat = b.pat; M.bar = b.bar; M.lev = {{lead, -s.DEP, t0, 0}, {uc + S / 2 - L / 4, T0, t0, uc + S / 2}}; M.end = uc + S / 2; M.far = 0; for (auto& p : M.pat) M.far = std::max(M.far, p.x + p.L); for (auto& q : M.bar) if (q.solid) M.far = std::max(M.far, q.x + q.w); return M;
}
int fdiv2(int a) { return a >> 1; }                                     // Python's // 2
Limb build(const Person* g, int son, int sg, const Size& s, const Try& t, int lead) {
    Limb M; M.g = g; M.son = son; M.sg = sg; int n = nk(g), L = s.fit(g->name, G3).L, H = s.H[G3]; if ((n && !grand(g)) || (n == 0 && !t.ex.empty()) || t.tower) return bouquet(M, s, t, lead, L, H);
    std::vector<const Person*> seq(g->kids.begin(), g->kids.end()); if (sg > 0) std::reverse(seq.begin(), seq.end()); int T = -s.DEP, t0 = thick(s, n); M.pat.push_back({g, G3, lead, T + fdiv2(t0) - H / 2, L, H}); Row prof(OF * 2, 0); addp(prof, s, M.pat[0]); M.lev.push_back({n ? lead + L - 8 : lead + L / 2, T, t0, 0}); int prev = lead + L - 9; const int S = s.STEM;
    for (int j = 0; j < n; j++) {
        const Person* u = seq[size_t(j)]; int h_ = t.ho.empty() ? 0 : t.ho[size_t(j)]; Unit c = place_unit(u, s, sg, t.w); shift(c, 0, -h_); T -= t.st[size_t(j)]; Row lp(OF * 2, 1000000); bool any = false;
        for (auto& p : c.pat) for (int i = 0; i < p.H; i++) { auto& v = lp[size_t(OF + T + p.r + i)]; v = std::min(v, p.x + s.inset(p.kind, p.H, i)); any = true; } for (auto& b : c.bar) if (b.solid) for (int i = 0; i < b.h; i++) { auto& v = lp[size_t(OF + T + b.r + i)]; v = std::min(v, b.x); } if (h_) for (int i = OF + T - h_; i < OF + T; i++) lp[size_t(i)] = std::min(lp[size_t(i)], 0);
        int nd = INT_MIN; if (any) { for (size_t i = 0; i < prof.size(); i++) nd = std::max(nd, prof[i] - lp[i]); nd += s.CH; } else nd = 0; int run = 3 * ((t.st[size_t(j)] + 1) / 2); auto& b0 = c.pat[0]; int in = 0; for (int i = 0; i < b0.H; i++) in = std::max(in, s.inset(b0.kind, b0.H, i)); int half = h_ ? S / 2 + 2 : b0.L / 2 - in;
        int uc = std::max(nd, prev + run + half - S / 2) + t.ex[size_t(j)]; int a = uc + S / 2 - half; prev = uc + S / 2 + half; M.lev.push_back({a, T, j < n - 1 ? thick(s, n - j - 1) : thick(s, 0), prev});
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
double load(const Person* s) { double t = 1.5; for (auto* g : s->kids) { if (!grand(g)) t += 2 + (nk(g) + 1) / 2; else { double m = 0; for (auto* u : g->kids) m = std::max(m, tall(u)); t += 2 + 2 + m + .5 * nk(g); } } return t; }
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
bool turkish_text(const Family& f, const Wishes& w) { auto has = [](const std::string& t) { for (const char* c : {"ı", "İ", "ş", "Ş", "ğ", "Ğ"}) if (t.find(c) != std::string::npos) return true; return false; }; for (auto* t : {&w.title, &w.founder, &w.count, &w.late_line}) if (has(*t)) return true; for (auto& p : f.all) if (has(p->name)) return true; return false; }
Planner::Planner(const Family& f, const Wishes& w) : fam(f) {
    root = f.root(); if (!root) throw std::runtime_error("the family is empty"); N = int(f.size()); fr = frame_for(N); chain = chain_of(root); base = chain.back(); strands = 0; for (auto* s : base->kids) strands += std::max(1, nk(s)); strands = std::max(1, strands); turkish = sz.turkish = turkish_text(f, w); sz.latin = w.latin();
}
int Planner::base_row(const Size& s) const { return chain.size() == 1 ? fr.yroot : fr.yroot - int(chain.size() - 1) * (s.H[G2] + 6 + 6); }
/// Sons from right to left on the trunk: in order of birth, unless one side would carry far more than the other. right: how many hang on the right; crown: the next one sits on top and fills both sides.
void Planner::pick_order(std::vector<int>& o, int& right, bool& crown) const {
    int n = nk(base); o.resize(size_t(n)); for (int i = 0; i < n; i++) o[size_t(i)] = i; right = n / 2; crown = n % 2; if (n < 2) return; std::vector<double> L; for (auto* s : base->kids) L.push_back(load(s));
    auto cost = [&](const std::vector<int>& q, int a, bool cr) { double r = 0, l = 0, m = 0; for (int i = 0; i < n; i++) (i < a ? r : i == a && cr ? m : l) += L[size_t(q[size_t(i)])]; int inv = 0; for (int i = 0; i < n; i++) for (int j = i + 1; j < n; j++) inv += q[size_t(i)] > q[size_t(j)]; return (std::max(r, l) + .6 * m) + std::abs(r - l) * .6 + .35 * inv + .3 * q[0]; };
    auto best_for = [&](int a, bool cr, std::vector<int> q, double& bc) { bc = cost(q, a, cr); std::vector<int> b = q; if (n <= 6) { std::sort(q.begin(), q.end()); do { double c = cost(q, a, cr); if (c < bc - 1e-12) bc = c, b = q; } while (std::next_permutation(q.begin(), q.end())); return b; } for (bool go = true; go;) { go = false; for (int i = 0; i < n; i++) for (int j = i + 1; j < n; j++) { std::swap(b[size_t(i)], b[size_t(j)]); double c = cost(b, a, cr); if (c < bc - 1e-9) bc = c, go = true; else std::swap(b[size_t(i)], b[size_t(j)]); } } return b; };
    double c0 = cost(o, right, crown), c1; auto o1 = best_for(right, crown, o, c1); if (N > 200) { if (c0 > c1 * 1.25 && c0 > c1 + 4) o = o1, c0 = c1; } else if (n <= 6 || c0 > c1 * 1.15) o = o1, c0 = c1;
    for (int a = 0; a < n; a++) for (int cr = 1; cr >= 0; cr--) if (a != n / 2 || bool(cr) != bool(n % 2)) { double c; std::vector<int> id(static_cast<size_t>(n)); for (int i = 0; i < n; i++) id[size_t(i)] = i; auto q = best_for(a, cr, id, c); if (c * 1.2 + 3 < c0) o = q, right = a, crown = cr, c0 = c * 1.2 + 3; }
}
bool Planner::solve(Plan& q, uint64_t seed, int K_, const Size& s, const std::map<int, Try>* fixed) const {
    const int lead = s.SW + 3, yroot = base_row(s), n_ = nk(base), H2 = s.H[G2], reach = fr.reach; NpRandom rng(seed); auto& sons = base->kids; q.yroot = yroot; q.limbs.clear(); q.sons.clear(); q.S.assign(size_t(n_), {}); q.G.clear(); std::map<int, Try> EX;
    { int n = 0; for (auto* p : sons) n += std::max(1, nk(p)); int T = n * s.SW + s.TG * std::max(0, n_ - 1), x = CX + T / 2 + T % 2; for (int i : q.order) { int b = x; auto* p = sons[size_t(i)]; for (auto* g : p->kids) q.G[g] = {x - s.SW, x}, x -= s.SW; if (p->kids.empty()) x -= s.SW; q.S[size_t(i)] = {x, b}; x -= s.TG; } }
    using SG = std::pair<int, const Person*>; std::vector<SG> Rl, Ll, Tr, Tl; for (int i = 0; i < n_; i++) { int k = q.order[size_t(i)]; if (i < q.right) { if (sons[size_t(k)]->kids.empty()) Rl.push_back({k, nullptr}); for (auto* g : sons[size_t(k)]->kids) Rl.push_back({k, g}); } }
    int mid = q.crown ? q.order[size_t(q.right)] : -1; for (int i = n_ - 1; i >= q.right + (q.crown ? 1 : 0); i--) { int k = q.order[size_t(i)]; auto& v = sons[size_t(k)]->kids; if (v.empty()) Ll.push_back({k, nullptr}); for (size_t j = v.size(); j-- > 0;) Ll.push_back({k, v[j]}); }
    if (mid >= 0) { auto& v = sons[size_t(mid)]->kids; size_t h2 = (v.size() + 1) / 2; for (size_t j = 0; j < h2; j++) Tr.push_back({mid, v[j]}); for (size_t j = v.size(); j-- > h2;) Tl.push_back({mid, v[j]}); }
    Occ occ; int y[2] = {yroot - 3, yroot - 3}; double acc[2] = {0, 0}; const bool small = N <= 120, bigF = N > 200;
    auto son_patch = [&](int k, int sg, int yy) { auto* p = sons[size_t(k)]; auto& f = s.fit(p->name, G2); auto [a, b] = q.S[size_t(k)]; int c0 = sg > 0 ? a - 1 : sg < 0 ? b + 1 - f.L : (a + b) / 2 - f.L / 2; Plate z{p, G2, k, c0, 0, f.L, H2, f.dx, f.dy, f.k}; auto clash = [&] { for (int i = 0; i < H2; i++) { int e = s.inset(G2, H2, i); Bits m{}; set_range(m, c0 + e, c0 + f.L - e); if (hits(m, occ.at(yy + i))) return true; } return false; }; while (clash()) if (--yy < -OFFR / 2) break;
        z.r0 = yy; for (int i = 0; i < H2; i++) { int e = s.inset(G2, H2, i); for (int d = -s.CV; d <= s.CV; d++) set_range(occ.at(yy + i + d), c0 + e - s.CH, c0 + f.L - e + s.CH); } q.sons.push_back(z); return yy; };
    auto run = [&](const std::vector<SG>& lst, int sg, int cur0, double ar) {
        int cur = cur0, sd = sg > 0 ? 0 : 1; auto gap = [&] { acc[sd] += ar; int v = int(acc[sd]); acc[sd] -= v; return v; };
        for (auto& [sn, g] : lst) {
            if (sn != cur) { cur = sn; y[sd] = son_patch(sn, sg, y[sd] - H2 - (y[sd] < yroot - 3 ? 4 : 2) - gap()); } if (!g) continue;
            auto [a, b] = q.G[g]; int inner = sg > 0 ? a : b, n = nk(g), RT = sg > 0 ? reach - inner : inner - (NC - reach); bool flat = !grand(g), hard = !flat && (n > 6 || grand2(g)); std::vector<Try> cand; const Try* fx = nullptr; if (fixed) if (auto i = fixed->find(g->id); i != fixed->end()) fx = &i->second;
            if (fx) cand = {*fx};
            else if (flat && small) {                                  // small families: limbs of alternating reach
                int f0 = build(g, sn, sg, s, {{0}, {4}, {}}, lead).far, k_ = 0; for (auto& m : q.limbs) k_ += m.sg == sg; static const double fr_[6] = {.12, .82, .45, .95, .3, .7};
                for (int i = 0; i < std::max(6, K_ / 4); i++) { double v = clip(fr_[(k_ + (sg < 0)) % 6] * (n ? 1.0 : .75) + rng.normal(0, .12), 0, 1); int e = int(std::max(0, RT - f0) * v); Try t; t.ex = {e}; t.st = {int(clip(e / 9., 2, 16) + double(rng.integers(0, 5)))}; cand.push_back(t); }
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
                Try t = t0; Limb M = build(g, sn, sg, s, t, lead);
                if (M.far > RT && !fx) { int sum = 0; for (int e : t.ex) sum += e; if (n == 0 || M.far - RT > sum) continue; int over = M.far - RT; double k = double(sum - over) / std::max(1, sum); for (auto& e : t.ex) e = int(e * k); M = build(g, sn, sg, s, t, lead); if (M.far > RT) continue; }
                Shape P = outline(M, s, inner); int yb = lowest(occ, P, y[sd] - 2); if (yb == NONE) continue; int sky = INT_MAX; for (auto& p : M.pat) sky = std::min(sky, yb + p.r); double sc = yb * 1.0 + .35 * sky + .02 * M.far + rng.normal(0, 2.0); if (!have || sc > bs) have = true, bs = sc, bM = std::move(M), bt = t, byb = yb;
            }
            if (!have) return false; int yb = byb; if (!q.limbs.empty() && q.limbs.back().sg == sg && q.limbs.back().son == sn) yb -= gap(); yb = lowest(occ, outline(bM, s, inner), yb); if (yb == NONE) return false; bM.yb = yb; bM.inner = inner; EX[g->id] = bt; fill_occ(occ, inner, bM, s, yb); q.limbs.push_back(std::move(bM)); y[sd] = yb;
        }
        return true; };
    if (!run(Rl, 1, -1, q.air[0]) || !run(Ll, -1, -1, q.air[1])) return false; q.ends[0] = y[0]; q.ends[1] = y[1]; q.mid = -1;
    if (mid >= 0) { int z = son_patch(mid, 0, std::min(y[0], y[1]) - H2 - 5 - int(q.air[2])); y[0] = y[1] = z; q.mid = z; if (!run(Tr, 1, mid, q.air[2]) || !run(Tl, -1, mid, q.air[2])) return false; }
    q.tR = q.tL = 999; for (auto& m : q.limbs) for (auto& p : m.pat) (m.sg > 0 ? q.tR : q.tL) = std::min(m.sg > 0 ? q.tR : q.tL, m.yb + p.r); for (auto& p : q.sons) { int& v = p.cx() > CX * PW ? q.tR : q.tL; v = std::min(v, p.r0); if (p.kind == G2 && nk(p.p) == 0) continue; } q.top = std::min(q.tR, q.tL); q.ex = std::move(EX); return true;
}
bool Planner::rebuild(Plan& q) { sz.hoist = q.hoist; sz.set(q.z, strands, fr.root_rows, sz.latin); auto ex = q.ex; return solve(q, 0, 0, sz, &ex); }
/// Largest plates that fit, then the spare height is shared out between the limbs. The number of tries is fixed: the same family always gives the same cloth.
Plan Planner::search(const Progress& prog) {
    const int tries = N > 200 ? 48 : 40, K_ = N > 200 ? 40 : 30, TOP = fr.top; Plan proto; pick_order(proto.order, proto.right, proto.crown); double z0 = std::min(2.2, 1.04 * std::pow(300. / std::max(N, 1), .47)); if (sz.latin) z0 = std::min(2.2, z0 * .93); std::vector<double> zs; for (double z = std::nearbyint(z0 * 100) / 100; z > .40; z = std::nearbyint((z - (z > 1.3 ? .06 : z > 1.05 ? .03 : z > .7 ? .01 : .02)) * 100) / 100) zs.push_back(z);
    if (prog && !prog(0)) throw Cancelled(); std::atomic<bool> stop{false}; Plan best; bool have = false;
    auto attempt = [&](double z, bool hoist, int from, int to, Plan& out) {      // best of the seeds from…to: highest free top, then level ends, then the later seed
        Size s = sz; s.hoist = hoist; s.set(z, strands, fr.root_rows, sz.latin); for (auto& p : fam.all) for (int k : {p->kids.empty() ? Leaf : G4, p->gen == base->gen + 2 ? G3 : Leaf, p->gen == base->gen + 1 ? G2 : Leaf}) if (k != Leaf || p->kids.empty()) s.fit(p->name, k);   // measured once, read by all threads
        std::vector<Plan> res(static_cast<size_t>(to - from)); std::vector<char> ok(static_cast<size_t>(to - from), 0); std::atomic<int> nx{0}; std::mutex mx; std::string err; auto work = [&] { for (;;) { int i = nx++; if (i >= to - from || stop) return; try { Plan q = proto; q.z = z; q.hoist = hoist; ok[size_t(i)] = solve(q, uint64_t(from + i), K_, s, nullptr); res[size_t(i)] = std::move(q); } catch (const std::exception& e) { std::lock_guard<std::mutex> L(mx); err = e.what(); stop = true; } } };
        unsigned nt = std::min(3u, std::max(1u, std::thread::hardware_concurrency())); std::vector<std::thread> T; for (unsigned i = 1; i < nt; i++) T.emplace_back(work); work(); for (auto& t : T) t.join(); if (!err.empty()) throw std::runtime_error(err); int bi = -1; auto key = [&](int i) { auto& q = res[size_t(i)]; return std::array<int, 3>{q.top, -std::abs(q.ends[0] - q.ends[1]), i}; }; for (int i = 0; i < to - from; i++) if (ok[size_t(i)] && (bi < 0 || key(i) > key(bi))) bi = i; if (bi >= 0) out = std::move(res[size_t(bi)]); return bi >= 0; };
    auto better = [](const Plan& u, const Plan& v) { return std::array<int, 2>{u.top, -std::abs(u.ends[0] - u.ends[1])} >= std::array<int, 2>{v.top, -std::abs(v.ends[0] - v.ends[1])}; }; int steps = 0;
    for (bool hoist : {false, true}) for (size_t zi = 0; zi < zs.size() && !have; zi++) {            // tall twigs only when plates would otherwise have to shrink by more than a twentieth
        if (!hoist && zs[zi] < zs[0] * .94) break; if (prog && !prog(.88 * (1 - std::exp(-.18 * steps++)))) throw Cancelled(); Plan q, q2; int lack = INT_MAX;
        if (attempt(zs[zi], hoist, 0, 8, q)) { if (TOP - q.top < 60 && attempt(zs[zi], hoist, 8, tries, q2) && better(q2, q)) q = std::move(q2); lack = TOP - q.top; if (lack <= 0) { best = std::move(q); have = true; break; } }
        if (lack > 60) { double zt = zs[zi] * (1 - (lack == INT_MAX ? .08 : clip((lack - 40) / 1400., 0, .2))); while (zi + 2 < zs.size() && zs[zi + 1] > zt) zi++; }   // far from fitting: skip ahead
    }
    if (!have) throw std::runtime_error("the family does not fit on this sheet"); sz.hoist = best.hoist; sz.set(best.z, strands, fr.root_rows, sz.latin); auto ex = best.ex;
    auto S_ = [&](std::array<double, 3> a, Plan& o) { if (prog && !prog(.92)) throw Cancelled(); o = proto; o.z = best.z; o.hoist = best.hoist; for (int i = 0; i < 3; i++) o.air[i] = a[size_t(i)]; return solve(o, 0, 0, sz, &ex) && o.top >= TOP; }; std::array<double, 3> air{0, 0, 0}; { Plan q0; if (S_(air, q0)) best = q0; } double a = 0;
    while (a < 200) {
        a += .5; std::array<double, 3> t{a, a, a}; Plan v; if (!S_(t, v)) break;
        for (int i_ = 0; i_ < 80; i_++) { int w = std::abs(v.ends[0] - v.ends[1]); if (w <= 2) break; int i = v.ends[0] > v.ends[1] ? 0 : 1; auto t2 = t; t2[size_t(i)] += .5; Plan v2; if (!S_(t2, v2) || std::abs(v2.ends[0] - v2.ends[1]) >= w) break; t = t2; v = v2; }   // both sides reach the crown together
        air = t; best = v;
    }
    for (int i : {0, 1}) for (int k = 0; k < 60; k++) { auto t = air; t[size_t(i)] += .5; Plan v; if (!S_(t, v) || (best.mid >= 0 && v.mid < best.mid)) break; air = t; best = v; }   // and both halves of the crown end level
    if (prog && !prog(1)) throw Cancelled(); return best;
}
std::vector<Plate> Planner::plates(const Plan& q) const {
    std::vector<Plate> o = q.sons; for (auto& M : q.limbs) for (auto& p : M.pat) { auto& f = sz.fit(p.p->name, p.kind); o.push_back({p.p, p.kind, M.son, M.sg > 0 ? M.inner + p.x : M.inner - p.x - p.L, M.yb + p.r, p.L, p.H, f.dx, f.dy, f.k}); } return o;
}
}  // namespace ar::sadu
