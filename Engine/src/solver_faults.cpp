// Counts everything that would let a name be misread; the definitions are those of the reference engine (kin.misread, nasab.check, oak.measure).
#include "solver_model.h"
#include <mutex>
namespace ar::solver {
static Pts outline_of(double L, double W, int n) { return along(leaf_shape(L, W).whole, n); }
static Pts turned(const Pts& r, V2 at, double a) { double c = std::cos(a), s = std::sin(a); Pts o; o.reserve(r.size()); for (V2 p : r) o.push_back({at.x + p.x * c - p.y * s, at.y + p.x * s + p.y * c}); return o; }
static Pts oval(V2 at, double w, double h, int n) { Pts o; for (int i = 0; i < n; i++) { double a = 2 * M_PI * i / n; o.push_back({at.x + w * std::cos(a), at.y + h * std::sin(a)}); } return o; }
static double clip_area(Pts s, const Pts& c) {             // part of ring s inside the convex ring c (counter clockwise in the sheet's own sense)
    double sg = area(c) > 0 ? 1 : -1; for (size_t i = 0, n = c.size(); i < n && !s.empty(); i++) { V2 a = c[i], d = c[(i + 1) % n] - a; Pts o; for (size_t j = 0, m = s.size(); j < m; j++) { V2 p = s[j], q = s[(j + 1) % m]; double u = d.cross(p - a) * sg, v = d.cross(q - a) * sg; if (u >= 0) o.push_back(p); if ((u >= 0) != (v >= 0)) o.push_back(p + (q - p) * (u / (u - v))); } s.swap(o); }
    return s.size() < 3 ? 0 : std::abs(area(s));
}
static double ring_dist(const Pts& r, V2 p) { if (inside(r, p)) return 0; double m = 1e300; for (size_t i = 0, n = r.size(); i < n; i++) m = std::min(m, seg_dist(p, r[i], r[(i + 1) % n])); return m; }
static double run_inside(const Pts& ring, V2 a, V2 b) {     // length of the straight line a-b inside a ring
    V2 d = b - a; double L = d.len(); if (L < 1e-9) return 0; Vec t{0, 1}; for (size_t i = 0, n = ring.size(); i < n; i++) { V2 p = ring[i], e = ring[(i + 1) % n] - p; double k = d.cross(e); if (std::abs(k) < 1e-15) continue; double u = (p - a).cross(e) / k, v = (p - a).cross(d) / k; if (u > 0 && u < 1 && v >= 0 && v <= 1) t.push_back(u); }
    std::sort(t.begin(), t.end()); double s = 0; for (size_t i = 1; i < t.size(); i++) if (t[i] > t[i - 1] && inside(ring, a + d * ((t[i] + t[i - 1]) / 2))) s += t[i] - t[i - 1]; return s * L;
}
static double run_oval(const Pts& l, V2 c, double w, double h) {   // length of a polyline inside an ellipse
    double s = 0; for (size_t i = 1; i < l.size(); i++) { V2 a{(l[i - 1].x - c.x) / w, (l[i - 1].y - c.y) / h}, b{(l[i].x - c.x) / w, (l[i].y - c.y) / h}, d = b - a; double A = d.dot(d), B = a.dot(d), C = a.dot(a) - 1, D = B * B - A * C; if (A < 1e-18 || D <= 0) continue; D = std::sqrt(D); double u = std::max(0.0, (-B - D) / A), v = std::min(1.0, (-B + D) / A); if (v > u) s += (v - u) * (l[i] - l[i - 1]).len(); } return s;
}
Faults faults(const Family& f, const std::vector<Limb>& br, const Fonts& fn) {
    Faults F; const Person* R = f.root(); std::vector<Person*> all, med, leaf; for (auto& u : f.all) { Person* p = u.get(); if (p == R) continue; all.push_back(p); (p->leaf() ? leaf : med).push_back(p); } auto blame = [&](char k, const Person* p, const Person* q) { F.list.push_back({k, p->id, q ? q->id : -1}); };
    std::map<std::pair<double, double>, std::pair<Pts, Pts>> LS; auto leaf_ring = [&](const Person* p) -> const std::pair<Pts, Pts>& { auto k = std::make_pair(std::round(p->L * 100) / 100, std::round(p->W * 100) / 100); auto i = LS.find(k); if (i != LS.end()) return i->second; auto& e = LS[k]; e.first = outline_of(k.first, k.second, 48); Region g = Region::from(outline_of(k.first, k.second, 40)).buffer(-.4); e.second = g.empty() ? e.first : g.largest().r[0]; return e; };
    // ---- overlap, touched
    struct S { Pts g, t; Box b; }; std::vector<S> sh(all.size()); std::vector<Box> bx;
    for (size_t i = 0; i < all.size(); i++) { Person* p = all[i]; S& s = sh[i]; if (p->leaf()) { s.g = turned(leaf_ring(p).first, p->pos(), p->ang); SkRect b = ink(p->name, fn.name); double w = b.width() * p->em / 2, h = b.height() * p->em / 2; s.t = turned({{-w, -h}, {w, -h}, {w, h}, {-w, h}}, p->pos(), p->ang); } else { s.g = oval(p->pos(), p->w, p->r, 64); s.t = oval(p->pos(), p->w * .8, p->r * .55, 64); } s.b = bounds(s.g); bx.push_back(s.b); }
    BoxIndex ix(bx); for (size_t i = 0; i < all.size(); i++) for (int j : ix.query(sh[i].b)) { if (j == int(i)) continue; const S &a = sh[i], &b = sh[size_t(j)]; if (j > int(i)) { double ar = all[size_t(j)]->med() ? clip_area(a.g, b.g) : all[i]->med() ? clip_area(b.g, a.g) : bounds(a.g).hits(bounds(b.g)) && clip_area(a.g, Region{.r = {b.g}}.hull()) > .5 ? (Region{.r = {a.g}} & Region{.r = {b.g}}).area() : 0; if (ar > .5) F.overlap++, blame('o', all[i], all[size_t(j)]); } if (clip_area(b.g, a.t) > .6) F.touched++, blame('t', all[i], all[size_t(j)]); }
    // ---- limb under a foreign plate, crossing limbs
    struct Ln { const Limb* l; Pts C; Box b; }; std::vector<Ln> B;
    for (auto& l : br) if (l.p->med()) { Box q = bounds(l.C); for (auto* p : med) if (p != l.p && p != l.p->parent && q.hits({p->x - p->w, p->y - p->r, p->x + p->w, p->y + p->r}) && run_oval(l.C, p->pos(), p->w * .95, p->r * .95) > 2) F.under++, blame('u', p, l.p); Ln e{&l, l.C, {}}; if (l.p->gen == 2) { Pts u; for (V2 c : l.C) if (c.y < R->y - 25) u.push_back(c); if (u.size() > 2) e.C = u; } e.b = bounds(e.C); B.push_back(std::move(e)); }
    for (size_t i = 0; i < B.size(); i++) for (size_t j = i + 1; j < B.size(); j++) { Person *k = B[i].l->p, *q = B[j].l->p; if (k->parent == q || q->parent == k || k->parent == q->parent || !B[i].b.hits(B[j].b)) continue; if (lines_cross(B[i].C, B[j].C)) F.cross++, blame('x', k, q); }
    // ---- a leaf that seems to belong to somebody else
    std::vector<Pts> E; std::map<const Person*, int> mi; for (auto* p : med) { mi[p] = int(E.size()); E.push_back(oval(p->pos(), p->w, p->r, 80)); } std::vector<Pts> LR; std::vector<Box> bb; std::vector<const Person*> own; for (auto* p : leaf) { LR.push_back(turned(leaf_ring(p).second, p->pos(), p->ang)); bb.push_back(bounds(LR.back())); own.push_back(p); } for (auto* p : med) { LR.push_back(E[size_t(mi[p])]); bb.push_back(bounds(LR.back())); own.push_back(p); } BoxIndex il(bb);
    auto other = [&](V2 q, const Person* not_) { double best = 1e300; for (auto* m : med) if (m != not_ && (m->pos() - q).len() - std::max(m->w, m->r) < best) best = std::min(best, ring_dist(E[size_t(mi[m])], q)); return best; };
    std::map<const Person*, bool> crowd; for (auto* p : med) { double w = 0, a = 0, L = 0; for (auto* k : p->kids) if (k->leaf()) w = k->W, L = std::max(L, k->L), a++; else a += .8; double u = p->w + L * .5, v = p->r + L * .5; crowd[p] = (a + 1) * w > M_PI * (3 * (u + v) - std::sqrt((3 * u + v) * (u + 3 * v))); }   // so many children that one ring of leaves cannot hold them
    for (auto* p : leaf) {
        const Person* d = p->parent; V2 b = p->pos() - polar(p->ang, p->L * .47); const Pts& me = E[size_t(mi[d])]; double d0 = ring_dist(me, b), d1 = other(b, d), ln = (b - d->pos()).len(); ln -= run_inside(me, d->pos(), b); double hid = 0;
        if (ln > 1) { V2 u = d->pos(), v = b; { V2 w = b - u; double k = 1 / std::sqrt((w.x / d->w) * (w.x / d->w) + (w.y / d->r) * (w.y / d->r)); u = u + w * std::min(1.0, k); } Box q; q.add(u); q.add(v); for (int i : il.query(q)) if (own[size_t(i)] != p && own[size_t(i)] != d) hid += run_inside(LR[size_t(i)], u, v); }
        bool bad = (d1 < 3.2 && d0 > d1 + .6) || (d0 > 9 && hid > .55 * ln && d1 < d0); if (!bad && d0 > 4 && hid > .35 * ln) bad = other(p->pos() + polar(p->ang, p->L * .5), d) < 2.2;
        if (bad) F.misread++, blame('m', p, nullptr); else if (d0 > p->W * (crowd[d] ? 1.85 : .77)) F.stray++, blame('s', p, nullptr); F.far = std::max(F.far, d0);
    }
    return F;
}
}  // namespace ar::solver
