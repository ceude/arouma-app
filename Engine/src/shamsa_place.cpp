// Placement inside given rings: one linear program puts every father over his own children, then every cell gets its width and every name its size.
#include "shamsa.h"
#include "shamsa_lp.h"
#include <algorithm>
namespace ar::shamsa {
using S = size_t;
static std::string face(const std::string& n, bool latin) {
    std::vector<std::string> F = latin ? std::vector<std::string>{"Fondamento-Italic.ttf", "Amiri-Bold.ttf"} : std::vector<std::string>{"Amiri-Bold.ttf", "Fondamento-Italic.ttf"}; if (latin == has_arabic(n) && has_arabic(n) != has_latin(n)) std::swap(F[0], F[1]);
    for (auto& f : F) if (font_covers(n, f)) return f; return "Amiri-Bold.ttf";
}
static Path centred(const Path& p) { auto b = tight(p); return moved(p, -(b.left() + b.right()) / 2, -(b.top() + b.bottom()) / 2); }
static Path on_two_lines(const std::string& n, const std::string& font) {   // broken at the space that gives the most even lines; empty if there is none
    TextOpt o; o.size = 1; o.baseline = true; double best = 1e9; Path r; for (S i = n.find(' '); i != std::string::npos; i = n.find(' ', i + 1)) { if (i == 0 || i + 1 >= n.size()) continue; Path a = text_path(n.substr(0, i), font, o), b = text_path(n.substr(i + 1), font, o); double w = std::max(tight(a).width(), tight(b).width()); if (w < best) { best = w; PB q; q.setFillType(a.getFillType()); q.addPath(a); q.addPath(moved(b, 0, .95)); r = q.detach(); } } return r.isEmpty() ? r : centred(r);
}
static Pts hull_of(const Path& t) { Region g; g.r.emplace_back(); for (auto& r : rings(t, 8, 8)) g.r[0].insert(g.r[0].end(), r.begin(), r.end()); return g.r[0].empty() ? Pts{} : g.hull(); }
static std::pair<double, double> reach_of(const Pts& H) { double br = 1e9, bs = 1e9, bd = 0; for (int i = -6; i <= 6; i++) { double dy = .02 * i, m = 0; for (auto& q : H) m = std::max(m, std::hypot(q.x, q.y - dy)); if (m + std::abs(dy) * .35 < bs) bs = m + std::abs(dy) * .35, br = m, bd = dy; } return {br, bd}; }
Kin::Kin(Family& fam, bool latin_) : f(fam), latin(latin_) {
    if (f.size() == 0) throw std::runtime_error("The family is empty."); int n = int(f.size()); for (int i = 0; i < n; i++) ix[f.all[S(i)].get()] = i, G = std::max(G, f.all[S(i)]->gen); lv.resize(S(G == 2 ? 4 : std::max(G, 4) + 1));   // rings of names only where there are names; the last one may be empty and holds the palms
     for (auto* p : walk(f.root())) lv[S(p->gen)].push_back(p);
    house.assign(S(n), -1); NS = int(f.root()->kids.size()); for (int s = 0; s < NS; s++) for (auto* p : walk(f.root()->kids[S(s)])) house[S(at(p))] = s;
    for (int i = 0; i < n; i++) { auto& p = *f.all[S(i)]; if (p.name.find_first_not_of(' ') == std::string::npos) throw std::runtime_error("A person has no name."); font_of.push_back(face(p.name, latin)); TextOpt o; o.size = 1; Path t = text_path(p.name, font_of.back(), o); auto b = tight(t); h.push_back(b.height()); w.push_back(b.width()); hull.push_back(hull_of(t)); if (hull.back().empty()) throw std::runtime_error("This name cannot be written: " + p.name); auto best = reach_of(hull.back()); Path u = t; Pts H = hull.back(); if (p.name.find(' ') != std::string::npos) { Path q = on_two_lines(p.name, font_of.back()); if (!q.isEmpty()) { auto z = reach_of(hull_of(q)); if (z.first < best.first * .9) best = z, u = q, H = hull_of(q); } } for (auto& v : H) v.x *= NARROW; auto thin = reach_of(H); reach2.push_back(thin.first); rise2.push_back(thin.second); reach.push_back(best.first); rise.push_back(best.second); flat.push_back(t); round.push_back(u); }
}
Pts tag_points(const Row& r, double hw, double d) {
    double t = std::tan(rad(hw)), k = 1.25 * d; auto s = [&](double x) { return std::max(.4, x * t - d); }; double w1 = s(r.r1), w2 = s(r.r2), n = std::min(.98, .42 * w1);
    return {{r.r0 + k, -n + d * .3}, {r.r1 + k * .2, -w1}, {r.r2 - k * .1, -w2}, {r.r3 - k, -.25}, {r.r3 - k, .25}, {r.r2 - k * .1, w2}, {r.r1 + k * .2, w1}, {r.r0 + k, n - d * .3}};
}
double medal_room(double R) { double k = std::sqrt(R / 16.4); return .945 * (R - 1.15 * k - .45 - .9 * k) - .8 * k; }

/// Room one man needs in his ring, in degrees.
double need(const Kin& k, const Ring& g, const Person* p, const Try& t) {
    auto& r = g.rows[0]; if (!g.tag) return g.two() ? g.pitch : deg((2 * r.r1 + 1.7) / r.r0); if (g.two()) return g.pitch;
    int i = k.at(p); double em = std::min(g.em * t.k4, (g.len > 0 ? g.len : r.r3 - r.r0 - 10.5) / k.w[S(i)]); return deg(std::max(t.minw, k.h[S(i)] * em + 2.5) / (r.r1 * .7 + r.r2 * .3));
}
/// Places everybody. U = pitch between brothers in the outer ring (degrees). False: there is no room this way.
bool solve(const Kin& k, Plan& P, const Try& t, bool only_test, const std::function<void()>& tick) {
    if (k.f.size() == 1) { P.at.assign(1, {}); P.div.clear(); P.cost = 0; P.rings.back().pitch = t.U; return true; }   // the founder alone in the middle of the tray
    Program Q; int G = int(k.lv.size()) - 1, NS = k.NS; auto& sons = k.lv[2]; std::vector<Person*> fam; for (auto* p : k.lv[S(G - 1)]) if (!p->kids.empty()) fam.push_back(p); auto R = [&](int g) -> const Ring& { return P.rings[S(g - 3)]; }; const Ring& last = P.rings.back(); bool two = last.two(), wide = !P.dense;
    std::vector<int> v(k.f.size(), -1); for (int g = 3; g < G; g++) for (auto* p : k.lv[S(g)]) v[S(k.at(p))] = Q.var(); std::unordered_map<const Person*, int> comb; for (auto* f : fam) comb[f] = Q.var(); std::vector<int> dv; for (int i = 0; i < NS; i++) dv.push_back(Q.var()); for (auto* s : sons) v[S(k.at(s))] = Q.var(); int own = int(Q.c.size());
    double U = t.U, step = 360. / std::max(1, NS); auto me = [&](const Person* p) { return Program::of(v[S(k.at(p))]); }; auto div = [&](int s) { return Program::of(dv[S(s)]); }; auto span = [&](const Person* f) { return (double(f->kids.size()) - 1) * U; };
    auto first = [&](const Person* f) { auto c = comb.find(f); return c != comb.end() ? Program::of(c->second) : me(f->kids.front()); }; auto lst = [&](const Person* f) { auto c = comb.find(f); return c != comb.end() ? Program::of(c->second) + span(f) : me(f->kids.back()); };
    double edge = two ? U : U * .5, small = NS <= 5 ? 12. : 60. / NS;
    int nf = int(fam.size()); double mean = 360 - nf * U; for (auto* f : fam) mean -= span(f); mean /= std::max(1, nf); auto house = [&](const Person* p) { return k.house[S(k.at(p))]; };
    for (int i = 0; i < nf; i++) { auto *f = fam[S(i)], *g = fam[S((i + 1) % nf)]; double w = i == nf - 1 ? 360 : 0; if (house(f) == house(g) && nf > 1) { Q.before(lst(f), first(g) + w, U + t.gmin); Q.near(first(g) - first(f) + (w - span(f) - U - std::min(mean, t.gmin * 1.8)), .10); } }
    for (int i = 0; i < NS; i++) {   // the divider stands between the last child of one house and the first of the next, in every ring
        int n = (i + 1) % NS; double w = i == NS - 1 ? 360 : 0; Person *a = nullptr, *b = nullptr; for (auto* f : fam) { if (house(f) == i) a = f; if (house(f) == n && !b) b = f; } if (a) Q.before(lst(a), div(i), edge + t.Dv / 2); if (b) Q.before(div(i), first(b) + w, edge + t.Dv / 2); Q.before(div(i), div(n) + w, small);
        if (G == 5 && wide) { Person *c = nullptr, *d = nullptr; for (auto* p : k.lv[4]) { if (house(p) == i) c = p; if (house(p) == n && !d) d = p; } if (c) Q.before(me(c), div(i), need(k, R(4), c, t) / 2 + .75); if (d) Q.before(div(i), me(d) + w, need(k, R(4), d, t) / 2 + .75); }
        if (!wide && a && b) Q.near(first(b) - lst(a) + (w - 2 * edge - t.Dv), 2.0);       // keep the dividers equally narrow
    }
    for (int i = 0; i < NS; i++) { auto a = me(sons[S(i)]), b = me(sons[S((i + 1) % NS)]); double w = i == NS - 1 ? 360 : 0; Q.before(a, b + w, t.free ? deg((2 * P.s_R + (NS <= 5 ? 9 : 4)) / P.r_s) : step - 1e-6); Q.near(b - a + (w - step), 3.0); }   // the sons stand at an even step; only a very lopsided family may push them apart
    for (int g = 3; g < G; g++) {   // inner rings: room for each name, close to the middle of a man's own children
        auto& L = k.lv[S(g)]; int n = int(L.size()); if (!n) continue; const Ring& r = R(g); int big = Q.var(g == 3 ? 12 : 60);
        auto apart = [&](int i) { auto *p = L[S(i)], *q = L[S((i + 1) % n)]; double d = (need(k, r, p, t) + need(k, r, q, t)) / 2; if (g == 3 && p->parent != q->parent) d += deg((P.mode == "rings" ? 2 + 3 * t.yard : 5) / r.rows[0].r0); if (g > 3 && p->parent != q->parent) d += deg(2 * t.yard / r.rows[0].r0); if (g > 3 && house(p) != house(q)) d += P.mode == "rings" ? deg(2 / r.rows[0].r0) : 1.3; if (r.two() && i == n - 1 && n % 2) d += r.pitch; return d; };
        Vec near_; double wide_ = 360; int far = 0; for (int i = 0; i < n; i++) { bool kin = L[S(i)]->parent == L[S((i + 1) % n)]->parent && i + 1 < n; near_.push_back(std::min(360. / n, apart(i) * (r.tag && !r.two() ? 1.5 : 1.22))); if (kin) wide_ -= near_.back(); else far++; } wide_ /= std::max(1, far);   // brothers stand side by side; free room goes between the children of different fathers
        for (int i = 0; i < n; i++) {
            auto *p = L[S(i)], *q = L[S((i + 1) % n)]; double w = i == n - 1 ? 360 : 0, d = apart(i); if (n > 1) { Q.before(me(p), me(q) + w, d); bool kin = p->parent == q->parent && i + 1 < n; Q.near(me(q) - me(p) + (w - (kin ? near_[S(i)] : wide_)), kin ? .5 : .06); } if (!p->kids.empty()) Q.near(me(p) - first(p) * .5 - lst(p) * .5, g == 3 ? 1.6 : 1.0, big);
        }
    }
    int big = Q.var(6); for (auto* s : sons) if (!s->kids.empty()) Q.near(me(s) - first(s) * .5 - lst(s) * .5, .6, big);
    if (t.lanes) for (int g = 2; g < G; g++) {   // arcs of neighbouring fathers never touch: lo and hi hold a father and all his children
        double gap = deg((P.mode == "rings" ? 3.4 : g == G - 1 ? (P.dense ? 3.0 : 6.0) : g == 2 ? 7.0 : 4.5) / R(g + 1).link); { auto& c = R(g + 1); auto& o = c.rows[0]; gap = std::max(gap, t.yard * (g + 1 < G && c.tag && !c.two() ? deg(std::max(t.minw, 1.15 * c.em * t.k4 + 2.5) * .5 / o.r1) : c.tag ? (g + 1 == G ? U : c.pitch) * (c.two() ? 1. : .5) : deg(o.r1 / o.r0))); } std::vector<std::pair<int, int>> E; for (auto* f : k.lv[S(g)]) if (!f->kids.empty()) { int lo = Q.var(), hi = Q.var(); E.push_back({lo, hi}); Q.before(Program::of(lo), me(f), 0); Q.before(Program::of(lo), first(f), 0); Q.before(me(f), Program::of(hi), 0); Q.before(lst(f), Program::of(hi), 0); }
        if (E.size() > 1) for (S i = 0; i < E.size(); i++) { S j = (i + 1) % E.size(); Q.before(Program::of(E[i].second), Program::of(E[j].first) + (j ? 0. : 360.), gap); }
    }
    if (!Q.feasible()) return false; if (only_test) return true;
    if (NS) { int o = v[S(k.at(sons[0]))]; Q.le0(Program::of(o)); Q.le0(Program::of(o, -1)); } for (int i = 0; i < own; i++) Q.le0(Program::of(i) + -800.), Q.le0(Program::of(i, -1) + -400.);
    std::vector<double> x; if (!Q.solve(x, P.cost, tick)) return false; double m0 = 0; for (int i = 0; i < NS; i++) m0 += x[S(v[S(k.at(sons[S(i)]))])] - step * i; m0 /= std::max(1, NS);
    P.at.resize(k.f.size()); for (S i = 0; i < v.size(); i++) if (v[i] >= 0) P.at[i].pos = x[S(v[i])] - m0; for (auto* f : fam) for (S j = 0; j < f->kids.size(); j++) P.at[S(k.at(f->kids[j]))].pos = x[S(comb[f])] + double(j) * U - m0; P.div.clear(); for (int d : dv) P.div.push_back(x[S(d)] - m0); P.rings.back().pitch = U; return true;
}
double gap(double a, double b) { return std::abs(pymod(a - b + 180, 360) - 180); }
/// Turns running coordinates into sheet angles and gives every cell its row and its width.
void widths(const Kin& k, Plan& P, const Try& t) {
    double A0 = 90 - 180. / std::max(1, k.NS); auto TH = [&](double u) { return k.latin ? 180 - A0 - u : A0 + u; };   // a palm, not a name, stands on the vertical axis; readers of Latin letters go round the other way
    for (auto& s : P.at) s.ang = TH(s.pos); for (auto& d : P.div) d = TH(d); int G = int(k.lv.size()) - 1; auto A = [&](const Person* p) -> Spot& { return P.at[S(k.at(p))]; };
    // which brother stands in the near row and which in the far one: strictly by turns along each house, starting so that the tall names get the wider far row
    Ring& L = P.rings.back(); if (L.two()) for (int s = 0; s < k.NS; s++) { std::vector<Person*> K; for (auto* f : k.lv[S(G - 1)]) if (k.house[S(k.at(f))] == s) K.insert(K.end(), f->kids.begin(), f->kids.end()); double sc[2] = {0, 0}; for (S i = 0; i < K.size(); i++) sc[i % 2] += std::max(0., k.h[S(k.at(K[i]))] - 1.12); S z = sc[0] <= sc[1] ? 0 : 1; for (S i = 0; i < K.size(); i++) A(K[i]).row = i % 2 == z ? 0 : 1; }
    for (int g = 3; g < G; g++) {
        Ring& r = P.rings[S(g - 3)]; auto& K = k.lv[S(g)]; if (!r.tag || K.empty()) continue; int n = int(K.size()); double rm = r.rows[0].r1 * .7 + r.rows[0].r2 * .3;
        if (r.two()) { for (int i = 0; i < n; i++) A(K[S(i)]).row = i % 2; for (int i = 0; i < n; i++) { double a = r.pitch * 1.3; auto& s = A(K[S(i)]); double o = r.rows[S(s.row)].r1; if (n > 1) for (int d : {1, n - 1}) { auto& q = A(K[S((i + d) % n)]); a = std::min(a, q.row == s.row ? gap(q.ang, s.ang) / 2 - deg(.5 / o) : gap(q.ang, s.ang) - deg((.1 + .5 * (r.line + r.contour())) / o)); } if (n > 2) for (int d : {2, n - 2}) a = std::min(a, gap(A(K[S((i + d) % n)]).ang, s.ang) / 2 - deg(.4 / o)); s.hw = a; } continue; }
        // every cell gets what its own name needs plus half of the free space on that side
        Vec sl; for (int i = 0; i < n; i++) sl.push_back((n == 1 ? 360 : pymod(A(K[S((i + 1) % n)]).pos - A(K[S(i)]).pos, 360)) / 2 - (need(k, r, K[S(i)], t) + need(k, r, K[S((i + 1) % n)], t)) / 4);
        for (int i = 0; i < n; i++) { double q = need(k, r, K[S(i)], t) / 2; A(K[S(i)]).hw = std::min(q + std::min(sl[S(i)], sl[S((i + n - 1) % n)]), std::max(deg((r.cap > 0 ? r.cap : P.dense ? 8.4 : 9.6) / rm), q)) - deg(.75 / rm); }
    }
    if (!L.tag) return; std::vector<Person*> near, far; for (auto* p : k.lv[S(G)]) (A(p).row ? far : near).push_back(p); double U = L.pitch;
    auto half = [&](const std::vector<Person*>& I, double cap, double g, double r) { Vec o; for (auto* p : I) { double a = A(p).ang, m = cap; for (auto* q : I) if (q != p) m = std::min(m, gap(a, A(q).ang) * .5); for (double b : P.div) m = std::min(m, gap(a, b) - deg(3 / r)); o.push_back(std::min(m - deg(g / 2 / r), cap)); } return o; };
    if (!L.two()) { double rO = (L.rows[0].r0 + L.rows[0].r1 + L.rows[0].r2 + L.rows[0].r3) / 4; auto o = half(near, deg((L.cap > 0 ? L.cap : 12.4) / rO), P.mode == "rings" ? 1.4 : 2.0, L.rows[0].r1); for (S i = 0; i < near.size(); i++) A(near[i]).hw = o[i]; return; }
    for (auto* p : near) { double a = A(p).ang, m = U * 1.12; for (auto* q : far) m = std::min(m, gap(a, A(q).ang)); for (auto* q : near) if (q != p) m = std::min(m, gap(a, A(q).ang) / 2 + .1); for (double b : P.div) m = std::min(m, gap(a, b) - (P.mode == "rings" ? .3 : .5)); A(p).hw = m - deg((P.mode == "rings" ? .1 + .5 * (L.line + L.contour()) : .95) / (P.mode == "rings" ? L.rows[0].r0 : 218)); }   // the near cell stops short of the stalks that climb to the far row on either side
    auto o = half(far, U, .2 + L.contour(), P.mode == "rings" ? L.rows[1].r0 : 275); for (S i = 0; i < far.size(); i++) A(far[i]).hw = o[i];
}
/// Largest even size and quietest place of a name inside its tag. The tag is convex, so only the hull of the letters matters.
/// foot: how far the letters stay away from the pointed foot, where the bead of the link sits.
static void seat(const Pts& H, const Pts& cell, bool flip, double rm, double foot, double emax, double emin, double m0, Spot& s) {
    struct Side { V2 n; double c, h; }; std::vector<Side> E; double sg = flip ? -1 : 1, x0 = 1e9, x1 = -1e9; for (S i = 0; i < cell.size(); i++) { V2 a = cell[i], d = (cell[(i + 1) % cell.size()] - a).unit(), n{d.y, -d.x}; double h = -1e9; for (auto& q : H) h = std::max(h, sg * n.dot(q)); E.push_back({n, n.dot(a), h}); x0 = std::min(x0, a.x); x1 = std::max(x1, a.x); }
    double mid = (x0 + x1) / 2 + rm, low = 1e9; for (auto& q : H) low = std::min(low, sg * q.x); auto in = [&](double em, double sx, double dx, double dy, double m) { if (mid + dx + low * em * sx < x0 + foot) return false; for (auto& e : E) { double h = e.h; if (sx != 1) { h = -1e9; for (auto& q : H) h = std::max(h, sg * (e.n.x * q.x * sx + e.n.y * q.y)); } if (h * em + e.n.x * (mid + dx) + e.n.y * dy > e.c - m - 1e-9) return false; } return true; };
    auto look = [&](double e0, double e1, double m, double sx, double st) { for (double em = e0; em >= e1 - 1e-6; em -= st) for (double dx : {0, 1, 2, 3, -1, 4, 5, -2, 6}) for (double dy : {0., .3, -.3, .6, -.6, .9, -.9}) if (in(em, sx, dx, dy, m)) { s.em = em; s.dx = mid + dx; s.dy = dy; s.sx = sx; return true; } return false; };
    double soft = emax - emin < 4 ? emin + .62 * (emax - emin) : emin + 2;   // first a comfortable margin, then a slightly smaller margin before the letters shrink any further
    if (look(emax, soft, m0, 1, .1) || look(soft + .6, emin + .2, m0 * .62, 1, .1) || look(emin + .6, emin, m0 * .45, 1, .1)) return;
    for (double sx : {.94, .88}) if (look(emin, emin * .9, m0 * .45, sx, .1)) return;   // a long name is written a little narrower, then smaller
    if (!look(emin, .5, m0 * .45, .88, .05)) s.em = .5, s.dx = mid, s.dy = 0, s.sx = 1;
}
void seat_round(const Kin& k, int i, double room, double top, Spot& s) {
    double a = room / k.reach[S(i)], b = std::min(5.4, room / k.reach2[S(i)]); s.sx = 1; s.em = std::min(top, a); s.dy = -k.rise[S(i)] * s.em; if (s.em < 5.4 && b > a) s.sx = NARROW, s.em = std::min(top, b), s.dy = -k.rise2[S(i)] * s.em;
}
double son_room(const Plan& P, double& top) { double q = P.s_R / 21.6; top = 18.5 * std::pow(q, .7); return .93 * (P.s_R - 5 * q) - .9 * q; }
void seat_names(const Kin& k, Plan& P) {
    for (S i = 0; i < P.at.size(); i++) {
        auto* p = k.f.all[i].get(); Spot& s = P.at[i]; s.sx = 1; s.dx = 0; if (p->gen == 1) continue;
        if (p->gen == 2) { double top, room = son_room(P, top); seat_round(k, int(i), room, top, s); continue; }
        if (P.column()) { seat_round(k, int(i), medal_room(P.s_R), 34, s); continue; }
        auto& r = P.rings[S(p->gen - 3)]; auto& c = r.rows[S(std::min(s.row, int(r.rows.size()) - 1))]; if (!r.tag) { seat_round(k, int(i), medal_room(c.r1), r.emcap, s); continue; }
        seat(k.hull[i], tag_points(c, s.hw), upside(s.ang), r.gen == int(k.lv.size()) - 1 ? .4 : .2, .25 + 1.12 * r.bead + .3, r.emax[S(s.row) % r.emax.size()], r.emin, r.margin, s);
    }
}
std::vector<int> stack_arcs(const Kin& k, Plan& P) {
    // A father whose sons were shifted sideways past his neighbour's stem needs his own arc further out than the neighbour's.
    std::vector<int> out; for (auto& s : P.at) s.level = 0;
    for (S g = 3; g < k.lv.size(); g++) {
        Ring& r = P.rings[g - 3]; r.levels = 1; struct H { Person* p; double f, a, b; }; std::vector<H> V; for (auto* p : k.lv[g - 1]) if (!p->kids.empty()) V.push_back({p, P.at[S(k.at(p))].pos, P.at[S(k.at(p->kids.front()))].pos, P.at[S(k.at(p->kids.back()))].pos}); S n = V.size(); double q = deg(3.2 / r.link); std::vector<std::vector<int>> below(n); std::vector<int> L(n, -1);
        for (S i = 0; i < n; i++) for (S j = 0; j < n; j++) for (double w : {0., 360.}) { double fj = V[j].f + w, aj = V[j].a + w; if (i == j || fj <= V[i].f || fj - V[i].f > 330) continue; if (V[i].b > fj - q) below[i].push_back(int(j)); else if (aj < V[i].f + q) below[j].push_back(int(i)); }   // below[x]: arcs that must lie further in than x
        std::function<int(int, int)> lev = [&](int i, int d) -> int { if (L[S(i)] >= 0) return L[S(i)]; if (d > int(n)) return 1000; int m = 0; for (int j : below[S(i)]) m = std::max(m, lev(j, d + 1) + 1); return L[S(i)] = m; }; int top = 0; for (S i = 0; i < n; i++) { int l = lev(int(i), 0); top = std::max(top, l); P.at[S(k.at(V[i].p))].level = l; } r.levels = top + 1; out.push_back(top >= 900 ? 0 : top + 1);
    }
    return out;
}
/// One word of more than 20 letters is small in every plan: it does not decide whether the sheet can be made.
static bool endless(const std::string& t) { int n = 0; for (char32_t c : code_points(t)) if (c == U' ') n = 0; else if (++n > 20) return true; return false; }
double smallest_letter(const Kin& k, const Plan& P) { double m = 1e9; for (S i = 0; i < P.at.size(); i++) if (k.f.all[i]->gen > 1 && !endless(k.f.all[i]->name)) m = std::min(m, P.at[i].em); return m; }
V2 in_column(const Plan& P, int gen) {
    double n = double(P.at.size()), a = P.r_c, b = P.s_R, step = P.r_s + b - a, y = CY - (2 * a + (n - 1) * step) / 2 + a; return {CX, gen == 1 ? y : y + P.r_s + (gen - 2) * step};   // step: from son to son
}
int gates(const Kin& k, const Plan& P) {
    int n = 0; if (P.column()) return 0; for (S g = 3; g < k.lv.size(); g++) { auto& r = P.rings[g - 3]; for (auto* f : k.lv[g - 1]) if (!f->kids.empty()) { bool in = false; for (auto* p : k.lv[g]) { auto& s = P.at[S(k.at(p))]; double d = gap(s.ang, P.at[S(k.at(f))].ang), h = r.tag ? s.hw : deg(r.rows[S(s.row) % r.rows.size()].r1 / r.rows[0].r0); if (p->parent != f && d < h * .75) in = true; } n += in; } } return n;
}
}  // namespace ar::shamsa
