// The rings of the shamsa: how many rows, how wide, medallions or tags. Chosen from the size and the shape of the family.
#include "shamsa.h"
#include <algorithm>
namespace ar::shamsa {
using S = size_t;
namespace {
// ---- the rings of the ordinary family: four or five generations. Fewer people: larger medallions, and the rim of woven bands grows to keep the disc full
void middle(Plan& P, int NS) {
    if (NS <= 3) { P.r_c = 47, P.s_R = 33, P.r_s = 85, P.r_b0 = 122, P.r_b1 = 134; return; } if (NS == 4) { P.r_c = 42, P.s_R = 27, P.r_s = 74, P.r_b0 = 105, P.r_b1 = 116; return; } if (NS == 5) { P.r_c = 38, P.s_R = 21.6, P.r_s = 70, P.r_b0 = 96, P.r_b1 = 106; return; }
    P.r_c = 38; P.r_s = std::max({70., NS * 4.46, std::min(82., 58 + 2. * NS)}); P.s_R = std::min({21.6, (2 * M_PI * P.r_s / NS - 5) / 2, P.r_s - P.r_c - 9}); P.r_b0 = P.r_s + P.s_R + 4.4; P.r_b1 = P.r_b0 + 10;
}
/// Larger medallions for the sons, for families whose sons have the longest names.
void larger_sons(Plan& P, int NS) {
    double s = P.s_R * 1.25, r = P.r_s; for (int i = 0; i < 6; i++) r = std::max(P.r_s, P.r_c + s + 8), s = std::min(s, (2 * M_PI * r / NS - 5) / 2); if (s <= P.s_R) return; const double d = r + s - P.r_s - P.s_R; P.r_s = r; P.s_R = s; P.r_b0 += d; P.r_b1 += d;
}
struct Grid { double hi, lo, gmin, Dv, step, over; };
/// small: factor for the medallions of the last ring.
Grid usual(const Kin& k, Plan& P, bool two, bool large, double small = 1) {
    middle(P, k.NS); if (large) larger_sons(P, k.NS); int G = int(k.lv.size()) - 1; double r_a = P.r_b1 + 5.4; P.rings.assign(S(G - 2), {}); Ring &a = P.rings[0], &z = P.rings.back(); int n3 = std::max(1, int(k.lv[3].size())), nO = int(k.lv[S(G)].size()); a.gen = 3; z.gen = G; z.tag = false; double g_R, r_3, r_e, r_l; bool tag2 = false;
    if (G == 5) {
        Ring& m = P.rings[1]; m.gen = 4; m.tag = true; double b, tg;
        if (nO > 90 || two) { tag2 = true; if (P.r_b1 > 108.5) { double q = 106 / P.r_b1; for (double* v : {&P.r_c, &P.s_R, &P.r_s, &P.r_b0, &P.r_b1}) *v *= q; r_a = P.r_b1 + 5.4; } g_R = 16.4; r_3 = 134; m.link = 157.2; m.rows = {{163, 166.4, 197.2, 202}}; r_e = 205; r_l = 210.6; z.rows = {{217, 220.6, 250.4, 257}, {252.4, 259, 292.6, 300}}; P.r_rim0 = 302; tg = 8.9; z.emax = {8.9, 9.9}; z.emin = 6.9; z.margin = .85; }
        else { g_R = std::min(23., .40 * 2 * M_PI * (r_a + 28) / n3); r_3 = r_a + 6.3 + g_R; m.link = r_3 + g_R + 6.4; b = m.link + 6; m.rows = {{b, b + 4, b + 38, b + 44}}; r_e = b + 47; r_l = r_e + 6; b = r_l + 6.6; z.rows = {{b, b + 4.6, 291, 299.5}}; P.r_rim0 = 302; tg = 11.6; z.emax = {13}; z.emin = 9; z.margin = 1.3; }
        double q = tag2 ? 1 : 1.3; z.tag = true; m.em = tg * (k.latin ? .97 : 1); m.line = .95 * q; m.bead = q; m.margin = 1.15; m.out = r_e;
    } else {
        const bool few = !nO && k.f.size() <= 14; g_R = std::min(few ? std::max(28., P.s_R) : 28., .415 * 2 * M_PI * (r_a + 32) / n3); r_3 = r_a + 6.6 + g_R; r_e = r_3 + g_R + 4; r_l = r_e + 6.4; double b = r_l + 6.6; a.out = r_e; z.under = 1.8; z.emcap = 18.5;
        if (!nO) { z.rows = {{b + 19, 19}}; P.r_rim0 = b + 42; } else if (nO <= 23) { double q = 27 * small; z.rows = {{b + q, q}}; P.r_rim0 = b + 2 * q + 4.5; } else { double q = std::min({22., 1300. / nO * .62, (300 - b - 5.7) / 3.72}) * small; z.rows = {{b + q, q}, {b + q + 1.72 * q, q + 1.2}}; P.r_rim0 = b + q + 1.72 * q + q + 1.2 + 4.5; }
    }
    a.rows = {{r_3, g_R}}; a.link = r_a; a.line = g_R < 20 ? 1.15 * g_R / 16.4 : 1.5; a.bead = g_R < 20 ? 1.15 : 1.5; a.under = 1.6; a.emcap = g_R < 17 ? 12.4 : g_R > 28 ? 22 : 17.5; z.link = r_l; z.line = z.bead = tag2 ? .80 : 1.25; z.out = P.r_rim0; z.ground = Ground::Sand; P.dense = tag2;
    auto& o = z.rows[0]; double rO = z.tag ? (o.r0 + o.r1 + o.r2 + o.r3) / 4 : o.r0, rO0 = z.tag ? o.r1 : rO;
    if (tag2) return {1.66, 1.44, .27, 5.0, .01, 2.0}; if (z.tag) return {deg(24.5 / rO0), deg(15 / rO0), 1.0, deg(13 / rO), .1, 1.2}; if (!z.two()) return {deg((2 * o.r1 + 5) / rO), deg((2 * o.r1 + 1.6) / rO), .6, deg(41 / rO), .05, .6}; return {deg((2 * o.r1 + 12) / 2 / rO), deg(o.r1 * 1.30 / rO), .8, deg(13 / rO), .05, 1.0};
}
constexpr double FULL = 290;                                                 // names come first: the rim of woven bands only keeps the room outside this radius
/// The whole placement larger: angles stay, every radius and every letter grows.
void zoom(Plan& P, double q) {
    if (q < 1.01) return; const double thin = std::sqrt(q); for (double* v : {&P.r_c, &P.s_R, &P.r_s, &P.r_b0, &P.r_b1, &P.r_rim0}) *v *= q;
    for (auto& g : P.rings) { for (auto& r : g.rows) for (double* v : {&r.r0, &r.r1, &r.r2, &r.r3}) *v *= q; for (double* v : {&g.link, &g.step, &g.out, &g.em, &g.len, &g.cap, &g.emin, &g.emcap}) *v *= q; for (double& v : g.emax) v *= q; for (double* v : {&g.line, &g.bead, &g.under, &g.margin}) *v *= thin; }
}
/// Only a founder and his sons: they fill the tray, one band of palms goes round them.
bool sons_only(const Kin& k, Plan& P, const std::function<void()>& tick) {
    if (k.lv.size() != 4) return false; const double q = 2.327 / k.NS; P = {}; P.mode = "usual"; P.r_b0 = 232; P.r_b1 = 244; P.r_rim0 = FULL; P.s_R = std::min(k.NS < 5 ? 57. : 54., 225 * q / (1 + q)); P.r_s = P.r_b0 - 7 - P.s_R; P.r_c = std::min(74., P.r_s - P.s_R - 14);
    Ring g; g.gen = 3; g.link = 247; g.out = FULL; g.ground = Ground::Sand; g.rows = {{269, 19}}; P.rings = {g}; Try t{9, 1, 0, false, true, 1, 10.4, 0}; if (!solve(k, P, t, false, tick)) return false; widths(k, P, t); return true;
}
/// One line of sons, a man, his son, his grandson: they stand below each other in the middle of the tray.
bool column(const Kin& k, Plan& P) {
    int n = int(k.f.size()); if (n < 2 || n > 7) return false; for (auto& p : k.f.all) if (p->kids.size() > 1) return false; P = {}; P.mode = "column"; P.r_b0 = 232; P.r_b1 = 244; P.r_rim0 = FULL; const double gap = 9, H = 2 * (P.r_b0 - 9); P.r_c = std::min(78., (H - gap * (n - 1)) / (2 + 1.62 * (n - 1))); P.s_R = .81 * P.r_c;
    P.r_s = P.r_c + P.s_R + std::min(n > 2 ? 16. : 24., (H - 2 * P.r_c - 2 * P.s_R * (n - 1)) / (n - 1)); Ring g; g.link = 247; g.out = FULL; g.ground = Ground::Sand; g.rows = {{269, 19}}; g.emcap = 34; for (S i = 3; i < k.lv.size(); i++) g.gen = int(i), P.rings.push_back(g); P.at.assign(S(n), {}); return true;
}
bool usual_plan(const Kin& k, Plan& best, double yard, bool large, const std::function<void()>& tick) {
    int G = int(k.lv.size()) - 1; if (G > 5) return false;
    for (bool two : {false, true}) {
        if (two && (G != 5 || k.lv[5].size() < 45)) break; Plan P; Grid g = usual(k, P, two, large); bool tag = P.rings.back().tag; if (P.rings[0].rows[0].r1 < 13 || P.r_rim0 > 303 || (tag && P.rings.back().rows[0].r2 - P.rings.back().rows[0].r1 < 24)) continue; double bv = 9e9; bool got = false; Try bt;
        for (double lo : tag ? Vec{1., .86} : Vec{1., .9, .8, .7, .6}) { if (!tag) g = usual(k, P, two, large, lo);   // tags stand closer, medallions become smaller
            for (bool fr : {false, true}) { for (double k4 : G == 5 ? Vec{1., .9, .8, .72} : Vec{1.}) {
            for (double u : arange(g.hi, g.lo * (tag ? lo : 1) - 1e-9, -g.step)) {   // as wide a cell as possible, as long as every father can stay with his children
                Try t{u, g.gmin, g.Dv, fr, true, k4, 10.4, yard}; Plan q = P; if (!solve(k, q, t, false, tick)) continue; double v = q.cost * (1 + g.over * (g.hi - u) / g.hi * 3); if (v < bv) bv = v, best = std::move(q), bt = t, got = true; if (P.dense) break;
            }
            if (got) { for (auto& r : best.rings) if (r.gen == 4 && r.tag && G == 5) r.emax = {r.em * k4 + .3}, r.emin = std::min(7.2, r.em * k4 - 1.2); best.mode = "usual"; { Plan c = best; widths(k, c, bt); seat_names(k, c); zoom(best, clip(k.f.size() <= 12 ? 2. : 14 / smallest_letter(k, c), 1, FULL / best.r_rim0)); } widths(k, best, bt); return true; }
        } } }
    }
    return false;
}

// ---- every other family: any number of generations and any shape. Each ring is one row of medallions or one or two rows of tags;
// the letters are made as large as the narrowest ring allows, then every other ring takes what room is left.
enum Kind : char { Med, One, Two };
struct Need { int n = 0; double w = 2, h = 1.1, reach = 1.2; };                 // names of a generation at letter size 1. A few very long names are written smaller, they do not set the size for all
struct Want { std::vector<char> kind; Vec e; std::vector<int> arcs; double z = 1, air = 0, slack = 0; bool lanes = true; double yard = 1.2; };
constexpr double END = 302, STEP = 2.6;

double medal_size(double room) { double a = 4, b = 60; for (int i = 0; i < 40; i++) { double m = (a + b) / 2; (medal_room(m) < room ? a : b) = m; } return b; }
std::vector<Need> needs(const Kin& k) {
    std::vector<Need> o; for (S g = 3; g < k.lv.size(); g++) { Need q; Vec w, h, r; for (auto* p : k.lv[g]) { S i = S(k.at(p)); w.push_back(k.w[i]); h.push_back(k.h0[i]); r.push_back(k.reach[i]); } q.n = int(w.size()); if (q.n) { auto top = [](Vec v, double c) { double m = *std::max_element(v.begin(), v.end()); return std::max(percentile(std::move(v), 90), m / c); }; q.w = std::max(1.5, top(w, 1.25)); q.h = top(h, 1.18); q.reach = top(r, 1.2); } o.push_back(q); } return o;
}
void small_middle(Plan& P, int NS, double z) {
    if (NS <= 5) { middle(P, NS); for (double* v : {&P.r_c, &P.s_R, &P.r_s, &P.r_b0, &P.r_b1}) *v *= z; return; }
    P.r_c = 38 * z; P.s_R = 21.6 * z; for (int i = 0; i < 60; i++) { P.r_s = std::max(P.r_c + P.s_R + 9 * z, NS * (2 * P.s_R + 5) / (2 * M_PI)); if (P.r_s < 82 * z + 12 || P.s_R < 12) break; P.s_R *= .97; } P.r_b0 = P.r_s + P.s_R + 4.4 * z; P.r_b1 = P.r_b0 + 10 * z;
}
/// Radii of all rings for these letters. False if the disc is too small.
bool build(const Kin& k, const std::vector<Need>& N, const Want& w, Plan& P) {
    P = {}; P.mode = "rings"; small_middle(P, k.NS, w.z); S m = N.size(); double a = w.air, r = P.r_b1 + 3.6 + 1.8 * a; P.rings.assign(m, {}); P.dense = w.kind[m - 1] == Two;
    for (S i = 0; i < m; i++) {
        Ring& g = P.rings[i]; const Need& q = N[i]; bool last = i + 1 == m; g.gen = 3 + int(i); double e = w.e[i], R = q.n && w.kind[i] == Med ? std::max(12., medal_size(e * q.reach)) : 0, t = R < 20 ? 1.15 * std::sqrt(R / 16.4) : 1.5; if (last) t = std::min(1.25, t); double fat = clip((e - 6) / 6, 0, 1), fine = w.kind[i] == Two ? clip((6.6 - e) / 3, 0, 1) : 0; if (w.kind[i] != Med) t = .80 + .45 * fat - .2 * fine; g.em = e; g.link = r; g.step = std::max(STEP, 2.2 * t + .5); g.levels = w.arcs[i]; r += (g.levels - 1) * g.step + 3.8 + 2.4 * a;   // step: arcs and their beads on neighbouring radii stay apart
        g.tag = w.kind[i] != Med; g.ground = last ? Ground::Sand : i < 2 ? Ground::Lapis : (i / 2) % 2 ? Ground::Green : Ground::Lapis; g.line = last || g.tag ? .80 + .45 * fat - .2 * fine : 0; g.bead = g.line * 1.04;
        if (last && !q.n) { double b = std::min(r + 50, END); g.tag = false; g.rows = {{(r + b) / 2, std::max(4., (b - r) / 2)}}; r = std::max(r, b); g.emcap = 12; break; }
        if (!g.tag) { g.rows = {{r + R, R}}; r += 2 * R; g.line = g.bead = t; g.under = 1.6; g.emcap = std::min(k.f.size() <= 24 ? 26. : 18.5, e * 1.25); }
        else {
            double pad = 10.5 * clip(e / 8.9, .60, 1), C = std::max(q.w, 1.9) * e + pad, foot = .33 * pad, tipl = (w.kind[i] == Two ? .62 : .46) * pad; g.len = C - pad; g.emax = {std::min(13., e * 1.06)}; g.emin = e * .84; g.margin = .7 + .5 * fat - .15 * fine; g.cap = std::max(.86 * e, 4.6);
            for (int z = 0; z < (w.kind[i] == Two ? 2 : 1); z++) { double f = foot, c = C; if (z) r -= .42 * pad, f = .62 * pad, c += .24 * pad; g.rows.push_back({r, r + f, r + c - tipl, r + c}); r += c; if (z) g.emax.push_back(std::min(13., e * 1.14)); }   // the far row stands with a long pointed foot between the gables of the near one
            g.pitch = w.kind[i] == Two ? deg((q.h * e + 3.5 - 1.2 * fine) / 2 / g.rows[0].r1) : last ? deg((q.h * e + 2.6) / g.rows[0].r1) : 0;
        }
        if (last) { r += 2 + 2 * a; break; } bool edge = i + 2 == m || (i >= 1 && i % 2 == 1); if (edge) { g.out = r + 2.2 + .9 * a; r = g.out + 3 + 2.8 * a; } else r += 2.8 + 3 * a;
    }
    P.r_rim0 = r; P.rings.back().out = r; return r <= END + 1e-6;
}
/// Moves the rings outwards until the disc is full: further out every name has more room. False if there is no room even without air.
bool fill(const Kin& k, const std::vector<Need>& N, Want& w) {
    Plan P; double lo = 0, hi = 1.6; w.air = 0; if (!build(k, N, w, P)) return false; w.air = hi; if (build(k, N, w, P)) return true; for (int i = 0; i < 9; i++) { w.air = (lo + hi) / 2; (build(k, N, w, P) ? lo : hi) = w.air; } w.air = lo; return true;
}
Try spread(const Kin& k, const Want& w, const Plan& P) {
    auto& g = P.rings.back(); auto& o = g.rows[0]; double r = g.tag ? o.r1 : o.r0; Try t; t.lanes = w.lanes; t.yard = w.yard; t.free = w.lanes && w.slack < 0; t.minw = 7.6; double s = std::max(0., w.slack); t.U = g.tag ? g.pitch : deg((2 * o.r1 + 2.2) / o.r0); t.gmin = deg((P.dense ? .5 + 1.2 * w.yard + 1.5 * s : .8 + 1.8 * w.yard + 4 * s) / r); t.Dv = std::min(5., (6 + 19 * s) / std::max(1, k.NS)); return t;
}
bool fits(const Kin& k, const Ring& g, int n) { double s = 0; if (!n) return true; if (g.two()) s = n * g.pitch; else if (g.tag) s = n * deg((k.latin ? 1.0 : 1.05) * std::max(5., g.em) / g.rows[0].r2); else s = n * deg((2 * g.rows[0].r1 + 1.7) / g.rows[0].r0); return s < 360;
}
bool possible(const Kin& k, const std::vector<Need>& N, Want& w, Plan& P) {
    if (!build(k, N, w, P)) return false; for (S i = 0; i < N.size(); i++) if (!fits(k, P.rings[i], N[i].n)) return false;
    if (w.lanes) for (double s : {0., -1.}) { w.slack = s; if (solve(k, P, spread(k, w, P), true, {})) return true; } w.slack = 0; return !w.lanes && solve(k, P, spread(k, w, P), true, {});
}
double top_size(char kind, S i, S all) { return kind == Med ? (i ? 15. : 17.) * (all <= 24 ? 1.5 : 1) : 13.; }
/// The best rings with every letter at least so large; e: the size all rings share. score: what an answer must beat, then what it reached.
bool search(const Kin& k, const std::vector<Need>& N, bool lanes, double yard, bool large, const std::vector<int>& arcs, Want& best, double& score, const std::function<void()>& tick) {
    S m = N.size(); const double floor = score; int G = int(m) + 2; std::vector<double> Z = large ? Vec{1.25} : G >= 6 || k.f.size() > 250 || k.NS > 5 ? Vec{1, .9, .8, .7, .62} : Vec{1, .9, .8};
    for (double z : Z) {
        std::vector<char> kind(m, Med); std::function<void(S)> go = [&](S i) {
            if (i < m) { int n = N[i].n; if (!n) { kind[i] = Med; go(i + 1); return; } for (char c : {Med, One, Two}) { if (c == Med && n > (i ? 40 : 34)) continue; if (c == Two && n < 24) continue; if (c == One && n > 170) continue; kind[i] = c; go(i + 1); } return; }
            tick(); double fav = 1 - .22 * (1 - z); if (kind[0] == Med && N[0].n) fav *= 1.3; for (S j = 1; j < m; j++) if (kind[j] == Med && N[j].n) fav *= 1.12; if (N[m - 1].n && kind[m - 1] == Two && N[m - 1].n < 40) fav *= .95;
            Plan mid; small_middle(mid, k.NS, z); double top, room = son_room(mid, top), cap = 1e9; for (auto* s : k.lv[2]) { Spot t; seat_round(k, k.at(s), room, top, t); cap = std::min(cap, t.em * 1.1); }   // a small middle is no gain when the sons' own names suffer
            auto worth = [&](double e) { return std::min(e * fav, cap) + .05 * e * fav; };
            Want w; w.kind = kind; w.z = z; w.lanes = lanes; w.yard = yard; w.arcs = arcs; auto set = [&](double e) { w.e.clear(); for (S j = 0; j < m; j++) w.e.push_back(std::min(e, top_size(kind[j], j, k.f.size()))); }; double hi = 17, lo = std::max(2.2, score / 1.05 / fav); Plan P; set(lo); if (!build(k, N, w, P)) return; for (int q = 0; q < 14; q++) { double c = (hi + lo) / 2; set(c); (build(k, N, w, P) ? lo : hi) = c; }
            auto inner = [&](double e, double f) { set(e); for (S j = 0; j + 1 < m; j++) w.e[j] = std::min(w.e[j] * f, top_size(kind[j], j, k.f.size())); w.air = 0; if (!build(k, N, w, P)) return false; for (S j = 0; j + 1 < m; j++) if (!fits(k, P.rings[j], int(N[j].n * 1.1))) return false; return true; };
            for (double e = lo; worth(e) > score && e > 2.2; e *= .965) {   // small letters leave room: larger inner rings and more air carry the crowded outer ring further out
                double f0 = 1, f1 = 3; for (int q = 0; q < 8; q++) { double c = (f0 + f1) / 2; (inner(e, c) ? f0 : f1) = c; } bool ok = false; for (double f : {f0, std::sqrt(f0), 1.}) { if (f < f0 && f0 < 1.05) break; inner(e, f); if (fill(k, N, w) && possible(k, N, w, P)) { ok = true; break; } } if (!ok) continue; score = worth(e); best = w; break;
            }
        }; go(0);
    }
    return score > floor;
}
/// Gives the room that is left to the rings, smallest letters first; what remains stays as space between them. A ring that grows carries the ones outside it
/// further out, where a crowded ring may find room again.
void loosen(const Kin& k, const std::vector<Need>& N, Want& w, const std::function<void()>& tick) {
    S m = N.size(); std::vector<char> done(m, 0); std::vector<int> again(m, 0); Plan P; bool lanes = w.lanes; for (S i = 0; i < m; i++) if (!N[i].n) done[i] = 1; auto ok = [&](Want& t) { t.lanes = lanes; return fill(k, N, t) && possible(k, N, t, P); };
    int tries = 60; for (; tries-- > 0;) { S b = m; for (S i = 0; i < m; i++) if (!done[i] && (b == m || w.e[i] < w.e[b])) b = i; if (b == m) break; tick(); Want t = w; t.e[b] *= 1.05; if (t.e[b] <= top_size(w.kind[b], b, k.f.size()) && ok(t)) { w = t; again[b]++; for (S i = b + 1; i < m; i++) if (done[i] && N[i].n && w.e[i] < w.e[b] && again[b] % 4 == 1) done[i] = 0; } else done[b] = 1; }
}
bool finish(const Kin& k, const std::vector<Need>& N, Want w, Plan& best, const std::function<void()>& tick) {
    double bv = 9e18; bool got = false; Plan base; Want ww = w; if (!possible(k, N, ww, base)) return false; double s0 = ww.slack;
    for (double s : {1., .6, .3, .1, 0.}) for (double wide : {1.12, 1.0}) {   // roomy groups first, as long as every father can stay with his children
        if (got && s < .3) break; Want t = w; t.slack = s0 < 0 ? s0 : s; Plan P = base; Try y = spread(k, t, P); if (s0 < 0) y.gmin *= 1 + s, y.Dv *= 1 + s; y.U *= wide; if (!solve(k, P, y, true, {}) || !solve(k, P, y, false, tick)) continue; double v = P.cost * (1 + 1.2 * (1 - s) + 2 * (1.12 - wide)); if (v < bv) { bv = v; widths(k, P, y); best = P; got = true; }
    }
    return got;
}
bool ring_plan(const Kin& k, Plan& best, bool plain, double yard, bool large, const std::function<void()>& tick) {
    auto N = needs(k); S m = N.size(); std::vector<int> one(m, 1); Want a, b; double sa = 0, sb = 0; bool la = search(k, N, true, yard, large, one, a, sa, tick); std::vector<int> arcs = one;
    // If fathers must be able to pass each other to use the disc well, their arcs lie on several radii. The number of radii is found by trying.
    Plan pb; bool lb = false; for (int round = 0; round < 5 && !plain; round++) { sb = la ? sa / .78 : 0; if (!search(k, N, false, yard, large, arcs, b, sb, tick)) break; Want t = b; loosen(k, N, t, tick); if (!finish(k, N, t, pb, tick)) break; auto need_ = stack_arcs(k, pb); bool fine = true; for (S i = 0; i < m; i++) { if (need_[i] < 1) { fine = false; round = 9; break; } if (need_[i] > arcs[i]) arcs[i] = need_[i], fine = false; } if (fine) { lb = true; break; } }
    if (lb) { best = pb; return true; } if (!la) return false; loosen(k, N, a, tick); return finish(k, N, a, best, tick);
}
}  // namespace

static Plan choose(Kin& k, bool plain, const std::function<void()>& tick) {
    Plan best; double sb = 0; auto take = [&](bool made, Plan& p, double fav) { if (!made) return; seat_names(k, p); double s = smallest_letter(k, p) * fav * (1 - (k.f.size() > 200 ? .015 : .06) * std::min(5, gates(k, p))); if (s > sb) sb = s, best = std::move(p); };
    for (double yard : k.f.size() > 220 ? Vec{.4} : Vec{1.2, .4}) {   // the open yard before every gate is given up only where the letters would become small
        const double w = 1 - .05 * (1.2 - yard); if (!plain) { Plan a; if (column(k, a) || sons_only(k, a, tick)) { seat_names(k, a); return a; } const double fav = (k.lv.back().empty() ? 1.8 : 1.12) * w; take(usual_plan(k, a, yard, false, tick), a, fav); if (sb < GOOD * fav * 1.3 && k.f.size() <= 100) { Plan c; take(usual_plan(k, c, yard, true, tick), c, fav * .98); } if (sb > GOOD) break; } Plan b; take(ring_plan(k, b, plain, yard, false, tick), b, w); if (sb < GOOD * 1.3 && k.f.size() <= 100) { Plan c; take(ring_plan(k, c, plain, yard, true, tick), c, w * .98); } if (sb > 6.4) break;
    }
    if (sb < SMALLEST) throw std::runtime_error("This family has too many names for the round tray: the letters would be too small to read. Please choose another artwork or leave out a branch."); return best;
}
/// The small lines keep their size when the names grow, so their share of the cell is only known afterwards: with the letters that came out the family is placed again.
Plan make_plan(Kin& k, const Progress& pr, bool plain) {
    int calls = 0; auto tick = [&] { calls++; if (pr && !pr(.98 * (1 - std::exp(-calls / 900.)))) throw Cancelled(); }; Plan p = choose(k, plain, tick); for (int i = 0; i < (k.f.size() > 100 ? 1 : 2) && k.fit_notes(p.at); i++) p = choose(k, plain, tick); return p;
}
}  // namespace ar::shamsa
