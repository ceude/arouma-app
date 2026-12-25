// Boughs that carry no names. A small family leaves wide parts of the crown empty: there the tree gets real branches, so that its leaves do not hang on long straight twigs.
#include "tree_art.h"
#include "geom.h"
#include "rng.h"
#include <algorithm>
#include <queue>
namespace ar {
namespace {
V2 nz(V2 v) { return v / (v.len() + 1e-9); }
V2 turn(V2 v, double a) { const double c = std::cos(a), s = std::sin(a); return {v.x * c - v.y * s, v.x * s + v.y * c}; }
double box_dist(const Person& p, V2 q) {   // from the edge of a name's plate or leaf, 0 inside
    double c = p.leaf() ? std::cos(p.ang) : 1, s = p.leaf() ? std::sin(p.ang) : 0, hw = p.leaf() ? p.L / 2 : p.w, hh = p.leaf() ? p.W / 2 : p.r; V2 d = q - p.pos(); return std::hypot(std::max(0., std::abs(d.x * c + d.y * s) - hw), std::max(0., std::abs(d.y * c - d.x * s) - hh));
}
struct Root { V2 at, dir; double r; const Person* plate; int limb; double s; int depth; };   // where a bough may start: behind a plate, or on the side of a limb (s mm along it)
struct Knot { V2 at; double r; };
struct Fork { int limb; double s; int side; };
struct Way { int root, side; double L, rise; Pts C; };                                       // one possible bough, a point every STRIDE mm
constexpr double STRIDE = 6, CELL = 13, NEAR = 20, FAR = 75;
/// Clear air round everything that stands already, looked up instead of measured (exact up to REACH mm).
struct Air {
    static constexpr double RES = 3, REACH = 21; double x0, y0; int w, h; std::vector<float> d;
    explicit Air(const Box& b) : x0(b.x0), y0(b.y0), w(int(b.w() / RES) + 2), h(int(b.h() / RES) + 2), d(size_t(w) * size_t(h), float(REACH)) {}
    template <class F> void stamp(const Box& b, F&& dist) { for (int j = std::max(0, int((b.y0 - REACH - y0) / RES)); j < std::min(h, int((b.y1 + REACH - y0) / RES) + 2); j++) for (int i = std::max(0, int((b.x0 - REACH - x0) / RES)); i < std::min(w, int((b.x1 + REACH - x0) / RES) + 2); i++) { float& v = d[size_t(j) * size_t(w) + size_t(i)]; v = std::min(v, float(dist(V2{x0 + i * RES, y0 + j * RES}))); } }
    double at(V2 p) const { const double u = clip((p.x - x0) / RES, 0, w - 1.001), v = clip((p.y - y0) / RES, 0, h - 1.001); const int i = int(u), j = int(v); const double a = u - i, b = v - j; auto q = [&](int m, int n) { return double(d[size_t(n) * size_t(w) + size_t(m)]); }; return (q(i, j) * (1 - a) + q(i + 1, j) * a) * (1 - b) + (q(i, j + 1) * (1 - a) + q(i + 1, j + 1) * a) * b; }
};
}  // namespace
std::vector<Limb> spare_boughs(const std::vector<Person*>& A, const std::vector<Limb>& br, const Canopy& can, std::vector<std::unique_ptr<Person>>& air) {
    std::vector<Limb> out; std::vector<Root> from; std::vector<Knot> wood; std::vector<Fork> forks; std::vector<const Person*> names; for (auto* p : A) if (p->kind != Person::None) names.push_back(p); int limbs_ = 0;
    Air clear(bounds(can.P).grown(60)), text = clear; for (auto* p : names) { const double m = p->leaf() ? std::hypot(p->L, p->W) / 2 : 0; const V2 e = p->leaf() ? V2{m, m} : V2{p->w, p->r}; text.stamp({p->x - e.x, p->y - e.y, p->x + e.x, p->y + e.y}, [&](V2 q) { return box_dist(*p, q); }); }
    int sons = 0; for (auto& b : br) sons += b.p->gen == 2; const double below = sons == 1 ? 46 : -2;   // a single trunk may send its lowest boughs out a little below the crown
    auto add_limb = [&](const Limb& b, int depth) {   // depth 0: a limb of the family, 1: a bough of this kind, 2: a fork of one
        const size_t n = b.C.size(); const int id = limbs_++; for (size_t i = 0; i < n; i++) { const V2 c = b.C[i]; const double r = b.r[i]; clear.stamp({c.x - r, c.y - r, c.x + r, c.y + r}, [&](V2 q) { return (q - c).len() - r; }); if (i + 1 < n) { const V2 m = (c + b.C[i + 1]) / 2; clear.stamp({m.x - r, m.y - r, m.x + r, m.y + r}, [&](V2 q) { return (q - m).len() - r; }); } wood.push_back({b.C[i], b.r[i]}); if (i + 1 < n) wood.push_back({(b.C[i] + b.C[i + 1]) / 2, b.r[i]}); } if (depth > 2) return;
        const double L = line_len(b.C); double run = 0, next = depth ? L * .26 : 0; for (size_t i = 1; i + 1 < n; i++) { run += (b.C[i] - b.C[i - 1]).len(); if (run < next || (depth && run > L * .80)) continue; next = run + 8; V2 p = b.C[i]; if (can.d(p.x, p.y) > (depth ? -20 : below) || (b.trunk[i] > .3 && std::abs(b.across[i]) > .3)) continue; if (text.at(p) >= 5) from.push_back({p, nz(b.C[i + 1] - b.C[i - 1]), b.r[i], nullptr, id, run, depth}); }
        if (!depth) from.push_back({b.C.back(), nz(b.C[n - 1] - b.C[n - 3]), b.r.back(), b.p, id, L, 0});
    };
    for (auto& b : br) if (b.p->med()) add_limb(b, 0);
    struct Cell { V2 p; double d; }; std::vector<Cell> grid; Box q = bounds(can.P); for (double y = q.y0; y < q.y1; y += CELL) for (double x = q.x0; x < q.x1; x += CELL) { if (can.d(x, y) > -14) continue; double d = FAR; for (auto& w : wood) d = std::min(d, (w.at - V2{x, y}).len() - w.r); for (auto* p : names) d = std::min(d, box_dist(*p, {x, y})); grid.push_back({{x, y}, d}); }
    auto open = [](double d) { return std::max(0., d - NEAR); }; double total = 0; for (auto& g : grid) total += open(g.d); if (total < 40 * NEAR) return out;
    // ---- all ways a bough can grow from here: it leaves its limb in an acute fork, bends evenly and never back, and ends before it meets a name, other wood or the edge of the crown
    auto free_at = [&](const Root& o, V2 p, double run) {
        const double seen = run - o.r * 1.3, room = std::min(7., 2.5 + seen * .15); if (seen <= 0) return true;   // inside the limb nothing of it is seen yet
        if (text.at(p) < room + .5) for (auto* n : names) if (n != o.plate && box_dist(*n, p) < room) return false; return clear.at(p) >= std::min(17., seen * .34);
    };
    const double mid = br.empty() ? can.cx : br[0].C[0].x;
    auto gain_of = [&](const Pts& C) { double g = 0; Box b = bounds(C).grown(FAR); for (auto& c : grid) { if (c.d <= NEAR || c.p.x < b.x0 || c.p.x > b.x1 || c.p.y < b.y0 || c.p.y > b.y1) continue; double d = c.d * c.d; for (size_t i = 3; i < C.size(); i += 2) { V2 v = C[i] - c.p; d = std::min(d, v.dot(v)); } g += open(c.d) - open(std::sqrt(d)); } return std::floor(g * 8 + .5) / 8; };   // rounded: two ways that mirror each other tie on every machine
    std::vector<Way> ways; using Item = std::pair<double, std::pair<int, size_t>>; std::priority_queue<Item> heap; PyRandom rnd(int64_t(29)); int turn_ = 0; size_t fresh = 0;   // the gain of a way only falls while the crown fills: an old value is a bound, only the best few are counted again
    auto grow = [&] {
        for (; fresh < from.size(); fresh++) {
            const Root o = from[fresh]; static const Vec SIDE{.46, .66, .88}, PLATE{.0, .42, .84, 1.22}; const double lean = rnd.uniform(-.07, .07);
            for (int sg : {-1, 1}) for (double fork : o.plate ? PLATE : SIDE) for (double bend : {-.55, -.28, 0., .28, .55}) {   // radians per 100 mm, away from the limb or back along it
                if (o.plate && sg < 0 && fork == 0) continue; V2 h = turn(o.dir, sg * (fork + lean)), p = o.at; if (h.y > .62) continue; Pts C{p}; double run = 0, sum_ = 0, reach = 0;
                while (run < 260) { const double k = bend * sg * STRIDE / 100; if (std::abs(sum_ + k) < 1.0) h = turn(h, k), sum_ += k; p += h * STRIDE; run += STRIDE; if ((h.y > .50 && run > 45) || (std::abs(p.x - mid) > 50 && h.x * (p.x - mid < 0 ? -1 : 1) < -.72)) break; if ((can.d(p.x, p.y) > -24 && !(o.depth == 0 && run < 90 && can.d(o.at.x, o.at.y) > -24)) || !free_at(o, p, run)) break; C.push_back(p); reach = run; }
                for (double f : {1., .78, .6}) { const double L = reach * f; if (L < (o.depth ? 38 : 56) + (o.plate ? 0 : o.r * 1.2)) break; const V2 e = C[size_t(L / STRIDE)]; if (can.d(e.x, e.y) > -24) break; Way w{int(fresh), sg, L, 0, Pts(C.begin(), C.begin() + long(L / STRIDE) + 1)}; { const V2 d = w.C.back() - w.C.front(); w.rise = clip(-d.y / L, 0, .6) / .6 - .8 * std::max(0., -d.x * (o.at.x < mid ? -1 : 1) / L) * std::min(1., std::abs(o.at.x - mid) / 60); } const double g = gain_of(w.C); if (g < 80) break; ways.push_back(std::move(w)); heap.push({g, {-1, ways.size() - 1}}); }
            }
        }
    };
    auto worth = [&](const Way& w) {   // neighbours on one limb stand apart and on alternate sides; what rises is better than what lies level or leans back over the trunk
        const Root& o = from[size_t(w.root)]; double k = .72 + .28 * w.rise; if (o.plate) return k; for (auto& f : forks) if (f.limb == o.limb) { const double d = std::abs(f.s - o.s); if (d < 9) k *= .35; else if (f.side == w.side && d < 55) k *= .45 + .55 * d / 55; else if (d < 20) k *= .8; } return k;
    };
    grow(); const double least = std::max(total * .011, 110.); const int most = A.size() > 30 ? 14 : 24;
    while (int(out.size()) < most && !heap.empty()) {
        auto [v, key] = heap.top(); heap.pop(); if (v < least) break; const Way w = ways[key.second]; const Root o = from[size_t(w.root)];
        if (key.first != turn_) { bool ok = true; for (size_t i = 1; i < w.C.size() && ok; i++) ok = free_at(o, w.C[i], double(i) * STRIDE); if (ok) heap.push({std::min(v, std::floor(gain_of(w.C) * worth(w) * 8 + .5) / 8), {turn_, key.second}}); continue; }
        auto u = std::make_unique<Person>(); u->id = 1000 + int(air.size()); u->gen = 3; u->kind = Person::Med; u->w8 = 2; Limb b; b.p = u.get();
        b.C = resample(w.C, 26).first; const double L = line_len(b.C), ph = rnd.uniform(0, 6.28), am = L * rnd.uniform(.010, .020); Pts D = gradient(b.C); for (size_t i = 1; i < 26; i++) { double t = double(i) / 25; V2 d = nz(D[i]); b.C[i] += V2{-d.y, d.x} * (am * std::sin(M_PI * t) * std::sin(t * 9 + ph)); }
        const double r0 = std::min(o.r * (o.plate ? .72 : .64), 2.1 + .034 * L); for (double t : linspace(0, 1, 26)) b.r.push_back(r0 * std::pow(1 - t, .8) + .85); D = gradient(b.C); for (V2 d : D) { d = nz(d); b.N.push_back({-d.y, d.x}); }
        b.trunk.assign(26, 0); b.across.assign(26, 0); u->x = b.C.back().x; u->y = b.C.back().y; air.push_back(std::move(u)); for (auto& g : grid) for (V2 c : b.C) g.d = std::min(g.d, (c - g.p).len());
        if (!o.plate) forks.push_back({o.limb, o.s, w.side}); add_limb(b, o.depth + 1); out.push_back(std::move(b)); turn_++; grow();
    }
    return out;
}
}  // namespace ar
