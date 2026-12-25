// Boughs that carry no names. A small family leaves wide parts of the crown empty: there the tree gets real branches, so that its leaves do not hang on long straight twigs.
#include "tree_art.h"
#include "geom.h"
#include "rng.h"
#include <algorithm>
namespace ar {
namespace {
V2 nz(V2 v) { return v / (v.len() + 1e-9); }
double box_dist(const Person& p, V2 q) {   // from the edge of a name's plate or leaf, 0 inside
    double c = p.leaf() ? std::cos(p.ang) : 1, s = p.leaf() ? std::sin(p.ang) : 0, hw = p.leaf() ? p.L / 2 : p.w, hh = p.leaf() ? p.W / 2 : p.r; V2 d = q - p.pos(); return std::hypot(std::max(0., std::abs(d.x * c + d.y * s) - hw), std::max(0., std::abs(d.y * c - d.x * s) - hh));
}
struct Root { V2 at, dir; double r; const Person* plate; };   // where a bough may start: behind a plate, or on the side of a limb
struct Wood { V2 at; double r; };
}  // namespace
std::vector<Limb> spare_boughs(const std::vector<Person*>& A, const std::vector<Limb>& br, const Canopy& can, std::vector<std::unique_ptr<Person>>& air) {
    std::vector<Limb> out; std::vector<Root> from; std::vector<Wood> wood; std::vector<const Person*> names; for (auto* p : A) if (p->kind != Person::None) names.push_back(p);
    auto add_limb = [&](const Limb& b, bool own) {   // own: a bough of this kind, it may fork once more
        const size_t n = b.C.size(); for (size_t i = 0; i < n; i++) { wood.push_back({b.C[i], b.r[i]}); if (i + 1 < n) wood.push_back({(b.C[i] + b.C[i + 1]) / 2, b.r[i]}); }
        for (double t : own ? Vec{.38, .52, .66} : b.p->gen == 2 ? Vec{.42, .5, .58, .66, .77, .88} : Vec{.55, .66, .77, .88}) { size_t i = size_t(t * double(n - 1)); V2 p = b.C[i]; if (can.d(p.x, p.y) > -20) continue; bool hid = false; for (auto* q : names) if (box_dist(*q, p) < 9) hid = true; if (!hid) from.push_back({p, nz(b.C[i + 1] - b.C[i - 1]), b.r[i], nullptr}); }
        if (!own) from.push_back({b.C.back(), nz(b.C[n - 1] - b.C[n - 3]), b.r.back(), b.p});
    };
    for (auto& b : br) if (b.p->med()) add_limb(b, false);
    constexpr double STEP = 13, NEAR = 20, FAR = 75; struct Cell { V2 p; double d; }; std::vector<Cell> grid; Box q = bounds(can.P); for (double y = q.y0; y < q.y1; y += STEP) for (double x = q.x0; x < q.x1; x += STEP) { if (can.d(x, y) > -14) continue; double d = FAR; for (auto& w : wood) d = std::min(d, (w.at - V2{x, y}).len() - w.r); for (auto* p : names) d = std::min(d, box_dist(*p, {x, y})); grid.push_back({{x, y}, d}); }
    auto open = [](double d) { return std::max(0., d - NEAR); }; double total = 0; for (auto& g : grid) total += open(g.d); if (total < 60 * NEAR) return out;
    PyRandom rnd(int64_t(29)); const double least = std::max(total * .025, 220.);
    for (int turn = 0; turn < 16; turn++) {
        Limb best; double worth = least; for (const Root& o : from) for (int a = 0; a < 40; a++) {
            const V2 u = polar(2 * M_PI * (a + .5) / 40); const double k = u.dot(o.dir); if (u.y > .42 || (o.plate ? k < -.15 : k < .02 || k > .88)) continue;
            double reach = 0; for (double s = 30; s < 250; s += 8) { V2 e = o.at + u * s; if (can.d(e.x, e.y) > -26) break; reach = s; } if (reach < 58) continue;
            for (double f : {1., .82, .66, .5}) {
                const double L = reach * f; if (L < 52) break; V2 e = o.at + u * L, t0 = nz(o.dir * (o.plate ? .45 : .8) + u * .6), t1 = nz(u + V2{0, -.22}); Pts C; for (double t : linspace(0, 1, 24)) { double v = 1 - t; C.push_back(o.at * (v * v * v) + (o.at + t0 * (L * .36)) * (3 * v * v * t) + (e - t1 * (L * .34)) * (3 * v * t * t) + e * (t * t * t)); }
                bool ok = true; for (size_t i = 3; i < C.size() && ok; i++) { double run = (C[i] - o.at).len(); for (auto* p : names) if (p != o.plate && box_dist(*p, C[i]) < 7) { ok = false; break; } if (ok) for (auto& w : wood) if ((w.at - C[i]).len() - w.r < std::min(15., run * .34 - (o.plate ? 0 : o.r * .8))) { ok = false; break; } } if (!ok) continue;
                double gain = 0; for (auto& g : grid) { if (open(g.d) <= 0) continue; double d = g.d; for (size_t i = 4; i < C.size(); i += 2) d = std::min(d, (C[i] - g.p).len()); gain += open(g.d) - open(d); } if (gain <= worth) break;
                worth = gain; double r0 = std::min(o.r * .72, 2.1 + .034 * L); best = {}; best.C = C; best.r.clear(); for (double t : linspace(0, 1, 24)) best.r.push_back(r0 * std::pow(1 - t, .75) + .75); break;
            }
        }
        if (best.C.empty()) break; auto u = std::make_unique<Person>(); u->id = 1000 + int(air.size()); u->gen = 3; u->kind = Person::Med; u->w8 = 2; u->x = best.C.back().x; u->y = best.C.back().y; best.p = u.get(); air.push_back(std::move(u));
        const double L = line_len(best.C), ph = rnd.uniform(0, 6.28), am = L * rnd.uniform(.008, .016); Pts D = gradient(best.C); for (size_t i = 1; i < best.C.size(); i++) { double t = double(i) / double(best.C.size() - 1); V2 d = nz(D[i]); best.C[i] += V2{-d.y, d.x} * (am * std::sin(M_PI * t) * std::sin(t * 9 + ph)); } D = gradient(best.C); for (V2 d : D) { d = nz(d); best.N.push_back({-d.y, d.x}); }
        best.trunk.assign(best.C.size(), 0); best.across.assign(best.C.size(), 0); for (auto& g : grid) for (V2 c : best.C) g.d = std::min(g.d, (c - g.p).len()); add_limb(best, true); out.push_back(std::move(best));
    }
    return out;
}
}  // namespace ar
