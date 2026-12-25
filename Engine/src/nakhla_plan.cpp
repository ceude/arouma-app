// The date palm, part 1: sizes of leaflets and plaques, and which man gets which frond.
#include "nakhla.h"
#include "shapes.h"
#include <array>
#include <map>
namespace ar::nakhla {
const Vec XS{0, .07, .17, .28, .40, .52, .64, .76, .87, .95, 1.}, RS{.10, .40, .76, .96, 1., 1., .96, .80, .52, .24, 0.};

Path toranj(double w, double h) {
    double e = h * .62, f = w - e; PB p; auto c = [&](double a, double b, double d, double g, double x, double y) { p.cubicTo(SkScalar(a), SkScalar(b), SkScalar(d), SkScalar(g), SkScalar(x), SkScalar(y)); };
    p.moveTo(SkScalar(-w), 0); c(-w + e * .34, -h * .05, -w + e * .36, -h * .30, -w + e * .44, -h * .48); c(-w + e * .62, -h * .86, -f + e * .02, -h, -f + e * .55, -h); p.lineTo(SkScalar(f - e * .55), SkScalar(-h));
    c(f - e * .02, -h, w - e * .62, -h * .86, w - e * .44, -h * .48); c(w - e * .36, -h * .30, w - e * .34, -h * .05, w, 0); c(w - e * .34, h * .05, w - e * .36, h * .30, w - e * .44, h * .48); c(w - e * .62, h * .86, f - e * .02, h, f - e * .55, h);
    p.lineTo(SkScalar(-f + e * .55), SkScalar(h)); c(-f + e * .02, h, -w + e * .62, h * .86, -w + e * .44, h * .48); c(-w + e * .36, h * .30, -w + e * .34, h * .05, -w, 0); p.close(); return p.detach();
}

/// The highest and lowest points of a name in narrow columns: all that counts for its distance to the edge of a leaflet. Letters with few points are left alone.
Pts skyline(const Pts& p) {
    if (p.size() < 260) return p; double a = 1e9, b = -1e9; for (auto v : p) a = std::min(a, v.x), b = std::max(b, v.x); const int n = 72; std::vector<int> lo(n, -1), hi(n, -1); Pts o; int ia = 0, ib = 0;
    for (int i = 0; i < int(p.size()); i++) { V2 v = p[size_t(i)]; if (v.x < p[size_t(ia)].x) ia = i; if (v.x > p[size_t(ib)].x) ib = i; size_t k = size_t(std::min(n - 1, int((v.x - a) / (b - a + 1e-9) * n))); if (lo[k] < 0 || v.y < p[size_t(lo[k])].y) lo[k] = i; if (hi[k] < 0 || v.y > p[size_t(hi[k])].y) hi[k] = i; }
    o = {p[size_t(ia)], p[size_t(ib)]}; for (int k = 0; k < n; k++) { if (lo[size_t(k)] >= 0) o.push_back(p[size_t(lo[size_t(k)])]); if (hi[size_t(k)] >= 0 && hi[size_t(k)] != lo[size_t(k)]) o.push_back(p[size_t(hi[size_t(k)])]); } return o;
}
// Leaflet sized to its name: every stroke and dot stays 1.15 mm inside the edge. A long name gets a longer leaflet first, then a slightly wider one, and only then smaller letters.
Fit fit_leaf(const std::string& name, const std::string& font, bool la) {
    const double EM = 8.2, mg = 1.15; TextOpt o; o.size = 1; Pts P1 = skyline(control_points(text_path(name, font, o))); double x0 = 1e9, x1 = -1e9; for (auto p : P1) x0 = std::min(x0, p.x), x1 = std::max(x1, p.x);
    auto tryfit = [&](double emin, double lmax, double wmax, Fit& out) {
        double best = 1e300; bool found = false; const int n = 161; double rr[n], r[n];
        for (double em : arange(EM, emin - .01, -.1)) {
            double w = (x1 - x0) * em;
            for (double W : arange(11.2, wmax + .01, .2)) for (double L : arange(std::max(32.5, w + 2 * mg + 3), lmax + .01, .75)) {
                double c = L * W + (EM - em) * 190 + (W - 11.2) * 34 + std::max(0., L - 44) * 9; if (found && c >= best) continue;
                double st = L / (n - 1); for (int i = 0; i < n; i++) r[i] = interp(double(i) / (n - 1), XS, RS) * W / 2;
                for (int i = 0; i < n; i++) { double sl = i == 0 ? (r[1] - r[0]) / st : i == n - 1 ? (r[n - 1] - r[n - 2]) / st : (r[i + 1] - r[i - 1]) / (2 * st); rr[i] = std::max(0., r[i] - mg * std::sqrt(1 + sl * sl)); }
                bool ok = false;
                for (double dx : {.485, .47, .50, .455, .515, .44}) {
                    if (x0 * em + dx * L < 0 || x1 * em + dx * L > L) continue; double lo = -1e9, hi = 1e9;
                    for (auto p : P1) { double u = (p.x * em + dx * L) / st; int i = std::min(n - 2, int(u)); double lim = rr[i] + (rr[i + 1] - rr[i]) * (u - i), y = p.y * em; lo = std::max(lo, -lim - y); hi = std::min(hi, lim - y); if (lo > hi) break; }
                    if (lo <= hi) { ok = true; best = c; found = true; out = {L, W, em}; break; }
                }
                if (ok) break;
            }
        }
        return found;
    };
    Fit f{52, 13.4, 5}; if (tryfit(la ? 7.3 : 7.5, 52, 13.4, f) || tryfit(6.2, 60, 14.2, f) || tryfit(5.7, 84, 15, f) || tryfit(4.6, 84, 15, f)) return f;
    f.L = 84; f.W = 15; f.em = std::max(2., 72 / std::max(1e-6, x1 - x0)); return f;      // a whole sentence: the letters shrink until it fits
}

/// Smallest plaque that keeps the name `need` mm off its outer edge; only when even the widest plaque is too tight the letters get smaller.
Seat fit_plaque(const std::string& name, const std::string& font, double em, double emin, double h, double wmin, double wmax, double need, double tall) {
    TextOpt o; o.size = 1; Region q; q.r = {control_points(text_path(name, font, o))}; Pts Q = q.hull(); double e = em, xa = 1e9, xb = -1e9, my = 0; for (auto p : Q) xa = std::min(xa, p.x), xb = std::max(xb, p.x), my = std::max(my, std::abs(p.y));
    for (;;) {
        if (my * e < h - need * .9) for (double w : arange(std::max(wmin, (xb - xa) * e / 2 + need * .8), wmax + .01, .35)) {
            Pts R = along(toranj(w, h), 160); double lim2 = need * need; bool ok = true;
            for (auto p : Q) { V2 u = p * e; for (size_t i = 0; i < R.size() && ok; i++) { V2 a = R[i], d = R[(i + 1) % R.size()] - a; double t = clip((u - a).dot(d) / (d.dot(d) + 1e-12), 0, 1); V2 g = u - (a + d * t); if (g.dot(g) < lim2) ok = false; } if (!ok) break; }
            if (ok) return {e, w, h};
        }
        if (e <= emin) { if (tall <= 0) return {e, wmax, h}; h += .3; tall -= 1; e = em; continue; }
        e -= .1;
    }
}

static int depth(const Person* p) { int d = 0; for (auto* k : p->kids) d = std::max(d, 1 + depth(k)); return d; }
/// Length of stem the names of one frond need at scale sc.
static double run_len(const Person* g, double sc) {
    auto rows = [&](size_t n) { return n ? 4 + 14 * sc * double((n + 1) / 2 - 1) : 0.; }; size_t n = 0; double L = 0; for (auto* k : g->kids) if (k->kids.empty()) n++; else L += 12.2 + 23 * std::min(sc, 1.6) + rows(k->kids.size()); return L + rows(n);
}

void Plan::build(const Family& f, bool la) {
    latin = la; FN = fonts(la).name; FA = la ? "Fondamento-Regular.ttf" : "Amiri-Regular.ttf"; Person* R = f.root(); if (!R) throw std::runtime_error("the family is empty");
    trunk.clear(); for (Person* p = R;; p = p->kids[0]) { trunk.push_back(p); if (p->kids.size() != 1) break; }
    auto& sons = trunk.back()->kids; int G = int(sons.size()); std::map<std::string, Fit> cache;
    auto leaf = [&](Person* p) { auto i = cache.find(p->name); if (i == cache.end()) i = cache.emplace(p->name, fit_leaf(p->name, FN, la)).first; Item t; t.p = p; t.a = t.a0 = i->second.L; t.b = t.b0 = i->second.W; t.em = t.em0 = i->second.em; return t; };
    // level 0: every grandson has his own frond. 1: sons with few generations below them carry their own frond instead of standing in the crown. 2: childless grandsons share a frond.
    double sc = 1; int level = G > 7 ? 1 : 0;
    for (int round = 0; round < 6; round++) {
        hubs.clear(); stems.clear(); auto holds = [&](Person* p) { return depth(p) <= 2 && run_len(p, sc) <= 250; };
        auto frond = [&](Person* p, int hub, int son) { Stem s; s.head = p; s.hub = hub; s.son = son; for (auto* k : p->kids) if (k->kids.empty()) s.items.push_back(leaf(k)); for (auto* k : p->kids) if (!k->kids.empty()) { Item t; t.p = k; t.plaque = true; s.items.push_back(t); for (auto* q : k->kids) s.items.push_back(leaf(q)); } stems.push_back(std::move(s)); };
        std::function<void(Person*, int, int)> rec = [&](Person* p, int hub, int son) {
            if (holds(p)) { frond(p, hub, son); return; }
            Stem s; s.head = p; s.hub = hub; s.son = son; s.fork = true; for (auto* k : p->kids) if (k->kids.empty()) s.items.push_back(leaf(k)); stems.push_back(std::move(s)); Hub h; h.p = p; h.stem = int(stems.size()) - 1; hubs.push_back(h); int me = int(hubs.size()) - 1; for (auto* k : p->kids) if (!k->kids.empty()) rec(k, me, son);
        };
        Hub heart; hubs.push_back(heart); crown = 0; for (int g = 0; g < G; g++) { Hub h; h.p = sons[size_t(g)]; hubs.push_back(h); crown++; }
        for (int g = 0; g < G; g++) {
            Person* s = sons[size_t(g)]; if (level >= 1 && holds(s)) { hubs[size_t(g + 1)].p = nullptr; frond(s, 0, g); continue; }
            if (s->kids.empty()) { Stem e; e.hub = g + 1; e.son = g; stems.push_back(std::move(e)); continue; }
            size_t bare = 0; for (auto* k : s->kids) bare += k->kids.empty(); bool share = level >= 2 && bare >= 2;
            if (share) { Stem e; e.hub = g + 1; e.son = g; for (auto* k : s->kids) if (k->kids.empty()) e.items.push_back(leaf(k)); stems.push_back(std::move(e)); }
            for (auto* k : s->kids) if (!(share && k->kids.empty())) rec(k, g + 1, g);
        }
        total = 0; for (auto& s : stems) total += int(s.items.size()); int N = int(stems.size()); if (N > 26 && level < 2) { level++; continue; }
        double need = std::min(1.92, std::sqrt(165000. / std::max(1., load()))); if (need < sc * .93 && round < 5) { sc = need; continue; } break;      // smaller lettering: a frond holds more
    }
    // very few fronds: nameless ones stand between and beside them so that the crown is full
    int n = int(stems.size()); if (n < 6) { static const std::vector<std::vector<int>> at{{}, {3}, {2, 4}, {1, 3, 5}, {1, 2, 4, 5}, {1, 2, 3, 4, 5}}; std::vector<Stem> all; size_t k = 0; for (int i = 0; i < 7; i++) { if (k < at[size_t(n)].size() && at[size_t(n)][k] == i) all.push_back(stems[k++]); else { Stem e; e.hub = 0; e.son = i % 5; all.push_back(e); } } for (auto& h : hubs) if (h.stem >= 0) h.stem = at[size_t(n)][size_t(h.stem)]; stems = std::move(all); }
    full = true; for (auto& s : stems) if (s.fork) full = false; if (stems.size() > 26) full = false;
    if (stems.size() > 250) throw std::runtime_error("this family has too many separate branches for the palm sheet");
}
double Plan::load() const { double a = 0; for (auto& s : stems) { if (s.head) a += s.fork ? 2200 : 1500; for (auto& t : s.items) a += t.plaque ? 850 : t.a0 * t.b0; } return a; }

void Plan::size(double sc) {
    SC = sc; SCG = std::min(1.46, std::pow(sc, .6)); double k8 = std::pow(SCG, .8), z = std::min(SC, 1.6); son_w = 17.8 * k8; son_h = 10.9 * k8; g_h = 8.2 * SCG; k_h = (latin ? 6.8 : 7.1) * z; std::map<std::string, Seat> c1, c2;
    // clearances shrink with the plaques once the lettering is smaller than on the standard sheet
    double nh = SCG >= .9 ? 1.2 + 1.3 * SCG : 2.37 * SCG / .9, nk = SC >= .9 ? 1.05 + 1.1 * z : 2.04 * SC / .9;
    // a double-rimmed plaque has one size; only a name that would become too small in it makes it wider
    std::map<std::string, double> c3; auto wide = [&](const std::string& name) { auto i = c3.find(name); if (i != c3.end()) return i->second; double em = 13.2 * k8, nd = 4.3 * std::min(1., SC / .95), low = .55 * em; Seat q = fit_plaque(name, FN, low, low - .01, son_h, son_w, son_w * 1.4, nd); double w = q.w / son_w; c3.emplace(name, w); return w; };
    for (auto& s : stems) {
        if (!s.head) { s.gw = 2; s.gh = g_h; s.gem = 1; }
        else if (s.fork) { s.gw = son_w * .92 * wide(s.head->name); s.gh = son_h * .92; s.gem = 12 * k8; }
        else { auto i = c1.find(s.head->name); if (i == c1.end()) { double em = (latin ? 8.4 : 9.4) * SCG, wm = (latin ? 21 : 18.5) * SCG; Seat q = fit_plaque(s.head->name, FN, em, 7.6 * SCG, g_h, 12. * SCG, wm, nh); if (q.w >= wm - 1e-9) q = fit_plaque(s.head->name, FN, 7.6 * SCG, 5.2 * SCG, g_h, wm, wm * 1.35, nh); i = c1.emplace(s.head->name, q).first; } s.gem = i->second.em; s.gw = i->second.w; s.gh = i->second.h; }
        for (auto& t : s.items) {
            if (!t.plaque) { t.a = t.a0 * SC; t.b = t.b0 * SC; t.em = t.em0 * SC; continue; }
            auto i = c2.find(t.p->name); if (i == c2.end()) { double wm = (latin ? 20. : 19.) * z; Seat q = fit_plaque(t.p->name, FN, (latin ? 7.2 : 8.1) * z, (latin ? 6.8 : 7.5) * z, k_h, 9.2 * z, wm, nk, 3); if (q.w >= wm - 1e-9 && q.em <= (latin ? 6.8 : 7.5) * z) q = fit_plaque(t.p->name, FN, (latin ? 6.8 : 7.5) * z, 5. * z, k_h, wm, wm * 1.35, nk); i = c2.emplace(t.p->name, q).first; } t.a = i->second.w; t.b = i->second.h; t.em = i->second.em;
        }
    }
    for (size_t g = 0; g < hubs.size(); g++) if (hubs[g].p && hubs[g].stem < 0) hubs[g].w = son_w * wide(hubs[g].p->name), hubs[g].h = son_h; else if (hubs[g].stem >= 0) hubs[g].w = stems[size_t(hubs[g].stem)].gw, hubs[g].h = stems[size_t(hubs[g].stem)].gh;
}

void hub_place(const Plan& p, Hub& h) {       // a son's plaque sits on an ellipse round the heart, a little higher at the very top
    double q = std::pow(p.SCG, .6), m = h.m / 57.29577951, z = (h.m - 90) / 26; h.x = HX + 55 * q * h.rad * std::cos(m); h.y = HY - (53 * q * h.rad + 15 * std::exp(-z * z)) * std::sin(m);
}
void stem_curve(const Plan& p, Stem& s) {
    static const std::array<double, M> PW = [] { std::array<double, M> a; for (int k = 0; k < M; k++) a[size_t(k)] = std::pow(k * DS / 330., 1.7); return a; }();
    const Hub& h = p.hubs[size_t(s.hub)]; double sg = std::cos(s.th / 57.29577951) >= 0 ? 1 : -1, x = h.x, y = h.y, pc = 0, ps = 0;
    for (int k = 0; k < M; k++) { double a = (s.th - sg * s.D * PW[size_t(k)]) / 57.29577951, c = std::cos(a), n = -std::sin(a); if (k) x += (c + pc) / 2 * DS, y += (n + ps) / 2 * DS; pc = c; ps = n; s.x[k] = x; s.y[k] = y; s.ph[k] = a; }
}
void Plan::curves() {
    for (auto& h : hubs) if (h.p && h.stem < 0) hub_place(*this, h);
    for (auto& s : stems) { Hub& h = hubs[size_t(s.hub)]; if (h.stem >= 0) { auto& f = stems[size_t(h.stem)]; int k = int(f.rm / DS); h.x = f.x[k]; h.y = f.y[k]; } stem_curve(*this, s); }      // a fork always comes before the fronds that start at it
}
std::vector<std::array<double, 3>> Plan::obstacles() const {
    std::vector<std::array<double, 3>> o; for (int y = 6; y < 330; y += 14) o.push_back({HX, HY + y, 35}); for (int x : {-36, -18, 18, 36}) o.push_back({HX + x, 718, 25}); for (int s : {-1, 1}) for (auto& d : {std::array<double, 3>{50, 62, 17}, {56, 84, 20}, {56, 106, 20}, {54, 126, 17}}) o.push_back({HX + s * d[0], HY + d[1], d[2]}); return o;
}
}  // namespace ar::nakhla
