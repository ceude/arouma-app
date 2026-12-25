// First guess and energy model of the placement (soy.pack): circles push each other apart, leaves cling to their own father, limbs keep off foreign plates,
// and a pressure field moves whole neighbourhoods from crowded places to empty ones, so that nothing gets tangled.
#include "solver_model.h"
namespace ar::solver {
void Cells::build(const double* x, const double* y, int n, double cell) {
    double X = -1e9, Y = -1e9; x0 = y0 = 1e9; for (int i = 0; i < n; i++) { x0 = std::min(x0, x[i]); X = std::max(X, x[i]); y0 = std::min(y0, y[i]); Y = std::max(Y, y[i]); } if (!n) x0 = y0 = X = Y = 0;
    c = std::max({cell, (X - x0) / 400, (Y - y0) / 400}); nx = int((X - x0) / c) + 1; ny = int((Y - y0) / c) + 1; st.assign(size_t(nx * ny + 1), 0); id.resize(size_t(n)); std::vector<int> k(static_cast<size_t>(n));
    for (int i = 0; i < n; i++) { k[size_t(i)] = int((y[i] - y0) / c) * nx + int((x[i] - x0) / c); st[size_t(k[size_t(i)] + 1)]++; } for (size_t i = 1; i < st.size(); i++) st[i] += st[i - 1]; std::vector<int> at(st.begin(), st.end() - 1); for (int i = 0; i < n; i++) id[size_t(at[size_t(k[size_t(i)])]++)] = i;
}
static double weight(const Model& m, int i, double pad = 1.5) { const Body& b = m.b[size_t(i)]; double a = b.leaf ? b.L * b.W * .86 : M_PI * (b.r + pad) * (b.w + pad) * 1.15; for (int k : b.child) a += weight(m, k, pad); return a; }
void sow(Model& m, uint64_t seed) {
    NpRandom rnd(seed); Pts pts; Box q = bounds(m.can.P); for (double y = q.y0; y < q.y1; y += 4) for (double x = q.x0; x < q.x1; x += 4) if (m.can.d(x, y) < -2) pts.push_back({x, y});
    // pie slices round the plate: a straight line from the plate to anything in a slice stays in that slice, so nothing can cross
    std::function<void(int, V2, const Pts&)> rec = [&](int p, V2 from, const Pts& reg) {
        std::vector<int> ks = p < 0 ? std::vector<int>() : m.b[size_t(p)].child; if (p < 0) for (size_t i = 0; i < m.b.size(); i++) if (m.b[i].par < 0) ks.push_back(int(i)); if (ks.empty()) return;
        V2 o = p < 0 ? m.hub : m.pos[size_t(p)]; double cut = -M_PI / 2; std::vector<int> ls = ks;
        if (p >= 0) { V2 v = from - o; cut = atan2_(-v.y, v.x); std::vector<int> lf, br; for (int k : ks) (m.b[size_t(k)].leaf ? lf : br).push_back(k); size_t h = br.empty() ? 0 : lf.size() / 2; ls.assign(lf.begin(), lf.begin() + long(h)); ls.insert(ls.end(), br.begin(), br.end()); ls.insert(ls.end(), lf.begin() + long(h), lf.end()); }
        std::vector<std::pair<double, int>> od; for (size_t i = 0; i < reg.size(); i++) { V2 d = reg[i] - o; double t = atan2_(-d.y, d.x) - cut; t -= 2 * M_PI * std::floor(t / (2 * M_PI)); od.push_back({t + rnd.uniform(0, 1e-6), int(i)}); } std::sort(od.begin(), od.end());
        Vec cum{0}; for (int k : ls) cum.push_back(cum.back() + weight(m, k)); double tw = 0; Vec w7; for (int k : ls) { w7.push_back(std::sqrt(weight(m, k)) * std::sqrt(std::sqrt(weight(m, k)))); tw += w7.back(); }
        Vec th, out; if (p < 0) {   // the sons stand in an even fan round the head of the trunk; if their plates are too wide for one row, they take turns in two
            size_t K = ls.size(); double fl = .4 * tw / double(K), t2 = 0; for (auto& w : w7) w = std::max(w, fl), t2 += w; double need = 0, room = 0, acc = 0; for (size_t i = 0; i < K; i++) { double mid = (acc + w7[i] / 2) / t2, s, cs; acc += w7[i]; th.push_back(rad(m.s->arc0 + mid * (m.s->arc1 - m.s->arc0))); sincos(th.back(), s, cs); need += 2 * (m.b[size_t(ls[i])].w * s + m.b[size_t(ls[i])].r * std::abs(cs)) + 8; } room = (m.fan0 + m.fan1) / 2 * rad(m.s->arc1 - m.s->arc0);
            out.assign(K, 0); if (need > room && K > 2) for (size_t i = 0; i < K; i++) { double q = m.b[size_t(ls[i])].r + 5; bool in = weight(m, ls[i]) < weight(m, ls[i ? i - 1 : 1]); if (K > 6 || i == 0) in = i % 2 == (seed & 1); out[i] = in ? -q : q; }
        }
        for (size_t i = 0; i < ls.size(); i++) {
            size_t a = size_t(cum[i] / cum.back() * double(reg.size()) + .5), b = size_t(cum[i + 1] / cum.back() * double(reg.size()) + .5); Pts R; V2 c; for (size_t j = a; j < b && j < od.size(); j++) { R.push_back(reg[size_t(od[j].second)]); c += R.back(); } if (R.empty()) { R.push_back(o + V2{0, -10}); c = R[0]; } else c = c / double(R.size());
            int k = ls[i]; const Body& B = m.b[size_t(k)]; V2 at;
            if (p < 0) { double s, cs; sincos(th[i], s, cs); at = {o.x + (m.fan0 + out[i]) * cs, o.y - (m.fan1 + out[i]) * s - m.fan2}; }
            else if (!B.leaf && B.share > .6) {   // the line goes on almost alone: straight on, in even steps up to the edge of the crown
                V2 v = o - from; double l = len(v) + 1e-6, s, cs; v = v / l; sincos((B.gen % 2 ? 1 : -1) * .16, s, cs); v = {v.x * cs - v.y * s, v.x * s + v.y * cs}; double far = 0; while (far < 600 && m.can.d(o.x + v.x * far, o.y + v.y * far) < -B.r - 14) far += 5; at = o + v * std::max(far / (B.below + 1.2), m.b[size_t(p)].r + B.r + 6);
            }
            else if (!B.leaf) at = c + (o - c) * (B.gen == 3 ? .34 : B.gen == 4 ? .16 : .1); else { V2 v = c - o; double l = len(v); const Body& F = m.b[size_t(p)]; at = o + v * (std::min(l, F.r + B.L * .6 + 3) / (l + 1e-6)); }
            m.pos[size_t(k)] = at; if (B.leaf) m.ang[size_t(k)] = lean(atan2_(at.y - o.y, at.x - o.x)); if (!B.child.empty()) rec(k, o, R);
        }
    };
    rec(-1, {}, pts);
}
// ---- pressure: solves the Poisson equation on a coarse grid with cosine sums
struct Pressure {
    int nx = 0, ny = 0, kx = 0, ky = 0; double x0 = 0, y0 = 0, step = 6; std::vector<float> CX, CXt, CY, K; std::vector<uint8_t> in; std::vector<float> rho, gx, gy, low;
    void init(const Canopy& c, double hub) {
        Box q = bounds(c.P); x0 = q.x0 - 12; y0 = q.y0 - 12; nx = int((q.x1 + 12 - x0) / step) + 2; ny = int((q.y1 + 12 - y0) / step) + 2; auto cs = [](int n) { std::vector<float> M(size_t(n) * n); for (int k = 0; k < n; k++) for (int i = 0; i < n; i++) { double s, co; sincos(M_PI * k * (i + .5) / n, s, co); M[size_t(k) * n + i] = float(co * std::sqrt((k ? 2.0 : 1.0) / n)); } return M; };
        CX = cs(nx); CY = cs(ny); kx = int(nx * .45); ky = int(ny * .45);   // after smoothing the short waves are nearly empty, so they are left out
        CXt.resize(size_t(nx) * kx); for (int i = 0; i < nx; i++) for (int k = 0; k < kx; k++) CXt[size_t(i) * kx + k] = CX[size_t(k) * nx + i]; K.resize(size_t(nx) * ny); for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) { double a = M_PI * i / nx, b = M_PI * j / ny, k = a * a + b * b; K[size_t(j) * nx + i] = k > 0 ? float(1 / k) : 0; } in.resize(K.size()); low.resize(K.size()); for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) { in[size_t(j) * nx + i] = c.d(x0 + i * step, y0 + j * step) < 0; low[size_t(j) * nx + i] = y0 + j * step > hub - 30 ? 1.4f : 1.15f; } gx.resize(K.size()); gy.resize(K.size());
    }
    void clear() { rho.assign(K.size(), 0); }
    void add(double x, double y, double v) { double u = (x - x0) / step, w = (y - y0) / step; int i = int(clip(std::floor(u), 0, nx - 2)), j = int(clip(std::floor(w), 0, ny - 2)); float a = float(u - i), b = float(w - j), f = float(v); float* p = &rho[size_t(j) * nx + i]; p[0] += f * (1 - a) * (1 - b); p[1] += f * a * (1 - b); p[nx] += f * (1 - a) * b; p[nx + 1] += f * a * b; }
    /// O (n x m) = A (n x k, rows sa apart) times B (k x m, rows sb apart); written so that the compiler can use vectors without changing the result
    static void mul(const float* A, size_t sa, const float* B, size_t sb, int n, int k, int m, std::vector<float>& O) { O.assign(size_t(n) * m, 0); for (int i = 0; i < n; i++) for (int q = 0; q < k; q++) { const float a = A[size_t(i) * sa + q], *b = B + size_t(q) * sb; float* o = &O[size_t(i) * m]; for (int j = 0; j < m; j++) o[j] += a * b[j]; } }
    void solve() {
        std::vector<float> a(rho), b(rho.size()); const float g[4] = {.249f, .205f, .114f, .0565f};   // smoothing of about 10 mm
        for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) { float s = 0; for (int k = -3; k <= 3; k++) { int u = i + k; u = u < 0 ? -1 - u : u >= nx ? 2 * nx - 1 - u : u; s += a[size_t(j) * nx + u] * g[std::abs(k)]; } b[size_t(j) * nx + i] = s; } for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) { float s = 0; for (int k = -3; k <= 3; k++) { int u = j + k; u = u < 0 ? -1 - u : u >= ny ? 2 * ny - 1 - u : u; s += b[size_t(u) * nx + i] * g[std::abs(k)]; } a[size_t(j) * nx + i] = s; }
        double t = 0, n = 0; for (size_t i = 0; i < a.size(); i++) if (in[i]) t += a[i], n++; t /= std::max(1.0, n); double q = 0; for (size_t i = 0; i < a.size(); i++) { if (!in[i]) a[i] = float(t * low[i]); a[i] -= float(t); q += a[i]; } for (auto& v : a) v -= float(q / double(a.size()));
        std::vector<float> c, d; mul(CY.data(), size_t(ny), a.data(), size_t(nx), ky, ny, nx, c); mul(c.data(), size_t(nx), CXt.data(), size_t(kx), ky, nx, kx, d);
        for (int j = 0; j < ky; j++) for (int i = 0; i < kx; i++) d[size_t(j) * kx + i] *= K[size_t(j) * nx + i];
        mul(d.data(), size_t(kx), CX.data(), size_t(nx), ky, kx, nx, c); a.assign(a.size(), 0); for (int j = 0; j < ny; j++) for (int k = 0; k < ky; k++) { const float v = CY[size_t(k) * ny + j], *b_ = &c[size_t(k) * nx]; float* o = &a[size_t(j) * nx]; for (int i = 0; i < nx; i++) o[i] += v * b_[i]; }
        auto at = [&](int i, int j) { return a[size_t(clip(j, 0, ny - 1)) * nx + size_t(clip(i, 0, nx - 1))]; };
        for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) { gx[size_t(j) * nx + i] = -(at(i + 1, j) - at(i - 1, j)) / 2; gy[size_t(j) * nx + i] = -(at(i, j + 1) - at(i, j - 1)) / 2; }
    }
    V2 field(double x, double y) const { double u = clip((x - x0) / step, 0, nx - 1.001), w = clip((y - y0) / step, 0, ny - 1.001); int i = int(u), j = int(w); double a = u - i, b = w - j; size_t k = size_t(j) * nx + size_t(i); auto f = [&](const std::vector<float>& g) { return (g[k] * (1 - a) + g[k + 1] * a) * (1 - b) + (g[k + size_t(nx)] * (1 - a) + g[k + size_t(nx) + 1] * a) * b; }; return {f(gx), f(gy)}; }
};
struct Wood { Vec x, y, r, t; Pts d; std::vector<int> own, par, gen; };   // limbs as rows of discs, 4 mm apart; only limbs that end at a plate
static Wood wood(const Model& m) {
    Wood w;
    for (size_t z = 0; z < m.br.size(); z++) { const Limb& l = m.br[z]; int k = m.bk[z]; double T = line_len(l.C); int n = std::max(4, int(T / 4)); double at = 0; size_t s = 1; double seg = len(l.C[1] - l.C[0]);
        for (int i = 0; i < n; i++) { double d = T * i / (n - 1); while (s + 1 < l.C.size() && d > at + seg) { at += seg; s++; seg = len(l.C[s] - l.C[s - 1]); } double f = seg > 0 ? clip((d - at) / seg, 0, 1) : 0; V2 q = l.C[s - 1] + (l.C[s] - l.C[s - 1]) * f; w.x.push_back(q.x); w.y.push_back(q.y); { V2 u = l.C[s] - l.C[s - 1]; w.d.push_back(u / (len(u) + 1e-9)); } w.r.push_back(l.r[s - 1] + (l.r[s] - l.r[s - 1]) * f); w.t.push_back(double(i) / (n - 1)); w.own.push_back(k); w.par.push_back(m.b[size_t(k)].par); w.gen.push_back(m.b[size_t(k)].gen); } }
    return w;
}
void grow(Model& m, uint64_t seed, int iters, const std::function<void(double)>& tick) {
    NpRandom rnd(seed * 7919 + 11); const int n = int(m.b.size()); const double gap = 1.3, sc = m.sc; auto& pos = m.pos; auto& ang = m.ang; std::vector<int> own; Vec off, rd;
    for (int i = 0; i < n; i++) { const Body& b = m.b[size_t(i)]; if (b.leaf) { static const double k[] = {-.84, -.50, -.05, .40, .80}, r[] = {.34, .80, 1.0, .84, .36}; for (int j = 0; j < 5; j++) own.push_back(i), off.push_back(k[j] * b.L / 2), rd.push_back(r[j] * b.W / 2 + gap / 2); } else { int c = b.w > b.r * 1.12 ? std::max(3, int(std::ceil(2 * (b.w - b.r) / (b.r * 1.2))) + 1) : 1; for (int j = 0; j < c; j++) own.push_back(i), off.push_back(c > 1 ? (b.w - b.r) * (2.0 * j / (c - 1) - 1) : 0), rd.push_back(b.r + gap / 2); } }
    const int q = int(own.size()); Vec cx(static_cast<size_t>(q)), cy(cx), area(static_cast<size_t>(q)); double rmax = 0; { Vec tot(static_cast<size_t>(n), 0.0); for (int i = 0; i < q; i++) area[size_t(i)] = M_PI * rd[size_t(i)] * rd[size_t(i)], tot[size_t(own[size_t(i)])] += area[size_t(i)]; for (int i = 0; i < q; i++) { const Body& b = m.b[size_t(own[size_t(i)])]; area[size_t(i)] *= (b.leaf ? b.L * b.W * .80 : M_PI * b.r * b.w * 1.05) / tot[size_t(own[size_t(i)])]; rmax = std::max(rmax, rd[size_t(i)]); } }
    Vec rest; for (int i = 0; i < n; i++) rest.push_back(len(pos[size_t(i)] - (m.b[size_t(i)].par < 0 ? m.hub : pos[size_t(m.b[size_t(i)].par)]))); Pts home(pos), vel(static_cast<size_t>(n)), F(static_cast<size_t>(n)), E(static_cast<size_t>(n)), drift(static_cast<size_t>(n)); Vec tq(static_cast<size_t>(n)); std::vector<int> nleaf(static_cast<size_t>(n), 0); for (auto& b : m.b) if (b.leaf) nleaf[size_t(b.par)]++;
    Pressure pr; pr.init(m.can, m.hub.y); double press = -1; Pts pts; { Box b = bounds(m.can.P); for (double y = b.y0; y < b.y1; y += 6) for (double x = b.x0; x < b.x1; x += 6) if (m.can.d(x, y) < -2) pts.push_back({x, y}); }
    struct Pr { int i, j; float ex; }; std::vector<Pr> pairs; struct Wp { int q, l, slot; float need, w; }; std::vector<Wp> wp; Vec ox, oy; const double skin = 6; Wood wd; Vec sa(static_cast<size_t>(n)), ca(static_cast<size_t>(n)); std::vector<int> cnt; std::vector<std::pair<double, int>> mid; bool stale = true;
    auto circles = [&] { for (int i = 0; i < n; i++) if (m.b[size_t(i)].leaf) sincos(ang[size_t(i)], sa[size_t(i)], ca[size_t(i)]); else sa[size_t(i)] = 0, ca[size_t(i)] = 1; for (int i = 0; i < q; i++) { int o = own[size_t(i)]; cx[size_t(i)] = pos[size_t(o)].x + off[size_t(i)] * ca[size_t(o)]; cy[size_t(i)] = pos[size_t(o)].y + off[size_t(i)] * sa[size_t(o)]; } };
    auto lists = [&] {
        ox = cx; oy = cy; Cells g; g.build(cx.data(), cy.data(), q, 10); pairs.clear(); wp.clear();
        for (int i = 0; i < q; i++) { double R = rd[size_t(i)]; g.around(cx[size_t(i)], cy[size_t(i)], R + rmax + 5 + skin, [&](int j) { if (own[size_t(i)] == own[size_t(j)] || (rd[size_t(j)] > R || (rd[size_t(j)] == R && j <= i))) return; double ex = m.b[size_t(own[size_t(i)])].fam != m.b[size_t(own[size_t(j)])].fam ? 5 : 0, c = R + rd[size_t(j)] + ex + skin, dx = cx[size_t(j)] - cx[size_t(i)], dy = cy[size_t(j)] - cy[size_t(i)]; if (dx * dx + dy * dy < c * c) pairs.push_back({i, j, float(ex)}); }); }
        std::vector<std::pair<int64_t, int>> key; for (int l = 0; l < int(wd.x.size()); l++) g.around(wd.x[size_t(l)], wd.y[size_t(l)], rmax + wd.r[size_t(l)] + 2.5 * sc + skin, [&](int i) {
            int o = own[size_t(i)], L = wd.own[size_t(l)], P = wd.par[size_t(l)]; if (o == L || o == P) return; const Body& b = m.b[size_t(o)]; bool same = b.fam == m.b[size_t(L)].fam; double w, need = rd[size_t(i)] + wd.r[size_t(l)]; int gl = wd.gen[size_t(l)];
            if (!b.leaf) w = .5, need += 2.6 * sc; else if (b.par == P || b.par == L) w = .06; else if (!same) w = gl == 2 ? .45 : gl == 3 ? .3 : .10, need += gl == 2 ? 2.5 : 0; else w = gl == 2 ? .22 : .05;
            double dx = cx[size_t(i)] - wd.x[size_t(l)], dy = cy[size_t(i)] - wd.y[size_t(l)], c = need + skin; if (dx * dx + dy * dy < c * c) { key.push_back({int64_t(o) * n + L, int(wp.size())}); wp.push_back({i, l, 0, float(need), float(w)}); } });
        std::sort(key.begin(), key.end()); int s = -1; int64_t last = -1; for (auto& k : key) { if (k.first != last) s++, last = k.first; wp[size_t(k.second)].slot = s; } cnt.assign(size_t(s + 1), 0); mid.resize(cnt.size()); stale = false;
    };
    for (int t = 0; t < iters; t++) {
        double T = double(t) / iters; if (t % 40 == 0) tick(T); if (t % (iters / 16) == 0 && t < iters * 7 / 8) { untie(m, 260 - 160 * T); stale = true; } if (t % 14 == 0 || stale) { m.relimb(); wd = wood(m); stale = true; } circles(); if (!stale) for (int i = 0; i < q; i++) { double dx = cx[size_t(i)] - ox[size_t(i)], dy = cy[size_t(i)] - oy[size_t(i)]; if (dx * dx + dy * dy > skin * skin / 4) { stale = true; break; } } if (stale) lists();
        for (auto& f : F) f = {}; for (auto& v : tq) v = 0; double k0 = (.40 + .12 * T) * (T < .8 ? 1 : 1.25) * std::min(1.0, .15 + T * 5), exk = std::min(1.0, T * 2);
        // circles
        for (auto& p : pairs) { double dx = cx[size_t(p.j)] - cx[size_t(p.i)], dy = cy[size_t(p.j)] - cy[size_t(p.i)], ex = p.ex * exk, R = rd[size_t(p.i)] + rd[size_t(p.j)], d2 = dx * dx + dy * dy; if (d2 >= (R + ex) * (R + ex)) continue; double d = std::sqrt(d2) + 1e-6, hard = R - d, pen = hard > 0 ? hard + ex * .35 : (hard + ex) * .35; int a = own[size_t(p.i)], b = own[size_t(p.j)]; double wa = m.b[size_t(a)].leaf ? 1 : .45, wb = m.b[size_t(b)].leaf ? 1 : .45, f = pen * k0 / (wa + wb) / d; V2 pa{-dx * f * wa, -dy * f * wa}, pb{dx * f * wb, dy * f * wb};
            F[size_t(a)] += pa; F[size_t(b)] += pb; tq[size_t(a)] += (cx[size_t(p.i)] - pos[size_t(a)].x) * pa.y - (cy[size_t(p.i)] - pos[size_t(a)].y) * pa.x; tq[size_t(b)] += (cx[size_t(p.j)] - pos[size_t(b)].x) * pb.y - (cy[size_t(p.j)] - pos[size_t(b)].y) * pb.x; }
        // limbs: plates never on a foreign limb; leaves keep off the big ones
        std::fill(cnt.begin(), cnt.end(), 0); double kw = std::min(1.0, .25 + T * 5) * (T < .8 ? 1 : .7); static thread_local std::vector<std::pair<int, V2>> hit; hit.clear();
        for (int i = 0; i < int(wp.size()); i++) { auto& p = wp[size_t(i)]; double dx = cx[size_t(p.q)] - wd.x[size_t(p.l)], dy = cy[size_t(p.q)] - wd.y[size_t(p.l)], d2 = dx * dx + dy * dy; if (d2 >= double(p.need) * p.need) continue; double d = std::sqrt(d2) + 1e-6, f = std::min(p.need - d, 8.0) * p.w * kw / d; if (!cnt[size_t(p.slot)]++) mid[size_t(p.slot)] = {1e9, i}; int o = own[size_t(p.q)]; if (!m.b[size_t(o)].leaf) { double u = (pos[size_t(o)].x - wd.x[size_t(p.l)]) / m.b[size_t(o)].w, w = (pos[size_t(o)].y - wd.y[size_t(p.l)]) / m.b[size_t(o)].r; u = u * u + w * w; if (u < mid[size_t(p.slot)].first) mid[size_t(p.slot)] = {u, i}; } else hit.push_back({i, {dx * f, dy * f}}); }
        for (auto& h : hit) { auto& p = wp[size_t(h.first)]; double c = cnt[size_t(p.slot)], s2 = std::sqrt(c); V2 u = h.second / (s2 * std::sqrt(s2)); F[size_t(own[size_t(p.q)])] += u; }
        for (size_t s = 0; s < cnt.size(); s++) if (cnt[s] && mid[s].first < 1e8) {   // a plate steps aside at right angles to the limb, so it never gets stuck in the middle of it
            auto& p = wp[size_t(mid[s].second)]; size_t l = size_t(p.l), o = size_t(own[size_t(p.q)]); const Body& b = m.b[o]; V2 t = wd.d[l], u{-t.y, t.x}; double of = (pos[o].x - wd.x[l]) * u.x + (pos[o].y - wd.y[l]) * u.y; if (of < 0) u = -u, of = -of; double ext = len(b.w * u.x, b.r * u.y) + wd.r[l] + 2.6 * sc - of; if (ext <= 0) continue; V2 v = u * (std::min(ext, 8.0) * .30 * kw); F[o] += v; double g = wd.t[l]; F[size_t(wd.own[l])] -= v * (.45 * g); if (wd.par[l] >= 0) F[size_t(wd.par[l])] -= v * (.45 * (1 - g)); }
        // leaves cling to their father's plate, plates hang loosely on theirs
        double fade = std::max(.25, 1 - T / .92);
        for (int i = 0; i < n; i++) {
            const Body& b = m.b[size_t(i)]; V2 P = b.par < 0 ? m.hub : pos[size_t(b.par)];
            if (b.leaf) {
                double h = b.L * .47; V2 s{pos[size_t(i)].x - ca[size_t(i)] * h, pos[size_t(i)].y - sa[size_t(i)] * h}, e = P - s; double l = len(e) + 1e-6, d0 = m.plate(b.par, s) - 1.6 * sc; V2 u = e / l; double f = clip(d0, 0, 30) * (.05 + .05 * T); V2 g = u * std::min(f, 1.1); F[size_t(i)] += g; F[size_t(b.par)] -= g * (.5 / std::sqrt(double(nleaf[size_t(b.par)])));
                V2 r{-ca[size_t(i)] * h, -sa[size_t(i)] * h}; tq[size_t(i)] += (r.x * g.y - r.y * g.x) * .6; double want = lean(atan2_(-e.y * .85, -e.x)), da = fold(want - ang[size_t(i)]); double turn = .05 * da + clip(tq[size_t(i)] / (std::max(b.L * b.L / 4, 1.0) * .55), -.1, .1); ang[size_t(i)] = lean(ang[size_t(i)] + turn);
            } else if (b.par >= 0) { V2 e = P - pos[size_t(i)]; double l = len(e) + 1e-6; const Body& B = m.b[size_t(b.par)]; F[size_t(i)] += e * (std::max(0.0, l - B.w * .5 - B.r * .5 - b.r - 22 * sc) * .006 * fade / l);
                // heavy limbs go on in the direction they came from and do not droop; a line that goes on alone climbs in even steps
                if (b.share > .2) { V2 in = P - (B.par < 0 ? m.hub : pos[size_t(B.par)]); in = in / (len(in) + 1e-6); V2 d = -e / l; double c = d.dot(in), lim = clip((b.share - .2) / .35, 0, 1) * 1.05 - .2; if (c < lim) { V2 s = in - d * c; F[size_t(i)] += s * ((lim - c) * (.5 + b.share) * 1.4 / (len(s) + 1e-6)); } if (b.share > .6) F[size_t(i)] += e * ((l - rest[size_t(i)]) * .03 / l); } }
        }
        // the crown's edge
        for (int i = 0; i < q; i++) { double x = cx[size_t(i)], y = cy[size_t(i)], o = m.can.d(x, y) + rd[size_t(i)]; if (o <= 0) continue; double gx = m.can.d(x + 2, y) - m.can.d(x - 2, y), gy = m.can.d(x, y + 2) - m.can.d(x, y - 2), g = len(gx, gy) + 1e-6, f = std::min(o, 12.0) * .16 / g; F[size_t(own[size_t(i)])] += V2{-gx * f, -gy * f}; }
        // everybody drifts to the middle of the free space around him
        if (t % 12 == 0 && T < .85) {
            Vec X(cx), Y(cy); std::vector<int> ow(own); for (size_t l = 0; l < wd.x.size(); l++) if (wd.gen[l] <= 3) X.push_back(wd.x[l]), Y.push_back(wd.y[l]), ow.push_back(n); Cells g; g.build(X.data(), Y.data(), int(X.size()), 9); Vec k(static_cast<size_t>(n + 1), 0.0); Pts s(static_cast<size_t>(n + 1));
            for (V2 p : pts) { int best = -1; double bd = 1e18; for (double R = 9; best < 0 && R < 2000; R *= 2) { g.around(p.x, p.y, R, [&](int i) { double dx = X[size_t(i)] - p.x, dy = Y[size_t(i)] - p.y, d = dx * dx + dy * dy; if (d < bd || (d == bd && i < best)) bd = d, best = i; }); if (best >= 0 && bd > R * R) { best = -1; bd = 1e18; } } int o = ow[size_t(best)]; k[size_t(o)]++; s[size_t(o)] += p; }
            for (int i = 0; i < n; i++) drift[size_t(i)] = k[size_t(i)] > 0 ? s[size_t(i)] / k[size_t(i)] - pos[size_t(i)] : V2{};
        }
        if (t % 8 == 0 && T < .93) {
            pr.clear(); for (int i = 0; i < q; i++) pr.add(cx[size_t(i)], cy[size_t(i)], area[size_t(i)] / (pr.step * pr.step)); for (size_t l = 0; l < wd.x.size(); l++) if (wd.gen[l] <= 3 && wd.y[l] < m.hub.y - 20) pr.add(wd.x[l], wd.y[l], 2 * wd.r[l] * 4 / (pr.step * pr.step) * .8); pr.solve();
            Vec a(static_cast<size_t>(n), 0.0); for (auto& e : E) e = {}; for (int i = 0; i < q; i++) { size_t o = size_t(own[size_t(i)]); E[o] += pr.field(cx[size_t(i)], cy[size_t(i)]) * area[size_t(i)]; a[o] += area[size_t(i)]; } Vec z; for (int i = 0; i < n; i++) E[size_t(i)] = E[size_t(i)] / a[size_t(i)], z.push_back(len(E[size_t(i)])); if (press < 0) { std::sort(z.begin(), z.end()); press = m.s->pmax / (z[size_t(.9 * (n - 1))] + 1e-9); }
        }
        for (int i = 0; i < n; i++) {
            const Body& b = m.b[size_t(i)]; V2& f = F[size_t(i)]; if (T < .93) { double g = b.gen == 2 ? .3 : 1; f += V2{clip(E[size_t(i)].x * press, -1.6, 1.6) * g, clip(E[size_t(i)].y * press, -1.6, 1.6) * g}; } if (T < .85) f += drift[size_t(i)] * ((b.leaf ? .03 : .07) * std::sqrt(1 - T / .85)); if (b.gen == 2) f += (home[size_t(i)] - pos[size_t(i)]) * (.04 * (T < .7 ? 1 : .5));
            double nz = .12 * sc * std::max(0.0, 1 - T / .4) * std::max(0.0, 1 - T / .4); V2& v = vel[size_t(i)]; V2 j; if (nz > 0) { j.x = rnd.uniform(-1.7, 1.7) * nz; j.y = rnd.uniform(-1.7, 1.7) * nz; } v = {clip(v.x * .35 + clip(f.x, -2.5, 2.5) + j.x, -2, 2), clip(v.y * .35 + clip(f.y, -2.5, 2.5) + j.y, -2, 2)}; pos[size_t(i)] += v;
        }
    }
    m.relimb();
}
}  // namespace ar::solver
