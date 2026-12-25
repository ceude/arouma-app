#include "treeplan.h"
#include "nlohmann/json.hpp"
#include <algorithm>
#include <numeric>
namespace ar {
using json = nlohmann::json;
static double sq(double v) { return v * v; }
// ---- exact squared distance transform (Felzenszwalb)
static void dt1(const double* f, double* d, int n, std::vector<int>& v, Vec& z) {
    int k = 0; v[0] = 0; z[0] = -1e30; z[1] = 1e30;
    for (int q = 1; q < n; q++) { double s; for (;;) { int p = v[k]; s = ((f[q] + sq(q)) - (f[p] + sq(p))) / (2.0 * q - 2.0 * p); if (s > z[k] || k == 0) break; k--; } if (s <= z[k]) { v[k] = q; } else { v[++k] = q; } z[k] = k ? s : -1e30; z[k + 1] = 1e30; }
    k = 0; for (int q = 0; q < n; q++) { while (z[k + 1] < q) k++; d[q] = sq(q - v[k]) + f[v[k]]; }
}
static Vec edt(const std::vector<uint8_t>& m, uint8_t zero, int w, int h) {   // distance to the nearest cell equal to `zero`
    Vec a(size_t(w) * h), f(std::max(w, h)), d(std::max(w, h)), z(std::max(w, h) + 1); std::vector<int> v(std::max(w, h)); for (size_t i = 0; i < a.size(); i++) a[i] = m[i] == zero ? 0 : 1e12;
    for (int x = 0; x < w; x++) { for (int y = 0; y < h; y++) f[y] = a[size_t(y) * w + x]; dt1(f.data(), d.data(), h, v, z); for (int y = 0; y < h; y++) a[size_t(y) * w + x] = d[y]; }
    for (int y = 0; y < h; y++) { dt1(&a[size_t(y) * w], d.data(), w, v, z); for (int x = 0; x < w; x++) a[size_t(y) * w + x] = std::sqrt(d[x]); }
    return a;
}
static Vec gauss1(const Vec& a, double s, bool nearest) {        // scipy gaussian_filter1d, truncate 4; border: nearest or reflect
    int R = int(4 * s + .5), n = int(a.size()); Vec k(2 * R + 1), o(n); double t = 0; for (int i = -R; i <= R; i++) t += k[i + R] = std::exp(-.5 * i * i / (s * s)); for (auto& v : k) v /= t;
    for (int i = 0; i < n; i++) { double q = 0; for (int j = -R; j <= R; j++) { int p = i + j; if (nearest) p = std::clamp(p, 0, n - 1); else { int m = 2 * n; p = ((p % m) + m) % m; if (p >= n) p = m - 1 - p; } q += a[p] * k[j + R]; } o[i] = q; } return o;
}
Canopy::Canopy(const Pts& o, double rs, double pad) : P(o), res(rs) {
    double X0 = 1e9, Y0 = 1e9, X1 = -1e9, Y1 = -1e9; for (V2 q : P) { X0 = std::min(X0, q.x); Y0 = std::min(Y0, q.y); X1 = std::max(X1, q.x); Y1 = std::max(Y1, q.y); }
    x0 = X0 - pad; y0 = Y0 - pad; w = int((X1 + pad - x0) / res); h = int((Y1 + pad - y0) / res); cx = (X0 + X1) / 2; cy = (Y0 + Y1) / 2; rx = (X1 - X0) / 2; ry = (Y1 - Y0) / 2;
    std::vector<std::pair<int, int>> g; for (V2 q : P) g.push_back({int(pyround((q.x - x0) / res)), int(pyround((q.y - y0) / res))}); std::vector<uint8_t> m(size_t(w) * h, 0); size_t n = g.size(); auto set = [&](int x, int y) { if (x >= 0 && y >= 0 && x < w && y < h) m[size_t(y) * w + x] = 1; };
    for (int y = 0; y < h; y++) { Vec xs; for (size_t i = 0; i < n; i++) { auto [ax, ay] = g[i]; auto [bx, by] = g[(i + 1) % n]; if ((ay <= y && by > y) || (by <= y && ay > y)) xs.push_back(ax + double(y - ay) / (by - ay) * (bx - ax)); } std::sort(xs.begin(), xs.end()); for (size_t i = 0; i + 1 < xs.size(); i += 2) for (int x = int(std::ceil(xs[i])); x <= int(std::floor(xs[i + 1])); x++) set(x, y); }
    for (size_t i = 0; i < n; i++) { auto [ax, ay] = g[i]; auto [bx, by] = g[(i + 1) % n]; int k = std::max({std::abs(bx - ax), std::abs(by - ay), 1}); for (int j = 0; j <= k; j++) set(int(std::lround(ax + double(bx - ax) * j / k)), int(std::lround(ay + double(by - ay) * j / k))); }
    Vec a = edt(m, 1, w, h), b = edt(m, 0, w, h); for (size_t i = 0; i < a.size(); i++) a[i] = (a[i] - b[i]) * res;
    Vec c(h); for (int x = 0; x < w; x++) { for (int y = 0; y < h; y++) c[y] = a[size_t(y) * w + x]; c = gauss1(c, 1.2, false); for (int y = 0; y < h; y++) a[size_t(y) * w + x] = c[y]; }
    Vec r(w); for (int y = 0; y < h; y++) { std::copy_n(&a[size_t(y) * w], w, r.begin()); r = gauss1(r, 1.2, false); std::copy_n(r.begin(), w, &a[size_t(y) * w]); } sdf.assign(a.begin(), a.end());
}
double Canopy::d(double x, double y) const {
    double u = clip((x - x0) / res, 0, w - 1), v = clip((y - y0) / res, 0, h - 1); int i = std::min(int(u), w - 2), j = std::min(int(v), h - 2); double a = u - i, b = v - j; const float* p = &sdf[size_t(j) * w + i];
    return (p[0] * (1 - a) + p[1] * a) * (1 - b) + (p[w] * (1 - a) + p[w + 1] * a) * b;
}
// ---- limbs
static V2 nz(V2 v) { return v / (v.len() + 1e-9); }
static double weigh(Person* p, double per) { double w = 0; if (p->kids.empty()) w = per; else for (auto* k : p->kids) w += weigh(k, per); return p->w8 = w; }
static Pts herm(V2 P0, V2 T0, double h0, V2 P1, V2 T1, double h1, int n) { Pts o; for (double t : linspace(0, 1, n)) { double u = 1 - t; o.push_back(P0 * (u * u * u) + (P0 + T0 * h0) * (3 * u * u * t) + (P1 - T1 * h1) * (3 * u * t * t) + P1 * (t * t * t)); } return o; }
static void frames(const Pts& C, Pts& N, Pts& D) { D = gradient(C); N.resize(C.size()); for (size_t i = 0; i < C.size(); i++) { D[i] = nz(D[i]); N[i] = {-D[i].y, D[i].x}; } }
static V2 tangent(Person* p) {
    V2 in = nz(p->pos() - p->parent->pos()); if (p->leaf()) return polar(p->ang); if (p->kids.empty()) return in; V2 o; for (auto* k : p->kids) o += nz(k->pos() - p->pos()) * std::pow(k->w8, .7); return nz(in * .6 + nz(o) * .4);
}
static std::vector<Person*> order(Person* p, V2 C0, V2 T0, V2 N0) { std::vector<std::pair<double, Person*>> v; for (auto* k : p->kids) { V2 q = k->pos() - C0; v.push_back({std::atan2(q.dot(N0), q.dot(T0) + 1e-6), k}); } std::stable_sort(v.begin(), v.end(), [](auto& a, auto& b) { return a.first < b.first; }); std::vector<Person*> o; for (auto& x : v) o.push_back(x.second); return o; }
std::vector<Limb> limbs(Person* R, V2 base, const Trunk& tk, double per, double min_r, int samples) {
    double WT = weigh(R, per); std::vector<Limb> out; auto rr = [&](Person* p) { return std::max(min_r, tk.r * std::min(std::pow(p->w8 / WT, tk.exp), std::pow(tk.step, p->gen - 2))); };
    std::function<void(Person*, V2, V2, V2, double)> rec = [&](Person* p, V2 C0, V2 T0, V2 N0, double r0) {
        double w0 = 0, wp = p->w8;
        for (auto* k : order(p, C0, T0, N0)) {
            double w = k->w8, c = ((w0 + w / 2) / wp * 2 - 1) * r0, share = r0 * w / wp; w0 += w; bool lf = k->leaf(); V2 B = lf ? k->pos() - polar(k->ang, k->L * .47) : k->pos(), P0 = C0 + N0 * c; double L = (B - P0).len(); V2 tb = tangent(k), sd = nz(nz(T0 * .75 + N0 * (c / (r0 + 1e-6) * .5)) * (1 - tk.lead) + nz(B - P0) * tk.lead);
            if (!lf && tk.lead) tb = nz(tb * (1 - tk.lead * .6) + nz(B - P0) * (tk.lead * .6));
            Limb b; b.p = k; b.C = herm(P0, sd, L * (lf ? .45 : .5 - .12 * tk.lead), B, tb, L * (lf ? .28 : .42 - .1 * tk.lead), lf ? 12 : samples); Pts D; frames(b.C, b.N, D); size_t n = b.C.size(); b.r.resize(n); b.trunk.assign(n, 0); b.across.assign(n, 0);
            for (size_t i = 0; i < n; i++) { double t = double(i) / (n - 1), e = std::min(1.0, t * t * (3 - 2 * t) * 1.7); b.r[i] = share + (rr(k) - share) * e; }
            V2 Ce = b.C.back(), De = D.back(), Ne = b.N.back(); double re = b.r.back(); out.push_back(std::move(b)); if (!k->kids.empty()) rec(k, Ce, De, Ne, re);
        }
    };
    V2 hub = R->pos(); double H = base.y - hub.y, w0 = 0; int q = 0;
    for (auto* k : order(R, hub, {0, -1}, {1, 0})) {
        double w = k->w8, u = (w0 + w / 2) / WT * 2 - 1, sh = w / WT; w0 += w; Pts lo;
        for (double t : linspace(0, 1, 26)) { double tr = tk.r * (1 + tk.flare * std::exp(-t * 6.5) + .05 * t * t), sw = tk.sway * std::sin(t * M_PI * 1.1), wob = tk.r * .055 * std::sin(t * M_PI * (2.1 + .35 * q) + q * 1.9) * std::sin(M_PI * std::min(1.0, t * 1.15)); lo.push_back({base.x + sw + u * tr + wob, base.y - H * t}); }
        V2 B = k->pos(), P0 = lo.back(), T0 = nz(lo.back() - lo[lo.size() - 3] + V2{u * 2.2, 0}); double L = (B - P0).len(); Pts hi = herm(P0, T0, L * .52, B, tangent(k), L * .42, 40), C(lo.begin(), lo.end() - 1); C.insert(C.end(), hi.begin(), hi.end());
        C = resample(C, 64).first; Pts C2 = C; for (int i = 1; i < 63; i++) C2[i] = (C[i - 1] + C[i] * 2 + C[i + 1]) / 4;
        Limb b; b.p = k; b.C = C2; Pts D; frames(b.C, b.N, D); b.r.resize(64); b.trunk.resize(64); b.across.resize(64);
        for (int i = 0; i < 64; i++) { double f = i > 40 ? 1 : clip((base.y - C2[i].y) / H, 0, 1), trk = 1 / (1 + std::exp((f - .93) * 22)), trC = tk.r * (1 + tk.flare * std::exp(-f * 6.5)); b.r[i] = trC * sh * 1.16 * trk + rr(k) * (1 - trk); b.trunk[i] = trk * .75; b.across[i] = (C2[i].x - base.x) / trC; }
        b.r = gauss1(b.r, 2, true); V2 Ce = b.C.back(), De = D.back(), Ne = b.N.back(); double re = b.r.back(); out.push_back(std::move(b)); rec(k, Ce, De, Ne, re); q++;
    }
    return out;
}
// ---- the four trees
Pts dome(double cx, double cy, double rx, double rt, double rb, double p, double notch, double depth) {
    Pts o; for (int i = 0; i < 300; i++) { double t = 2 * M_PI * i / 300, c = std::cos(t), s = std::sin(t), X = cx + rx * (c > 0 ? 1 : c < 0 ? -1 : 0) * std::pow(std::abs(c), p), Y = cy - (s > 0 ? rt * std::pow(std::abs(s), p) : -rb * std::pow(std::abs(s), p)); if (Y > cy) Y -= std::exp(-sq((X - cx) / notch)) * rb * depth * clip((Y - cy) / rb, 0, 1); o.push_back({X, Y}); } return o;
}
static Pts ogee() { Pts q = dome(350, 455, 282, 236, 224, .84, 80, .55); for (auto& v : q) if (v.y < 455) v.y -= std::exp(-std::abs(v.x - 350) / 74) * 42 * clip((455 - v.y) / 236, 0, 1); return q; }
static Pts umbrella() { Pts a, b; for (double x : linspace(-1, 1, 241)) { double u = std::abs(x); a.push_back({350 + 300 * x, 450 - 250 * std::pow(1 - std::pow(u, 3.1), .62) - 7 * std::cos(x * 13) * (1 - std::pow(u, 4))}); b.push_back({350 + 300 * x, 450 + 178 * std::pow(1 - std::pow(u, 3.4), .62) - 92 * std::exp(-sq(x / .30))}); } a.insert(a.end(), b.rbegin(), b.rend()); return a; }
static Pts circle_room(double cx, double cy, double r) { Pts o; for (int i = 0; i < 120; i++) { double a = 2 * M_PI * i / 120; o.push_back({cx + r * std::cos(a), cy + r * std::sin(a)}); } return o; }
static Pts arch_room(double d, double down) {   // the arch of layl (TreeArt::field), d mm inside, in the coordinates of its tree, which is drawn `down` mm higher
    Pts L, l{{31 + d, 900}}; for (double t : linspace(0, 1, 50)) { double u = 1 - t; L.push_back(V2{31, 398} * (u * u * u) + V2{31, 233} * (3 * u * u * t) + V2{158.6, 147.2} * (3 * u * t * t) + V2{350, 68} * (t * t * t)); } Pts T = gradient(L); for (size_t i = 0; i < L.size(); i++) { V2 u = T[i] / T[i].len(), p = L[i] + V2{-u.y, u.x} * d; if (p.x < 350) l.push_back(p); }
    for (size_t i = l.size(); i-- > 0;) l.push_back({700 - l[i].x, l[i].y}); for (V2& p : l) p.y += down; return l;
}
const TreeSpec& tree_spec(const std::string& a) {
    static const std::map<std::string, TreeSpec> M = [] {
        std::map<std::string, TreeSpec> m; TreeSpec s; s.art = "mahtut"; s.crown = dome(350, 456, 288, 262, 238, .84, 78, .55); for (V2& q : s.crown) { V2 d = q - V2{350, 446}; q = V2{350, 446} + d * std::min(1.0, 275 / d.len()); } s.room = circle_room(350, 446, 280.5); s.hub = {350, 718}; s.base = {350, 822}; s.trunk = {30, .585, .7, .6, 2}; s.sc = .98; m["mahtut"] = s;
        s.art = "layl"; s.crown = ogee(); s.room = arch_room(11, 14); s.hub = {350, 692}; s.base = {350, 792}; s.trunk = {28, .585, .62, .6, 2}; s.sc = .955; m["layl"] = s; s.art = "najd"; s.crown = umbrella(); s.room = {{46, 180}, {654, 180}, {654, 836}, {46, 836}}; s.hub = {350, 712}; s.base = {350, 828}; s.trunk = {26, .60, .5, .6, 3}; s.sc = .97; m["najd"] = s;
        s.art = "mural"; s.crown = dome(525, 322, 440, 238, 202, .80, 88, .50); s.room = dome(525, 322, 456, 252, 240, .72, 88, 0); s.hub = {525, 556}; s.base = {525, 630}; s.trunk = {34, .585, .8, .6, 2}; s.sc = 1.10; s.arc0 = 2; s.arc1 = 178; s.fan0 = 215; s.fan1 = 175; s.fan2 = 10; m["mural"] = s; return m; }();
    auto i = M.find(a); if (i == M.end()) throw std::runtime_error("unknown tree: " + a); return i->second;
}
json TreePlan::to_json(const Family& f) const {
    json c = json::array(), q = json::array(); for (V2 p : can.P) c.push_back({p.x, p.y});
    for (auto& u : f.all) { Person* p = u.get(); json j{{"id", p->id}, {"kind", p->med() ? "med" : p->leaf() ? "leaf" : "none"}, {"x", p->x}, {"y", p->y}, {"r", p->r}, {"ang", p->ang}}; if (p->med()) { j["w"] = p->w; j["mem"] = p->mem; } if (p->leaf()) { j["L"] = p->L; j["W"] = p->W; j["em"] = p->em; } q.push_back(j); }
    return {{"canopy", c}, {"trunk", {{"trunk_r", trunk.r}, {"exp", trunk.exp}, {"flare", trunk.flare}, {"lead", trunk.lead}, {"sway", trunk.sway}, {"step", trunk.step}}}, {"scale", sc}, {"people", q}};
}
TreePlan TreePlan::from_json(Family& f, const json& j, const TreeSpec& s) {
    TreePlan t; t.trunk = s.trunk; t.sc = s.sc; t.room = s.room; if (j.contains("scale") && j["scale"].is_number()) t.sc = j["scale"].get<double>(); if (j.contains("trunk") && j["trunk"].is_object()) { auto& k = j["trunk"]; t.trunk = {k.at("trunk_r").get<double>(), k.at("exp").get<double>(), k.at("flare").get<double>(), k.at("lead").get<double>(), k.at("sway").get<double>(), k.value("step", 1.0)}; }
    Pts c; for (auto& p : j.at("canopy")) c.push_back({p.at(0).get<double>(), p.at(1).get<double>()}); if (c.size() < 3) throw std::runtime_error("layout without crown"); t.can = Canopy(c);
    std::map<int, Person*> by; for (auto& u : f.all) by[u->id] = u.get(); if (j.at("people").size() != f.size()) throw std::runtime_error("layout belongs to another family");
    for (auto& q : j.at("people")) { auto i = by.find(q.at("id").get<int>()); if (i == by.end()) throw std::runtime_error("layout belongs to another family"); Person* p = i->second; std::string k = q.at("kind"); p->kind = k == "med" ? Person::Med : k == "leaf" ? Person::Leaf : Person::None; auto g = [&](const char* n) { return q.contains(n) ? q[n].get<double>() : 0.0; }; p->x = g("x"); p->y = g("y"); p->r = g("r"); p->ang = g("ang"); p->w = g("w"); p->mem = g("mem"); p->L = g("L"); p->W = g("W"); p->em = g("em"); if (p->parent && p->kind == Person::None) throw std::runtime_error("layout misses somebody"); }
    t.br = limbs(f.root(), s.base, t.trunk); return t;
}
}  // namespace ar
