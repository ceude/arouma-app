// The solved lineage turned into cloth: one palette index per yarn and pick, and who owns every cell (for the check).
#include "sadu.h"
#include <algorithm>
#include <climits>
#include <queue>
namespace ar::sadu {
const char* const PALH[NCOL] = {"#e8dcc4", "#8c1a1f", "#211b1a", "#98420f", "#2b4635", "#5f151d", "#a32a2b", "#ad5420", "#37302d", "#3d5c47", "#7b2430", "#c2521b", "#8c1a1f", "#7a3208", "#b08a5e", "#74141a", "#1a1514", "#213a2b", "#4c0f17", "#d9c9a8"};
namespace {
int md(int a, int b) { int r = a % b; return r < 0 ? r + b : r; }
// ---------------------------------------------------------------- warp stripes read off real pieces
using Rows = std::vector<std::string>;
template <class F> Rows rows(int n, F f) { Rows o; for (int r = 0; r < n; r++) { std::string s; for (int x = -9; x <= 9; x++) s += f(x, r) ? '#' : '.'; o.push_back(s); } return o; }
Rows operator+(Rows a, const Rows& b) { a.insert(a.end(), b.begin(), b.end()); return a; }
/// الشجرة panel: black on ivory, motifs in sequence along the warp (no animals).
const Rows& shajara() {
    static const Rows S = [] {
        auto a = [](int v) { return std::abs(v); }; auto b = [](int n) { return rows(n, [](int, int) { return false; }); }; auto line = [&] { return rows(1, [&](int x, int) { return a(x) <= 8; }); }; auto wide = [&] { return rows(1, [&](int x, int) { return a(x) <= 9; }); };
        auto comb = [&](bool up) { Rows R = wide() + rows(4, [&](int x, int r) { return a(md(x + 2, 4) - 2) <= (r < 1 ? 1 : 0) && a(x) <= 8 && r < 4; }); if (!up) std::reverse(R.begin(), R.end()); return R; };
        auto hour = [&] { return rows(19, [&](int x, int r) { int y = r - 9, p = a(x), q = a(y); return (q == 0 && p <= 9) || p == q || (p < q && md(x + y, 2) == 0) || (p == q + 4 && q > 0) || (p == q + 7 && q > 0); }); };
        auto loz = [&](int h, int w, int step = 4, bool dbl = false) { return rows(2 * h + 1, [&](int x, int r) { int y = r - h; double d = double(a(x)) / w + double(a(y)) / h; if (d > 1.001) return false; if (a(x) + a(y) == w) return true; if (dbl && d > 1 - 2.05 / w) return false; return md(x + y, step) == 0 || md(x - y, step) == 0; }); };
        auto twin = [&] { return rows(7, [&](int x, int r) { for (int c : {-5, 5}) if (a(x - c) + a(r - 3) == 3 || (x == c && r == 3)) return true; return false; }); }; auto small = [&] { return rows(11, [&](int x, int r) { return a(x) + a(r - 5) == 5 || (r == 5 && a(x) <= 5); }); };
        auto zig = [&] { return wide() + rows(4, [&](int x, int r) { return a(a(md(x + 20, 8) - 4) - (3 - r)) < 1; }) + wide(); }; auto ex = [&] { return rows(13, [&](int x, int r) { int d = a(a(x) - a(r - 6)); return d == 0 || d == 3; }); };
        Rows R; for (const Rows& m : {b(3), comb(false), b(2), hour(), b(2), comb(true), b(4), loz(8, 8), b(3), twin(), b(3), loz(7, 7, 2), b(3), line(), b(3), small(), b(3), line(), b(3), zig(), b(4), loz(9, 9, 4, true), b(3), comb(false), b(1), comb(true), b(4), ex(), b(4), twin(), b(3), hour(), b(3), line(), b(4), loz(8, 8), b(2), loz(8, 8), b(4), comb(false), b(3), small(), b(2), small(), b(3), zig(), b(4), loz(7, 7, 2), b(3), twin(), b(4)}) R = R + m;
        while (R.size() % 8) R = R + b(1); return R; }(); return S;
}
struct Stripe { char t; int w; uint8_t c1, c2; bool flip; };           // p plain, t horse teeth, u stepped triangles, s the panel
uint8_t stripe(const Stripe& s, int i, int k) { switch (s.t) { case 'p': return s.c1; case 't': return md(k, 2) == 0 ? BLACK : IVORY; case 'u': { int t = md(k, 8), d = s.w - 2 * std::abs(t - 4), j = s.flip ? s.w - 1 - i : i; return j < d ? s.c1 : s.c2; } default: { auto& S = shajara(); return S[size_t(md(k, int(S.size())))][size_t(i)] == '#' ? BLACK : IVORY; } } }
/// Side stripes from the selvedge inwards. Fewer names: wider weaving.
std::vector<Stripe> side(int level) {
    auto p = [](uint8_t c, int n) { return Stripe{'p', n, c, c, false}; }; const Stripe t{'t', 2, 0, 0, false}, s{'s', 19, 0, 0, false}; auto u = [](uint8_t a, uint8_t b, bool f = false) { return Stripe{'u', 8, a, b, f}; };
    std::vector<Stripe> a{p(BLACK, 11), t, p(BRE, 4), u(BLACK, BOR, true), p(BRE, 3), t, s, t, p(BRE, 3), u(BLACK, BOR)}; auto add = [&](std::initializer_list<Stripe> l) { a.insert(a.end(), l); };
    if (level == 0) add({p(BRE, 4), t, p(BLACK, 2)}); if (level == 1) add({p(BRE, 3), t, p(GREEN, 4), u(BLACK, IVORY), p(BLACK, 3), t, p(BRE, 3)}); if (level == 2) add({p(BRE, 3), t, p(GREEN, 4), t, s, t, p(GREEN, 4), t, p(BRE, 3), u(BLACK, BOR, true), p(BRE, 4), t, p(BLACK, 3)}); return a;
}
/// End bands from the edge inwards, one colour row per pick; i = column relative to the middle.
std::vector<std::function<uint8_t(int)>> ends(int level) {
    using F = std::function<uint8_t(int)>; std::vector<F> h; auto pl = [&](uint8_t c, int n) { for (int i = 0; i < n; i++) h.push_back([c](int) { return c; }); }; auto tooth = [&] { h.push_back([](int i) { return md(i >= 0 ? i / 2 : -((1 - i) / 2), 2) ? BLACK : IVORY; }); };
    auto tri = [&](bool up) { const int n = 6, per = 20; for (int r = 0; r < n; r++) h.push_back([=](int i) { return std::abs(md(i, per) - (per - 1) / 2.) <= (per / 2 - 1) * (1 - double(up ? r : n - 1 - r) / n) + .01 ? BLACK : BOR; }); };
    auto chain = [&](int H, int w, int per) { int m = (H - 1) / 2; for (int r = 0; r < H; r++) h.push_back([=](int i) { int j = md(i, per) - per / 2, b = std::abs(r - m), a = std::abs(j); double d = double(a) / w + double(b) / m; if (d <= 1.001) return (d > 1 - 1.7 / m || md(j + r - m, 4) == 0 || md(j - r + m, 4) == 0) ? BLACK : IVORY; int j2 = std::abs(md(i + per / 2, per) - per / 2); return j2 + b * 1.6 <= w * .55 && (j2 + b) % 2 == 0 && b < m - 1 ? BLACK : IVORY; }); };
    pl(BLACK, 10); tooth(); pl(BRE, 2); tri(true); pl(BRE, 2); tooth(); if (level == 0) pl(BLACK, 2); if (level == 1) { pl(IVORY, 1); chain(13, 9, 24); pl(IVORY, 1); tooth(); pl(BRE, 2); pl(BLACK, 2); } if (level == 2) { pl(IVORY, 2); chain(17, 12, 32); pl(IVORY, 2); tooth(); pl(BRE, 2); tri(false); pl(BRE, 2); tooth(); pl(BLACK, 2); } return h;
}
/// Start of the side pattern: both ends open on a whole motif and the two halves meet on plain ground.
int phase() {
    static const int P = [] { auto& S = shajara(); int n = int(S.size()), c = NR / 2 - 10; std::vector<char> bl; for (auto& r : S) bl.push_back(r.find('#') == std::string::npos); std::array<int, 3> best{INT_MAX, 0, 0}; for (int p = 0; p < n; p++) { if (!bl[size_t(p)]) continue; int a = 0; while (bl[size_t((p + a) % n)]) a++; int q = (p + c) % n, b = 0; while (b < n && bl[size_t(md(q - b, n))]) b++; best = std::min(best, {std::abs(a - 2) * 3 + std::abs(b - 2), p % 8 != 0, p}); } return best[2]; }(); return P;
}
/// One dress of four yarns per son: ground, plate, leaf, late leaf / plate ground. Neighbours on the trunk never share a colour.
std::vector<std::array<uint8_t, 4>> dress(int n, const std::vector<int>& order) {
    static const std::array<uint8_t, 4> R{RED, RED2, RED3, RED3}, O{ORANGE, ORANGE2, ORANGE3, ORANGE3}, B{BLACK, BLACK2, BLACK3, BLACK3}, G{GREEN, GREEN2, GREEN3, GREEN3}, M{MADDER, MADDER2, MADDER3, MADDER3};
    switch (n) { case 0: case 1: return {R}; case 2: return {R, G}; case 3: return {R, B, G}; case 4: return {R, O, B, G}; case 5: return {R, O, B, G, M}; default: break; }
    std::vector<std::array<uint8_t, 4>> o(static_cast<size_t>(n), R); const std::array<uint8_t, 4> C[5] = {R, O, B, G, M}; for (int i = 0; i < n; i++) o[size_t(order[size_t(i)])] = C[i % 5]; return o;
}
using Mask = std::vector<uint8_t>; constexpr int GW = Grid::w, GH = Grid::h;
/// Shrinks a shape by one cell all round, corners included.
void erode(Mask& m) { Mask t(m.size()); auto at = [&](const Mask& a, int r, int c) { return a[size_t(md(r, GH)) * GW + size_t(md(c, GW))]; }; for (int r = 0; r < GH; r++) for (int c = 0; c < GW; c++) t[size_t(r) * GW + size_t(c)] = at(m, r, c) & at(m, r - 1, c) & at(m, r + 1, c); for (int r = 0; r < GH; r++) for (int c = 0; c < GW; c++) m[size_t(r) * GW + size_t(c)] = at(t, r, c) & at(t, r, c - 1) & at(t, r, c + 1); }
/// Black and white pick edge round a band.
void edge(std::vector<uint8_t>& A, const Mask& m, const Mask& w) { Mask e = w; erode(e); for (int r = 1; r < GH; r++) for (int c = 0; c < GW; c++) { size_t i = size_t(r) * GW + size_t(c); if (!m[i] || e[i]) continue; bool up = !w[i - GW] || !w[size_t(std::min(r + 1, GH - 1)) * GW + size_t(c)]; A[i] = (up ? (c / 2) % 2 == 0 : r % 2 == 0) ? IVORY : BLACK; } }
struct Stamp { int h, w; std::vector<uint8_t> g; };                    // 255 = ground
/// Stepped lozenge, 2h+1 picks high; cols = colour of each ring from outside, -1 = ground. par: parity of its middle yarn, because neighbouring yarns sit half a pick apart.
Stamp loz(int h, const std::vector<int>& cols, int par) {
    int w = int(std::nearbyint(h * 1.6)); Stamp s{2 * h + 3, 2 * w + 1, {}}; s.g.assign(size_t(s.h * s.w), 255); for (int x = -w; x <= w; x++) { double sh = md(x + par, 2) == 0 ? .25 : -.25; for (int r = -h - 1; r <= h + 1; r++) { double d = h + .55 - (std::abs(x) / 1.6 + std::abs(r + sh)); if (d < 0) continue; int v = cols[std::min(cols.size() - 1, size_t(d))]; if (v >= 0) s.g[size_t((r + h + 1) * s.w + x + w)] = uint8_t(v); } } return s;
}
std::vector<std::pair<int, int>> solid(const Stamp& s) { std::vector<std::pair<int, int>> o; for (int r = 0; r < s.h; r++) { int a = -1, b = -1; for (int c = 0; c < s.w; c++) if (s.g[size_t(r * s.w + c)] != 255) { if (a < 0) a = c; b = c; } o.push_back({a, b}); } return o; }
}  // namespace
Frame frame_for(int n) {
    Frame f; f.level = n > 90 ? 0 : n > 45 ? 1 : 2; for (auto& s : side(f.level)) f.sbw += s.w; f.hbh = int(ends(f.level).size()); static const int rr[3] = {33, 37, 41}, rl[3] = {140, 160, 180}, yr[3] = {118, 116, 118}; f.root_rows = rr[f.level]; f.rootL = rl[f.level]; f.t_top = f.hbh + (f.level == 0 ? 8 : 9); f.top = f.t_top + f.t_h + 7; f.yroot = NR - f.hbh - yr[f.level]; f.reach = NC - f.sbw - (f.level == 0 ? 7 : 9); return f;
}
Grid weave_grid(const Planner& pl, const Plan& q, const Wishes& w, const std::vector<BoxC>& boxes) {
    Grid G; auto &A = G.A; auto& O = G.O; A.assign(size_t(GW) * GH, IVORY); O.assign(A.size(), 0); G.own.push_back({}); const Size& s = pl.sz; const Frame& fr = pl.fr; auto& sons = pl.base->kids; int n = int(sons.size()); G.dress = dress(n, q.order); auto& D = G.dress; const int SW = s.SW, S = s.STEM, TG = s.TG;
    auto own = [&](Own::T t, const Person* p = nullptr, int i = 0) { G.own.push_back({t, p, i}); return int32_t(G.own.size()) - 1; }; auto ix = [](int r, int c) { return size_t(r + BY) * GW + size_t(c + BX); }; auto ok = [](int r, int c) { return r >= -BY && r < NR + BY && c >= -BX && c < NC + BX; }; auto put = [&](int r, int a, int b, uint8_t v, int32_t o = -1) { for (int c = a; c < b; c++) if (ok(r, c)) { A[ix(r, c)] = v; if (o >= 0) O[ix(r, c)] = o; } };
    G.flat.assign(size_t(GW), 0); auto SD = side(fr.level); { int c = 0; for (auto& t : SD) for (int i = 0; i < t.w; i++, c++) if (t.t == 't') G.flat[size_t(BX + c)] = G.flat[size_t(BX + NC - 1 - c)] = 1; }
    auto f = own(Own::Frame);
    if (w.on("bands")) {
        int c = 0; for (auto& t : SD) for (int i = 0; i < t.w; i++, c++) for (int k = -BY; k < NR + BY; k++) A[ix(k, c)] = A[ix(k, NC - 1 - c)] = stripe(t, i, std::min(k, NR - 1 - k) - 10 + phase());
        auto H = ends(fr.level); for (int r = 0; r < fr.hbh; r++) for (int i = fr.sbw; i < NC - fr.sbw; i++) A[ix(r, i)] = A[ix(NR - 1 - r, i)] = H[size_t(r)](i - CX);
        for (int r = -BY; r < NR + BY; r++) for (int c2 = -BX; c2 < NC + BX; c2++) { if (r < 10 || r >= NR - 10 || c2 < 11 || c2 >= NC - 11) A[ix(r, c2)] = BLACK; if (r < fr.hbh || r >= NR - fr.hbh || c2 < fr.sbw || c2 >= NC - fr.sbw) O[ix(r, c2)] = f; }
    }
    // ---- trunk
    auto dep = [&](const Person* g) { for (auto& M : q.limbs) if (M.g == g) return M.yb; return q.yroot; }; auto son_plate = [&](const Person* p) { for (auto& z : q.sons) if (z.p == p) return z; return q.sons.at(0); }; const int baseH = pl.chain.size() > 1 ? s.chain_rows(pl.base) : s.H[Root], foot = q.yroot + baseH / 2; Mask m(A.size(), 0); auto clear = [&] { std::fill(m.begin(), m.end(), 0); }; auto mark = [&](int r0, int r1, int a, int b) { for (int r = r0; r < r1; r++) for (int c = a; c < b; c++) if (ok(r, c)) m[ix(r, c)] = 1; }; auto paint = [&](uint8_t v, int32_t o) { for (size_t i = 0; i < m.size(); i++) if (m[i]) A[i] = v, O[i] = o; };
    auto strand = [&](int c0, int r0, uint8_t v) { int h = SW - 2, p = 2 * std::max(4, h); for (int r = r0; r < foot; r++) { int t = md(r, p), x = int(std::nearbyint(h * (std::min(t, p - t) / (p / 2.)))); x -= md(h - x, 2); if (x > 0) put(r, c0 + (SW - x) / 2, c0 + (SW - x) / 2 + x, v); } };   // a toothed lighter line in every strand
    for (int i = 0; i < n; i++) {
        auto* p = sons[size_t(i)]; auto [a, b] = q.S[size_t(i)]; auto o = own(Own::Trunk, p); clear(); int r0 = 0; if (p->kids.empty()) { r0 = son_plate(p).r0 + son_plate(p).H / 2; mark(r0, foot, a, b); } for (auto* g : p->kids) { auto c = q.G.at(g); mark(dep(g), foot, c.a, c.b); } paint(D[size_t(i)][0], o); if (p->kids.empty()) strand(a, r0, D[size_t(i)][1]); for (auto* g : p->kids) strand(q.G.at(g).a, dep(g), D[size_t(i)][1]); edge(A, m, m);
    }
    for (int i = 0; i + 1 < n; i++) { int a = q.S[size_t(q.order[size_t(i)])].a, top = -9999; for (int d : {0, 1}) { auto* p = sons[size_t(q.order[size_t(i + d)])]; int t = p->kids.empty() ? son_plate(p).r0 + son_plate(p).H / 2 : foot; for (auto* g : p->kids) t = std::min(t, dep(g)); top = std::max(top, t); } auto gf = own(Own::Gap, nullptr, i); for (int r = top; r < foot; r++) put(r, a - TG, a, md(r, 2) ? BLACK : IVORY, gf); }   // teeth between neighbouring sons
    // ---- limbs
    for (auto& M : q.limbs) {
        auto o = own(Own::LimbT, M.g); auto C = band_cells(M); auto& d = D[size_t(M.son)]; auto col = [&](int u) { return M.sg > 0 ? M.inner + u : M.inner - 1 - u; }; auto left = [&](int x, int wd) { return M.sg > 0 ? M.inner + x : M.inner - x - wd; }; clear(); for (auto& [u, yt] : C) mark(M.yb + yt.first, M.yb + yt.first + yt.second, col(u), col(u) + 1); for (auto& t : M.twig) mark(M.yb + t.a, M.yb + t.b + 1, left(t.u, S), left(t.u, S) + S); paint(d[0], o);
        for (auto& [u, yt] : C) { auto [y, t] = yt; int h = t - 2, p = 4 * h, k = u % p, x = int(std::nearbyint(h * (std::min(k, p - k) / (p / 2.)))); for (int i = 0; i < x; i++) put(M.yb + y + t - 2 - i, col(u), col(u) + 1, d[1]); }
        { Mask mm = m; auto c = q.G.at(M.g); for (int r = M.yb; r < foot; r++) for (int i = c.a; i < c.b; i++) if (ok(r, i)) mm[ix(r, i)] = 1; edge(A, m, mm); }
        std::map<const Person*, int32_t> so; for (bool arm : {true, false}) for (auto& b : M.bar) if (b.arm == arm) {
            auto& os = so.try_emplace(b.p, 0).first->second; if (!os) os = own(Own::Stem, b.p); int x = left(b.x, b.w), r0 = M.yb + b.r, r1 = r0 + b.h;
            if (!arm) { int e = std::max(1, S / 4); for (int r = r0; r < r1; r++) put(r, x, x + S, d[0], os), put(r, x + e, x + S - e, md(r, 2) ? IVORY : BLACK); continue; }
            clear(); mark(r0, r1, x, x + b.w); paint(d[0], os); int h = b.h - 2, p = 4 * h; for (int u = 0; u < b.w; u++) { int k = u % p, v = int(std::nearbyint(h * (std::min(k, p - k) / (p / 2.)))); for (int i = 0; i < v; i++) put(r0 + b.h - 2 - i, x + u, x + u + 1, d[1]); } edge(A, m, m);
        }
    }
    // ---- plates
    G.P = pl.plates(q); { auto mk = [&](const Person* p, int k, int r0, int L, int H) { Plate z{p, k, 0, CX - L / 2, r0, L, H, 0, 0, 1}; G.P.push_back(z); }; int T = n ? q.S[size_t(q.order[0])].b - q.S[size_t(q.order.back())].a : 0, Lr = std::max(fr.rootL, (T + 28) / 2 * 2), r = q.yroot; for (size_t i = pl.chain.size(); i-- > 0;) { int H = i ? s.chain_rows(pl.chain[i]) : s.H[Root]; if (i) mk(pl.chain[i], Root, r, Lr - 8, H), r += H + 6; else mk(pl.chain[0], Root, r, std::max(Lr, fr.topL), H); } }
    if (pl.chain.size() > 1) { int T0 = q.S.empty() ? CX - 20 : q.S[size_t(q.order.back())].a, T1 = q.S.empty() ? CX + 20 : q.S[size_t(q.order[0])].b; for (size_t i = 1; i < pl.chain.size(); i++) { const Plate *u = nullptr, *v = nullptr; for (auto& z : G.P) { if (z.p == pl.chain[i]) u = &z; if (z.p == pl.chain[i - 1]) v = &z; } auto o = own(Own::Trunk, pl.chain[i]); clear(); mark(u->r0 + u->H / 2, v->r0 + v->H / 2, T0, T1); paint(MADDER, o); for (int c = T0 + 3; c + 3 < T1; c += 6) for (int r = u->r0; r < v->r0 + 4; r++) if (md(r, 4) < 2 && ok(r, c) && m[ix(r, c)]) put(r, c, c + 3, MADDER2); edge(A, m, m); } }
    for (auto& z : G.P) {
        auto o = own(Own::Patch, z.p); bool rt = z.kind == Root; auto& d = D[size_t(z.son)]; uint8_t base = rt ? BLACK : z.kind != Leaf ? d[2] : d[1]; if (z.p->late && w.on("late") && z.kind == Leaf) base = d[3]; std::vector<uint8_t> rim; int r = s.ring[z.kind]; if (z.kind == Leaf) rim.assign(size_t(r), d[0]); else if (rt) rim = {BLACK, BLACK, IVORY, BLACK, BRE}; else if (z.kind == G2) rim = r == 3 ? std::vector<uint8_t>{d[0], IVORY, d[0]} : std::vector<uint8_t>{d[0], d[0], IVORY, IVORY, d[0]}; else { rim.assign(size_t(r / 2), d[0]); rim.resize(size_t(r), IVORY); }
        // rings are shrunk one after the other inside a small window
        int hh = z.H + 2, ww = z.L + 2; Mask p(size_t(hh * ww), 0); for (int i = 0; i < z.H; i++) { int e = s.inset(z.kind, z.H, i); for (int c = e; c < z.L - e; c++) { p[size_t((i + 1) * ww + c + 1)] = 1; if (ok(z.r0 + i, z.c0 + c)) O[ix(z.r0 + i, z.c0 + c)] = o; } }
        auto lay = [&](uint8_t v) { for (int i = 1; i < hh - 1; i++) for (int c = 1; c < ww - 1; c++) if (p[size_t(i * ww + c)] && ok(z.r0 + i - 1, z.c0 + c - 1)) A[ix(z.r0 + i - 1, z.c0 + c - 1)] = v; }; for (uint8_t v : rim) { lay(v); Mask t = p; for (int i = 1; i < hh - 1; i++) for (int c = 0; c < ww; c++) t[size_t(i * ww + c)] = p[size_t(i * ww + c)] & p[size_t((i - 1) * ww + c)] & p[size_t((i + 1) * ww + c)]; for (int i = 0; i < hh; i++) for (int c = 1; c < ww - 1; c++) p[size_t(i * ww + c)] = t[size_t(i * ww + c)] & t[size_t(i * ww + c - 1)] & t[size_t(i * ww + c + 1)]; } lay(base);
    }
    if (!w.on("motifs")) return G;
    // ---- the empty cloth: small lozenges on a half drop, larger ones where there is room
    Mask busy(A.size()); for (size_t i = 0; i < busy.size(); i++) busy[i] = O[i] > 0; for (auto& b : boxes) for (int r = std::max(-BY, b.r0); r < std::min(NR + BY, b.r1); r++) for (int c = std::max(-BX, b.c0); c < std::min(NC + BX, b.c1); c++) busy[ix(r, c)] = 1; auto mo = own(Own::Motif);
    auto stamp = [&](const Stamp& g, int r, int c, int mr, int mc) { int r0 = r - g.h / 2 + BY, c0 = c - g.w / 2 + BX; if (r0 - mr < 0 || c0 - mc < 0 || r0 + g.h + mr > GH || c0 + g.w + mc > GW) return; auto sl = solid(g); for (int i = 0; i < g.h; i++) if (sl[size_t(i)].first >= 0) for (int d = -mr; d <= mr; d++) for (int x = sl[size_t(i)].first - mc; x <= sl[size_t(i)].second + mc; x++) if (busy[size_t(r0 + i + d) * GW + size_t(c0 + x)]) return;
        for (int i = 0; i < g.h; i++) for (int x = 0; x < g.w; x++) { size_t j = size_t(r0 + i) * GW + size_t(c0 + x); uint8_t v = g.g[size_t(i * g.w + x)]; if (v != 255) A[j] = v; if (sl[size_t(i)].first >= 0 && x >= sl[size_t(i)].first && x <= sl[size_t(i)].second) O[j] = mo, busy[j] = 1; } G.motifs++; };
    const int px = 22, py = 14; std::vector<std::pair<int, int>> pts; { int ri = 0; for (int r = fr.hbh + 6; r < NR - fr.hbh - 5; r += py / 2, ri++) for (int c = -45; c <= 45; c++) if (md(c + ri, 2) == 0) pts.push_back({r, CX + c * px / 2}); }
    std::vector<std::pair<int, int>> sizes = fr.level == 0 ? std::vector<std::pair<int, int>>{{10, 4}, {7, 3}, {5, 3}} : std::vector<std::pair<int, int>>{{17, 4}, {12, 4}, {8, 3}, {5, 3}}; auto P = pts; std::stable_sort(P.begin(), P.end(), [](auto& a, auto& b) { return a.first != b.first ? a.first < b.first : std::abs(a.second - CX) < std::abs(b.second - CX); });
    static const int ring[15] = {BLACK, -1, CAMEL, CAMEL, -1, BRE, BRE, -1, BLACK, BLACK, -1, BOR, BOR, -1, BLACK}; auto ringed = [&](int h, int par) { int k = h == 5 ? 4 : h == 4 ? 2 : h - 2; std::vector<int> c(ring, ring + std::min(k, 15)); c.push_back(BRE); return loz(h, c, par); };
    for (auto [h, mg] : sizes) for (auto [r, c] : P) { if (h >= 7 && md((r - fr.hbh - 6) / (py / 2), 2)) continue; stamp(ringed(h, md(c + BX, 2)), r, c, mg, int(mg * 1.6)); } for (auto [r, c] : pts) stamp(loz(2, {CAMEL, CAMEL, BRE}, md(c + BX, 2)), r, c, 2, 4); return G;
}
// ---------------------------------------------------------------- the check: reads the woven sheet itself, cell by cell, not the plan it came from
std::map<std::string, int> check_grid(const Planner& pl, const Plan& q, const Grid& G, const Family& f, std::vector<std::string>* notes) {
    std::map<std::string, int> bad{{"foreign", 0}, {"missing", 0}, {"touching", 0}, {"covered", 0}, {"broken", 0}, {"colour", 0}, {"outside", 0}, {"stump", 0}, {"order", 0}}; auto V = [&](const char* k, const std::string& t) { bad[k]++; if (notes) notes->push_back(std::string(k) + ": " + t); }; auto& O = G.O; auto& K = G.own; std::map<int, std::set<int>> T; auto join = [&](int a, int b) { if (a != b && a > 0 && b > 0) T[a].insert(b), T[b].insert(a); };
    for (int r = 0; r < GH; r++) for (int c = 0; c < GW; c++) { size_t i = size_t(r) * GW + size_t(c); if (r + 1 < GH) join(O[i], O[i + GW]); if (c + 1 < GW) join(O[i], O[i + 1]); }
    std::map<std::pair<int, const Person*>, int> key; for (size_t i = 1; i < K.size(); i++) if (K[i].p) key[{K[i].t, K[i].p}] = int(i); using PS = std::set<const Person*>; auto has = [&](Own::T t, const Person* p) { return key.count({t, p}) > 0; }; auto nb = [&](Own::T t, const Person* p, Own::T want) { PS o; auto k = key.find({t, p}); if (k != key.end()) for (int j : T[k->second]) if (K[size_t(j)].t == want) o.insert(K[size_t(j)].p); return o; };
    auto cmp = [&](const PS& got, const PS& want, const std::string& w) { for (auto* p : got) if (!want.count(p)) V("foreign", w + " touches " + p->name); for (auto* p : want) if (!got.count(p)) V("missing", w + " misses " + p->name); };
    std::map<const Person*, const Plate*> at; for (auto& z : G.P) if (!at.emplace(z.p, &z).second) V("missing", z.p->name + " twice"); for (auto& p : f.all) if (!at.count(p.get())) V("missing", p->name + " has no plate"); if (at.size() != f.size()) return bad;
    PS chain(pl.chain.begin(), pl.chain.end()); const Person* base = pl.base; std::map<const Person*, int> br; for (size_t i = 0; i < base->kids.size(); i++) for (auto* p : walk(base->kids[i])) br[p] = int(i);
    for (auto* c : chain) if (c != pl.root) cmp(nb(Own::Trunk, c, Own::Patch), {c->parent, c}, "stripe of " + c->name);
    for (auto* s : base->kids) { cmp(nb(Own::Trunk, s, Own::Patch), {base, s}, "stripe of " + s->name); cmp(nb(Own::Trunk, s, Own::LimbT), PS(s->kids.begin(), s->kids.end()), "stripe of " + s->name); for (auto* g : s->kids) { PS kids(g->kids.begin(), g->kids.end()); bool st = has(Own::Stem, g); PS want = st ? PS{} : kids; want.insert(g); cmp(nb(Own::LimbT, g, Own::Patch), want, "band of " + g->name); cmp(nb(Own::LimbT, g, Own::Trunk), {s}, "band of " + g->name); } }
    for (auto& up : f.all) { auto* p = up.get(); if (chain.count(p) || p->parent == base) continue; if (has(Own::Stem, p)) { PS want(p->kids.begin(), p->kids.end()); want.insert(p); cmp(nb(Own::Stem, p, Own::Patch), want, "stem of " + p->name); for (auto* x : nb(Own::Stem, p, Own::Stem)) if (x != p) V("foreign", "stem of " + p->name + " touches the stem of " + x->name); } else if (!p->kids.empty() && p->parent->parent != base) V("missing", p->name + " has no stem"); }
    // a band ends under a plate; brothers stand in the order of the list: along each side of the trunk, along a band and in one row beside a stem, from the right in Arabic, from the left in Latin letters
    for (auto& M : q.limbs) { const auto e = band_cells(M).back(); const int u = e.first, y = e.second.first, t = e.second.second; if (std::none_of(M.pat.begin(), M.pat.end(), [&](const Pat& p) { return p.x <= u && u < p.x + p.L && p.r <= y && y + t <= p.r + p.H; })) V("stump", "band of " + M.g->name); }
    { const int way = pl.sz.latin ? -1 : 1, n = int(q.order.size()); for (int i = 0; i + 1 < n; i++) if (i + 1 != q.right && i != q.right - 1 + q.crown && !(q.crown && i == q.right) && (q.order[size_t(i + 1)] - q.order[size_t(i)]) * way < 0) V("order", base->kids[size_t(q.order[size_t(i)])]->name + " and " + base->kids[size_t(q.order[size_t(i + 1)])]->name);
        for (auto& up : f.all) { const bool band = br.count(up.get()) && up->parent && up->parent->parent == base && !has(Own::Stem, up.get()); const auto& k = up->kids; if (chain.count(up.get())) continue; if (up->parent == base) { std::map<int, double> low[2]; for (size_t i = 0; i < k.size(); i++) if (at.count(k[i])) { for (auto& M : q.limbs) if (M.g == k[i]) low[M.sg > 0][int(i)] = M.yb; } for (int sd : {0, 1}) { double v = 0; bool any = false; for (auto& [i, y] : low[sd]) { if (any && (y - v) * (sd == (way > 0) ? 1 : -1) > 0) V("order", k[size_t(i)]->name + " on the trunk"); v = y; any = true; } } continue; }
            for (size_t i = 0; i + 1 < k.size(); i++) for (size_t j = i + 1; j < k.size(); j++) { auto *a = at.at(k[i]), *b = at.at(k[j]); if ((band || std::abs(a->cy() - b->cy()) < PH) && (a->cx() - b->cx()) * way < 0) V("order", k[i]->name + " and " + k[j]->name); } } }
    // plates against plates, bands against foreign plates
    std::vector<int> cnt(K.size(), 0); for (int32_t v : O) cnt[size_t(v)]++;
    for (auto& z : G.P) {
        int o = key[{Own::Patch, z.p}], want = 0; for (int i = 0; i < z.H; i++) want += z.L - 2 * pl.sz.inset(z.kind, z.H, i); if (cnt[size_t(o)] != want) V("covered", z.p->name); const Person* par = z.p->parent;
        for (int j : T[o]) { auto& k = K[size_t(j)]; if (k.t == Own::Patch) { if (k.p->id > z.p->id) V("touching", z.p->name + " and " + k.p->name); } else if ((k.t == Own::LimbT || k.t == Own::Stem) && k.p != z.p && k.p != par) V("foreign", z.p->name + " touches the band of " + k.p->name); else if (k.t == Own::Trunk && k.p != z.p && !(z.kind == Root && k.p->parent == z.p)) V("foreign", z.p->name + " touches the stripe of " + k.p->name); else if (k.t == Own::Motif || k.t == Own::Frame) V("touching", z.p->name + " touches the ornament"); else if (k.t == Own::Gap && z.kind != Root && z.kind != G2) V("touching", z.p->name + " touches the trunk"); }
        if (z.r0 < 0 || z.r0 + z.H > NR || z.c0 < 0 || z.c0 + z.L > NC) V("outside", z.p->name); if (z.kind != Root && br.count(z.p) && br[z.p] != z.son) V("colour", z.p->name);
        if (z.kind == Root) continue; Path nm = pl.sz.words(z.p, z.kind, z.k, z.cx() + z.dx, z.cy() + z.dy).all(); int rg = pl.sz.ring[z.kind], out = 0; Prof pr = profile(nm); std::vector<double> e(size_t(z.H), 0);
        for (int i = 0; i < z.H; i++) { double v = pl.sz.inset(z.kind, z.H, i); if (z.kind != Leaf) { for (int d = -rg; d <= rg; d++) v = std::max(v, i + d >= 0 && i + d < z.H ? double(pl.sz.inset(z.kind, z.H, i + d)) : 999.); v += rg; } e[size_t(i)] = v; }
        for (size_t j = 0; j < pr.y.size(); j++) { int i = int(std::floor(pr.y[j] / PH)) - z.r0; if (i < 0 || i >= z.H) { out++; continue; } if (pr.l[j] < (z.c0 + e[size_t(i)]) * PW - .11 || pr.r[j] > (z.c0 + z.L - e[size_t(i)]) * PW + .11) out++; } if (out) V("outside", "letters of " + z.p->name);
    }
    // one piece per band (a band may pass under its own man's plate)
    std::vector<uint8_t> seen(O.size(), 0); std::map<int, int> group; for (size_t i = 1; i < K.size(); i++) if (K[i].t == Own::LimbT || K[i].t == Own::Stem || K[i].t == Own::Trunk || K[i].t == Own::Patch) {
        int a = int(i), b = key[{Own::Patch, K[i].p}], n = 0; std::vector<size_t> tch; for (size_t j = 0; j < O.size(); j++) if ((O[j] == a || O[j] == b) && !seen[j]) { n++; std::vector<size_t> st{j}; seen[j] = 1; tch.push_back(j); while (!st.empty()) { size_t u = st.back(); st.pop_back(); int r = int(u / GW), c = int(u % GW); for (int dr = -1; dr <= 1; dr++) for (int dc = -1; dc <= 1; dc++) { int rr = r + dr, cc = c + dc; if (rr < 0 || cc < 0 || rr >= GH || cc >= GW) continue; size_t v = size_t(rr) * GW + size_t(cc); if (!seen[v] && (O[v] == a || O[v] == b)) seen[v] = 1, st.push_back(v), tch.push_back(v); } } } for (size_t v : tch) seen[v] = 0; if (n != 1) V("broken", "band of " + K[i].p->name + " is in " + std::to_string(n) + " pieces");
    }
    return bad;
}
}  // namespace ar::sadu
