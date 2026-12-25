// Shamsa: the drawing (700 x 1000 mm) and the artwork class.
#include "shamsa_orn.h"
#include "kit.h"
#include "include/core/SkBBHFactory.h"
#include "include/core/SkPicture.h"
#include "include/core/SkPictureRecorder.h"
#include "include/core/SkRRect.h"
#include "nlohmann/json.hpp"
#include <algorithm>
#include <mutex>
namespace ar::shamsa {
using S = size_t;
using json = nlohmann::json;
Path scallop(double cx, double cy, double r, int n, double depth, double rot) {
    PB p; auto P = [&](double q, double a) { return SkPoint{SkScalar(cx + q * std::cos(a)), SkScalar(cy + q * std::sin(a))}; };
    for (int i = 0; i < n; i++) { double a0 = rot + 2 * M_PI * i / n, a1 = rot + 2 * M_PI * (i + 1) / n, ri = r * (1 - depth), am = (a0 + a1) / 2, k = r * (1 + depth * .72); if (!i) p.moveTo(P(ri, a0)); p.cubicTo(P(k, a0 + (am - a0) * .35), P(k, a1 - (a1 - am) * .35), P(ri, a1)); }
    p.close(); return p.detach();
}
namespace {
constexpr double W = 700, H = 1000;
struct Shapes { std::map<const Person*, Path> cell, inner; std::vector<std::pair<const Person*, Path>> text, link; };   // what was really drawn: read by faults()

struct Sheetwork : Hand {
    const Kin& k; const Plan& P; const Wishes& w; Shapes* log; const std::string AMB = "Amiri-Bold.ttf"; V2 cen{CX, CY}; int G;
    Sheetwork(Canvas& c_, Pass m, const Kin& k_, const Plan& P_, const Wishes& w_, Shapes* l) : Hand(c_, m), k(k_), P(P_), w(w_), log(m == Pass::Text ? l : nullptr), G(int(k_.lv.size()) - 1) {}
    const Spot& at(const Person* p) const { return P.at[S(k.at(p))]; } double ang(const Person* p) const { return at(p).ang; }
    static V2 pt(double th, double r) { return {CX + r * std::cos(rad(th)), CY - r * std::sin(rad(th))}; }
    static Path round_to(const Path& p, double th) { Mat m = Mat::Translate(SkScalar(CX), SkScalar(CY)); m.preRotate(SkScalar(-th)); return xform(p, m); }
    Ink tan(Ink i) const { i.round = true; i.cen = cen; return i; }
    void disc(double r_, const Str& col, double jit = .035, double dab = 0) { Ink i = tan(dye(col, 0, jit)); i.dab = dab; circ(CX, CY, r_, i); }
    void hoop(double r_, double lw, const Str& col) { circ(CX, CY, r_, pen_line(col, lw)); } void gold_hoop(double r_, double lw) { circ(CX, CY, r_, leaf_gold(lw)); }
    void letters(const Path& q, const Str& col, const Person* p) { Ink i = dye(col); i.txt = true; put(q, i); if (log) log->text.push_back({p, q}); }
    // ---- names
    void label(const Person* p, const Str& col) { auto& s = at(p); Mat m = Mat::Translate(CX, CY); m.preRotate(SkScalar(-s.ang)); m.preTranslate(SkScalar(s.dx), SkScalar(s.dy)); if (upside(s.ang)) m.preRotate(180); m.preScale(SkScalar(s.em * s.sx), SkScalar(s.em)); letters(xform(k.name(k.at(p), false), m), col, p); }
    bool gold_ground(const Person* p) const { return p->late && w.on("late"); }
    /// living: colour of the ground. The gold ground is kept for those who have passed away.
    bool plate(const Person* p, const Row& row, double th, double hw, const Str& living, double contour) {
        auto T = [&](double d) { return round_to(poly(tag_points(row, hw, d)), th); }; Path q = T(0); double fl = -rad(th); if (log) log->cell[p] = q; bool L = gold_ground(p), ivory = living == IVO; put(q, pen_line(ivory ? INK : NIGHT, contour));
        if (L) { put(q, leaf_gold(0, fl)); put(T(1.05), pen_line(UMBERL, .3)); } else { put(q, dye(living, fl, .05)); if (ivory) put(T(.95), pen_line("#c9a86a", .2, .9)); else { put(q, leaf_gold(.42)); put(T(1.05), pen_line(living == LEAF ? "#93b8a4" : "#7f9fc4", .18, .8)); } } return L;
    }
    // ---- links: radial stems and concentric arcs, nothing else
    void link(const Pts& C, const Pts& N, double lw, double span, const Str& col, double fl, bool round_, const Person* key) { double ph = r.uniform(0, 6); Vec ww = linspace(0, span, int(C.size())); for (auto& v : ww) v = lw * (1 + .10 * std::sin(v * 2 + ph)); Path q = ribbon(C, N, Vec(C.size(), 0.), ww); Ink i = dye(col, fl); if (round_) i = tan(i); i.gold = col.empty(); if (i.gold) i.col = "#000000"; put(q, i); if (log) log->link.push_back({key, q}); }
    void bar(double th, double r0, double r1, double lw, const Str& col, const Person* key) { int n = std::max(6, int(std::abs(r1 - r0) / 1.2)); Pts C; for (double x : linspace(r0, r1, n)) C.push_back(pt(th, x)); double a = rad(th); link(C, Pts(S(n), V2{std::sin(a), std::cos(a)}), lw, 3, col, -a, false, key); }
    void bow(double a0, double a1, double rr, double lw, const Str& col, const Person* key) { int n = std::max(8, int(std::abs(a1 - a0) * 2)); Pts C, N; for (double x : linspace(a0, a1, n)) C.push_back(pt(x, rr)), N.push_back({std::cos(rad(x)), -std::sin(rad(x))}); link(C, N, lw, 4, col, 0, true, key); }
    void bead(double th, double rr, double s, const Str& col, const Person* key) { V2 o = pt(th, rr); double q = s * (1 + r.gauss(0, .04)); Ink i = dye(col.empty() ? "#000000" : col); i.gold = col.empty(); circ(o.x, o.y, q, i); if (log) log->link.push_back({key, Path::Circle(SkScalar(o.x), SkScalar(o.y), SkScalar(q))}); }
    double foot(const Ring& g, const Person* p) const { auto& r_ = g.rows[S(at(p).row) % g.rows.size()]; return !g.tag ? r_.r0 - r_.r1 * .995 : r_.r0 + (g.gen == G ? .25 : .2); }
    /// Stem from the father's tip, one arc over his sons, one drop to each son.
    void tree(const Person* f, double r0, const Ring& g, const Str& col) {
        double t = ang(f), ra = g.link + at(f).level * g.step, lw = g.line, lo = t, hi = t; Vec K; for (auto* q : f->kids) { K.push_back(t + (k.latin ? -1 : 1) * (at(q).pos - at(f).pos)); lo = std::min(lo, K.back()); hi = std::max(hi, K.back()); }   // sons may stand more than half a turn away
        bar(t, r0, ra, lw * 1.15, col, f); if (hi - lo > 1e-3) bow(lo - deg(lw * .5 / ra), hi + deg(lw * .5 / ra), ra, lw, col, f);
        for (S i = 0; i < K.size(); i++) { double e = foot(g, f->kids[i]), deep = g.tag ? g.under : std::max(g.under, .065 * g.rows[S(at(f->kids[i]).row) % g.rows.size()].r1); bar(K[i], ra, e + deep, lw * .92, col, f); bead(K[i], e, g.bead, col, f); } bead(t, ra, g.bead * 1.45, col, f); V2 o = pt(t, ra); circ(o.x, o.y, g.bead * .92, leaf_gold());
    }
    // ---- medallions
    void round_name(const Person* p, double x, double y, const Path& ring_, const Str& col) { if (log) log->inner[p] = ring_; auto& s = at(p); Mat m = Mat::Translate(SkScalar(x), SkScalar(y + s.dy)); m.preScale(SkScalar(s.em * s.sx), SkScalar(s.em)); letters(xform(k.name(k.at(p), true), m), col, p); }
    void medal(const Person* p, V2 o, double R, const Str& living, const Str& ink_l) {
        bool L = gold_ground(p), dark = living != IVO; double rot = rad(18), fl = r.uniform(-.5, .5), q = std::sqrt(R / 16.4), rim = 1.15 * q, i0 = rim + .45; auto sh = [&](double rr) { return scallop(o.x, o.y, rr, 10, .055, rot); }; if (log) log->cell[p] = sh(R);
        put(sh(R), pen_line(dark ? NIGHT : INK, 1.0)); put(sh(R), leaf_gold(0, fl)); put(sh(R - rim), dye(dark ? NIGHT : INK)); Path in = sh(R - i0 - .9 * q); Ink g = L ? leaf_gold(0, fl) : dye(living, fl, .05); g.dab = 16; put(sh(R - i0), g);
        if (L) put(in, pen_line(UMBERL, .28)); else put(in, pen_line(living == LEAF ? "#93b8a4" : dark ? "#7f9fc4" : "#c9a86a", .22, .85)); round_name(p, o.x, o.y, in, L ? INK : ink_l);
    }
    // ---- planting: one frond or palm in every empty stretch
    void grove(double a, double r0, double r1) { c.save(); c.translate(CX, CY); c.rotate(SkScalar(90 - a)); c.translate(0, SkScalar(-r0)); palm((r1 - r0) / 46.5, UMBER, {GREEN, GREEN2}, UMBERL); c.restore(); }
    void ray(double a, double r0, double r1, double L, double fw, bool dark) { c.save(); Mat m = Mat::Translate(CX, CY); m.preRotate(SkScalar(-a)); c.concat(m); Pts q; for (double x : linspace(r0, r1, 60)) q.push_back({x, 0}); Fan f; f.cols = dark ? std::vector<Str>{SAGE, SAGED} : std::vector<Str>{GREEN, GREEN2}; f.rib = dark ? SAND2 : UMBERL; f.w0 = 1.1 * L / 8; f.w1 = .4 * L / 8; f.open0 = 40; f.open1 = 22; f.foot = .05; frond(q, std::max(7, int((r1 - r0) / 3.0 * 8 / L)), L, fw, f); c.restore(); }
    static std::vector<std::pair<double, double>> holes(std::vector<std::pair<double, double>> B, double least) {   // empty stretches of a ring; items = (angle, half width) in degrees
        std::vector<std::pair<double, double>> o; for (auto& b : B) b.first = pymod(b.first, 360); std::sort(B.begin(), B.end()); if (B.empty()) return {{90, 450}}; for (S i = 0; i < B.size(); i++) { auto& b = B[(i + 1) % B.size()]; double lo = B[i].first + B[i].second, hi = b.first + (i + 1 < B.size() ? 0 : 360) - b.second; if (hi - lo >= least) o.push_back({lo, hi}); } return o;
    }
    void fill_outer(const Ring& g) {
        double r_out = P.r_rim0 - (P.dense ? 7 : 4), r_in = g.link + (g.levels - 1) * g.step + (P.dense ? 4.5 : 5), rO = g.tag ? (g.rows[0].r0 + g.rows[0].r1 + g.rows[0].r2 + g.rows[0].r3) / 4 : g.rows[0].r0; int kind = g.tag ? (P.dense ? 0 : 1) : g.two() ? 3 : 2; const double fwid[] = {26, 22, 24, 30}, Ls[] = {12.5, 11.5, 11.5, 13}; const int least[] = {3, 2, 1, 2}; double pw = deg(43 * (r_out - r_in) / 46.5 / rO), fw = deg(fwid[kind] / rO);
        std::vector<std::pair<double, double>> B; if (!P.column()) for (auto* p : k.lv[S(G)]) { auto& c_ = g.rows[S(at(p).row) % g.rows.size()]; B.push_back({ang(p), g.tag ? at(p).hw : deg(c_.r1 / c_.r0)}); }
        for (auto [lo, hi] : holes(B, fw * .80)) { int n = int((hi - lo) / pw + .12); if (n >= least[kind]) { for (int j = 0; j < n; j++) grove(lo + (hi - lo) * (j + (B.empty() ? 0 : .5)) / n, r_in, r_out); continue; } n = std::max(1, int(pyround((hi - lo) / fw / 1.12))); for (int j = 0; j < n; j++) ray(lo + (hi - lo) * (j + .5) / n, r_in, r_out, Ls[kind], P.dense ? 2.1 : 2.3, false); }
    }
    // ---- rings, from the outside in
    void rim() {
        double r0 = P.r_rim0; disc(RIM + 1, UMBER); disc(r0, GROUND, .035, 30); double w_ = std::min(RIM - r0, RIM - r0 < 16 ? 12.0 : (RIM - r0) * .60), r1 = RIM - w_, rm = (r1 + RIM) / 2; weave(round_band(CX, CY, rm + .2), 2 * M_PI * rm, w_ - 1.6, std::max(4, 2 * int(pyround(w_ / 6))), 3.15); hoop(r1, .8, UMBER); if (r1 - r0 <= 4) return;
        double h = r1 - r0; PB b; b.addCircle(CX, CY, SkScalar(r1 - .4)); b.addCircle(CX, CY, SkScalar(r0)); b.setFillType(SkPathFillType::kEvenOdd); Ink i = tan(dye(GREEN, 0, 0)); i.dab = 26; put(b.detach(), i); rm = (r0 + r1) / 2; double Lg = 2 * M_PI * rm; int n = int(pyround(Lg / (h * 1.02))); auto xy = round_band(CX, CY, rm);   // fewer rings: two rows of Najdi triangles take the place of the missing one
        triangles(xy, Lg, h * .62, Lg / n, SAND, -h / 2 + .9, 1, .90, GREEN); triangles([=](double s, double o) { return xy(s + Lg / n / 2, o); }, Lg, h * .50, Lg / n, UMBERL, h / 2 - .9, -1, .80); hoop(r0, .8, UMBER); hoop(r1 - .1, .8, UMBER);
    }
    double tip(const Person* p) const {   // where a man's own cell ends
        if (p->gen == 2) return P.r_s + P.s_R - .3; auto& g = P.rings[S(p->gen - 3)]; auto& c_ = g.rows[S(at(p).row) % g.rows.size()]; return g.tag ? c_.r3 - .4 : c_.r0 + c_.r1 * .92;
    }
    void outer() {
        rim(); auto& g = P.rings.back(); double r0 = P.rings.size() > 1 ? P.rings[P.rings.size() - 2].out - .4 : P.r_b1; if (P.column()) { if (w.on("scroll")) fill_outer(g); return; } for (auto* f : k.lv[S(G - 1)]) if (!f->kids.empty()) tree(f, r0, g, UMBER); std::vector<Person*> V; for (int z : {1, 0}) for (auto* p : k.lv[S(G)]) if (at(p).row == z) V.push_back(p);
        for (auto* p : V) { auto& c_ = g.rows[S(at(p).row) % g.rows.size()]; if (g.tag) { double jr = r.gauss(0, .25); Row q{c_.r0, c_.r1, c_.r2 + jr, c_.r3 + jr * .5}; plate(p, q, ang(p), at(p).hw, IVO, g.contour()); label(p, INK); } else medal(p, pt(ang(p), c_.r0), c_.r1, IVO, INK); }
        if (w.on("scroll") && P.r_rim0 - g.link > 24) fill_outer(g);
    }
    void ground(const Ring& g) { bool green = g.ground == Ground::Green; disc(g.out + .9, UMBER); disc(g.out, green ? FIELD : LAPIS, 0, 26); gold_hoop(g.out - .55, .7); }
    /// The ground under one or more rings, and the stems that cross its edge towards the next ground.
    void base(const Ring& g) { if (g.out <= 0) return; ground(g); if (!g.tag && g.gen < G) for (auto* f : k.lv[S(g.gen)]) if (!f->kids.empty()) bar(ang(f), tip(f), g.out - .2, 1.3, "", f); }
    /// One inner ring: links, fronds in the wide gaps, cells.
    void cells(const Ring& g) {
        auto& K = k.lv[S(g.gen)]; bool plant = w.on("scroll") && (!P.dense || P.mode == "rings"); const Str body = g.ground == Ground::Green ? LEAF : BLUE; double in = g.gen > 3 ? P.rings[S(g.gen - 4)].out : 0; for (auto* f : k.lv[S(g.gen - 1)]) if (!f->kids.empty()) tree(f, in > 0 ? in - .4 : tip(f), g, "");
        if (g.tag) {
            for (auto* p : K) { auto& c_ = g.rows[S(at(p).row) % g.rows.size()]; bool L = plate(p, c_, ang(p), at(p).hw, body, g.contour()); label(p, L ? INK : IVO); if (g.out > 0 && !p->kids.empty()) bar(ang(p), c_.r3 - .4, g.out - .2, g.line, "", p); }
            if (plant) { double q = P.dense ? 1 : g.line / .95, rm = g.rows[0].r1 * .7 + g.rows[0].r2 * .3; std::vector<std::pair<double, double>> B; for (auto* p : K) B.push_back({ang(p), at(p).hw}); for (auto [lo, hi] : holes(B, deg((P.dense ? 16 : 13) * q / rm))) { int n = std::max(1, int((hi - lo) * rad(rm) / (15 * q))); for (int j = 0; j < n; j++) ray(lo + (hi - lo) * (j + .5) / n, g.rows[0].r0 + 2, g.rows.back().r3 - 3, 6.2 * q, 1.5 * q, true); } }
            return;
        }
        double R = g.rows[0].r1, r3 = g.rows[0].r0;
        if (plant) {   // wide gaps between the medallions carry a slender frond, so the ring stays even
            std::vector<double> B; for (auto* p : K) B.push_back(pymod(ang(p), 360)); std::sort(B.begin(), B.end()); double h = deg(R / r3); auto plant_ = [&](double lo, double hi) { int n = int((hi - lo) * rad(1) * r3 / (R < 20 ? 15 : 19)); for (int j = 0; j < n; j++) ray(lo + (hi - lo) * (j + .5) / n, r3 - R * .80, r3 + R * .86, 6.0 * std::pow(R / 16.4, .8), 1.45 * std::pow(R / 16.4, .6), true); };
            for (S i = 0; i < B.size(); i++) plant_(B[i] + h, (i + 1 < B.size() ? B[i + 1] : B[0] + 360) - h); if (B.empty()) plant_(0, 360);
        }
        for (auto* p : K) medal(p, pt(ang(p), r3), R, body, IVO);
    }
    void plait_ring() { disc(P.r_b1 + .6, NIGHT); double b = P.r_b1 - P.r_b0; if (!w.on("braid")) { disc(P.r_b1 - .1, LAPIS); return; } gold_hoop(P.r_b0 + .1, .7); gold_hoop(P.r_b1 - .1, .7); double q = (P.r_b0 + P.r_b1) / 2; plait(round_band(CX, CY, q), 2 * M_PI * q, b * .31, int(pyround(30 * (q / 101) * (10 / b))), .12 * b, 24, .3); }
    /// The ground on both sides of a column of names: tall palms, smaller ones and single fronds toward the ends, none like the other.
    void orchard() {
        auto post = [&](const Person* f, double y0, double y1, double lw) { int n = std::max(6, int((y1 - y0) / 1.2)); Pts C; for (double y : linspace(y0, y1, n)) C.push_back({CX, y}); link(C, Pts(S(n), V2{1, 0}), lw, 3, "", M_PI / 2, false, f); }; for (auto& u : k.f.all) if (auto* p = u.get(); !p->kids.empty()) post(p, in_column(P, p->gen).y + (p->gen == 1 ? P.r_c - .6 : P.s_R * (p->gen == 2 ? .985 : .925)), in_column(P, p->gen + 1).y - P.s_R + (p->gen == 1 ? .4 : .075 * P.s_R), 2.2);
        if (!w.on("scroll")) return; const double a = P.r_c, R = P.r_b0 - 6; auto tree_ = [&](double x, double y, double s, double lean) { c.save(); c.translate(SkScalar(CX + x), SkScalar(CY + y)); c.rotate(SkScalar(lean)); palm(s, GREEND, {SAGE, SAGED}, SAND2); c.restore(); };
        double s = std::min(3.3, (R - a) / 47), x = a + (R - a) * .47; for (int sg : {-1, 1}) { tree_(sg * x, 31 * s, s, sg * -1.5); double z = s * .5, u = a + z * 22 + 5, v = u + z * 12, h = std::sqrt(R * R - v * v); tree_(sg * u, -h + 47 * z, z, sg * 5); tree_(sg * (u - 3), h - 4, z, sg * -3); }
    }
    void field() {
        disc(P.r_b0 - .3, FIELD, 0, 26); double h = P.r_b0 - P.r_c - 4.4; int NS = k.NS;
        if (P.column()) { orchard(); return; }
        if (w.on("scroll") && !NS) for (int i = 0; i < 6; i++) { c.save(); c.translate(CX, CY); c.rotate(SkScalar(60 * i)); c.translate(0, SkScalar(-(P.r_c + 2.6))); palm(h / 48., GREEND, {SAGE, SAGED}, SAND2); c.restore(); }
        if (w.on("scroll") && NS) {
            std::vector<double> A; for (auto* s : k.lv[2]) A.push_back(pymod(ang(s), 360)); std::sort(A.begin(), A.end()); double own = deg(2 * P.s_R / P.r_s);
            for (int i = 0; i < NS; i++) {
                double a = A[S(i)], b = i < NS - 1 ? A[S(i + 1)] : A[0] + 360, free = rad(b - a) * P.r_s - 2 * P.s_R, z = h / 48.0 * (NS == 5 ? .98 : 1.), q = std::min(1., (b - a - own) / (360. / NS - own)); int n = 1; if (NS <= 5) z = q > .55 ? z * std::sqrt(q) : 0; else z = std::min(z, free / 40); if (NS <= 5) n = NS == 1 ? 3 : z > 0 ? std::max(1, int(free / (62 * z + 14))) : 1;
                for (int j = 1; j <= n; j++) { double t = a + (b - a) * j / (n + 1); if (z >= .60) { c.save(); c.translate(CX, CY); c.rotate(SkScalar(90 - t)); c.translate(0, SkScalar(-(P.r_c + 2.6))); palm(z, GREEND, {SAGE, SAGED}, SAND2); c.restore(); } else if (free > 9) ray(t, P.r_c + 5, P.r_b0 - 5, std::min(9., 5 + free * .16), 1.7, true); }
            }
        }
        for (auto* s : k.lv[2]) bar(ang(s), P.r_c - .6, P.r_s - P.s_R + .4, 1.5 * P.s_R / 21.6, "", k.f.root());
    }
    /// Where a son's line crosses the plaited ring it runs through a small clasp, so the eye never loses it.
    void clasps() { if (!w.on("braid")) return; for (auto* s : k.lv[2]) { if (s->kids.empty()) continue; double q = P.s_R / 21.6; PB b; b.addRRect(SkRRect::MakeRectXY(SkRect::MakeLTRB(SkScalar(P.r_b0 - 1.6), SkScalar(-3.4 * q), SkScalar(P.r_b1 + 1.6), SkScalar(3.4 * q)), 1.6f, 1.6f)); Path t = round_to(b.detach(), ang(s)); put(t, pen_line(NIGHT, 1.4)); put(t, leaf_gold(.8)); put(t, dye(LAPIS)); } }
    void sons() {
        double q = P.s_R / 21.6, R = P.s_R, rot = rad(18); if (P.column()) for (S g = 3; g < k.lv.size(); g++) for (auto* p : k.lv[g]) medal(p, in_column(P, p->gen), R, BLUE, IVO);
        for (auto* s : k.lv[2]) {
            V2 o = P.column() ? in_column(P, 2) : pt(ang(s), P.r_s); auto T = [&](Ink i) { i.round = true; i.cen = o; return i; }; bool L = gold_ground(s); if (log) log->cell[s] = Path::Circle(SkScalar(o.x), SkScalar(o.y), SkScalar(R)); circ(o.x, o.y, R + .6, T(dye(GREEND))); circ(o.x, o.y, R, T(leaf_gold())); circ(o.x, o.y, R - 1.3 * q, T(dye(NIGHT)));
            for (int j = 0; j < 36; j++) { double t = 2 * M_PI * j / 36 + r.gauss(0, .006), z = .62 * q * (1 + r.gauss(0, .07)); circ(o.x + (R - 2.55 * q) * std::cos(t), o.y + (R - 2.55 * q) * std::sin(t), z, dye(SAND2)); }
            Path b = scallop(o.x, o.y, R - 3.9 * q, 10, .07, rot), in = scallop(o.x, o.y, R - 5.0 * q, 10, .07, rot); put(b, pen_line(NIGHT, .9)); Ink g = L ? leaf_gold(0, r.uniform(-.5, .5)) : dye(BLUE); g.dab = 16; put(b, g); put(in, pen_line(L ? UMBERL : "#7f9fc4", .28 * q)); round_name(s, o.x, o.y, in, L ? INK : IVO);
        }
    }
    // ---- founder
    /// A line of the founder's name. The Madina faces leave out the points of a last yeh: such a line is set word by word.
    static Path written(const std::string& t, const std::string& font, const TextOpt& o) {
        Path p = text_path(t, font, o); if (font.find("Madina") == std::string::npos) return p; std::vector<S> cut{0}; for (S i = 0; i < t.size(); i++) if (t[i] == ' ') cut.push_back(i + 1); bool dots = false; PB a, b;
        for (S i = 0; i < cut.size(); i++) { S e = i + 1 < cut.size() ? cut[i + 1] - 1 : t.size(); std::string w = t.substr(cut[i], e - cut[i]); if (w.empty()) continue; double x = e < t.size() ? shape(t.substr(e), font).advance : 0; Path bare = moved(shape(w, font).path, x, 0), full = moved(kit::naskh_word(w, font, false), x, 0); dots |= full.countVerbs() != bare.countVerbs(); a.addPath(bare); b.addPath(full); }
        if (!dots) return p; auto s = tight(a.detach()), d = tight(p); double k = double(d.height()) / s.height(); return moved(xform(b.detach(), Mat::Scale(SkScalar(k), SkScalar(k))), d.centerX() - k * s.centerX(), d.centerY() - k * s.centerY());
    }
    struct Word { std::string t, font; double w, h, y; };
    std::vector<Word> founder_lines() const {
        std::string n = w.founder.empty() ? k.f.root()->name : w.founder; bool la = has_latin(n) && !has_arabic(n); std::string F = la ? "Fondamento-Italic.ttf" : AMB; if (la) { if (!font_covers(n, F)) F = AMB; } else for (auto f : {"OldMadina.otf", "NewMadina.otf"}) if (font_covers(n, f)) { F = f; break; }
        std::vector<std::string> u; std::string cur; for (char ch : n) { if (ch == ' ') { if (!cur.empty()) u.push_back(cur); cur.clear(); } else cur += ch; } if (!cur.empty()) u.push_back(cur); auto join = [&](S a, S b) { std::string s; for (S i = a; i < b; i++) s += (i > a ? " " : "") + u[i]; return s; }; auto width = [&](const std::string& s) { TextOpt o; o.size = 1; return double(tight(written(s, F, o)).width()); };
        std::vector<std::string> L; S m = u.size(); if (m <= 1) L = {n}; else { S cut = 0; for (S i = 1; i < m && !cut; i++) if (u[i] == "بن" || u[i] == "ابن" || u[i] == "بنت") cut = i; if (!cut) { double b = 1e9; for (S i = 1; i < m; i++) { double q = std::max(width(join(0, i)), width(join(i, m))); if (q < b - 1e-6) b = q, cut = i; } } L = {join(0, cut), join(cut, m)}; if (m - cut > 3) { S c2 = 0; for (S i = cut + 1; i < m; i++) if (u[i] == "بن") { c2 = i; break; } if (c2) L = {join(0, cut), join(cut, c2), join(c2, m)}; } }
        double up = w.founder_note.empty() ? 4.2 : 0; std::vector<Word> o; if (L.size() == 1) o.push_back({L[0], F, 41, la ? 19. : 18., -2.5 + up}); else if (L.size() == 2) o = {{L[0], F, la ? 37. : 30., la ? 17.5 : 15.5, (la ? -9.4 : -9.6) + up}, {L[1], F, la ? 33. : 31., la ? 17.5 : 15.5, (la ? 5.2 : 5.0) + up}}; else o = {{L[0], F, 27, 11.5, -14 + up}, {L[1], F, 37, 10.5, -2.8 + up}, {L[2], F, 38, 10.5, 7.6 + up}};
        if (const std::string& t = k.f.root()->note; !t.empty()) {   // the small line stands right below the name, the prayer moves down
            const bool both = !w.founder_note.empty(); for (auto& l : o) l.y = l.y * .92 - (both ? 4.6 : 3.4), l.h *= .92, l.w *= .96; std::string f = has_latin(t) && !has_arabic(t) ? "Fondamento-Regular.ttf" : "Amiri-Regular.ttf"; if (!font_covers(t, f)) f = "Amiri-Regular.ttf"; o.push_back({t, f, both ? 34. : 30., 7.2, both ? 11.4 : 14.});
            if (both) { o.push_back({w.founder_note, has_latin(w.founder_note) && !has_arabic(w.founder_note) ? "Fondamento-Regular.ttf" : AMB, 16.5, 8, 19.6}); return o; }
        }
        if (!w.founder_note.empty()) o.push_back({w.founder_note, has_latin(w.founder_note) && !has_arabic(w.founder_note) ? "Fondamento-Regular.ttf" : AMB, 19.5, 10, 18.2}); return o;
    }
    void founder() {
        double q = P.r_c / 38, R = P.r_c, rr = R - 1.9 * q; const Person* p = k.f.root(); const V2 o_ = P.column() ? in_column(P, 1) : V2{CX, CY}; auto tan = [&](Ink i) { i.round = true; i.cen = o_; return i; }; auto disc = [&](double r_, const Str& col) { circ(o_.x, o_.y, r_, tan(dye(col))); }; if (log) log->cell[p] = Path::Circle(o_.x, o_.y, SkScalar(R)); disc(R + .6, GREEND); circ(o_.x, o_.y, R, tan(leaf_gold())); disc(R - 1.2 * q, NIGHT); auto xy = round_band(o_.x, o_.y, rr); triangles([=](double s, double o) { return xy(s, -o); }, 2 * M_PI * rr, 4.6 * q, 2 * M_PI * rr / 40, SAND2, .1, 1, .86);   // Najdi row, teeth toward the name
        Path b = scallop(o_.x, o_.y, R - 7.2 * q, 10, .06, rad(18)); put(b, pen_line(NIGHT, 1.0)); Ink g = leaf_gold(0, .25); g.dab = 16; put(b, g); put(scallop(o_.x, o_.y, R - 8.5 * q, 10, .06, rad(18)), pen_line(UMBERL, .3));
        double room = .94 * (R - 8.5 * q) - .8 * q; for (auto& t : founder_lines()) { TextOpt o; o.width = t.w * q; o.height = t.h * q; o.cx = o_.x; o.cy = o_.y + t.y * q; if (double h = tight(written(t.t, t.font, o)).height(); h < .5 * o.height) o.width = 54 * q, o.height *= .5;   // a very long name may use the whole circle
            for (int i = 0; i < 24; i++) { Path u = written(t.t, t.font, o); double m = 0; for (auto& c_ : rings(u, 6, 6)) for (auto& v : c_) m = std::max(m, std::hypot(v.x - o_.x, v.y - o_.y)); if (m <= room || i == 23) { letters(u, INK, p); break; } o.width *= .96; o.height *= .96; } }
    }
    // ---- title, foot, frame
    static Path box(double l, double t, double r_, double b) { return Path::Rect(SkRect::MakeLTRB(SkScalar(l), SkScalar(t), SkScalar(r_), SkScalar(b))); }
    static Path cartouche(double xc, double ym, double cw, double ch, double d = 0) {   // long plate with stepped ends, like the crenels of a Najdi wall
        double a = cw / 2 - d, b = ch / 2 - d; Pts st{{a - 26, b}, {a - 26, ch * .30 - d * .6}, {a - 12, ch * .30 - d * .6}, {a - 12, ch * .115 - d * .35}, {a, 0}}, Q{{xc - (a - 26), ym - b}}; for (auto& s : st) Q.push_back({xc + s.x, ym - s.y}); for (S i = 4; i-- > 0;) Q.push_back({xc + st[i].x, ym + st[i].y}); for (auto& s : st) Q.push_back({xc - s.x, ym + s.y}); for (S i = 4; i-- > 0;) Q.push_back({xc - st[i].x, ym - st[i].y}); return poly(Q);
    }
    /// Words of the family name on one line, at size 1. Arabic: set by hand on one baseline, right to left, with a real word space and a long last letter.
    Path headline(const std::vector<std::string>& u, bool last) const {
        if (has_latin(w.title) && !has_arabic(w.title)) { std::string t; for (auto& x : u) t += (t.empty() ? "" : " ") + x; TextOpt o; o.size = .81765; o.baseline = true; return text_path(t, "Fondamento-Regular.ttf", o); }
        std::string F = font_covers(w.title, "NewMadina.otf") ? "NewMadina.otf" : AMB; PB b; double at = 0; for (S j = 0; j < u.size(); j++) { Path q = F == AMB ? shape(u[j], F).path : kit::naskh_word(u[j], F, last && j + 1 == u.size()); auto t = tight(q); b.addPath(moved(q, at - t.right(), 0)); at -= t.width() + .30; } return b.detach();
    }
    /// The family name, at most maxw wide. A long one that would become small stands on two lines of nearly the same length, if that gives larger letters; two: height for both lines.
    Path headword(double x, double y, double size, double lw, double maxw, double two) const {
        std::vector<std::string> u; std::string cur; for (char ch : w.title + " ") { if (ch == ' ') { if (!cur.empty()) u.push_back(cur); cur.clear(); } else cur += ch; } if (u.empty()) return {}; const bool la = has_latin(w.title) && !has_arabic(w.title);
        Path q = headline(u, true); auto t = tight(q); double z = std::min({size, maxw / t.width(), size * (la ? 1.15 : 1.32) / t.height()});
        if (z < .72 * size && u.size() > 1) {
            static const std::set<std::string> HOLD{"بن", "ابن", "بنت", "آل", "أبو", "ابو", "أبي", "أم", "ذو", "و", "ve", "&"}; double bw = 1e9; Path a, b; for (S n = 1; n < u.size(); n++) { Path c1 = headline({u.begin(), u.begin() + long(n)}, false), c2 = headline({u.begin() + long(n), u.end()}, true); double v = std::max(tight(c1).width(), tight(c2).width()) * (HOLD.count(u[n - 1]) ? 1.35 : 1); if (v < bw) bw = v, a = c1, b = c2; }   // no line ends with a word that belongs to the next one
            auto ta = tight(a), tb = tight(b); a = moved(a, -(ta.left() + ta.right()) / 2, 0); b = moved(b, -(tb.left() + tb.right()) / 2, 0); std::map<int, std::pair<double, double>> col; auto scan = [&](const Path& p, bool upper) { for (auto& r : rings(p, 8, 8)) for (S m = 0; m < r.size(); m++) { V2 A = r[m], B = r[(m + 1) % r.size()]; int n = 1 + int(std::abs(B.x - A.x) / .04); for (int e = 0; e <= n; e++) { double X = A.x + (B.x - A.x) * e / n, Y = A.y + (B.y - A.y) * e / n; int c0 = int(std::floor(X / .05)); for (int c1 = c0 - 1; c1 <= c0 + 1; c1++) { auto& v = col.try_emplace(c1, -1e9, 1e9).first->second; if (upper) v.first = std::max(v.first, Y); else v.second = std::min(v.second, Y); } } } };
            scan(a, true); scan(b, false); double step = la ? .74 : .86; for (auto& [at, v] : col) if (v.first > -1e8 && v.second < 1e8) step = std::max(step, v.first - v.second + (la ? .06 : .10));   // the lower line moves up until its tall letters nearly touch the upper one
            PB g; g.addPath(a); g.addPath(moved(b, 0, step)); Path q2 = g.detach(); auto t2 = tight(q2); const double z2 = std::min({size * .8, maxw / t2.width(), two / t2.height()}); if (z2 > z * 1.08) q = q2, t = t2, z = z2;
        }
        q = xform(q, Mat::Scale(SkScalar(z), SkScalar(z))); t = tight(q); q = moved(q, x - (t.left() + t.right()) / 2, y - (t.top() + t.bottom()) / 2); if (la) return q; SkPaint s; s.setStyle(SkPaint::kStroke_Style); s.setStrokeWidth(SkScalar(lw * std::max(.7, std::min(1., z / size)))); s.setStrokeJoin(SkPaint::kRound_Join); auto v = op(q, outline(q, s), kUnion_SkPathOp); return v ? *v : q;
    }
    void title() {
        double x0 = 80, x1 = 620, y0 = 54, y1 = 156, ym = 105, xc = W / 2; auto r_ = [&](double d) { return box(x0 + d, y0 + d, x1 - d, y1 - d); }; const Str blue = "#16294a"; if (!w.on("panel")) { if (!w.title.empty()) letters(headword(xc, ym, 56, 1.1, 540, 84), blue, nullptr); return; }
        put(r_(-1.0), dye(UMBER)); put(r_(-.4), leaf_gold()); put(r_(.7), dye(UMBER)); double bw = 8.6, m = .9 + bw / 2; weave(straight_band(x0 + .9, y0 + m, 0), x1 - x0 - 1.8, bw, 3, 3.15, false); weave(straight_band(x0 + .9, y1 - m, 0), x1 - x0 - 1.8, bw, 3, 3.15, false); weave(straight_band(x0 + m, y0 + .9 + bw, M_PI / 2), y1 - y0 - 1.8 - 2 * bw, bw, 3, 3.15, false); weave(straight_band(x1 - m, y0 + .9 + bw, M_PI / 2), y1 - y0 - 1.8 - 2 * bw, bw, 3, 3.15, false);
        double d = .9 + bw + .4, iw = d + 1.0; put(r_(d), leaf_gold()); Ink l = dye(LAPIS, 0, 0); l.dab = 26; put(r_(iw), l); c.save(); c.clipPath(r_(iw), SkClipOp::kIntersect, true); for (int sg : {1, -1}) triangles([=](double s, double o) { return V2{x0 + iw + s, (sg > 0 ? y0 + iw : y1 - iw) + sg * o}; }, x1 - x0 - 2 * iw, 5.4, 8.0, SAND, 0, 1, .9);   // Najdi triangles on the inner edge, teeth inward
        const bool bare = w.title.empty(); double cw = bare ? 40 : 266, ch = 66; Path word; if (!bare) { word = headword(xc, ym - .3, 48.5, 1.1, 292, 58); cw = std::max(cw, double(tight(word).width()) + 72); }
        if (w.on("scroll")) for (int sg : {-1, 1}) { c.save(); c.translate(SkScalar(xc), SkScalar(ym)); c.scale(SkScalar(sg), 1); double a = cw / 2 + 7, b = (x1 - x0) / 2 - iw - 12, z = std::sqrt((b - a) / 107.7); Vec X = linspace(a, b, 70), u = linspace(0, 1, 70); Pts q; for (S i = 0; i < 70; i++) q.push_back({X[i], 2.0 - 9.0 * std::pow(u[i], 1.6) + 4.0 * u[i]}); Fan f; f.cols = {SAGE, SAGED}; f.rib = SAND2; f.line = NIGHT; f.w0 = 2.0; f.w1 = .6; f.open0 = 46; f.open1 = 20; f.foot = .03; frond(q, z > .985 ? 27 : std::max(9, int(27 * z)), 25.0 * z, 3.3 * z, f); c.restore(); }   // one palm frond on either side of the name
        c.restore(); if (bare) { put(scallop(xc, ym, 16, 10, .07, rad(18)), pen_line(NIGHT, 1.2)); put(scallop(xc, ym, 16, 10, .07, rad(18)), leaf_gold(0)); put(scallop(xc, ym, 12.4, 10, .07, rad(18)), pen_line(UMBERL, .35)); return; }   // no name: a gold rosette where the fronds meet
        Path q = cartouche(xc, ym, cw, ch); put(q, pen_line(NIGHT, 3.4)); put(q, leaf_gold(2.2)); put(q, dye(IVO, 0, 0)); put(cartouche(xc, ym, cw, ch, 2.2), pen_line("#b98f4c", .35)); letters(word, blue, nullptr);
    }
    void foot_lines() {
        double y = 905, xc = W / 2; auto line = [&](const std::string& t, const std::string& f, double em, double yy, double maxw, const Str& col) { TextOpt o; o.size = em; o.width = maxw; o.cx = xc; o.cy = yy; Path q = text_path(t, f, o); letters(q, col, nullptr); return double(tight(q).width()); }; auto fnt = [&](const std::string& t) -> std::string { return has_latin(t) && !has_arabic(t) ? "Fondamento-Regular.ttf" : "Amiri-Regular.ttf"; };
        if (w.on("dua") && is_verse(w.dua)) { const std::string Q = kit::face(w.dua, "AmiriQuran-Regular.ttf"); auto L = kit::fit_lines(w.dua, Q, 12.2, 500, 2, .97); for (S i = 0; i < L.size(); i++) line(L[i].text, Q, L[i].em, y - 7 - (double(L.size()) - 1 - double(i)) * L[i].em * 1.95, 520, "#16294a"); }
        else if (w.on("dua") && !w.dua.empty()) {
            const std::string F = kit::phrase_face(w.dua); auto L = kit::fit_lines(w.dua, F, 15.5115, 420, 1); if (L[0].em < 10.5) L = kit::fit_lines(w.dua, F, 12.6, 420, 2, .97); const double up = double(L.size() - 1) * L[0].em * 1.45, low = up ? y - 6 : y - 9; double q = 0;
            for (S i = 0; i < L.size(); i++) q = std::max(q, line(L[i].text, F, up ? L[i].em : 15.5115, low - up * double(L.size() - 1 - i), 420, "#16294a"));
            if (w.on("scroll")) for (int sg : {-1, 1}) { c.save(); c.translate(SkScalar(xc + sg * (q / 2 + 15)), SkScalar(low - up / 2)); c.scale(SkScalar(sg), 1); Pts p; for (double u : linspace(0, 1, 40)) p.push_back({34 * u, 1.2 - 3.2 * std::pow(u, 1.5) + 1.6 * u}); Fan f; f.cols = {GREEN, GREEN2}; f.rib = UMBERL; f.w0 = .8; f.w1 = .3; f.open0 = 44; f.open1 = 20; f.foot = .04; frond(p, 14, 7.2, 1.35, f); c.restore(); } }
        if (w.on("count") && !w.count.empty()) line(w.count, fnt(w.count), has_arabic(w.count) ? 6.9312 : 6.3768, y + 13, 420, "#4a321d");
        if (w.on("late") && !w.late_line.empty()) { double q = line(w.late_line, fnt(w.late_line), has_arabic(w.late_line) ? 8.1025 : 6.2904, y + 28, 400, "#4a321d"); for (int sg : {-1, 1}) { c.save(); c.translate(SkScalar(xc + sg * (q / 2 + 18)), SkScalar(y + 28)); auto T = [](double d) { return poly({{-9.5 + d * 1.2, 0}, {-6.4 + d * .4, -4.0 + d}, {6.4 - d * .4, -4.0 + d}, {9.5 - d * 1.2, 0}, {6.4 - d * .4, 4.0 - d}, {-6.4 + d * .4, 4.0 - d}}); }; put(T(0), pen_line(INK, .9)); put(T(0), leaf_gold()); put(T(.95), pen_line(UMBERL, .28)); c.restore(); } }   // small sample tag on both sides
    }
    void frame() { auto f = [&](double d, const Ink& i) { put(box(d, d, W - d, H - d), i); }; f(20.4, pen_line(UMBER, 2.5)); f(20.4, leaf_gold(1.7)); f(23.4, pen_line(LAPIS, .8)); f(25.2, pen_line(UMBER, .3)); }
    void all() {
        if (w.on("frame")) frame(); outer(); for (S i = P.column() ? 1 : P.rings.size() - 1; i-- > 1;) base(P.rings[i]), cells(P.rings[i]); const bool one = P.rings.size() < 2 || P.column(); if (!one) base(P.rings[0]); plait_ring(); field(); if (!one) clasps(), cells(P.rings[0]); sons(); founder(); title(); foot_lines();
    }
};
}  // namespace

class Shamsa : public Artwork {
public:
    Shamsa(Family&& f, const Wishes& w) : fam(std::move(f)), wish(w), kin(fam, w.latin()) {}
    void solve(const Progress& p) override { plan = make_plan(kin, p); ready = true; load_layout(layout_json());   // what is drawn now is exactly what a saved placement gives later
         // Nobody may ever stand under a wrong father: the drawn sheet is read once, and in doubt the family is placed again in the simplest way.
        auto broken = [&] { int n = 0; static const std::set<std::string> LOOKS{"small", "gate", "uneven", "note"}; for (auto& [name, c] : faults()) if (!LOOKS.count(name)) n += c; return n; };
        if (int n = broken()) { json keep = layout_json(); try { plan = make_plan(kin, p ? Progress([&](double v) { return p(.98 + .01 * v); }) : p, true); load_layout(layout_json()); if (broken() >= n) load_layout(keep); } catch (const Cancelled&) { ready = false; throw; } catch (const std::runtime_error&) { load_layout(keep); } }
        if (p && !p(1)) throw Cancelled();
    }
    json layout_json() const override {
        need(); auto R = [](double x) { return round_n(x, 5); }; auto V = [&](const Vec& v) { json j = json::array(); for (double x : v) j.push_back(R(x)); return j; }; json j{{"art", "shamsa"}, {"version", 2}, {"mode", plan.mode}, {"middle", V({plan.r_c, plan.s_R, plan.r_s, plan.r_b0, plan.r_b1})}, {"rim", R(plan.r_rim0)}, {"dense", plan.dense}, {"cost", R(plan.cost)}, {"div", V(plan.div)}}; json& G = j["rings"] = json::array(); json& P = j["people"] = json::array();
        for (auto& g : plan.rings) { json r{{"gen", g.gen}, {"tag", g.tag}, {"link", R(g.link)}, {"levels", g.levels}, {"step", R(g.step)}, {"out", R(g.out)}, {"ground", int(g.ground)}, {"pitch", R(g.pitch)}, {"em", R(g.em)}, {"line", R(g.line)}, {"bead", R(g.bead)}, {"under", R(g.under)}, {"emax", V(g.emax)}, {"emin", R(g.emin)}, {"margin", R(g.margin)}, {"emcap", R(g.emcap)}}; for (auto& o : g.rows) r["rows"].push_back(V({o.r0, o.r1, o.r2, o.r3})); G.push_back(r); }
        for (S i = 0; i < fam.size(); i++) { auto& s = plan.at[i]; auto* p = fam.all[i].get(); P.push_back({{"id", p->id}, {"of", p->parent ? p->parent->id : -1}, {"name", p->name}, {"ang", R(s.ang)}, {"pos", R(s.pos)}, {"hw", R(s.hw)}, {"row", s.row}, {"level", s.level}, {"em", R(s.em)}, {"dx", R(s.dx)}, {"dy", R(s.dy)}, {"sx", R(s.sx)}, {"note", R(s.note)}}); if (!p->note.empty()) P.back()["below"] = p->note; } return j;
    }
    void load_layout(const json& j) override {
        if (j.value("art", "") != "shamsa" || j.value("version", 0) != 2 || !j.contains("people") || j.at("people").size() != fam.size()) throw std::runtime_error("This placement belongs to another family or artwork."); Plan q; auto V = [](const json& a) { return a.get<Vec>(); }; auto m = V(j.at("middle")); if (m.size() != 5) throw std::runtime_error("The placement is damaged."); q.r_c = m[0]; q.s_R = m[1]; q.r_s = m[2]; q.r_b0 = m[3]; q.r_b1 = m[4]; q.r_rim0 = j.at("rim"); q.dense = j.at("dense"); q.mode = j.value("mode", ""); q.cost = j.value("cost", 0.); q.div = V(j.at("div"));
        for (auto& r : j.at("rings")) { Ring g; g.gen = r.at("gen"); g.tag = r.at("tag"); g.link = r.at("link"); g.levels = r.at("levels"); g.step = r.at("step"); g.out = r.at("out"); g.ground = Ground(r.at("ground").get<int>()); g.pitch = r.at("pitch"); g.em = r.at("em"); g.line = r.at("line"); g.bead = r.at("bead"); g.under = r.at("under"); g.emax = V(r.at("emax")); g.emin = r.at("emin"); g.margin = r.at("margin"); g.emcap = r.at("emcap"); for (auto& o : r.at("rows")) { auto v = V(o); if (v.size() == 4) g.rows.push_back({v[0], v[1], v[2], v[3]}); } if (g.rows.empty()) throw std::runtime_error("The placement is damaged."); q.rings.push_back(g); }
        if (q.rings.size() + 3 != kin.lv.size()) throw std::runtime_error("This placement belongs to another family."); std::map<int, int> at; for (S i = 0; i < fam.size(); i++) at[fam.all[i]->id] = int(i); q.at.resize(fam.size()); std::vector<char> seen(fam.size(), 0); bool renamed = false;
        for (auto& o : j.at("people")) { auto it = at.find(o.at("id").get<int>()); if (it == at.end() || seen[S(it->second)]) throw std::runtime_error("This placement belongs to another family."); S i = S(it->second); seen[i] = 1; auto* p = fam.all[i].get(); if (o.at("of").get<int>() != (p->parent ? p->parent->id : -1)) throw std::runtime_error("This placement belongs to another family."); auto& s = q.at[i]; s.ang = o.at("ang"); s.pos = o.at("pos"); s.hw = o.at("hw"); s.row = o.at("row"); s.level = o.at("level"); s.em = o.at("em"); s.dx = o.at("dx"); s.dy = o.at("dy"); s.sx = o.at("sx"); s.note = o.value("note", 0.); if (s.note > 0 && !p->note.empty()) kin.write(int(i), s.note); renamed |= o.value("name", "") != p->name;
            if (p->gen > 1) { const std::string was = o.value("below", ""); if (was.empty() != p->note.empty()) throw std::runtime_error("This placement was made without the small lines, or with others."); renamed |= was != p->note; } }   // a cell made for the name alone has no room for a line below it: the family is placed anew
        if (renamed) seat_names(kin, q); plan = std::move(q); ready = true; pics = {};   // a corrected name keeps its place and is only fitted anew
    }
    Sheet sheet() override { need(); record(); Sheet s; s.W = W; s.H = H; s.paper = paper("ivory"); s.wob = .6; auto d = [this](int i) { return [q = pics[S(i)]](Canvas& c) { c.drawPicture(q); }; }; s.color = d(0); s.foil = d(1); s.flow = d(2); s.text = d(3); return s; }
    std::vector<NameBox> names() const override {
        need(); std::vector<NameBox> o; for (S i = 0; i < fam.size(); i++) { auto* p = fam.all[i].get(); auto& s = plan.at[i]; auto at = [&](double r) { return Sheetwork::pt(s.ang, r); }; if (plan.column()) { V2 c = in_column(plan, p->gen); double d = 2 * (p->gen == 1 ? plan.r_c : plan.s_R); o.push_back({p->id, c.x, c.y, d, d, 0}); continue; } if (p->gen == 1) { o.push_back({p->id, CX, CY, 2 * plan.r_c, 2 * plan.r_c, 0}); continue; } if (p->gen == 2) { V2 c = at(plan.r_s); o.push_back({p->id, c.x, c.y, 2 * plan.s_R, 2 * plan.s_R, 0}); continue; }
            auto& g = plan.rings[S(p->gen - 3)]; auto& r = g.rows[S(s.row) % g.rows.size()]; if (!g.tag) { V2 c = at(r.r0); o.push_back({p->id, c.x, c.y, 2 * r.r1, 2 * r.r1, 0}); continue; } double m = (r.r0 + r.r3) / 2; V2 c = at(m); o.push_back({p->id, c.x, c.y, r.r3 - r.r0, 2 * m * std::tan(rad(s.hw)), -rad(s.ang)}); } return o;
    }
    /// Read from the drawn shapes themselves and not from the family table: every connected piece of connector line may touch
    /// one father's cell and that man's own children, all of them, and nobody else.
    std::map<std::string, int> faults() const override {
        need(); record(); std::map<std::string, int> o{{"misread", 0}, {"overlap", 0}, {"outside", 0}, {"on_line", 0}, {"touching", 0}, {"small", 0}, {"gate", 0}, {"uneven", 0}, {"note", 0}, {"lost", 0}}; std::vector<const Person*> who; std::vector<Region> C; std::vector<Box> B; std::map<const Person*, S> ix; for (auto& u : fam.all) { auto it = log.cell.find(u.get()); if (it == log.cell.end()) { o["lost"]++; continue; } ix[u.get()] = who.size(); who.push_back(u.get()); C.push_back(Region::from(it->second)); B.push_back(C.back().bounds()); }
        BoxIndex I(B); std::vector<Region> L; for (auto& [p, q] : log.link) L.push_back(Region::from(q)); Region lines = Region::unite(L); std::map<const Person*, std::set<const Person*>> found; std::vector<Region> pieces = lines.buffer(.02).parts(); std::vector<Box> LB;
        for (auto& g : pieces) { LB.push_back(g.bounds()); std::vector<const Person*> T; for (int i : I.query(LB.back())) if (C[S(i)].intersects(g)) T.push_back(who[S(i)]); const Person* f = nullptr; int heads = 0; for (auto* p : T) if (std::all_of(T.begin(), T.end(), [&](auto* q) { return q == p || q->parent == p; })) f = p, heads++; if (heads != 1 || T.size() < 2) { o["misread"]++; continue; } for (auto* q : T) if (q != f) found[f].insert(q); }
        for (auto& u : fam.all) { std::set<const Person*> want(u->kids.begin(), u->kids.end()); if (want != found[u.get()]) o["misread"]++; }
        for (S i = 0; i < C.size(); i++) for (int j : I.query(B[i])) if (S(j) > i && (C[i] & C[S(j)]).area() > .01) o["overlap"]++;
        std::vector<Region> N, U; std::vector<Box> NB;   // U: hull of each name. Only a name whose hull is in doubt is looked at stroke by stroke
        std::vector<const Person*> NP; std::set<const Person*> named; BoxIndex LI(LB); for (auto& [p, q] : log.text) if (p) { NP.push_back(p); named.insert(p); N.push_back(Region::from(q)); NB.push_back(N.back().bounds()); U.push_back(Region::from(N.back().hull())); }
        for (S i = 0; i < N.size(); i++) { auto in = log.inner.find(NP[i]); const Region cell = in != log.inner.end() ? Region::from(in->second) : C[ix.at(NP[i])]; if ((U[i] - cell).area() > 1e-3 && (N[i] - cell).area() > 1e-3) o["outside"]++; for (int j : LI.query(NB[i])) if (U[i].intersects(pieces[S(j)]) && N[i].intersects(pieces[S(j)])) { o["on_line"]++; break; } }
        BoxIndex NI(NB); for (S i = 0; i < N.size(); i++) for (int j : NI.query(NB[i])) if (S(j) > i && NP[i] != NP[S(j)] && U[i].intersects(U[S(j)]) && N[i].intersects(N[S(j)])) o["touching"]++; for (S i = 0; i < fam.size(); i++) { auto* p = fam.all[i].get(); if (!named.count(p)) o["lost"]++; if (p->gen > 1 && plan.at[i].em < LEGIBLE - 1e-6) o["small"]++; } o["gate"] = gates(kin, plan); o["uneven"] = uneven(kin, plan); for (S i = 0; i < fam.size(); i++) if (auto* p = fam.all[i].get(); p->gen > 1 && !p->note.empty() && plan.at[i].em * plan.at[i].note < .64 * NOTE) o["note"]++; return o;
    }
private:
    Family fam; Wishes wish; Kin kin; Plan plan; bool ready = false; mutable std::array<sk_sp<SkPicture>, 4> pics; mutable Shapes log; mutable std::mutex mx;
    void need() const { if (!ready) throw std::runtime_error("The sheet is not placed yet."); }
    void record() const { std::lock_guard<std::mutex> lock(mx); if (pics[3]) return; log = {}; for (int i = 0; i < 4; i++) { SkPictureRecorder R; SkRTreeFactory T; Canvas* c = R.beginRecording(SkRect::MakeWH(W, H), &T); Sheetwork(*c, Pass(i), kin, plan, wish, &log).all(); pics[S(i)] = R.finishRecordingAsPicture(); }}
};
}  // namespace ar::shamsa
namespace ar { std::unique_ptr<Artwork> make_shamsa(Family&& f, const Wishes& w) { return std::make_unique<shamsa::Shamsa>(std::move(f), w); } }
