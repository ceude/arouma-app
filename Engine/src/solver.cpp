// Places a family in the crown of a tree: sizes, first guess, growth, settling, and a choice between several attempts.
#include "solver_model.h"
namespace ar {
using namespace solver;
std::map<std::string, int> tree_faults(Family& f, const TreePlan& t, const Fonts& fn) { auto q = faults(f, t.br, fn, t.room); return {{"misread", q.misread}, {"cross", q.cross}, {"under", q.under}, {"overlap", q.overlap}, {"touched", q.touched}, {"near", q.near}, {"hidden", q.hidden}, {"outside", q.outside}, {"order", q.order}}; }
namespace {
Box names_box(const Model& m) { Box q; for (size_t i = 0; i < m.b.size(); i++) { const Body& b = m.b[i]; double s = 0, c = 1; if (b.leaf) sincos(m.ang[i], s, c); for (V2 v : b.h.v) q.add(m.pos[i] + V2{v.x * c - v.y * s, v.x * s + v.y * c}); } return q; }
struct Best { double v = 1e18; Pts pos; Vec ang; Faults f; void keep(const Model& m) { pos = m.pos; ang = m.ang; } void give(Model& m) const { m.pos = pos; m.ang = ang; m.relimb(); } };
/// Rounds of settling until nothing is wrong. Returns the faults that are left. grown: a finished sheet whose letters have been made a little larger, nobody changes his place without need.
Faults finish(Model& m, const Family& f, const Fonts& fn, uint64_t seed, int rounds, bool grown, const std::function<void(double)>& tick) {
    NpRandom rnd(seed + 1000); Best b; int stuck = 0; const double air = m.air, leaf_air = m.leaf_air, bough = m.bough;
    for (int r = 0; r < rounds; r++) {
        tick(.6 + .4 * r / rounds); const bool few = r && b.f.sum() <= 8;
        if (few) { b.give(m); if (stuck % 3 == 2) regroup(m, &rnd, .6 * stuck); else mend(m, b.f, rnd, .9 * stuck); } else if (r != 1 && !(grown && !r)) regroup(m, r ? &rnd : nullptr, r ? .5 * r : 0);
        Settle S; S.mixed = r < 3; { const double k = r < 4 ? 1 : std::pow(.8, r - 3); m.air = std::max(1.8, air * k); m.leaf_air = std::max(2.0, leaf_air * k); m.bough = std::max(4.5, bough * k); }   /* where it is tight, air and mixed order give way before anything touches */ settle(m, S); uncross(m, 3); Faults F = faults(f, m.br, fn, m.s->room, air, leaf_air); double v = F.cost(); stuck++; if (v < b.v) b.v = v, b.f = F, b.keep(m), stuck = 0; if ((!F.sum() && (!F.order || r > 2)) || (stuck > 3 && !b.f.five())) break;
    }
    m.air = air; m.leaf_air = leaf_air; m.bough = bough; b.give(m); return b.f;
}
Faults attempt(Model& m, const Family& f, const Fonts& fn, uint64_t seed, int iters, int rounds, const std::function<void(double)>& tick) { sow(m, seed); grow(m, seed, iters, [&](double t) { tick(t * .6); }); return finish(m, f, fn, seed, rounds, false, tick); }
}  // namespace
TreePlan place_tree(Family& f, const TreeSpec& s, const Fonts& fn, int seed, const Progress& p) {
    Person* R = f.root(); if (!R) throw std::runtime_error("the family is empty"); double shown = 0; auto say = [&](double t) { shown = std::max(shown, clip(t, 0, 1)); if (p && !p(shown)) throw Cancelled(); }; say(0);
    TreePlan out; out.trunk = s.trunk; out.sc = s.sc; out.room = s.room; const Canopy room(s.room); const bool latin = fn.name == fonts(true).name; if (R->kids.empty()) { R->x = s.hub.x; R->y = s.hub.y; out.can = Canopy(s.crown); return out; }
    // letters: the crown is about two thirds full; small families get bigger letters up to a limit
    Sizer Z(f, fn); Z.room = (s.fan0 + s.fan1) / 2 * rad(s.arc1 - s.arc0); double all = std::abs(area(s.crown)), tgt = f.size() <= 60 ? .58 : latin ? .63 : .66, cap = 1.9 * s.sc, sc = s.sc; const size_t n = f.size(); auto fill = [&] { double c = 0; for (auto* k : R->kids) c += Z.content(k); return c / all; };
    for (int i = 0; i < 5; i++) { Z.apply(sc); sc = std::min(cap, sc * std::sqrt(tgt / fill())); }
    const int seeds = seed ? 1 : n <= 60 ? 12 : n <= 350 ? 8 : 5, enough = n <= 60 ? 4 : n <= 350 ? 4 : 3, iters = 1600; int extra = n <= 350 ? 2 : 0, tries = n <= 60 ? 40 : n <= 350 ? 9 : 7; Best best; Model win; bool have = false; double first = 0; auto fair = [&](const Faults& q) { return q.five() == q.near && q.near <= int(n / 100); };   // a leaf or two that come close to a foreign plate are no reason for smaller letters in a big family
    auto model = [&](double z_sc, double fl, double z) {
        V2 o{s.hub.x, s.hub.y - 40}; Pts P; for (V2 q : s.crown) P.push_back(o + (q - o) * z); const bool few = n <= 45; Model m; m.can = Canopy(P); m.trunk = s.trunk; m.trunk.r *= n > 150 ? 1 : n > 45 ? .92 : n > 12 ? .84 : .74; m.trunk.step = .66; m.sc = z_sc; m.fan0 = s.fan0 * z * (few ? .92 : 1); m.fan1 = s.fan1 * z; m.fan2 = s.fan2 * z + (few ? 14 : 0);
        m.room = room; const double k = clip((.57 - fl) / .14, 0, 1) * clip(z_sc / 1.4, 0, 1); m.air = 2 + 7.5 * k * clip(z_sc / 1.4, 0, 1); m.leaf_air = 2 + 3.5 * k; m.bough = 4.8 + 3.2 * k; m.init(f, s, Z, latin); return m;   // names that fill less than half of the crown keep a finger of air between them, small letters less
    };
    for (int step = 0; step < 9; step++) {                    // too crowded for a clean sheet: a little smaller, then again
        sc = snap(sc); if (!step) first = sc; Z.apply(sc); const double fl = fill(), z = fl < .36 ? clip(std::sqrt(fl / .36), .95, 1) : 1; Model m = model(sc, fl, z);
        auto part = [&](double t) { say(step ? .9 + .02 * step : t * .9); };
        if (n <= 90) { Box C = bounds(m.can.P); double top = m.hub.y - C.y0; for (int k = 0; k < 4; k++) { sow(m, 1); grow(m, 1, 700, [&](double) { say(.02); }); Box q = names_box(m); double up = q.mid().y - C.mid().y - C.h() * .02; if (up < 12) break; m.fan1 = std::min(m.fan1 + up * .9, top * .86); } }   // a small family stands in the middle of the crown, not at its foot
        int clean = 0, least = 1 << 20; 
        for (int k = 0; k < seeds && clean < enough; k++) {
            if (tries-- <= 0 && have && fair(best.f)) break;            // good enough; the last leaf is not worth another minute
            if (!clean && ((k == (n <= 350 ? 4 : 2) && (least > 2 || n <= 60)) || (k == 2 && least > 5))) break;   // no use going on at this size
            Faults F = attempt(m, f, fn, uint64_t(seed ? seed + step * 100 : k + 1 + step * 100), iters, clean ? 5 : 10, [&](double t) { part((k + t) / seeds); }); double v = F.cost() * 100 + beauty(m) + 1000 * (first / sc - 1); least = std::min(least, F.five() + std::max(0, F.stray - 2)); clean += !F.sum(); const bool same = !F.sum() && have && std::abs(v - best.v) < 1;
            if (v < best.v) best.v = v, best.f = F, best.keep(m), win = m, have = true;
            if (same && k > 1) break;                          // the same good place found twice: there is no better one
        }
        if (!best.f.sum() || (fair(best.f) && (tries <= 0 || (best.f.stray < 3 && extra-- <= 0)))) break;
        sc *= least > 6 ? .90 : least > 0 ? .94 : .97;    // only a leaf or two away from their father: one more try with letters a little smaller
    }
    if (!have) throw std::runtime_error("no place found for this family");
    // room is left once everybody has found his place: the letters grow again as long as the sheet stays clean
    double more = 1.035; for (int k = 0; k < 9 && more > 1.01 && win.sc < first * .995 && fair(best.f); k++) { say(.97); const double q = snap(std::min(first, win.sc * more)); Z.apply(q); Model m = model(q, fill(), 1); m.can = win.can; best.give(m); Faults F = finish(m, f, fn, uint64_t(500 + k), 4, true, [&](double) { say(.97); }); if (F.five() > best.f.five() || !fair(F) || F.stray > std::max(best.f.stray, int(n / 100)) || F.order > best.f.order + int(n / 60)) { more = 1 + (more - 1) * .6; continue; } best.f = F; best.keep(m); win = m; }
    Z.apply(win.sc); best.give(win); out.sc = win.sc; out.trunk = win.trunk; out.can = win.can; out.br = limbs(R, win.base, win.trunk); say(1); return out;
}
namespace solver {
double beauty(const Model& m) {
    // empty places inside the crown, long stalks, limbs that bend back, weight on one side
    Vec X, Y, Q; auto disc = [&](V2 p, double r) { X.push_back(p.x); Y.push_back(p.y); Q.push_back(r); }; double stalk = 0, bend = 0; int nl = 0; V2 mass; double wt = 0;
    for (size_t i = 0; i < m.b.size(); i++) { const Body& b = m.b[i]; double a = b.leaf ? b.L * b.W * .8 : 4 * b.w * b.r * .85; mass += m.pos[i] * a; wt += a; if (b.leaf) { double s, c; sincos(m.ang[i], s, c); for (double k : {-.55, 0.0, .55}) disc(m.pos[i] + V2{c, s} * (k * b.L / 2), b.W * (k == 0 ? .5 : .36)); double d = std::max(0.0, m.plate(b.par, m.stalk(int(i))) - 2.5); stalk += std::min(d, 40.0); nl++; } else for (double k : {-1.0, 0.0, 1.0}) disc(m.pos[i] + V2{k * (b.w - b.r), 0}, b.r); }
    for (auto& l : m.br) { double L = line_len(l.C), s = len(l.C.back() - l.C.front()), turn = 0; for (size_t i = 2; i < l.C.size(); i++) { V2 a = l.C[i - 1] - l.C[i - 2], b = l.C[i] - l.C[i - 1]; turn += std::abs(atan2_(a.cross(b), a.dot(b))); } if (l.p->gen > 2) bend += std::max(0.0, turn - .9) * std::sqrt(l.r[l.r.size() / 2]) + std::max(0.0, L / (s + 1) - 1.08) * 6; for (size_t i = 0; i < l.C.size(); i += 3) disc(l.C[i], l.r[i]); }
    Cells g; g.build(X.data(), Y.data(), int(X.size()), 12); double rm = 0; for (double r : Q) rm = std::max(rm, r); Box q = bounds(m.can.P); double hole = 0, big = 0, n = 0, lim = 9 * std::sqrt(std::max(.5, m.sc)); for (double y = q.y0; y < q.y1; y += 7) for (double x = q.x0; x < q.x1; x += 7) { double e = -m.can.d(x, y); if (e < 4) continue; double d = 1e9; for (double R = 24; R < 400; R *= 2) { g.around(x, y, R + rm, [&](int i) { d = std::min(d, len(X[size_t(i)] - x, Y[size_t(i)] - y) - Q[size_t(i)]); }); if (d <= R) break; } d = std::min(d, e + 6); n++; hole += std::max(0.0, d - lim) * std::max(0.0, d - lim); big = std::max(big, d); }
    mass = mass / wt; double side = std::abs(mass.x - m.hub.x) / m.can.rx; double v = std::sqrt(hole / std::max(1.0, n)) * 1.0 + big * .06 + (nl ? stalk / nl * .8 : 0) + bend / double(m.b.size()) * 6 + side * 6; return v;
}
}
}  // namespace ar
