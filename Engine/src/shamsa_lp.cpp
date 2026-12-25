#include "shamsa_lp.h"
#include <algorithm>
#include <cmath>
#include <set>
namespace ar::shamsa {
using Vec = std::vector<double>;
Lin operator+(Lin a, const Lin& b) { for (auto& [i, k] : b.v) { auto it = std::find_if(a.v.begin(), a.v.end(), [&, i = i](auto& q) { return q.first == i; }); if (it == a.v.end()) a.v.push_back({i, k}); else it->second += k; } a.c += b.c; return a; }
Lin operator*(Lin a, double k) { for (auto& q : a.v) q.second *= k; a.c *= k; return a; }
Lin operator-(Lin a, const Lin& b) { return std::move(a) + b * -1.0; }
Lin operator+(Lin a, double k) { a.c += k; return a; }

void Program::le0(const Lin& e) { Row r; r.b = -e.c; for (auto& q : e.v) if (q.second != 0) r.v.push_back(q); if (r.v.empty()) { if (r.b < -1e-9) E.push_back({0, 0, r.b}); return; } A.push_back(std::move(r)); }
void Program::before(const Lin& a, const Lin& b, double gap) { E.push_back({b.v.empty() ? -1 : b.v[0].first, a.v.empty() ? -1 : a.v[0].first, b.c - a.c - gap}); le0(a - b + gap); }
void Program::near(const Lin& e, double w, int big) { Lin t = of(var(w)); le0(e - t); le0(e * -1.0 - t); if (big >= 0) le0(t - of(big)); }
bool Program::feasible() const {   // x[a] <= x[b] + len for every edge b -> a
    int n = int(c.size()) + 1; Vec d(size_t(n), 0.0); std::vector<int> from(size_t(n), -1), seen(size_t(n), 0); bool ch = true; int mark = 0;
    for (int it = 0; it <= n && ch; it++) {
        ch = false; for (auto& e : E) { double v = d[size_t(e.a + 1)] + e.len; if (v < d[size_t(e.b + 1)] - 1e-9) { if (e.a == e.b) return false; d[size_t(e.b + 1)] = v; from[size_t(e.b + 1)] = e.a + 1; ch = true; } }
        if (ch && it % 4 == 3) { int first = mark + 1; for (int i = 0; i < n; i++) { mark++; for (int j = i; j >= 0 && seen[size_t(j)] < first; j = from[size_t(j)]) { seen[size_t(j)] = mark; if (int q = from[size_t(j)]; q >= 0 && seen[size_t(q)] == mark) return false; } } }   // the last steps form a loop: going round it always gets shorter, so there is no answer
    }
    return !ch;
}

namespace {
/// L·L' = M with M given as lower triangle columns in a good elimination order.
struct Factor {
    int n; std::vector<int> pos, ord; std::vector<std::vector<int>> R; std::vector<Vec> V; std::vector<std::vector<int>> rowOf;   // R[j]: rows below the diagonal of column j
    Vec dg, w; std::vector<std::vector<std::pair<int, int>>> dep;   // dep[j]: columns k with L[j,k] != 0 and where it sits
    Factor(int n_, const std::vector<std::vector<int>>& rows) : n(n_), pos(size_t(n_)), dg(size_t(n_)), w(size_t(n_)) {
        std::vector<std::set<int>> G(static_cast<size_t>(n)); for (auto& r : rows) for (int a : r) for (int b : r) if (a != b) G[size_t(a)].insert(b);
        std::set<std::pair<int, int>> Q; for (int i = 0; i < n; i++) Q.insert({int(G[size_t(i)].size()), i}); std::vector<std::vector<int>> S(static_cast<size_t>(n));
        while (!Q.empty()) { int i = Q.begin()->second; Q.erase(Q.begin()); pos[size_t(i)] = int(ord.size()); ord.push_back(i); std::vector<int> N(G[size_t(i)].begin(), G[size_t(i)].end()); for (int a : N) { auto& g = G[size_t(a)]; Q.erase({int(g.size()), a}); g.erase(i); for (int b : N) if (b != a) g.insert(b); Q.insert({int(g.size()), a}); } S[size_t(i)] = std::move(N); G[size_t(i)].clear(); }
        R.resize(size_t(n)); V.resize(size_t(n)); dep.resize(size_t(n));
        for (int j = 0; j < n; j++) { auto& r = R[size_t(j)]; for (int a : S[size_t(ord[size_t(j)])]) r.push_back(pos[size_t(a)]); std::sort(r.begin(), r.end()); V[size_t(j)].resize(r.size()); for (size_t q = 0; q < r.size(); q++) dep[size_t(r[q])].push_back({j, int(q)}); }
    }
    void clear() { std::fill(dg.begin(), dg.end(), 0.0); for (auto& v : V) std::fill(v.begin(), v.end(), 0.0); }
    void add(int a, int b, double x) { int i = pos[size_t(a)], j = pos[size_t(b)]; if (i == j) { dg[size_t(i)] += x; return; } if (i < j) return; auto& r = R[size_t(j)]; V[size_t(j)][size_t(std::lower_bound(r.begin(), r.end(), i) - r.begin())] += x; }   // both triangles may be given, one is kept
    void factor() {
        for (int j = 0; j < n; j++) {
            auto& r = R[size_t(j)]; auto& v = V[size_t(j)]; for (size_t q = 0; q < r.size(); q++) w[size_t(r[q])] = v[q]; double d = dg[size_t(j)];
            for (auto [k, at] : dep[size_t(j)]) { auto& rk = R[size_t(k)]; auto& vk = V[size_t(k)]; double l = vk[size_t(at)]; d -= l * l; for (size_t q = size_t(at) + 1; q < rk.size(); q++) w[size_t(rk[q])] -= l * vk[q]; }
            d = std::sqrt(d > 1e-13 ? d : 1e60); dg[size_t(j)] = d; for (size_t q = 0; q < r.size(); q++) v[q] = w[size_t(r[q])] / d, w[size_t(r[q])] = 0;
        }
    }
    void solve(Vec& b) const {
        Vec y(static_cast<size_t>(n)); for (int j = 0; j < n; j++) y[size_t(j)] = b[size_t(ord[size_t(j)])];
        for (int j = 0; j < n; j++) { double t = y[size_t(j)] /= dg[size_t(j)]; auto& r = R[size_t(j)]; auto& v = V[size_t(j)]; for (size_t q = 0; q < r.size(); q++) y[size_t(r[q])] -= v[q] * t; }
        for (int j = n; j-- > 0;) { auto& r = R[size_t(j)]; auto& v = V[size_t(j)]; double t = y[size_t(j)]; for (size_t q = 0; q < r.size(); q++) t -= v[q] * y[size_t(r[q])]; y[size_t(j)] = t / dg[size_t(j)]; }
        for (int j = 0; j < n; j++) b[size_t(ord[size_t(j)])] = y[size_t(j)];
    }
};
}  // namespace

bool Program::solve(Vec& x, double& cost, const std::function<void()>& tick) const {
    size_t n = c.size(), m = A.size(); if (!m) return false; Vec price(n, 0.0); for (auto& r : A) for (auto& e : r.v) price[size_t(e.first)] = c[size_t(e.first)];   // a variable that no line holds costs nothing
    std::vector<std::vector<int>> P; for (auto& r : A) { std::vector<int> q; for (auto& e : r.v) q.push_back(e.first); P.push_back(q); }
    Factor F(int(n), P); x.assign(n, 0.0); Vec s(m), y(m, 1.0), rp(m), rd(n), rc(m), ds(m), dy(m), dx(n), g(n); auto ax = [&](size_t i, const Vec& v) { double t = 0; for (auto& e : A[i].v) t += e.second * v[size_t(e.first)]; return t; };
    for (size_t i = 0; i < m; i++) s[i] = std::max(1.0, A[i].b); double bn = 1, cn = 1; for (auto& r : A) bn = std::max(bn, std::abs(r.b)); for (double q : price) cn = std::max(cn, std::abs(q)); auto end = [&] { cost = 0; for (size_t j = 0; j < n; j++) cost += price[j] * x[j]; return true; };
    for (int it = 0; it < 120; it++) {
        if (tick) tick(); double mu = 0, ep = 0, ed = 0; rd = price; for (size_t i = 0; i < m; i++) { rp[i] = ax(i, x) + s[i] - A[i].b; ep = std::max(ep, std::abs(rp[i])); mu += s[i] * y[i]; for (auto& e : A[i].v) rd[size_t(e.first)] += e.second * y[i]; } mu /= double(m); for (double q : rd) ed = std::max(ed, std::abs(q));
        if (mu < 1e-9 && ep < 1e-8 * bn && ed < 1e-7 * cn) return end(); if (!std::isfinite(mu)) return false;
        F.clear(); for (size_t i = 0; i < m; i++) { double d = y[i] / s[i]; for (auto& a : A[i].v) for (auto& b : A[i].v) F.add(a.first, b.first, d * a.second * b.second); } for (size_t j = 0; j < n; j++) F.add(int(j), int(j), 1e-10); F.factor();
        auto step = [&] {   // Newton direction for the complementarity target rc
            for (size_t j = 0; j < n; j++) g[j] = -rd[j]; for (size_t i = 0; i < m; i++) { double t = (rc[i] - y[i] * rp[i]) / s[i]; for (auto& e : A[i].v) g[size_t(e.first)] += e.second * t; } dx = g; F.solve(dx);
            for (size_t i = 0; i < m; i++) { ds[i] = -rp[i] - ax(i, dx); dy[i] = (-rc[i] - y[i] * ds[i]) / s[i]; }
        };
        auto len = [&](const Vec& v, const Vec& d) { double a = 1; for (size_t i = 0; i < m; i++) if (d[i] < 0) a = std::min(a, -v[i] / d[i]); return a; };
        for (size_t i = 0; i < m; i++) rc[i] = s[i] * y[i]; step(); double a = len(s, ds), b = len(y, dy), mf = 0; for (size_t i = 0; i < m; i++) mf += (s[i] + a * ds[i]) * (y[i] + b * dy[i]); mf /= double(m); double sg = std::pow(mf / mu, 3);
        for (size_t i = 0; i < m; i++) rc[i] = s[i] * y[i] + ds[i] * dy[i] - sg * mu; step(); a = std::min(1.0, .9995 * len(s, ds)); b = std::min(1.0, .9995 * len(y, dy)); if (a < 1e-10 && b < 1e-10) return mu < 1e-5 && ep < 1e-6 * bn ? end() : false;
        for (size_t j = 0; j < n; j++) x[j] += a * dx[j]; for (size_t i = 0; i < m; i++) s[i] = std::max(1e-14, s[i] + a * ds[i]), y[i] = std::max(1e-16, y[i] + b * dy[i]);
    }
    double ep = 0, mu = 0; for (size_t i = 0; i < m; i++) ep = std::max(ep, std::abs(ax(i, x) + s[i] - A[i].b)), mu += s[i] * y[i]; return ep < 1e-5 && mu / double(m) < 1e-4 ? end() : false;
}
}  // namespace ar::shamsa
