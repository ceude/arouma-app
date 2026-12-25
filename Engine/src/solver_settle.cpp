// Last touches: true shapes pushed apart, stalks led to their own father, limbs untangled (soyfix, kin).
#include "solver_model.h"
namespace ar::solver {
/// How far two convex outlines are closer than `gap` (0: they are not); dir points from a to b.
static double touch(const Hull& A, V2 pa, double sa, double ca, const Hull& B, V2 pb, double sb, double cb, double gap, V2& dir) {
    double best = -1e18; V2 d = pb - pa; if (d.x * d.x + d.y * d.y > (A.rad + B.rad + gap) * (A.rad + B.rad + gap)) return 0;
    for (int side = 0; side < 2; side++) {
        const Hull &P = side ? B : A, &Q = side ? A : B; double sp = side ? sb : sa, cp = side ? cb : ca, sq = side ? sa : sb, cq = side ? ca : cb; V2 e = side ? -d : d; double ex = e.x * cp + e.y * sp, ey = -e.x * sp + e.y * cp, c = cq * cp + sq * sp, s = sq * cp - cq * sp;
        for (size_t i = 0; i < P.n.size(); i++) { V2 u = P.n[i]; double nx = u.x * c + u.y * s, ny = -u.x * s + u.y * c, m = 1e18; for (V2 v : Q.v) m = std::min(m, v.x * nx + v.y * ny); double g = m + u.x * ex + u.y * ey - P.o[i]; if (g > best) { best = g; V2 w{u.x * cp - u.y * sp, u.x * sp + u.y * cp}; dir = side ? -w : w; if (best >= gap) return 0; } }
    }
    return gap - best;
}
static double out(const Hull& H, V2 at, double s, double c, V2 q, V2& dir) {   // signed distance of a point from an outline, dir points outwards
    V2 d = q - at; double x = d.x * c + d.y * s, y = -d.x * s + d.y * c, b = -1e18; V2 u; for (size_t i = 0; i < H.n.size(); i++) { double g = H.n[i].x * x + H.n[i].y * y - H.o[i]; if (g > b) b = g, u = H.n[i]; } dir = {u.x * c - u.y * s, u.x * s + u.y * c}; return b;
}
double Model::over(int i, V2& back) const {   // how far a body stands outside the clear paper, with 3 mm in hand because the distances are rounded to a grid; back: the way in
    const Body& B = b[size_t(i)]; double s = 0, c = 1, w = 0; if (B.leaf) sincos(ang[size_t(i)], s, c); V2 q; for (V2 v : B.h.v) { V2 p = pos[size_t(i)] + V2{v.x * c - v.y * s, v.x * s + v.y * c}; double d = room.d(p.x, p.y) + 3; if (d > w) w = d, q = p; } back = {}; if (w <= 0) return 0;
    V2 g{room.d(q.x + 3, q.y) - room.d(q.x - 3, q.y), room.d(q.x, q.y + 3) - room.d(q.x, q.y - 3)}; back = g * (-w / (len(g) + 1e-6)); return w;
}
int settle(Model& m, const Settle& S) {
    const int n = int(m.b.size()); Pts mv(static_cast<size_t>(n)); Vec sa(static_cast<size_t>(n)), ca(sa), x(sa), y(sa), tq(sa); double R = 0; for (auto& b : m.b) R = std::max(R, b.h.rad); std::vector<int> med; for (int i = 0; i < n; i++) if (!m.b[size_t(i)].leaf) med.push_back(i); int left = 0; Pts lc, ld; Vec lr, lt; struct Near { int k, l; double q, deep; }; std::vector<Near> near; std::vector<int> lo; double lrm = 0; const double sc = m.sc, wide = std::max({S.gap, m.air, m.bough, m.leaf_air}); Cells gl;
    for (int it = 0; it < S.iters; it++) {
        double T = double(it) / S.iters, ease = 1 - .55 * clip((T - .6) / .3, 0, 1), clear = S.clear * ease; if (it % 40 == 0 && T < .7) line_up(m, false); if (it % 6 == 0) { m.relimb(); lc.clear(); ld.clear(); lr.clear(); lt.clear(); lo.clear(); lrm = 0; for (size_t z = 0; z < m.br.size(); z++) { const Limb& l = m.br[z]; size_t N = l.C.size(); for (size_t i = 0; i + 1 < N; i++) { int d = std::max(1, int(len(l.C[i + 1] - l.C[i]) / 4 + .5)); for (int j = 0; j < d; j++) { double f = double(j) / d; lc.push_back(l.C[i] + (l.C[i + 1] - l.C[i]) * f); ld.push_back(l.C[i + 1] - l.C[i]); ld.back() = ld.back() / (len(ld.back()) + 1e-9); lr.push_back(l.r[i] + (l.r[i + 1] - l.r[i]) * f); lt.push_back((double(i) + f) / double(N - 1)); lo.push_back(m.bk[z]); lrm = std::max(lrm, lr.back()); } } } Vec X, Y; for (V2 q : lc) X.push_back(q.x), Y.push_back(q.y); gl.build(X.data(), Y.data(), int(X.size()), 12); }
        for (int i = 0; i < n; i++) { if (m.b[size_t(i)].leaf) sincos(m.ang[size_t(i)], sa[size_t(i)], ca[size_t(i)]); else sa[size_t(i)] = 0, ca[size_t(i)] = 1; x[size_t(i)] = m.pos[size_t(i)].x; y[size_t(i)] = m.pos[size_t(i)].y; mv[size_t(i)] = {}; tq[size_t(i)] = 0; } left = 0; Cells g; g.build(x.data(), y.data(), n, 16);
        for (int i = 0; i < n; i++) {
            const Body& a = m.b[size_t(i)]; V2 p = m.pos[size_t(i)];
            g.around(p.x, p.y, a.h.rad + R + wide, [&](int j) { if (j <= i) return; const double air = m.apart(i, j), gap = std::max(air > 1 ? air : 0, S.gap * ease), hard = S.gap * ease; const Body& b = m.b[size_t(j)]; V2 d; double dep = touch(a.h, p, sa[size_t(i)], ca[size_t(i)], b.h, m.pos[size_t(j)], sa[size_t(j)], ca[size_t(j)], gap, d); if (dep < .03) return; const double deep = dep - (gap - hard); if (deep > hard * .8 || dep > gap * .6) left++; if (gap > hard) dep = std::max(deep, 0.0) + .35 * std::min(dep, gap - hard);   // true contact first, then the air around a name
                V2 c = m.pos[size_t(j)] - p, v = d * .8 + c * (.2 / (len(c) + 1e-6)); v = v * (std::min(.9, dep * .5) / (len(v) + 1e-9)); double wa = a.leaf ? 1 : .45, wb = b.leaf ? 1 : .45; mv[size_t(i)] -= v * wa; mv[size_t(j)] += v * wb; if (a.leaf) tq[size_t(i)] += (c.x * -v.y - c.y * -v.x); if (b.leaf) tq[size_t(j)] += (-c.x * v.y + c.y * v.x); });
            // limbs: a plate steps aside at right angles to the limb, so it never gets stuck in the middle of it
            bool plate = !a.leaf; double cl = plate ? clear : .6; near.clear();
            gl.around(p.x, p.y, a.h.rad + lrm + cl, [&](int l) { int k = lo[size_t(l)]; if (k == i || m.b[size_t(k)].par == i) return; const Body& K = m.b[size_t(k)]; if (!plate && (K.fam == a.fam || K.gen > 3)) return; if (k == a.par && lt[size_t(l)] > .93) return; double need = lr[size_t(l)] + cl; V2 e = lc[size_t(l)] - p; if (e.x * e.x + e.y * e.y > (a.h.rad + need) * (a.h.rad + need)) return;
                V2 d; double dep = need - out(a.h, p, sa[size_t(i)], ca[size_t(i)], lc[size_t(l)], d); if (dep < .05) return; double u = e.x / (plate ? a.w : 1), w = e.y / (plate ? a.r : 1), q = u * u + w * w; for (auto& h : near) if (h.k == k) { h.deep = std::max(h.deep, dep); if (q < h.q || (q == h.q && l < h.l)) h.q = q, h.l = l; return; } near.push_back({k, l, q, dep}); });
            std::sort(near.begin(), near.end(), [](const Near& u, const Near& w) { return u.k < w.k; });
            for (auto& h : near) { V2 t = ld[size_t(h.l)], u{-t.y, t.x}, e = p - lc[size_t(h.l)]; double off = e.dot(u); if (off < 0) u = -u, off = -off; double ext = 0; for (V2 w : a.h.v) ext = std::max(ext, -((w.x * ca[size_t(i)] - w.y * sa[size_t(i)]) * u.x + (w.x * sa[size_t(i)] + w.y * ca[size_t(i)]) * u.y)); double dep = std::min(ext + lr[size_t(h.l)] + cl - off, h.deep > cl ? 1e9 : h.deep); if (dep < .05) continue; if (plate && h.deep > cl) left++; V2 v = u * (std::min(.9, dep * .5) * (plate ? 1 : .5)); mv[size_t(i)] += v; double g = lt[size_t(h.l)]; mv[size_t(h.k)] -= v * (.4 * g); int P = m.b[size_t(h.k)].par; if (P >= 0) mv[size_t(P)] -= v * (.4 * (1 - g)); }
        }
        m.rank(mv, .5 * clip((.85 - T) / .3, 0, 1), S.mixed);   // fades with the pull towards the father, or it would carry leaves away from him
        // stalks to their own father, away from other plates
        if (S.hook > 0) for (int i = 0; i < n; i++) {
            const Body& a = m.b[size_t(i)]; if (!a.leaf) continue; V2 s = m.stalk(i), e = m.tip(i), v = m.pos[size_t(a.par)] - s; double d0 = m.plate(a.par, s), k = S.hook * clip((.85 - T) / .3, 0, 1); v = v / (len(v) + 1e-6); if (d0 > 1.9 && k > 0) { mv[size_t(i)] += v * (std::min(.6, .06 * (d0 - 1.9) + .06) * k); mv[size_t(a.par)] -= v * (std::min(.12, .015 * (d0 - 1.9)) * k * (T < .5)); }
            for (int q : med) { if (q == a.par) continue; const Body& Q = m.b[size_t(q)]; V2 o = m.pos[size_t(q)], w = s - o, z = e - o; double lim = Q.w + 6 * sc; if (std::abs(w.x) < lim && std::abs(w.y) < Q.r + 6 * sc) { double d1 = m.plate(q, s); if (d1 < 4.2 && d0 > d1 - .4) { left += d1 < 3.2 && d0 > d1 + .6; V2 u = w / (len(w) + 1e-6); double e_ = std::max(k, .35 * S.hook); mv[size_t(i)] += (u * .6 + v * .5) * (.7 * e_); mv[size_t(q)] -= u * (.15 * e_ * (T < .5)); } }
                if (d0 > 3.5 && std::abs(z.x) < lim && std::abs(z.y) < Q.r + 6 * sc && m.plate(q, e) < 3) { V2 u = z / (len(z) + 1e-6); mv[size_t(i)] += u * (.35 * std::max(k, .35 * S.hook)); } }
        }
        for (int i = 0; i < n; i++) {
            const Body& b = m.b[size_t(i)]; V2 v = mv[size_t(i)]; V2& p = m.pos[size_t(i)]; p += V2{clip(v.x, -1.2, 1.2), clip(v.y, -1.2, 1.2)}; double d = m.can.d(p.x, p.y) + (b.leaf ? b.W * .5 : b.r); if (d > 0) p += V2{m.can.cx - p.x, m.can.cy - p.y} * (.004 * std::min(d, 6.0)); if (m.room.d(p.x, p.y) > -b.h.rad - 3) { V2 o; if (m.over(i, o) > 2) left++; p += V2{clip(o.x, -2, 2), clip(o.y, -2, 2)}; }   // never over the ring or the frame
            if (b.leaf) { V2 f = p - m.pos[size_t(b.par)]; double want = lean(atan2_(f.y, f.x)); m.ang[size_t(i)] = lean(m.ang[size_t(i)] + .08 * fold(want - m.ang[size_t(i)]) + clip(tq[size_t(i)] / (b.L * b.L * .25), -.06, .06)); }
        }
        if (!left && T > .9) break;
    }
    m.relimb(); return left;
}
// ---- crossings
struct Cross { int a, b; V2 at; bool far; };
static std::vector<Cross> crossings(const Model& m) {
    struct Ln { int k; Pts C; Box b; }; std::vector<Ln> B; for (size_t z = 0; z < m.br.size(); z++) { const Limb& l = m.br[z]; int k = m.bk[z]; Ln e{k, l.C, {}}; if (m.b[size_t(k)].gen == 2) { Pts u; for (V2 c : l.C) if (c.y < m.hub.y - 25) u.push_back(c); if (u.size() > 2) e.C = u; } e.b = bounds(e.C); B.push_back(std::move(e)); }
    std::vector<Cross> o; for (size_t i = 0; i < B.size(); i++) for (size_t j = i + 1; j < B.size(); j++) { const Body &a = m.b[size_t(B[i].k)], &b = m.b[size_t(B[j].k)]; if (!B[i].b.hits(B[j].b) || a.par == B[j].k || b.par == B[i].k || a.par == b.par) continue; V2 at; if (lines_cross(B[i].C, B[j].C, &at)) o.push_back({B[i].k, B[j].k, {snap(at.x), snap(at.y)}, a.fam != b.fam}); } return o;
}
static void subtree(const Model& m, int k, std::vector<int>& o) { o.push_back(k); for (int c : m.b[size_t(k)].child) subtree(m, c, o); }
static double knots(const std::vector<Cross>& X) { double c = double(X.size()); for (auto& x : X) c += x.far; return c; }
/// Sheets of the same size, only cheaper to draw: moves one household over the limb that it crosses (or lets the two change places) and keeps every move that leaves fewer crossings.
int untie(Model& m, double reach) {
    m.relimb(); auto X = crossings(m); std::vector<int> T, U; auto at = [&](int k) { int p = m.b[size_t(k)].par; return p < 0 ? m.hub : m.pos[size_t(p)]; };
    for (int budget = 260, q = 0; budget > 0 && q < int(X.size());) {
        Cross x = X[size_t(q)]; const double now = knots(X); double best = now - .5; Pts keep = m.pos, win; std::vector<Cross> after; auto test = [&](double l) { budget--; m.relimb(); auto Y = crossings(m); double v = knots(Y) + l / 400; if (v < best - 1e-6) best = v, win = m.pos, after = std::move(Y); m.pos = keep; };
        for (int s = 0; s < 2; s++) { int k = s ? x.b : x.a; if (m.b[size_t(k)].gen == 2) continue; T.clear(); subtree(m, k, T); for (double f : {1.06, 1.3}) { V2 d = (x.at - keep[size_t(k)]) * f + (at(k) - x.at) * (f > 1.2 ? .15 : .05); double l = len(d); if (l > reach) continue; for (int i : T) m.pos[size_t(i)] += d; test(l * (1 + .05 * double(T.size()))); } }
        if (m.b[size_t(x.a)].gen > 2 && m.b[size_t(x.b)].gen > 2) { V2 d = keep[size_t(x.b)] - keep[size_t(x.a)]; if (len(d) < reach) { T.clear(); U.clear(); subtree(m, x.a, T); subtree(m, x.b, U); bool in = false; for (int i : T) in |= i == x.b; for (int i : U) in |= i == x.a; if (!in) { for (int i : T) m.pos[size_t(i)] += d; for (int i : U) m.pos[size_t(i)] -= d; test(len(d)); } } }
        if (win.empty()) q++; else m.pos = win, X = std::move(after), q = 0;
    }
    m.relimb(); return int(X.size());
}
int uncross(Model& m, int rounds) {   // for a finished sheet: after every move the neighbours are settled again
    m.relimb(); auto X = crossings(m); double was = knots(X); Pts P = m.pos; Vec A = m.ang;
    for (int r = 0; r < rounds && !X.empty(); r++) { size_t n = X.size(); if (untie(m, 110) >= int(n)) break; Settle z; z.iters = 90; settle(m, z); X = crossings(m); double v = knots(X); if (v < was) was = v, P = m.pos, A = m.ang; }
    m.pos = P; m.ang = A; m.relimb(); return int(crossings(m).size());
}
// ---- the few faults that settling cannot reach
/// Gives every misread, stray or stuck leaf a new place at its own father's plate, and brings the smaller of two crossing households round to a free side of its father.
void mend(Model& m, const Faults& F, NpRandom& rnd, double amp) {
    std::map<int, int> ix; for (size_t i = 0; i < m.b.size(); i++) ix[m.b[i].p->id] = int(i); const int n = int(m.b.size()); Vec X(static_cast<size_t>(n)), Y(X); double R = 0; Cells g; auto index = [&] { for (int i = 0; i < n; i++) X[size_t(i)] = m.pos[size_t(i)].x, Y[size_t(i)] = m.pos[size_t(i)].y; g.build(X.data(), Y.data(), n, 20); }; for (auto& b : m.b) R = std::max(R, b.h.rad); index(); std::vector<char> mine(static_cast<size_t>(n), 0);
    auto press = [&](int i, V2 at, double a) { const Body& b = m.b[size_t(i)]; double s = 0, c = 1, v = 0; if (b.leaf) sincos(a, s, c); g.around(at.x, at.y, b.h.rad + R + std::max({.6, m.air, m.leaf_air, m.bough}), [&](int j) { if (j == i || mine[size_t(j)]) return; const Body& q = m.b[size_t(j)]; double t = 0, k = 1; if (q.leaf) sincos(m.ang[size_t(j)], t, k); V2 d; double p = touch(b.h, at, s, c, q.h, m.pos[size_t(j)], t, k, std::max(.6, m.apart(i, j)), d); if (p > 0) v += (q.leaf ? 1 : 3) * (std::max(0.0, p - std::max(0.0, m.apart(i, j) - .6)) + .5 * p); }); const V2 was = m.pos[size_t(i)]; const double wa = m.ang[size_t(i)]; m.pos[size_t(i)] = at; m.ang[size_t(i)] = a; V2 o; v += 4 * m.over(i, o); m.pos[size_t(i)] = was; m.ang[size_t(i)] = wa; double e = m.can.d(at.x, at.y) + (b.leaf ? b.W * .5 : b.r); return v + std::max(0.0, e) * (b.leaf ? 1.2 : .6); };
    for (auto& f : F.list) if (f.kind != 'x' && f.kind != 'u' && f.kind != 'h' && f.kind != 'p' && !(f.kind == 'f' && !m.b[size_t(ix[f.a])].leaf)) {
        int i = ix[f.a]; if (f.kind == 'o' || f.kind == 't') { int k = ix[f.b]; if (!m.b[size_t(i)].leaf || (m.b[size_t(k)].leaf && rnd.random() < .5)) i = k; if (!m.b[size_t(i)].leaf || amp == 0) continue; }
        const int f_ = m.b[size_t(i)].par; const Body& P = m.b[size_t(f_)]; const V2 o = m.pos[size_t(f_)]; Vec th; std::vector<int> sib; for (int k : P.child) if (m.b[size_t(k)].leaf) sib.push_back(k);
        auto seat = [&](int k, double t, double gap, V2& at, double& a) { double s, c, sa, ca; sincos(t, s, c); a = lean(atan2_(s * P.r, c * P.w)); sincos(a, sa, ca); double q = m.b[size_t(k)].L * .47; at = {o.x + (P.w + gap) * c + ca * q, o.y + (P.r + gap) * s + sa * q}; };
        auto worth = [&](int k, V2 at, double a) { double v = press(k, at, a); const Body& b = m.b[size_t(k)]; double sa, ca, w = 0; sincos(a, sa, ca); V2 u; for (auto& l : m.br) for (size_t j = 0; j < l.C.size(); j += 2) { V2 d = l.C[j] - at; double r = b.h.rad + l.r[j]; if (d.x * d.x + d.y * d.y > r * r || m.plate(f_, l.C[j]) <= 0) continue; w = std::max(w, l.r[j] - out(b.h, at, sa, ca, l.C[j], u)); } return v + std::min(w, 8.0) * .35; };
        V2 best, at; double bv = 1e18, ba = 0, a; const double g0 = 1.4 * m.sc, g1 = 5.5 * m.sc; for (int k = 0; k < 72; k++) { double t = 2 * M_PI * (k / 2) / 36; seat(i, t, k & 1 ? g1 : g0, at, a); double v = (worth(i, at, a) + (k & 1) * .4) * (1 + amp * rnd.random()); if (v < bv) bv = v, best = at, ba = a; } m.pos[size_t(i)] = best; m.ang[size_t(i)] = ba; index();
        // the brothers make room by moving round the plate
        double wide = 1; for (int k : P.child) wide += m.b[size_t(k)].leaf ? 1 : .8; double u = P.w + m.b[size_t(i)].L * .5, v_ = P.r + m.b[size_t(i)].L * .5; if (wide * m.b[size_t(i)].W > M_PI * (3 * (u + v_) - std::sqrt((3 * u + v_) * (u + 3 * v_)))) continue;
        for (int k : sib) { V2 q = m.stalk(k) - o; th.push_back(atan2_(q.y / P.r, q.x / P.w)); }
        for (int round = 0; round < 14; round++) { bool any = false; const double step = round < 5 ? .30 : round < 10 ? .14 : .06; for (size_t z = 0; z < sib.size(); z++) { int k = sib[z]; double now = worth(k, m.pos[size_t(k)], m.ang[size_t(k)]) + .5 * std::max(0.0, m.plate(f_, m.stalk(k)) - 3); if (now < .05) continue; V2 pick; double pa = 0, pt = 0, pv = now - .02; for (double g : {g0, g1}) for (double d : {-step, step, -2.3 * step, 2.3 * step, 0.0}) { seat(k, th[z] + d, g, at, a); double v = worth(k, at, a) + (g > g0) * .4; if (v < pv) pv = v, pick = at, pa = a, pt = th[z] + d; } if (pv < now - .02) m.pos[size_t(k)] = pick, m.ang[size_t(k)] = pa, th[z] = pt, any = true; } if (!any && round > 9) break; }
        index();
    }
    std::vector<int> T; std::vector<char> done(static_cast<size_t>(n), 0);
    for (auto& f : F.list) if (f.kind == 'x' || f.kind == 'u' || f.kind == 'h') {
        int a = ix[f.a], b = ix[f.b]; if (done[size_t(a)] || done[size_t(b)]) continue; const Pts keep = m.pos; Pts win; double bv = 1e18; int who = -1;
        for (int s = 0; s < (f.kind == 'h' ? 1 : 2); s++) { int k = s ? b : a; const Body& B = m.b[size_t(k)]; if (B.gen == 2) continue; T.clear(); subtree(m, k, T); for (int i : T) mine[size_t(i)] = 1; const Body& P = m.b[size_t(B.par)]; V2 o = keep[size_t(B.par)], v0 = keep[size_t(k)] - o; double l0 = len(v0);
            for (int q = 0; q < 16; q++) for (double r : {P.r + B.r + 9 * m.sc, P.r + B.r + 30 * m.sc, l0}) { double sn, cs; sincos(2 * M_PI * q / 16, sn, cs); V2 d = V2{o.x + cs * r, o.y + sn * r * (r < P.w + B.w ? .9 : 1)} - keep[size_t(k)]; double l = len(d), v = l * .02 * std::sqrt(double(T.size())); if (std::abs(cs) * r < P.w + B.w && std::abs(sn) * r < P.r + B.r) continue; for (int i : T) v += press(i, keep[size_t(i)] + d, m.ang[size_t(i)]) * .12; v *= 1 + amp * rnd.random(); if (v > bv) continue; for (int i : T) m.pos[size_t(i)] += d; m.relimb(); v += 14 * knots(crossings(m)); if (v < bv) bv = v, win = m.pos, who = k; m.pos = keep; }
            for (int i : T) mine[size_t(i)] = 0; }
        if (who >= 0) m.pos = win, done[size_t(a)] = done[size_t(b)] = 1; index();
    }
    line_up(m, false); m.relimb();
}
// ---- who takes which place?
int regroup(Model& m, NpRandom* rnd, double amp) {   // hands every household the leaf places nearest to its own father
    std::vector<int> med, lf; for (size_t i = 0; i < m.b.size(); i++) (m.b[i].leaf ? lf : med).push_back(int(i)); size_t n = lf.size(); if (n < 2) return 0;
    auto dell = [&](V2 q, int p, double k) { const Body& b = m.b[size_t(p)]; double dx = q.x - m.pos[size_t(p)].x, dy = q.y - m.pos[size_t(p)].y, u = dx / (b.w * k), v = dy / (b.r * k), h = std::sqrt(u * u + v * v) + 1e-9; return std::sqrt(dx * dx + dy * dy) * std::max(0.0, 1 - 1 / h); }; std::vector<Vec> C(n, Vec(n)); std::vector<std::vector<int>> near(n); Vec MX, MY; double wm = 0; for (int p : med) MX.push_back(m.pos[size_t(p)].x), MY.push_back(m.pos[size_t(p)].y), wm = std::max(wm, m.b[size_t(p)].w); Cells g; g.build(MX.data(), MY.data(), int(med.size()), 20); std::vector<std::vector<int>> cache(n);
    for (size_t s = 0; s < n; s++) { V2 q = m.pos[size_t(lf[s])]; g.around(q.x, q.y, m.b[size_t(lf[s])].L * 1.5 + wm, [&](int p) { near[s].push_back(med[size_t(p)]); }); std::sort(near[s].begin(), near[s].end()); }
    int last = -1; Vec row(n), rd0(n);   // everything except the length and the way back depends on the father only
    for (size_t i = 0; i < n; i++) {
        int f = m.b[size_t(lf[i])].par; V2 F = m.pos[size_t(f)]; double L = m.b[size_t(lf[i])].L; V2 me = m.pos[size_t(lf[i])]; if (f != last || L != rd0[0]) { last = f; rd0[0] = L;
            for (size_t s = 0; s < n; s++) { V2 S = m.pos[size_t(lf[s])]; double a = lean(atan2_(S.y - F.y, S.x - F.x)), sn, cs; sincos(a, sn, cs); V2 b{S.x - cs * L * .47, S.y - sn * L * .47}, e{S.x + cs * L * .5, S.y + sn * L * .5}; double d0 = dell(b, f, 1), d1 = 1e9, dt = 1e9; for (int q : near[s]) if (q != f) d1 = std::min(d1, dell(b, q, 1)), dt = std::min(dt, dell(e, q, 1)); int on = 0; if (len(S - F) < 160) for (int j = 0; j < 8; j++) { double t = .15 + .75 * j / 7; V2 q = F + (b - F) * t; bool h = false; g.around(q.x, q.y, wm, [&](int p) { if (med[size_t(p)] != f && dell(q, med[size_t(p)], .85) <= 0) h = true; }); on += h; }
                double z = std::min(d0, 60.0); row[s] = (dt < 3 && d0 > 3.5 ? 9 : 0) + z * std::sqrt(std::sqrt(z)) * .7 + (d0 > d1 ? 6 + 3 * clip(6 - d1, 0, 6) : 0) + on * 4; } }
        for (size_t s = 0; s < n; s++) { double l = m.b[size_t(lf[s])].L; C[i][s] = row[s] + std::max(0.0, L - l) * .5 + std::max(0.0, l - L) * .12 + .03 * len(m.pos[size_t(lf[s])] - me); if (rnd && amp > 0) { double u = rnd->random(); C[i][s] += amp * 2 * u * u; } }
    }
    auto to = assign(C); int mv = 0; Pts P; for (size_t i = 0; i < n; i++) P.push_back(m.pos[size_t(lf[i])]); for (size_t i = 0; i < n; i++) { int k = lf[i]; mv += to[i] != int(i); V2 q = P[size_t(to[i])], F = m.pos[size_t(m.b[size_t(k)].par)]; m.pos[size_t(k)] = q; m.ang[size_t(k)] = lean(atan2_(q.y - F.y, q.x - F.x)); } line_up(m, true); return mv;
}
void line_up(Model& m, bool seat) {
    Vec th, t; std::vector<int> at; for (int p = -1; p < int(m.b.size()); p++) {
        const auto& ks = m.kids(p); const size_t n = ks.size(); if (n < 2) continue; m.turn(p, th); at.clear(); for (size_t i = 0; i < n; i++) if (m.b[size_t(ks[i])].leaf) at.push_back(int(i)); if (at.empty()) continue;
        std::vector<int> by(at); std::stable_sort(by.begin(), by.end(), [&](int a, int b) { return th[size_t(a)] < th[size_t(b)]; }); if (by != at) { std::vector<std::pair<V2, double>> place; for (int i : by) place.push_back({m.stalk(ks[size_t(i)]), m.ang[size_t(ks[size_t(i)])]}); for (size_t j = 0; j < at.size(); j++) { size_t k = size_t(ks[size_t(at[j])]); double s, c; sincos(place[j].second, s, c); m.ang[k] = place[j].second; m.pos[k] = place[j].first + V2{c, s} * (m.b[k].L * .47); } }
        if (!seat || at.size() == n || p < 0) continue; m.turn(p, th); const Body& P = m.b[size_t(p)]; const V2 o = m.pos[size_t(p)], in = (P.par < 0 ? m.hub : m.pos[size_t(P.par)]) - o; const double cut = atan2_(-in.y, in.x);
        for (size_t i = 0; i < n;) {   // each run of leaves between two boughs
            if (!m.b[size_t(ks[i])].leaf) { i++; continue; } size_t e = i; while (e < n && m.b[size_t(ks[e])].leaf) e++; double lo = 0, hi = 2 * M_PI; for (size_t j = 0; j < i; j++) if (!m.b[size_t(ks[j])].leaf) lo = std::max(lo, th[j]); for (size_t j = e; j < n; j++) if (!m.b[size_t(ks[j])].leaf) hi = std::min(hi, th[j]);
            bool bad = false; for (size_t j = i; j < e; j++) bad |= th[j] < lo + .05 || th[j] > hi - .05; if (hi < lo + .2) hi = lo + .2;
            if (bad) for (size_t j = i; j < e; j++) { const Body& B = m.b[size_t(ks[j])]; double s, c; sincos(cut + lo + (hi - lo) * double(j - i + 1) / double(e - i + 1), s, c); V2 u{c, -s}; double r = 1 / len(u.x / (P.w + 1.5 * m.sc), u.y / (P.r + 1.5 * m.sc)), a = lean(atan2_(u.y, u.x)); sincos(a, s, c); m.ang[size_t(ks[j])] = a; m.pos[size_t(ks[j])] = o + u * r + V2{c, s} * (B.L * .47); } i = e;
        }
    }
}
}  // namespace ar::solver
