// The date palm, part 3: from the plan to the final shapes. Leaflets stretch into free room, names are seated, stems get their length, nameless fronds fill gaps.
#include "nakhla_draw.h"
#include "kit.h"
#include <algorithm>
#include <map>
namespace ar::nakhla {
V2 Bend::operator()(V2 q) const {
    double t = q.x / L, o = -sag * 4 * t * (1 - t), d = -sag * 4 * (1 - 2 * t) / L * side, k = 1 / std::hypot(1, d), y = q.y * k + side * o, x = q.x - q.y * d * k; return {b.x + u.x * (1 + x) - u.y * y, b.y + u.y * (1 + x) + u.x * y};
}
Bend bend(V2 b, V2 u, int sd, double sag, double L) { return {b, u, sag, L, sd > 0 ? 1 : -1}; }

// ---- distances between outlines, exact below `cap`
static double seg_gap(V2 a, V2 b, V2 c, V2 d) {
    V2 u = b - a, v = d - c; double k = u.cross(v); if (std::abs(k) > 1e-12) { double s = (c - a).cross(v) / k, t = (c - a).cross(u) / k; if (s >= 0 && s <= 1 && t >= 0 && t <= 1) return 0; } return std::min({seg_dist(a, c, d), seg_dist(b, c, d), seg_dist(c, a, b), seg_dist(d, a, b)});
}
static double gap(const Pts& A, bool ca, const Box& ba, const Pts& B, bool cb, const Box& bb, double cap) {
    if (!ba.grown(cap).hits(bb) || A.empty() || B.empty()) return cap; Box win = bb.grown(cap), wib = ba.grown(cap); double m = cap; std::vector<int> J; size_t nb = B.size() - (cb ? 0 : 1), na = A.size() - (ca ? 0 : 1);
    auto near = [](V2 a, V2 b, const Box& w) { return std::max(a.x, b.x) >= w.x0 && std::min(a.x, b.x) <= w.x1 && std::max(a.y, b.y) >= w.y0 && std::min(a.y, b.y) <= w.y1; }; for (size_t j = 0; j < nb; j++) if (near(B[j], B[(j + 1) % B.size()], wib)) J.push_back(int(j));
    if (!J.empty()) for (size_t i = 0; i < na; i++) { V2 a = A[i], b = A[(i + 1) % A.size()]; if (!near(a, b, win)) continue; for (int j : J) { V2 c = B[size_t(j)], d = B[(size_t(j) + 1) % B.size()]; if (std::min(a.x, b.x) - std::max(c.x, d.x) > m || std::min(c.x, d.x) - std::max(a.x, b.x) > m || std::min(a.y, b.y) - std::max(c.y, d.y) > m || std::min(c.y, d.y) - std::max(a.y, b.y) > m) continue; m = std::min(m, seg_gap(a, b, c, d)); if (m <= 0) return 0; } }
    if (cb && inside(B, A[0])) return 0; if (ca && inside(A, B[0])) return 0; return m;
}
double line_gap(const Pts& l, const Pts& p) { return gap(l, false, bounds(l), p, true, bounds(p), 1e6); }
static double common(const Pts& a, const Pts& b) { return (Region::from(a) & Region::from(b)).area(); }
static Pts outline_of(const Path& p) { auto r = rings(p, 6, 6); return r.empty() ? Pts() : r[0]; }
static Pts box_pts(double x, double y, double w, double h) { return {{x - w, y - h}, {x + w, y - h}, {x + w, y + h}, {x - w, y + h}}; }

V2 Grove::at(int i, double s) const { auto& t = P.stems[size_t(i)]; double k = clip(s / DS, 0, M - 1); int a = std::min(M - 2, int(k)); double u = k - a; return {t.x[a] + (t.x[a + 1] - t.x[a]) * u, t.y[a] + (t.y[a + 1] - t.y[a]) * u}; }
double Grove::rim(Rank r) const { return r == Father ? .70 * q : r == Head ? .85 * q : r == Son ? 1.0 * q : 1.5; }
double Grove::band(Rank r) const { return r == Son ? 1.05 * q : r == Founder ? .9 : 0; }
Str Grove::font(const Str& name) const { return kit::face(name, P.FN); }

Grove::Grove(const Plan& p, int n, const Str& founder, const Str& note) : P(p), people(n), q(std::min(1., p.SC / .95)) {
    for (int i = 0; i < int(P.stems.size()); i++) if (P.hubs[size_t(P.stems[size_t(i)].hub)].stem < 0) crown.push_back(i);
    rich = people < 200 ? clip((20 - double(crown.size())) / 7, 0, 1) : 0; hang(); stretch(); write_names(); plates(founder, note); run_stems(); fill_gaps();
}

void Grove::hang() {
    PyRandom rn(int64_t(11)); int z = 0; for (int i = 0; i < int(P.stems.size()); i++) for (auto& t : P.stems[size_t(i)].items) {
        int me = z++; if (t.plaque) { Plaque m; m.p = t.p; m.rank = Father; m.stem = i; m.s = t.s; V2 c = at(i, t.s); m.x = c.x; m.y = c.y; m.w = t.a; m.h = t.b; m.em = t.em; plaques.push_back(m); continue; }
        Blade b; b.item = me; b.word = t.word; b.p = t.p; b.stem = i; b.s = t.s; b.sd = t.sd; b.th = t.th; b.b = at(i, t.s); b.L = b.L0 = t.a; b.W = t.b; b.em = t.em; b.u = {std::cos(t.th), -std::sin(t.th)}; rn.uniform(.85, 1.1); b.seed = rn.random(); blades.push_back(b);
    }
}

static void shape_blade(Blade& b, double L) {
    PyRandom st(int64_t(b.item)), sg(int64_t(b.item + 7)); b.L = L; b.map = bend(b.b, b.u, b.sd, 1.8 * sg.uniform(.85, 1.1), L); b.up.clear(); b.dn.clear();
    for (size_t k = 0; k < XS.size(); k++) b.up.push_back({XS[k] * L, -RS[k] * b.W / 2 * (1 + st.uniform(-.03, .03))}); for (size_t k = 0; k < XS.size(); k++) b.dn.push_back({XS[k] * L, RS[k] * b.W / 2 * (1 + st.uniform(-.03, .03))});
    Pts p = b.up; for (size_t k = b.dn.size() - 1; k-- > 1;) p.push_back(b.dn[k]); b.path = warp(smooth(p, true), b.map); b.poly = outline_of(b.path);
}
/// Leaflets stretch into the free room round them, slender like a palm's, never closer than 1 mm to a neighbour.
void Grove::stretch() {
    struct Shape { Pts p; bool closed; Box b; double pad; }; std::vector<Shape> fix; auto put = [&](Pts p, bool c = true, double pad = 0) { Box b = bounds(p); fix.push_back({std::move(p), c, b.grown(pad), pad}); };
    for (auto& m : plaques) put(box_pts(m.x, m.y, m.w, m.h)); for (int i = 0; i < int(P.stems.size()); i++) { auto& s = P.stems[size_t(i)]; if (s.head) { int k = int(s.rm / DS); put(box_pts(s.x[k], s.y[k], s.gw, s.gh)); } }
    for (auto& h : P.hubs) if (h.p && h.stem < 0) put(box_pts(h.x, h.y, h.w, h.h)); put(box_pts(HX, HY + 160, 34, 170)); auto obs = P.obstacles(); for (size_t k = obs.size() - 8; k < obs.size(); k++) { Pts c; for (int a = 0; a < 48; a++) c.push_back(V2{obs[k][0], obs[k][1]} + polar(a * M_PI / 24, obs[k][2])); put(c); }
    size_t stem0 = fix.size(); for (int i = 0; i < int(P.stems.size()); i++) { auto& s = P.stems[size_t(i)]; double top = s.head ? s.rm : 0; for (auto& t : s.items) top = std::max(top, t.s); Pts c; for (int k = 8; k < std::min(M, int((top + 60) / DS)); k++) c.push_back({s.x[k], s.y[k]}); if (c.size() < 2) c = {{s.x[0], s.y[0]}, {s.x[1], s.y[1]}}; put(c, false, 1.6); }
    for (auto& b : blades) shape_blade(b, b.L);
    for (int round = 0; round < 2; round++) {
        std::vector<int> O(blades.size()); for (size_t i = 0; i < O.size(); i++) O[i] = int(i); std::stable_sort(O.begin(), O.end(), [&](int a, int b) { return blades[size_t(a)].L < blades[size_t(b)].L; });
        for (int o : O) {
            Blade& b = blades[size_t(o)]; const double L1 = b.L, cap = .95; std::vector<const Shape*> N; std::vector<Shape> nb; Box reach = bounds(b.poly).grown(b.L0 * .35 + 2);
            for (auto& c : blades) if (&c != &b) { Box k = bounds(c.poly); if (k.hits(reach)) nb.push_back({c.poly, true, k, 0}); } for (size_t k = 0; k < fix.size(); k++) if (int(k) - int(stem0) != b.stem && fix[k].b.hits(reach)) N.push_back(&fix[k]); for (auto& s : nb) N.push_back(&s);
            auto away = [&](const Shape& s, double lim) { return std::max(0., gap(b.poly, true, bounds(b.poly), s.p, s.closed, bounds(s.p), lim + s.pad) - s.pad); }; std::vector<double> d0, a0; for (auto* s : N) { d0.push_back(away(*s, cap)); a0.push_back(d0.back() <= 0 && s->closed ? common(b.poly, s->p) : 0); }
            auto free = [&] { for (size_t k = 0; k < N.size(); k++) if (away(*N[k], cap) < d0[k] - 1e-6) return false; for (size_t k = 0; k < N.size(); k++) if (d0[k] <= 0 && N[k]->closed && common(b.poly, N[k]->p) > a0[k] + 1e-3) return false; return true; };
            bool ok = false; for (double f : {1.30, 1.25, 1.20, 1.15, 1.10, 1.05}) { if (b.L0 * f <= L1) break; shape_blade(b, b.L0 * f); Box q2 = bounds(b.poly); if (q2.x0 > 43 && q2.x1 < 657 && q2.y0 > 180 && free()) { ok = true; break; } } if (!ok && b.L != L1) shape_blade(b, L1);
        }
    }
}

/// The name inside its leaflet, every stroke and dot as far from the edge as possible.
void Grove::write_names() {
    const Vec g = linspace(0, 1, 201); const double want = 1.15 * std::min(1., P.SC), low = (P.latin ? 7.3 : 7.5) * P.SC * .985;
    for (auto& b : blades) {
        const double L = b.L, W = b.W, st = L / 200; Vec r = interp(g, XS, RS), sl; for (auto& v : r) v *= W / 2; { Vec d = gradient(r); for (double v : d) sl.push_back(std::sqrt(1 + v / st * (v / st))); }
        Path t1 = P.words[size_t(b.word)]; if (std::cos(b.th) < 0) t1 = rotated(t1, 180); const Pts Q = skyline(control_points(t1)); double em = b.em, floor_ = std::min(low, b.em * .94), best, bx, by;
        for (;;) {
            best = -9; bx = .485 * L; by = 0; for (int i = 0; i < 15; i++) {
                double dx = (.40 + .0125 * i) * L; std::vector<std::array<double, 3>> R; bool out = false; for (auto p : Q) { double X = p.x * em + dx; if (X < .4 || X > L - .4) { out = true; break; } double k = X / st; int a = std::min(199, int(k)); double u = k - a; R.push_back({r[size_t(a)] + (r[size_t(a + 1)] - r[size_t(a)]) * u, p.y * em, 1 / (sl[size_t(a)] + (sl[size_t(a + 1)] - sl[size_t(a)]) * u)}); } if (out) continue;
                for (int j = 0; j < 17; j++) { double dy = (-1.6 + .2 * j) * W / 11.5, m = 1e9; for (auto& e : R) { m = std::min(m, (e[0] - std::abs(e[1] + dy)) * e[2]); if (m <= best + .02) break; } if (m > best + .02) best = m, bx = dx, by = dy; }
            }
            if (best >= want || em <= floor_) break; em -= .08;
        }
        Mat m = Mat::Translate(SkScalar(bx), SkScalar(by)); m.preScale(SkScalar(em), SkScalar(em)); b.em = em; b.margin = best; b.text = warp(xform(t1, m), b.map); b.ink = rings(b.text, 6, 6);
    }
}

Path plate(const Plaque& m, double k) { Mat t = Mat::Translate(SkScalar(m.x), SkScalar(m.y)); t.preScale(SkScalar((m.w + k) / m.w), SkScalar((m.h + k) / m.h)); return xform(toranj(m.w, m.h), t); }
/// The name set into the plaque so that every stroke and dot keeps `clear` mm from the inner rim; nudged first, then made smaller.
Path Grove::label(Plaque& m, double clear) const {
    const double need = rim(m.rank) + .35 + (m.rank == Son ? band(m.rank) + .3 : 0) + clear; Pts R = outline_of(toranj(m.w, m.h)); double bx = 0, by = 0, d0 = 0;
    auto fit = [&](const Path& t, double em) {   // the largest letters, up to em
        Region h; h.r = {control_points(t)}; const Pts H = h.hull(); double best;
        for (;;) {
            best = -9; bx = by = 0; for (double dy : {0., .3, -.3, .6, -.6, .9, -.9}) for (double dx : {0., .5, -.5, 1., -1.}) {
                double d = 1e9; for (auto p : H) { V2 u{p.x * em + dx, p.y * em + dy}; if (std::abs(u.y) >= m.h || !inside(R, u)) { d = -1; break; } for (size_t k = 0; k < R.size() && d > best; k++) d = std::min(d, seg_dist(u, R[k], R[(k + 1) % R.size()])); if (d <= best) break; } if (d > best + .05) best = d, bx = dx, by = dy;
            }
            if (best >= need || em < 2.2) break; em -= em > 5 ? .1 : .05;
        }
        d0 = best; return em;
    };
    const double full = m.em; const Str note = m.rank == Founder ? Str() : m.p->note; Path t = lettering(m.p->name, note, P.FN, full); m.em = fit(t, full);
    if (m.em < full * .86 && m.p->name.find(' ') != Str::npos) {   // a very long name reads better in two rows
        const double x = bx, y = by, d = d0; Path two = lettering(m.p->name, note, P.FN, full, true);
        const double e = fit(two, full); if (e > m.em * 1.12) m.em = e, t = two; else bx = x, by = y, d0 = d;
    }
    if (!note.empty()) {   // the small line is set for the size the name really has
        double e = full; bool rows = tight(t).height() > tight(lettering(m.p->name, note, P.FN, full)).height() + .3; m.small = small_line(note, P.FN, e) * m.em;
        for (int k = 0; k < 3 && m.small < 2.6 && m.em < e * .97; k++) { e = m.em; const Path u = lettering(m.p->name, note, P.FN, e, rows); m.em = fit(u, e); t = u; m.small = small_line(note, P.FN, e) * m.em; }
    }
    m.clear = d0 - need + clear; Mat a = Mat::Translate(SkScalar(m.x + bx), SkScalar(m.y + by)); a.preScale(SkScalar(m.em), SkScalar(m.em)); return xform(t, a);
}
/// The founder's name: one row, or two if a long name would become too small. em: size of its letters.
static Path founder_name(const Str& t, const Str& f, double x, double y, double w, double h, double* em = nullptr) {
    TextOpt o; o.width = w; o.height = h; o.cx = x; o.cy = y; if (t.empty()) return Path(); Path one = text_path(t, f, o); auto k = tight(one); if (em) { TextOpt s; s.size = 1; *em = k.height() / std::max(1e-6, double(tight(text_path(t, f, s)).height())); } std::vector<size_t> sp; for (size_t i = 0; i < t.size(); i++) if (t[i] == ' ') sp.push_back(i); if (k.height() > h * .62 || sp.empty()) return one;
    // the row is broken before «بن», never behind it; without small lines below it the name may use the whole height
    double best = 1e9, least = 1e9; size_t cut = 0; for (size_t i : sp) { const Str l = t.substr(0, i), z = l.substr(l.rfind(' ') + 1); double a = ink(l, f).width(), b = ink(t.substr(i + 1), f).width(), c = std::max(a, b) * (z == "بن" || z == "ابن" || z == "بنت" || z == "آل" || z == "bin" ? 2.5 : 1); if (c < least) least = c, best = std::max(a, b), cut = i; }
    TextOpt u; u.size = 1; Path a = text_path(t.substr(0, cut), f, u), b = text_path(t.substr(cut + 1), f, u); double ha = tight(a).height(), hb = tight(b).height(), e = std::min((w - 3) / best, ((h < 25 ? h : 34) + 1.5) / (ha + hb + .12)); if (e * best < k.width() * .72 && e * ha < k.height() * 1.1) return one; if (em) *em = e;
    double top = y - (ha + hb + .12) * e / 2; PB q; q.addPath(place(a, x, top + ha * e / 2, e)); q.addPath(place(b, x, top + (ha + .12) * e + hb * e / 2, e)); return q.detach();
}
/// Room for the founder's name in a plaque of half width fw with so many small lines below it.
static V2 founder_room(int rows, double fw) { return {(rows == 2 ? 64 : 70) + 2 * (fw - 48), rows == 2 ? 15.5 : rows ? 19 : 25}; }
double founder_plaque(const Person& p, const Str& founder, const Str& note, size_t people, const Str& names) {
    if (people > 60) return 48; const Str t = founder.empty() ? p.name : founder, f = kit::face(t, names); const int rows = int(!note.empty()) + int(!p.note.empty()); auto em = [&](double fw) { double e = 0; const V2 r = founder_room(rows, fw); founder_name(t, f, 0, 0, r.x, r.y, &e); return e; };
    const double top = std::min(20., .97 * em(74)); double fw = 48; while (fw < 74 && em(fw) < top) fw = std::min(74., fw + 4); return fw;
}
void Grove::plates(const Str& founder, const Str& note) {
    double c = 1.1 * std::min(P.SC, 1.5); for (auto& m : plaques) m.text = label(m, c);
    for (int i = 0; i < int(P.stems.size()); i++) { auto& s = P.stems[size_t(i)]; if (!s.head) continue; int k = int(s.rm / DS); Plaque m; m.p = s.head; m.rank = s.fork ? Son : Head; m.stem = i; m.s = s.rm; m.x = s.x[k]; m.y = s.y[k]; m.w = s.gw; m.h = s.gh; m.em = s.gem; m.text = label(m, (s.fork ? 1.5 : 1.4) * q); plaques.push_back(m); }
    for (auto& h : P.hubs) if (h.p && h.stem < 0) { Plaque m; m.p = h.p; m.rank = Son; m.x = h.x; m.y = h.y; m.w = h.w; m.h = h.h; m.em = 13.2 * std::pow(P.SCG, .8); m.text = label(m, 1.5 * q); plaques.push_back(m); }
    // a line of only sons climbs the trunk above the founder: a long name takes a wider plaque, a short one no more than 1.4 times the letters of the longest
    int up = int(P.trunk.size()) - 1; double room = 120, th = up ? std::min(std::any_of(P.trunk.begin() + 1, P.trunk.end(), [](auto* p) { return !p->note.empty(); }) ? 15. : 12.5, (room / up - 5) / 2) : 0, least = 1e9; const size_t first = plaques.size(); const double air = 1.4 * std::min(1., th / 11);
    for (int k = 1; k <= up; k++) { Plaque m; m.p = P.trunk[size_t(k)]; m.rank = Son; m.x = HX; m.y = 716 - 25 - 5 - th - (k - 1) * (up < 4 ? std::min(2 * th + 12, room / up) : room / up); m.h = th; const double em = std::min(th, 12.5) * 1.02; for (double w : {std::min(34., th * 2.7), 38., 42., 47.}) { m.w = w; m.em = em; m.text = label(m, air); if (m.em > em * .84) break; } least = std::min(least, m.em); plaques.push_back(m); }
    for (size_t k = first; k < plaques.size(); k++) if (auto& m = plaques[k]; m.em > least * 1.4) m.em = least * 1.4, m.text = label(m, air);
    Plaque a; a.p = P.trunk[0]; a.rank = Founder; a.x = HX; a.y = 716; a.w = P.fw; a.h = 25; Str f = founder.empty() ? a.p->name : founder; const Str small = a.p->note; const int rows = int(!note.empty()) + int(!small.empty());
    a.text = founder_name(f, font(f), a.x, a.y - (rows == 2 ? 9.6 : rows ? 6.6 : 0), founder_room(rows, a.w).x, founder_room(rows, a.w).y); auto line = [&](const Str& t, double size, double w, double y) { TextOpt o; o.size = size; o.width = w; o.cx = a.x; o.cy = a.y + y; return text_path(t, has_arabic(t) ? "Amiri-Bold.ttf" : font(t), o); };
    if (rows) { PB q; if (!note.empty()) q.addPath(line(note, rows == 2 ? 10.4 : 11.6, 58, rows == 2 ? 5.2 : 11.9)); if (!small.empty()) q.addPath(line(small, rows == 2 ? 8.8 : 10, 50, rows == 2 ? 15.6 : 11.9)); a.sub = q.detach(); } plaques.push_back(a);
    for (auto& m : plaques) m.poly = outline_of(plate(m, 0));
}

/// How far each stem runs: past its last name, but never behind anybody else's leaflet, plaque or stem. And its naked stretches.
void Grove::run_stems() {
    int N = int(P.stems.size()); std::vector<Pts> mid; for (auto& s : P.stems) { Pts c; for (int k = 0; k < 150; k++) c.push_back({s.x[k], s.y[k]}); mid.push_back(c); }
    std::vector<Box> bb, pb; for (auto& b : blades) bb.push_back(bounds(b.poly)); for (auto& m : plaques) pb.push_back(bounds(m.poly)); ends.assign(size_t(N), 0); last.assign(size_t(N), 0); bare.resize(size_t(N));
    auto to = [](const Pts& r, bool closed, V2 p, double cap) { double d = cap; if (closed && inside(r, p)) return 0.; for (size_t k = 0; k + (closed ? 0 : 1) < r.size(); k++) d = std::min(d, seg_dist(p, r[k], r[(k + 1) % r.size()])); return d; };
    for (int i = 0; i < N; i++) { auto& s = P.stems[size_t(i)]; double l = s.head ? s.rm + s.gw : s.rm + 2; for (auto& t : s.items) l = std::max(l, t.plaque ? t.s + t.a : t.s); last[size_t(i)] = l; }
    for (int i = 0; i < N; i++) {
        auto& s = P.stems[size_t(i)]; if (s.fork && s.items.empty() && !P.goes_on(i)) { ends[size_t(i)] = s.rm; continue; } double e = last[size_t(i)] + 8; while (e > last[size_t(i)] + 1 && (at(i, e).x < 46 || at(i, e).x > 654 || at(i, e).y < 184)) e -= 1; double top = std::max(last[size_t(i)] + 40, !s.fork && (!s.items.empty() || rich > 0) ? 318. : 236.); top = std::min(top, (M - 2) * DS); if (s.fork) top = std::min(top, last[size_t(i)] + 40 + 60 * rich);
        while (e < top) {
            V2 p = at(i, e + 2); bool ok = p.x > 58 && p.x < 642 && p.y > 200 && p.y < 806; Box q{p.x - 1.4, p.y - 1.4, p.x + 1.4, p.y + 1.4};
            for (size_t k = 0; ok && k < blades.size(); k++) if (blades[k].stem != i && bb[k].hits(q) && to(blades[k].poly, true, p, 9) < 1.4) ok = false;
            for (size_t k = 0; ok && k < plaques.size(); k++) if (plaques[k].stem != i && plaques[k].rank != Founder && !(plaques[k].stem < 0 && plaques[k].p == P.hubs[size_t(s.hub)].p) && pb[k].hits(q) && to(plaques[k].poly, true, p, 9) < 1.4) ok = false;
            for (int j = 0; ok && j < N; j++) if (j != i) { auto& o = P.stems[size_t(j)]; int k0 = o.hub == s.hub || P.hubs[size_t(o.hub)].stem == i || P.hubs[size_t(o.hub)].stem < 0 ? 20 : 3; for (int k = k0; k + 1 < 150 && ok; k++) if (std::abs(mid[size_t(j)][size_t(k)].x - p.x) < 5 && std::abs(mid[size_t(j)][size_t(k)].y - p.y) < 5 && seg_dist(p, mid[size_t(j)][size_t(k)], mid[size_t(j)][size_t(k + 1)]) < 2.6) ok = false; } if (!ok) break; e += 2;
        }
        ends[size_t(i)] = std::min(e, (M - 2) * DS);
    }
    for (int i = 0; i < N; i++) { auto& s = P.stems[size_t(i)]; auto& b = bare[size_t(i)]; b.push_back({0, s.rm + (std::abs(std::cos(s.ph[int(s.rm / DS)])) > .5 ? s.gw : s.gh) + 2}); double a = s.rm; for (auto& t : s.items) { if (t.plaque) b.push_back({a + 1.5, t.s + t.b + 3}); a = t.s; } }
}

/// Nameless fronds between and beside the named ones, an even fan whatever the family: a pale few for a big family, many green ones for a small family.
void Grove::fill_gaps() {
    std::vector<int> O = crown; std::stable_sort(O.begin(), O.end(), [&](int a, int b) { return P.stems[size_t(a)].th < P.stems[size_t(b)].th; }); constexpr int K = 155, FAR = 105; const V2 heart{HX, HY};
    struct Ray { Pts c; Vec r, a; int hub = 0; }; std::vector<Ray> C;                          // a frond seen from the heart: distance and angle, 0 is right, 90 up, 180 left
    auto seen = [&](const Stem& s) { Ray q; q.hub = s.hub; for (int k = 0; k < K; k++) { V2 p{s.x[k], s.y[k]}, v = p - heart; double a = v.len() < 12 ? s.th : std::atan2(-v.y, v.x) * 57.29577951; if (a < -90) a += 360; q.c.push_back(p); q.r.push_back(v.len()); q.a.push_back(a); } return q; };
    for (int i : O) C.push_back(seen(P.stems[size_t(i)])); if (C.empty()) return;
    auto apart = [&](const Ray& a, const Ray& b) { return std::abs(b.a[FAR] - a.a[FAR]) / 57.29577951 * (a.r[FAR] + b.r[FAR]) / 2; };
    // the crown opens equally far to both sides
    for (int side : {0, 1}) { Stem e; e.th = side ? 226 : -46; e.D = 26 + 40 * std::abs(std::cos(rad(e.th))); stem_curve(P, e); Ray q = seen(e); const Ray& o = side ? C.back() : C.front(); if ((side ? q.a[FAR] - o.a[FAR] : o.a[FAR] - q.a[FAR]) > 0 && apart(q, o) > (rich > 0 ? 34 : 80)) { fillers.push_back({q.c, 0}); C.insert(side ? C.end() : C.begin(), q); } }
    int N = int(C.size()); if (N < 2) return; std::vector<int> n(size_t(N - 1), 1); std::vector<double> d; for (int i = 0; i + 1 < N; i++) d.push_back(apart(C[size_t(i)], C[size_t(i + 1)]));
    if (rich > 0) { int all = N; while (all < 21) { size_t b = 0; for (size_t i = 1; i < d.size(); i++) if (d[i] / n[i] > d[b] / n[b]) b = i; if (d[b] / n[b] < 34) break; n[b]++; all++; } } else for (size_t i = 0; i < d.size(); i++) if (d[i] > 62) n[i] = 2 + int(d[i] > 150);
    auto behind = [&](V2 p) { for (auto& m : plaques) if (m.rank != Founder && std::abs(p.x - m.x) < m.w && std::abs(p.y - m.y) < m.h && inside(m.poly, p)) return true; return false; };
    for (int i = 0; i + 1 < N; i++) for (int k = n[size_t(i)], z = 1; z < k; z++) {      // between two neighbours in distance and angle: as long as they are, and it never crosses them; the one that keeps clear of every plaque
        auto &A = C[size_t(i)], &B = C[size_t(i + 1)]; V2 h = A.hub == B.hub ? V2{P.hubs[size_t(A.hub)].x, P.hubs[size_t(A.hub)].y} : heart; int bh = 1 << 30; double bd = 0; Pts bx;
        for (double dt : {0., .1, -.1, .2, -.2, .3, -.3}) {
            double t = clip((z + dt) / k, .12, .88); Pts X; for (size_t j = 0; j < size_t(K); j++) X.push_back(heart + polar(-rad(A.a[j] + (B.a[j] - A.a[j]) * t), A.r[j] + (B.r[j] - A.r[j]) * t)); V2 x34 = X[34]; int hit = 0; for (int j = 0; j < K; j++) { double u = clip(j / 34., 0, 1), w = 1 - u * u * (3 - 2 * u); X[size_t(j)] = X[size_t(j)] * (1 - w) + (h + (x34 - h) * (u * .96)) * w; if (j >= 14 && behind(X[size_t(j)])) hit = j; }
            if (hit < bh || (hit == bh && std::abs(dt) < bd - 1e-12)) bh = hit, bd = std::abs(dt), bx = X;
        }
        fillers.push_back({bx, bh});      // one that meets a plaque is seen from there on: its stalk ends behind the plaque, never in the air
    }
}

// ---- the proof, on the shapes that are really drawn
std::map<Str, int> Grove::faults(const Family& f, bool) const {
    std::map<Str, int> F{{"missing", 0}, {"wrong_father", 0}, {"order", 0}, {"brothers_order", 0}, {"one_line", 0}, {"stalk_in_air", 0}, {"small_line", 0}, {"stem_behind_plaque", 0}, {"stem_behind_leaf", 0}, {"stems_cross", 0}, {"overlap", 0}, {"name_outside", 0}, {"off_sheet", 0}}; int N = int(P.stems.size());
    std::map<const Person*, int> seen; for (auto& b : blades) seen[b.p]++; for (auto& m : plaques) seen[m.p]++; for (auto& p : f.all) if (seen[p.get()] != 1) F["missing"]++;
    std::vector<Pts> L; for (int i = 0; i < N; i++) { Pts c; auto& s = P.stems[size_t(i)]; for (int k = 0; k <= std::min(M - 1, int(ends[size_t(i)] / DS)); k++) c.push_back({s.x[k], s.y[k]}); L.push_back(c); }
    size_t z = 0, zp = 0; for (int i = 0; i < N; i++) {                                // who follows whom on every stem
        auto& s = P.stems[size_t(i)]; auto& h = P.hubs[size_t(s.hub)]; const Person* own = h.p ? h.p : P.trunk.back(); if (s.head && s.head->parent != own) F["wrong_father"]++; const Person* cur = s.head ? s.head : own; double at_ = s.head ? s.rm : 0; bool any = false;
        for (auto& t : s.items) { if (t.s < at_ || t.s < 0) F["order"]++; at_ = t.s; if (t.plaque) { if (!s.head || t.p->parent != s.head->parent) F["wrong_father"]++; cur = t.p; auto& m = plaques[zp++]; if (m.p != t.p || (V2{m.x, m.y} - at(i, t.s)).len() > .6) F["wrong_father"]++; } else { if (t.p->parent != cur) F["wrong_father"]++; auto& b = blades[z++]; if (b.p != t.p || (b.b - at(i, t.s)).len() > .6) F["wrong_father"]++; } any = true; } (void)any;
    }
    for (int i = 0; i < N; i++) { int h = P.hubs[size_t(P.stems[size_t(i)].hub)].stem; if (h >= 0 && P.goes_on(h) && std::abs(P.aside(i)) < 20) F["one_line"]++; for (int j = i + 1; j < N; j++) if (P.disorder(i, j)) F["brothers_order"]++; }      // a father, his son and his grandson never look like brothers
    // a small line under 2.6 mm is a fault only where three quarters of the name would have been enough for it: it must stay smaller than the name
    auto low = [&](const Person* p, double h, double em) { return h < 2.5 && small_line(p->note, P.FN, .01) * em >= 2.6; };
    for (auto& b : blades) if (!b.p->note.empty() && low(b.p, P.line[size_t(b.word)] * b.em, b.em)) F["small_line"]++;
    for (auto& m : plaques) if (m.small > 0 && low(m.p, m.small, m.em)) F["small_line"]++;
    for (auto& q : fillers) if (q.from && std::none_of(plaques.begin(), plaques.end(), [&](auto& m) { return inside(m.poly, q.c[size_t(q.from)]); })) F["stalk_in_air"]++;
    std::vector<Box> lb, bb, pb; for (auto& l : L) lb.push_back(bounds(l).grown(2)); for (auto& b : blades) bb.push_back(bounds(b.poly)); for (auto& m : plaques) pb.push_back(bounds(m.poly));
    auto child = [&](int a, int b) { return P.hubs[size_t(P.stems[size_t(b)].hub)].stem == a; };
    for (int i = 0; i < N; i++) {
        auto& s = P.stems[size_t(i)]; auto& h = P.hubs[size_t(s.hub)]; for (size_t k = 0; k < plaques.size(); k++) { auto& m = plaques[k]; if (m.rank == Founder || m.stem == i || (h.p && m.p == h.p) || !lb[size_t(i)].hits(pb[k])) continue; if (std::find(P.trunk.begin(), P.trunk.end(), m.p) != P.trunk.end()) continue; if (line_gap(L[size_t(i)], m.poly) <= .5) F["stem_behind_plaque"]++; }
        for (size_t k = 0; k < blades.size(); k++) if (blades[k].stem != i && lb[size_t(i)].hits(bb[k]) && line_gap(L[size_t(i)], blades[k].poly) <= .05) F["stem_behind_leaf"]++;
        for (int j = i + 1; j < N; j++) { if (!lb[size_t(i)].hits(lb[size_t(j)])) continue; bool same = s.hub == P.stems[size_t(j)].hub; size_t a = same || child(j, i) ? 12 : 0, b = same || child(i, j) ? 12 : 0; if (a >= L[size_t(i)].size() || b >= L[size_t(j)].size()) continue; if (lines_cross(Pts(L[size_t(i)].begin() + long(a), L[size_t(i)].end()), Pts(L[size_t(j)].begin() + long(b), L[size_t(j)].end()))) F["stems_cross"]++; }
    }
    std::vector<const Pts*> S; std::vector<Box> B = bb; for (auto& b : blades) S.push_back(&b.poly); for (auto& m : plaques) S.push_back(&m.poly); B.insert(B.end(), pb.begin(), pb.end()); BoxIndex I(B); for (size_t i = 0; i < S.size(); i++) for (int j : I.query(B[i])) if (size_t(j) > i && common(*S[i], *S[size_t(j)]) > .02) F["overlap"]++;
    for (auto& b : blades) { bool ok = b.margin >= .94 * std::min(1., P.SC); for (auto& r : b.ink) for (auto p : r) if (!inside(b.poly, p)) ok = false; if (!ok) F["name_outside"]++; } for (auto& m : plaques) if (m.rank != Founder && m.clear < .95 * q * .9) F["name_outside"]++;
    for (auto& b : B) if (b.x0 < 38 || b.x1 > 662 || b.y0 < 172 || b.y1 > 830) F["off_sheet"]++; return F;
}
}  // namespace ar::nakhla
