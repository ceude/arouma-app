// Sizes, outlines and bookkeeping of the placement solver.
#include "solver_model.h"
namespace ar::solver {
// ---- sine and arc tangent from additions and multiplications only
void sincos(double a, double& s, double& c) {
    double k = std::floor(a * .63661977236758134308 + .5), r = (a - k * 1.57079632673412561417) - k * 6.07710050650619224932e-11, z = r * r; int q = int(int64_t(k) & 3);
    double S = r * (1 + z * (-1.0 / 6 + z * (1.0 / 120 + z * (-1.0 / 5040 + z * (1.0 / 362880 + z * (-1.0 / 39916800 + z * (1.0 / 6227020800.0)))))));
    double C = 1 + z * (-.5 + z * (1.0 / 24 + z * (-1.0 / 720 + z * (1.0 / 40320 + z * (-1.0 / 3628800 + z * (1.0 / 479001600.0 + z * (-1.0 / 87178291200.0)))))));
    s = q == 0 ? S : q == 1 ? C : q == 2 ? -S : -C; c = q == 0 ? C : q == 1 ? -S : q == 2 ? -C : S;
}
double atan2_(double y, double x) {
    double ay = std::abs(y), ax = std::abs(x); if (ax == 0 && ay == 0) return 0; bool sw = ay > ax; double t = sw ? ax / ay : ay / ax, add = 0; if (t > .2679491924311227) { t = (t * 1.7320508075688772 - 1) / (t + 1.7320508075688772); add = M_PI / 6; }
    double z = t * t, p = 0; for (int k = 21; k >= 1; k -= 2) p = 1.0 / k - z * p; double r = add + t * p; if (sw) r = M_PI / 2 - r; if (x < 0) r = M_PI - r; return y < 0 ? -r : r;
}
double fold(double a) { return a - 2 * M_PI * std::floor((a + M_PI) / (2 * M_PI)); }
double lean(double t, double am) { t = fold(t); double b = std::abs(t) <= M_PI / 2 ? 0 : M_PI; return b + clip(fold(t - b), -am, am); }
// ---- outlines
static Pts hull_of(Pts p) {
    std::sort(p.begin(), p.end(), [](V2 a, V2 b) { return a.x < b.x || (a.x == b.x && a.y < b.y); }); Pts h(p.size() * 2); size_t k = 0;
    for (size_t i = 0; i < p.size(); i++) { while (k >= 2 && (h[k - 1] - h[k - 2]).cross(p[i] - h[k - 2]) <= 1e-9) k--; h[k++] = p[i]; } for (size_t i = p.size() - 1, t = k + 1; i-- > 0;) { while (k >= t && (h[k - 1] - h[k - 2]).cross(p[i] - h[k - 2]) <= 1e-9) k--; h[k++] = p[i]; } h.resize(k - 1); return h;
}
void Hull::close() { v = hull_of(v); size_t m = v.size(); n.resize(m); o.resize(m); rad = 0; for (size_t i = 0; i < m; i++) { V2 d = v[(i + 1) % m] - v[i]; double l = len(d); n[i] = {d.y / l, -d.x / l}; o[i] = n[i].dot(v[i]); rad = std::max(rad, len(v[i])); } }
static V2 bez(V2 a, V2 b, V2 c, V2 d, double t) { double u = 1 - t; return a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t); }
static Hull leaf_hull(double L, double W, V2 text) {   // the leaf itself plus the box of its name (a name may reach a little over the edge)
    double a = L / 2, s = -.06 * L; V2 u[7] = {{-a, 0}, {-a * .70, -W * .20}, {-a * .44, -W * .50}, {-a * .02 + s, -W * .50}, {a * .44, -W * .50}, {a * .72, -W * .17}, {a, 0}}; Hull h;
    for (int i = 0; i <= 6; i++) for (int k = 0; k < 2; k++) { V2 q = k ? bez(u[3], u[4], u[5], u[6], i / 6.0) : bez(u[0], u[1], u[2], u[3], i / 6.0); h.v.push_back(q); h.v.push_back({q.x, -q.y}); }
    for (int k = 0; k < 4; k++) h.v.push_back({(k & 1 ? 1 : -1) * text.x * .49, (k & 2 ? 1 : -1) * text.y * .485}); h.close(); return h;
}
static Hull plate_hull(double w, double r, bool plank) {
    Hull h; double a = plank ? .20 : .95, e = plank ? .94 : 1; for (int k = 0; k < 4; k++) { double x = k & 1 ? 1 : -1, y = k & 2 ? 1 : -1; double q = std::max(w - r * a, r * .15); h.v.push_back({x * q, y * r * e}); if (!plank) h.v.push_back({x * std::max(w - r * .42, r * .5), y * r * .62}); } for (int k = 0; k < 24; k++) { double s, co; sincos(M_PI * k / 12, s, co); h.v.push_back({w * co, r * s}); } h.close(); return h;   // the drawn plate and the oval that is used for counting
}
// ---- sizes
static const double HN[] = {6, 6, 13.4, 8.6, 6.6, 6.0};
static double hn(int g) { return g < 6 ? HN[g] : 6; }
Sizer::Sizer(Family& f, const Fonts& fn) : F(f) {
    for (auto& u : F.all) {
        Person* p = u.get(); if (!p->parent) continue; SkRect b = ink(p->name, fn.name); Txt t; t.w = snap(b.width()); t.h = snap(b.height()); if (!(t.w > 0)) t.w = .3; if (!(t.h > 0)) t.h = .3;
        TextOpt o; o.size = 100; Pts c = control_points(text_path(p->name, fn.name, o)); double x0 = 1e9, x1 = -1e9; for (auto& q : c) { q = {snap(q.x / 100), snap(q.y / 100)}; x0 = std::min(x0, q.x); x1 = std::max(x1, q.x); }
        const int n = 72; std::vector<int> best(n, -1); for (size_t i = 0; i < c.size(); i++) { int k = clip(int((c[i].x - x0) / (x1 - x0 + 1e-9) * n), 0, n - 1); if (best[size_t(k)] < 0 || std::abs(c[i].y) > std::abs(c[size_t(best[size_t(k)])].y)) best[size_t(k)] = int(i); }
        for (int k : best) if (k >= 0) t.ctl.push_back(c[size_t(k)]); if (t.ctl.empty()) t.ctl.push_back({}); t.ctl.push_back({x0, 0}); t.ctl.push_back({x1, 0}); T[p] = std::move(t);
    }
}
void Sizer::apply(double sc) {
    Vec g(122); for (int i = 0; i <= 121; i++) g[size_t(i)] = i > 120 ? 0 : half_width(-.5 + i / 120.0, 1, 1); g[0] = g[120] = 0;
    for (auto& u : F.all) {
        Person* p = u.get(); if (!p->parent) { p->kind = Person::None; continue; } const Txt& t = T[p];
        if (!p->kids.empty() || p->gen <= 2) { double em = hn(p->gen) * sc / .62, h = std::max(t.h * em * .5 + 3 * sc, hn(p->gen) * sc * .98); p->kind = Person::Med; p->mem = em; p->r = snap(h); p->w = snap(std::max(t.w * em / 2 + h * .62, h * 1.12)); p->ang = 0; p->L = p->W = p->em = 0; continue; }
        // the shortest leaf that holds every stroke and dot; long names get a longer leaf, only then smaller letters
        double em0 = 6.4 / .62 * sc, W = 16.2 * sc, x0 = 1e9, x1 = -1e9, em = em0 * .88, L = 0; for (V2 q : t.ctl) { x0 = std::min(x0, q.x); x1 = std::max(x1, q.x); }
        for (double s : {1.0, .96, .92, .88}) {
            double e = em0 * s, L0 = std::max(33 * sc, (x1 - x0) * e * 1.10); L = L0 * 1.30; bool ok = false;
            for (double l = L0; l < L0 * 1.30 && !ok; l += 1) for (int k = -2; k <= 2 && !ok; k++) { double dx = k * .025 * l; ok = true; for (V2 q : t.ctl) { double x = q.x * e + dx; if (std::abs(x) >= l * .455) { ok = false; break; } double v = (x / l + .5) * 120; int i = int(v); double hw = (g[size_t(i)] + (g[size_t(i) + 1] - g[size_t(i)]) * (v - i)) * W; if (std::abs(q.y * e) > hw * .86) { ok = false; break; } } if (ok) L = l, em = e; }
            if (ok) break;
        }
        p->kind = Person::Leaf; p->L = snap(L); p->W = snap(W); p->em = snap(em); p->r = p->w = p->mem = 0;
    }
}
double Sizer::content(const Person* p, double pad) const { double a = p->med() ? M_PI * (p->r + pad) * (p->w + pad) * 1.15 : p->leaf() ? p->L * p->W * .86 : 0; for (auto* k : p->kids) a += content(k, pad); return a; }
// ---- arrays
void Model::init(Family& F, const TreeSpec& S, const Sizer& Z) {
    f = &F; s = &S; hub = S.hub; base = S.base; planks = S.art == "najd"; b.clear(); std::map<Person*, int> ix; Person* R = F.root(); nfam = int(R->kids.size());
    for (auto& u : F.all) { Person* p = u.get(); if (p == R) continue; ix[p] = int(b.size()); Body q; q.p = p; q.leaf = p->leaf(); q.gen = p->gen; q.kids = int(p->kids.size()); q.w = p->w; q.r = p->r; q.L = p->L; q.W = p->W; q.h = q.leaf ? leaf_hull(p->L, p->W, Z.box(p)) : plate_hull(p->w, p->r, planks); b.push_back(std::move(q)); }
    for (size_t i = 0; i < b.size(); i++) { Person* p = b[i].p; if (p->parent == R) { b[i].par = -1; b[i].fam = int(std::find(R->kids.begin(), R->kids.end(), p) - R->kids.begin()); } else { b[i].par = ix[p->parent]; b[i].fam = b[size_t(b[i].par)].fam; } for (auto* k : p->kids) b[i].child.push_back(ix[k]); }
    Vec n(b.size(), 0.0); for (size_t i = b.size(); i-- > 0;) { if (b[i].child.empty()) n[i] = 1; int p = b[i].par; if (p >= 0) { n[size_t(p)] += n[i]; if (!b[i].leaf) b[size_t(p)].below = std::max(b[size_t(p)].below, b[i].below + 1); } } for (size_t i = 0; i < b.size(); i++) b[i].share = b[i].par < 0 ? 1 : n[i] / n[size_t(b[i].par)];   // kids always stand after their father in the list
    pos.assign(b.size(), hub); ang.assign(b.size(), 0); load();
}
void Model::store() const { Person* R = f->root(); R->x = hub.x; R->y = hub.y; for (size_t i = 0; i < b.size(); i++) { b[i].p->x = pos[i].x; b[i].p->y = pos[i].y; b[i].p->ang = ang[i]; } }
void Model::load() { for (size_t i = 0; i < b.size(); i++) { pos[i] = b[i].p->pos(); ang[i] = b[i].p->ang; } }
void Model::relimb() { store(); br = limbs(f->root(), base, trunk); for (auto& l : br) { for (auto& q : l.C) q = {snap(q.x), snap(q.y)}; for (auto& r : l.r) r = snap(r); } }
double Model::plate(int m, V2 q) const {   // nearest point of an ellipse, by three steps of the usual iteration
    const Body& B = b[size_t(m)]; double x = std::abs(q.x - pos[size_t(m)].x), y = std::abs(q.y - pos[size_t(m)].y), a = B.w, r = B.r; if ((x / a) * (x / a) + (y / r) * (y / r) <= 1) return 0; double tx = .70710678118654752, ty = tx;
    for (int k = 0; k < 3; k++) { double X = a * tx, Y = r * ty, ex = (a * a - r * r) * tx * tx * tx / a, ey = (r * r - a * a) * ty * ty * ty / r, rx = X - ex, ry = Y - ey, qx = x - ex, qy = y - ey, u = len(rx, ry), v = len(qx, qy) + 1e-12; tx = clip((qx * u / v + ex) / a, 0, 1); ty = clip((qy * u / v + ey) / r, 0, 1); double t = len(tx, ty) + 1e-12; tx /= t; ty /= t; }
    return len(x - a * tx, y - r * ty);
}
}  // namespace ar::solver
