// Sizes, outlines and bookkeeping of the placement solver.
#include "solver_model.h"
#include "kit.h"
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
Sizer::Sizer(Family& f, const Fonts& fn) : F(f) {
    for (auto& u : F.all) {
        Person* p = u.get(); if (!p->parent) continue; SkRect b = ink(p->name, fn.name); Txt t; t.w = snap(b.width()); t.h = snap(b.height()); if (!(t.w > 0)) t.w = .3; if (!(t.h > 0)) t.h = .3;
        if (!p->note.empty()) t.note = snap(ink(p->note, kit::face(p->note, fn.name)).width()); TextOpt o; o.size = 100; Pts c = control_points(text_path(p->name, fn.name, o)); double x0 = 1e9, x1 = -1e9; for (auto& q : c) { q = {snap(q.x / 100), snap(q.y / 100)}; x0 = std::min(x0, q.x); x1 = std::max(x1, q.x); }
        if (c.empty()) x0 = -.15, x1 = .15;                        // nothing to draw: a small blank leaf
        const int n = 72; std::vector<int> best(n, -1); for (size_t i = 0; i < c.size(); i++) { int k = clip(int((c[i].x - x0) / (x1 - x0 + 1e-9) * n), 0, n - 1); if (best[size_t(k)] < 0 || std::abs(c[i].y) > std::abs(c[size_t(best[size_t(k)])].y)) best[size_t(k)] = int(i); }
        for (int k : best) if (k >= 0) t.ctl.push_back(c[size_t(k)]); if (t.ctl.empty()) t.ctl.push_back({}); t.ctl.push_back({x0, 0}); t.ctl.push_back({x1, 0}); T[p] = std::move(t);
    }
}
// A person with a small line below the name: the box is as wide as the wider of the two and 1.45 times as high; the name stands in the upper 62 % of it, the line in the rest. The drawing follows the same rule.
static const double NOTE = 1.45; static double note_size(double em) { return std::max(.46 * em, 2.7 / .62); }   // letters of the small line: never below 2.7 mm
void Sizer::apply(double sc) {
    Vec g(122); for (int i = 0; i <= 121; i++) g[size_t(i)] = i > 120 ? 0 : half_width(-.5 + i / 120.0, 1, 1); g[0] = g[120] = 0;
    auto plate = [&](const Person* p, const Txt& t, double k) { double e = (p->gen < 6 ? HN[p->gen] : 6) * k * sc, em = e / .62, h = std::max(t.h * em * .5 + 3 * sc, e * .98), lim = std::min(60 * sc, 78.0); if (t.w * em / 2 + h * .62 > lim) { em = std::max(.2 * em, (lim - h * .62) * 2 / t.w); h = std::max(t.h * em * .5 + 3 * sc, e * .7); } double w = t.w * em; if (t.note > 0) h *= NOTE, w = std::max(w, t.note * note_size(em)); return std::array<double, 3>{em, snap(h), snap(std::max(w / 2 + h * .62, h * 1.12))}; };
    double need = 0; for (auto* k : F.root()->kids) { auto q = plate(k, T[k], 1); need += 1.28 * (q[1] + q[2]) + 8 * sc; } head = snap(clip(1.55 * room / (need + 1e-9), .72, 1));
    for (auto& u : F.all) {
        Person* p = u.get(); if (!p->parent) { p->kind = Person::None; continue; } const Txt& t = T[p];
        if (!p->kids.empty() || p->gen <= 2) { auto q = plate(p, t, p->gen == 2 ? head : 1); p->kind = Person::Med; p->mem = q[0]; p->r = q[1]; p->w = q[2]; p->ang = 0; p->L = p->W = p->em = 0; continue; }
        // the shortest leaf that holds every stroke and dot; long names get a longer leaf, only then smaller letters
        const bool two = t.note > 0; double em0 = 6.4 / .62 * sc, W = 16.2 * sc * (two ? NOTE : 1), dy = two ? .12 * W : 0, x0 = 1e9, x1 = -1e9, em = em0, L = 0; for (V2 q : t.ctl) { x0 = std::min(x0, q.x); x1 = std::max(x1, q.x); }
        const double lim = std::min(75 * sc, 125.0); double s = 1;
        for (int t_ = 0; t_ < 60; t_++, s = t_ < 4 ? 1 - .04 * t_ : s * .94) {   // past the limit the letters give way however long the name is
            double e = em0 * s, en = note_size(e), hn = t.note * en / 2, L0 = std::max(33 * sc, std::max((x1 - x0) * e, two ? 2.3 * hn : 0) * 1.10); L = L0 * 1.30; em = e; bool ok = false; if (t_ > 3 && L0 > lim) continue;
            for (double l = L0; l < L0 * 1.30 && !ok && (t_ < 4 || l <= lim); l += 1) for (int k = -2; k <= 2 && !ok; k++) { double dx = k * .025 * l; ok = true; for (V2 q : t.ctl) { double x = q.x * e + dx; if (std::abs(x) >= l * .455) { ok = false; break; } double v = (x / l + .5) * 120; int i = int(v); double hw = (g[size_t(i)] + (g[size_t(i) + 1] - g[size_t(i)]) * (v - i)) * W; if (std::abs(q.y * e - dy) > hw * .86) { ok = false; break; } } if (ok && two) ok = dy + en * .8 < half_width(hn, l, W) * .92 && dy + en * .8 < half_width(-hn, l, W) * .92; if (ok) L = l; }
            if (L <= lim && (ok || t_ == 3)) break;
        }
        p->kind = Person::Leaf; p->L = snap(L); p->W = snap(W); p->em = snap(em); p->r = p->w = p->mem = 0;
    }
}
double Sizer::content(const Person* p, double pad) const { double a = p->med() ? M_PI * (p->r + pad) * (p->w + pad) * 1.15 : p->leaf() ? p->L * p->W * .86 : 0; for (auto* k : p->kids) a += content(k, pad); return a; }
// ---- arrays
void Model::init(Family& F, const TreeSpec& S, const Sizer& Z, bool latin) {
    f = &F; s = &S; hub = S.hub; base = S.base; planks = S.art == "najd"; b.clear(); std::map<Person*, int> ix; Person* R = F.root(); nfam = int(R->kids.size());
    for (auto& u : F.all) { Person* p = u.get(); if (p == R) continue; ix[p] = int(b.size()); Body q; q.p = p; q.leaf = p->leaf(); q.gen = p->gen; q.kids = int(p->kids.size()); q.w = p->w; q.r = p->r; q.L = p->L; q.W = p->W; q.h = q.leaf ? leaf_hull(p->L, p->W, Z.box(p)) : plate_hull(p->w, p->r, planks); b.push_back(std::move(q)); }
    for (size_t i = 0; i < b.size(); i++) { Person* p = b[i].p; if (p->parent == R) { b[i].par = -1; b[i].fam = int(std::find(R->kids.begin(), R->kids.end(), p) - R->kids.begin()); } else { b[i].par = ix[p->parent]; b[i].fam = b[size_t(b[i].par)].fam; } for (auto* k : p->kids) b[i].child.push_back(ix[k]); if (latin) std::reverse(b[i].child.begin(), b[i].child.end()); }   // the eldest stands where a line of writing begins: at the right on an Arabic sheet, at the left on a Latin one
    Vec n(b.size(), 0.0); for (size_t i = b.size(); i-- > 0;) { if (b[i].child.empty()) n[i] = 1; int p = b[i].par; if (p >= 0) { n[size_t(p)] += n[i]; if (!b[i].leaf) b[size_t(p)].below = std::max(b[size_t(p)].below, b[i].below + 1); } } for (size_t i = 0; i < b.size(); i++) b[i].share = b[i].par < 0 ? 1 : n[i] / n[size_t(b[i].par)];   // kids always stand after their father in the list
    pos.assign(b.size(), hub); ang.assign(b.size(), 0); load(); prepare(); if (latin) std::reverse(heads.begin(), heads.end());
}
void Model::store() const { Person* R = f->root(); R->x = hub.x; R->y = hub.y; for (size_t i = 0; i < b.size(); i++) { b[i].p->x = pos[i].x; b[i].p->y = pos[i].y; b[i].p->ang = ang[i]; } }
void Model::load() { for (size_t i = 0; i < b.size(); i++) { pos[i] = b[i].p->pos(); ang[i] = b[i].p->ang; } }
double Model::plate(int m, V2 q) const {   // nearest point of an ellipse, by three steps of the usual iteration
    const Body& B = b[size_t(m)]; double x = std::abs(q.x - pos[size_t(m)].x), y = std::abs(q.y - pos[size_t(m)].y), a = B.w, r = B.r; if ((x / a) * (x / a) + (y / r) * (y / r) <= 1) return 0; double tx = .70710678118654752, ty = tx;
    for (int k = 0; k < 3; k++) { double X = a * tx, Y = r * ty, ex = (a * a - r * r) * tx * tx * tx / a, ey = (r * r - a * a) * ty * ty * ty / r, rx = X - ex, ry = Y - ey, qx = x - ex, qy = y - ey, u = len(rx, ry), v = len(qx, qy) + 1e-12; tx = clip((qx * u / v + ex) / a, 0, 1); ty = clip((qy * u / v + ey) / r, 0, 1); double t = len(tx, ty) + 1e-12; tx /= t; ty /= t; }
    return len(x - a * tx, y - r * ty);
}
void Model::turn(int p, Vec& th) const {
    const auto& ks = kids(p); const size_t n = ks.size(); const V2 o = p < 0 ? hub : pos[size_t(p)], in = p < 0 ? V2{0, 1} : (b[size_t(p)].par < 0 ? hub : pos[size_t(b[size_t(p)].par)]) - o; const double cut = atan2_(-in.y, in.x); th.resize(n);
    for (size_t i = 0; i < n; i++) { size_t k = size_t(ks[i]); V2 d = pos[k] - o; if (b[k].leaf) { double s, c; sincos(ang[k], s, c); d -= V2{c, s} * (b[k].L * .2); } double t = atan2_(-d.y, d.x) - cut; t -= 2 * M_PI * std::floor(t / (2 * M_PI)); if (2 * i + 1 < n && t > 2 * M_PI - .9) t -= 2 * M_PI; if (2 * i + 1 > n && t < .9) t += 2 * M_PI; th[i] = t; }   // a little past the bough is still its own side
}
void Model::rank(Pts& F, double k, bool mixed) const {
    static thread_local Vec th; for (int p = -1; p < int(b.size()); p++) {
        const auto& ks = kids(p); const size_t n = ks.size(); if (n < 2) continue; turn(p, th); const V2 o = p < 0 ? hub : pos[size_t(p)];
        auto go = [&](size_t i, double a) { size_t q = size_t(ks[i]); V2 d = pos[q] - o; double l = len(d) + 1e-6, f = std::min(k, .3 * std::abs(a) * l) * (a < 0 ? -1 : 1) * (b[q].leaf ? 1 : .6); F[q] += V2{d.y, -d.x} * (f / l); };   // a > 0: on against the clock
        for (int kind = 0; kind < (mixed ? 1 : 2); kind++) { size_t last = n; for (size_t i = 0; i < n; i++) { const bool leaf = b[size_t(ks[i])].leaf; if (!mixed && leaf != (kind == 0)) continue; if (last < n) { double gap = (leaf && b[size_t(ks[last])].leaf ? .10 : .16) - (th[i] - th[last]); if (gap > 0) go(last, -gap), go(i, gap); } last = i; } }
        if (th[0] < .12) go(0, .12 - th[0]); if (th[n - 1] > 2 * M_PI - .12) go(n - 1, 2 * M_PI - .12 - th[n - 1]);
    }
}
// ---- the limbs as ar::limbs() draws them, but only those that end at a plate, straight from the arrays, and with sums and products only,
// so that every machine gets the same curves; they are needed thousands of times while the family finds its places
static double exp_(double x) {
    if (x < -700) return 0; double k = std::floor(x * 1.4426950408889634 + .5), r = (x - k * .693147180369123816490) - k * 1.90821492927058770002e-10, p = 1; for (int i = 13; i >= 1; i--) p = 1 + p * r / i; return std::ldexp(p, int(k));
}
static V2 unit(V2 v) { return v / (len(v) + 1e-9); }
static void bow(V2 P0, V2 T0, double h0, V2 P1, V2 T1, double h1, int n, V2* o) { V2 A = P0 + T0 * h0, B = P1 - T1 * h1; for (int i = 0; i < n; i++) { double t = double(i) / (n - 1), u = 1 - t; o[i] = P0 * (u * u * u) + A * (3 * u * u * t) + B * (3 * u * t * t) + P1 * (t * t * t); } }
void Model::prepare() {
    const size_t n = b.size(); w8.assign(n, 0); w7.resize(n); rr.resize(n); heads.clear(); WT = 0; for (size_t i = n; i-- > 0;) { if (b[i].child.empty()) w8[i] = 2; if (b[i].par >= 0) w8[size_t(b[i].par)] += w8[i]; else WT += w8[i]; }
    for (size_t i = 0; i < n; i++) { w7[i] = snap(std::pow(w8[i], .7)); rr[i] = snap(std::max(.5, trunk.r * std::min(std::pow(w8[i] / WT, trunk.exp), std::pow(trunk.step, b[i].gen - 2)))); if (b[i].par < 0) heads.push_back(int(i)); }
    br.clear(); bone.assign(n, -1); bk.clear(); for (size_t i = 0; i < n; i++) if (!b[i].leaf) { bone[i] = int(br.size()); bk.push_back(int(i)); br.push_back(Limb{.p = b[i].p}); }
}
void Model::relimb() {
    store(); if (b.empty()) return; std::vector<std::pair<double, int>> od;
    auto order = [&](const std::vector<int>& ks, V2 C, V2 T, V2 N) { od.clear(); for (int k : ks) { V2 q = pos[size_t(k)] - C; od.push_back({atan2_(q.dot(N), q.dot(T) + 1e-6), k}); } std::sort(od.begin(), od.end()); };
    auto tangent = [&](size_t k) { V2 in = unit(pos[k] - (b[k].par < 0 ? hub : pos[size_t(b[k].par)])); if (b[k].child.empty()) return in; V2 o; for (int c : b[k].child) o += unit(pos[size_t(c)] - pos[k]) * w7[size_t(c)]; return unit(in * .6 + unit(o) * .4); };
    // every plate hands the end of its limb on to its sons; fathers always come first in the list
    struct End { V2 C, D; double r; }; std::vector<End> end(b.size()); const double H = base.y - hub.y; const int LO = 26, HI = 40, N = 64;
    order(heads, hub, {0, -1}, {1, 0}); double w0 = 0; const auto first = od; V2 raw[LO - 1 + HI], even[N]; double at[LO - 1 + HI], r[N];
    static const std::array<double, 9> G = [] { std::array<double, 9> g; double t = 0; for (int i = 0; i < 9; i++) g[size_t(i)] = exp_(-i * i / 8.0), t += i ? 2 * g[size_t(i)] : g[0]; for (auto& v : g) v /= t; return g; }();
    for (size_t q = 0; q < first.size(); q++) {
        const size_t k = size_t(first[q].second); double w = w8[k], u = (w0 + w / 2) / WT * 2 - 1, sh = w / WT; w0 += w; V2 l3, l1;
        for (int i = 0; i < LO; i++) { double t = double(i) / (LO - 1), s1, s2, s3, c; sincos(t * M_PI * 1.1, s1, c); sincos(t * M_PI * (2.1 + .35 * double(q)) + double(q) * 1.9, s2, c); sincos(M_PI * std::min(1.0, t * 1.15), s3, c); double tr = trunk.r * (1 + trunk.flare * exp_(-t * 6.5) + .05 * t * t); V2 v{base.x + trunk.sway * s1 + u * tr + trunk.r * .055 * s2 * s3, base.y - H * t}; if (i == LO - 3) l3 = v; if (i == LO - 1) l1 = v; else raw[i] = v; }
        V2 B = pos[k], T0 = unit(l1 - l3 + V2{u * 2.2, 0}); double L = len(B - l1); bow(l1, T0, L * .52, B, tangent(k), L * .42, HI, raw + LO - 1); const int m = LO - 1 + HI; at[0] = 0; for (int i = 1; i < m; i++) at[i] = at[i - 1] + len(raw[i] - raw[i - 1]);
        for (int i = 0, j = 0; i < N; i++) { double d = at[m - 1] * i / (N - 1); while (j + 2 < m && d > at[j + 1]) j++; double g = at[j + 1] - at[j], f = g > 0 ? clip((d - at[j]) / g, 0, 1) : 0; even[i] = raw[j] + (raw[j + 1] - raw[j]) * f; }
        Limb& l = br[size_t(bone[k])]; l.C.resize(N); l.r.resize(N); l.C[0] = even[0]; l.C[N - 1] = even[N - 1]; for (int i = 1; i < N - 1; i++) l.C[size_t(i)] = (even[i - 1] + even[i] * 2 + even[i + 1]) / 4;
        for (int i = 0; i < N; i++) { double f = i > 40 ? 1 : clip((base.y - l.C[size_t(i)].y) / H, 0, 1), k_ = 1 / (1 + exp_((f - .93) * 22)), c = trunk.r * (1 + trunk.flare * exp_(-f * 6.5)); r[i] = c * sh * 1.16 * k_ + rr[k] * (1 - k_); }
        for (int i = 0; i < N; i++) { double s = r[i] * G[0]; for (int j = 1; j < 9; j++) s += (r[std::max(0, i - j)] + r[std::min(N - 1, i + j)]) * G[size_t(j)]; l.r[size_t(i)] = s; }
        end[k] = {l.C[N - 1], unit(l.C[N - 1] - l.C[N - 2]), l.r[N - 1]};
    }
    const int S = 22; for (size_t p = 0; p < b.size(); p++) if (!b[p].leaf && !b[p].child.empty()) {
        bool any = false; for (int c : b[p].child) any |= !b[size_t(c)].leaf; if (!any) continue; const End e = end[p]; const V2 nor{-e.D.y, e.D.x}; order(b[p].child, e.C, e.D, nor); double s0 = 0; const double lead = trunk.lead;
        for (auto& o : od) {
            const size_t k = size_t(o.second); double w = w8[k], c = ((s0 + w / 2) / w8[p] * 2 - 1) * e.r, share = e.r * w / w8[p]; s0 += w; if (b[k].leaf) continue; V2 B = pos[k], P0 = e.C + nor * c, way = unit(B - P0), sd = unit(unit(e.D * .75 + nor * (c / (e.r + 1e-6) * .5)) * (1 - lead) + way * lead), tb = tangent(k); double L = len(B - P0); if (lead > 0) tb = unit(tb * (1 - lead * .6) + way * (lead * .6));
            Limb& l = br[size_t(bone[k])]; l.C.resize(S); l.r.resize(S); bow(P0, sd, L * (.5 - .12 * lead), B, tb, L * (.42 - .1 * lead), S, l.C.data()); for (int i = 0; i < S; i++) { double t = double(i) / (S - 1); l.r[size_t(i)] = share + (rr[k] - share) * std::min(1.0, t * t * (3 - 2 * t) * 1.7); }
            end[k] = {l.C[S - 1], unit(l.C[S - 1] - l.C[S - 2]), l.r[S - 1]};
        }
    }
}
}  // namespace ar::solver
