#include "geom.h"
#include "clipper2/clipper.h"
#include <algorithm>
#include <limits>
#include <queue>
namespace ar {
namespace C2 = Clipper2Lib;
static constexpr double K = 1e6;
static C2::Path64 to(const Pts& p) { C2::Path64 o; o.reserve(p.size()); for (auto v : p) o.emplace_back(int64_t(std::llround(v.x * K)), int64_t(std::llround(v.y * K))); return o; }
static C2::Paths64 to(const std::vector<Pts>& r) { C2::Paths64 o; for (auto& p : r) o.push_back(to(p)); return o; }
static Region back(const C2::Paths64& p) { Region o; for (auto& q : p) if (q.size() > 2) { Pts v; for (auto& a : q) v.push_back({double(a.x) / K, double(a.y) / K}); o.r.push_back(std::move(v)); } return o; }
Box bounds(const Pts& p) { Box b; for (auto v : p) b.add(v); return b; }
double area(const Pts& r) { double s = 0; for (size_t i = 0, n = r.size(); i < n; i++) s += r[i].cross(r[(i + 1) % n]); return s / 2; }
V2 centroid(const Pts& r) { if (r.empty()) return {}; V2 o = r[0]; double A = 0; V2 c; for (size_t i = 0, n = r.size(); i < n; i++) { V2 a = r[i] - o, b = r[(i + 1) % n] - o; double w = a.cross(b); A += w; c += (a + b) * w; } if (std::abs(A) < 1e-14) { V2 m; for (auto v : r) m += v; return m / double(r.size()); } return o + c / (3 * A); }
bool inside(const Pts& r, V2 p) { bool in = false; for (size_t i = 0, n = r.size(), j = n - 1; i < n; j = i++) if ((r[i].y > p.y) != (r[j].y > p.y) && p.x < (r[j].x - r[i].x) * (p.y - r[i].y) / (r[j].y - r[i].y) + r[i].x) in = !in; return in; }
double seg_dist(V2 p, V2 a, V2 b) { V2 d = b - a; double l = d.dot(d), t = l > 0 ? clip((p - a).dot(d) / l, 0, 1) : 0; return (p - (a + d * t)).len(); }
double line_dist(const Pts& l, V2 p) { double m = 1e300; if (l.size() == 1) return (p - l[0]).len(); for (size_t i = 1; i < l.size(); i++) m = std::min(m, seg_dist(p, l[i - 1], l[i])); return m; }
double line_len(const Pts& l) { double s = 0; for (size_t i = 1; i < l.size(); i++) s += (l[i] - l[i - 1]).len(); return s; }
V2 line_at(const Pts& l, double d) { for (size_t i = 1; i < l.size(); i++) { double s = (l[i] - l[i - 1]).len(); if (d <= s) return l[i - 1] + (l[i] - l[i - 1]) * (s > 0 ? d / s : 0); d -= s; } return l.back(); }
static bool segx(V2 a, V2 b, V2 c, V2 d, double* t = nullptr) { V2 r = b - a, s = d - c; double k = r.cross(s); if (std::abs(k) < 1e-15) return false; double u = (c - a).cross(s) / k, v = (c - a).cross(r) / k; if (u < 0 || u > 1 || v < 0 || v > 1) return false; if (t) *t = u; return true; }
bool lines_cross(const Pts& a, const Pts& b, V2* at) { if (!bounds(a).hits(bounds(b))) return false; for (size_t i = 1; i < a.size(); i++) { Box q; q.add(a[i - 1]); q.add(a[i]); for (size_t j = 1; j < b.size(); j++) { Box w; w.add(b[j - 1]); w.add(b[j]); double t; if (q.hits(w) && segx(a[i - 1], a[i], b[j - 1], b[j], &t)) { V2 x = a[i - 1] + (a[i] - a[i - 1]) * t; if ((x - a.front()).len() < 1e-9 || (x - a.back()).len() < 1e-9 || (x - b.front()).len() < 1e-9 || (x - b.back()).len() < 1e-9) continue; if (at) *at = x; return true; } } } return false; }
// ---- Region
Region Region::from(const Pts& p) { return back(C2::Union(C2::Paths64{to(p)}, C2::FillRule::NonZero)); }
Region Region::from(const std::vector<Pts>& r) { return back(C2::Union(to(r), C2::FillRule::EvenOdd)); }
Region Region::from(const Path& p) { auto ft = p.getFillType(); return back(C2::Union(to(rings(p)), ft == SkPathFillType::kEvenOdd ? C2::FillRule::EvenOdd : C2::FillRule::NonZero)); }
Region Region::rect(double a, double b, double c, double d) { Region o; o.r.push_back({{a, b}, {c, b}, {c, d}, {a, d}}); return o; }
Region Region::ellipse(V2 c, double rx, double ry, int q) { Region o; Pts p; for (int i = 0; i < 4 * q; i++) { double a = 2 * M_PI * i / (4 * q); p.push_back({c.x + rx * std::cos(a), c.y + ry * std::sin(a)}); } o.r.push_back(p); return o; }
static double arc_tol(double d, int q) { return std::max(1.0, std::abs(d) * K * (1 - std::cos(M_PI / 4 / q))); }
Region Region::line(const Pts& l, double d, bool rc, int q) { C2::ClipperOffset o(2.0, arc_tol(d, q)); o.AddPath(to(l), C2::JoinType::Round, rc ? C2::EndType::Round : C2::EndType::Butt); C2::Paths64 s; o.Execute(d * K, s); return back(s); }
Region Region::unite(const std::vector<Region>& v) { C2::Paths64 a; for (auto& g : v) for (auto& q : g.r) a.push_back(to(q)); return back(C2::Union(a, C2::FillRule::Positive)); }
Region Region::operator+(const Region& o) const { return back(C2::BooleanOp(C2::ClipType::Union, C2::FillRule::NonZero, to(r), to(o.r))); }
Region Region::operator-(const Region& o) const { return back(C2::BooleanOp(C2::ClipType::Difference, C2::FillRule::NonZero, to(r), to(o.r))); }
Region Region::operator&(const Region& o) const { return back(C2::BooleanOp(C2::ClipType::Intersection, C2::FillRule::NonZero, to(r), to(o.r))); }
Region Region::buffer(double d, bool rj, int q) const { C2::ClipperOffset o(2.0, arc_tol(d, q)); o.AddPaths(to(r), rj ? C2::JoinType::Round : C2::JoinType::Miter, C2::EndType::Polygon); C2::Paths64 s; o.Execute(d * K, s); return back(s); }
double Region::area() const { double s = 0; for (auto& q : r) s += ar::area(q); return std::abs(s); }
V2 Region::centroid() const { double A = 0; V2 c; for (auto& q : r) { double a = ar::area(q); A += a; c += ar::centroid(q) * a; } if (std::abs(A) < 1e-14) return r.empty() ? V2{} : ar::centroid(r[0]); return c / A; }
Box Region::bounds() const { Box b; for (auto& q : r) b.add(ar::bounds(q)); return b; }
double Region::perimeter() const { double s = 0; for (auto& q : r) s += line_len(q) + (q.front() - q.back()).len(); return s; }
bool Region::contains(V2 p) const { bool in = false; for (auto& q : r) if (inside(q, p)) in = !in; return in; }
double Region::edge_dist(V2 p) const { double m = 1e300; for (auto& q : r) for (size_t i = 0, n = q.size(); i < n; i++) m = std::min(m, seg_dist(p, q[i], q[(i + 1) % n])); return m; }
double Region::dist(V2 p) const { return contains(p) ? 0 : edge_dist(p); }
bool Region::intersects(const Region& o) const {
    if (!bounds().hits(o.bounds())) return false; for (auto& q : r) if (o.contains(q[0])) return true; for (auto& q : o.r) if (contains(q[0])) return true;
    for (auto& a : r) for (size_t i = 0, n = a.size(); i < n; i++) { V2 u = a[i], v = a[(i + 1) % n]; Box e; e.add(u); e.add(v); for (auto& b : o.r) for (size_t j = 0, m = b.size(); j < m; j++) { V2 s = b[j], t = b[(j + 1) % m]; Box f; f.add(s); f.add(t); if (e.hits(f) && segx(u, v, s, t)) return true; } } return false;
}
double Region::dist(const Region& o) const { if (intersects(o)) return 0; double m = 1e300; for (auto& q : r) for (auto p : q) m = std::min(m, o.edge_dist(p)); for (auto& q : o.r) for (auto p : q) m = std::min(m, edge_dist(p)); return m; }
double Region::inside_len(const Pts& l) const {
    double s = 0; Box b = bounds(); for (size_t i = 1; i < l.size(); i++) { V2 a = l[i - 1], c = l[i]; Box e; e.add(a); e.add(c); if (!e.hits(b)) continue; Vec t{0, 1}; for (auto& q : r) for (size_t j = 0, m = q.size(); j < m; j++) { double u; if (segx(a, c, q[j], q[(j + 1) % m], &u)) t.push_back(u); } std::sort(t.begin(), t.end()); double L = (c - a).len(); for (size_t j = 1; j < t.size(); j++) if (t[j] > t[j - 1] && contains(a + (c - a) * ((t[j] + t[j - 1]) / 2))) s += (t[j] - t[j - 1]) * L; } return s;
}
bool Region::hits(const Pts& l) const { if (!bounds().hits(ar::bounds(l))) return false; for (auto p : l) if (contains(p)) return true; for (size_t i = 1; i < l.size(); i++) for (auto& q : r) for (size_t j = 0, m = q.size(); j < m; j++) if (segx(l[i - 1], l[i], q[j], q[(j + 1) % m])) return true; return false; }
std::vector<Region> Region::parts() const {
    C2::PolyTree64 T; C2::BooleanOp(C2::ClipType::Union, C2::FillRule::NonZero, to(r), {}, T); std::vector<Region> o; std::function<void(const C2::PolyPath64&)> w = [&](const C2::PolyPath64& n) { C2::Paths64 p{n.Polygon()}; for (auto& h : n) { p.push_back(h->Polygon()); for (auto& i : *h) w(*i); } if (auto g = back(p); !g.empty()) o.push_back(g); }; for (auto& c : T) w(*c); return o;
}
Region Region::largest() const { Region b; double m = -1; for (auto& g : parts()) if (g.area() > m) m = g.area(), b = g; return b; }
Region Region::segmentize(double mx) const { Region o; for (auto& q : r) { Pts p; for (size_t i = 0, n = q.size(); i < n; i++) { V2 a = q[i], b = q[(i + 1) % n]; int k = std::max(1, int(std::ceil((b - a).len() / mx))); for (int j = 0; j < k; j++) p.push_back(a + (b - a) * (double(j) / k)); } o.r.push_back(p); } return o; }
Region Region::map(const std::function<V2(V2)>& f) const { Region o = *this; for (auto& q : o.r) for (auto& p : q) p = f(p); return o; }
Region Region::rotated(double a, V2 o) const { double c = std::cos(a), s = std::sin(a); return map([=](V2 p) { V2 d = p - o; return V2{o.x + d.x * c - d.y * s, o.y + d.x * s + d.y * c}; }); }
Region Region::scaled(double sx, double sy, V2 o) const { Region q = map([=](V2 p) { return V2{o.x + (p.x - o.x) * sx, o.y + (p.y - o.y) * sy}; }); if (sx * sy < 0) for (auto& c : q.r) std::reverse(c.begin(), c.end()); return q; }
Region Region::simplified(double t) const { return back(C2::SimplifyPaths(to(r), t * K, true)); }
Path Region::path() const { return ring_path(r, SkPathFillType::kEvenOdd); }
Pts Region::hull() const { Pts p; for (auto& q : r) p.insert(p.end(), q.begin(), q.end()); std::sort(p.begin(), p.end(), [](V2 a, V2 b) { return a.x < b.x || (a.x == b.x && a.y < b.y); }); if (p.size() < 3) return p; Pts h(p.size() * 2); size_t k = 0; for (size_t i = 0; i < p.size(); i++) { while (k >= 2 && (h[k - 1] - h[k - 2]).cross(p[i] - h[k - 2]) <= 0) k--; h[k++] = p[i]; } for (size_t i = p.size() - 1, t = k + 1; i-- > 0;) { while (k >= t && (h[k - 1] - h[k - 2]).cross(p[i] - h[k - 2]) <= 0) k--; h[k++] = p[i]; } h.resize(k - 1); return h; }
Pts Region::min_rect() const { Pts h = hull(); double best = 1e300; Pts o; for (size_t i = 0, n = h.size(); i < n; i++) { V2 u = (h[(i + 1) % n] - h[i]).unit(), v = u.perp(); double a = 1e300, b = -1e300, c = 1e300, d = -1e300; for (auto p : h) { double s = p.dot(u), t = p.dot(v); a = std::min(a, s); b = std::max(b, s); c = std::min(c, t); d = std::max(d, t); } double A = (b - a) * (d - c); if (A < best) best = A, o = {u * a + v * c, u * b + v * c, u * b + v * d, u * a + v * d}; } return o; }
// ---- indexes
BoxIndex::BoxIndex(const std::vector<Box>& b) : B(b) { Box a; double m = 0; for (auto& q : B) a.add(q), m += std::max(q.w(), q.h()); if (B.empty()) { G.resize(1); return; } c = std::max(1e-6, m / double(B.size()) * 1.2); c = std::max(c, std::max(a.w(), a.h()) / 400); x0 = a.x0; y0 = a.y0; nx = int(a.w() / c) + 1; ny = int(a.h() / c) + 1; G.resize(size_t(nx * ny)); for (size_t i = 0; i < B.size(); i++) for (int y = int((B[i].y0 - y0) / c); y <= int((B[i].y1 - y0) / c); y++) for (int x = int((B[i].x0 - x0) / c); x <= int((B[i].x1 - x0) / c); x++) G[size_t(y * nx + x)].push_back(int(i)); }
std::vector<int> BoxIndex::query(const Box& b) const { std::vector<int> o; if (B.empty()) return o; auto cl = [](double v, int n) { return std::max(0, std::min(n - 1, int(std::floor(v)))); }; for (int y = cl((b.y0 - y0) / c, ny); y <= cl((b.y1 - y0) / c, ny); y++) for (int x = cl((b.x0 - x0) / c, nx); x <= cl((b.x1 - x0) / c, nx); x++) for (int i : G[size_t(y * nx + x)]) if (B[size_t(i)].hits(b)) o.push_back(i); std::sort(o.begin(), o.end()); o.erase(std::unique(o.begin(), o.end()), o.end()); return o; }
KDTree::KDTree(const Pts& p) : P(p) { I.resize(P.size()); for (size_t i = 0; i < I.size(); i++) I[i] = int(i); build(0, int(I.size()), 0); }
void KDTree::build(int a, int b, int ax) { if (b - a < 2) return; int m = (a + b) / 2; std::nth_element(I.begin() + a, I.begin() + m, I.begin() + b, [&](int u, int v) { return ax ? P[size_t(u)].y < P[size_t(v)].y : P[size_t(u)].x < P[size_t(v)].x; }); build(a, m, 1 - ax); build(m + 1, b, 1 - ax); }
template <class F> void KDTree::walk(int a, int b, int ax, V2 q, F&& f) const { if (a >= b) return; int m = (a + b) / 2; V2 p = P[size_t(I[size_t(m)])]; double d = ax ? q.y - p.y : q.x - p.x; f(I[size_t(m)], (p - q).len(), true); int l0 = a, l1 = m, r0 = m + 1, r1 = b; if (d > 0) std::swap(l0, r0), std::swap(l1, r1); walk(l0, l1, 1 - ax, q, f); if (std::abs(d) <= f(-1, 0, false)) walk(r0, r1, 1 - ax, q, f); }
std::pair<int, double> KDTree::nearest(V2 q) const { int bi = -1; double bd = std::numeric_limits<double>::infinity(); auto f = [&](int i, double d, bool real) { if (real && d < bd) bd = d, bi = i; return bd; }; walk(0, int(I.size()), 0, q, f); return {bi, bd}; }
std::vector<std::pair<int, double>> KDTree::nearest(V2 q, int k) const { std::priority_queue<std::pair<double, int>> H; auto f = [&](int i, double d, bool real) { if (real) { if (int(H.size()) < k) H.push({d, i}); else if (d < H.top().first) H.pop(), H.push({d, i}); } return int(H.size()) < k ? 1e300 : H.top().first; }; walk(0, int(I.size()), 0, q, f); std::vector<std::pair<int, double>> o; while (!H.empty()) o.push_back({H.top().second, H.top().first}), H.pop(); std::reverse(o.begin(), o.end()); return o; }
std::vector<int> KDTree::within(V2 q, double r) const { std::vector<int> o; auto f = [&](int i, double d, bool real) { if (real && d <= r) o.push_back(i); return r; }; walk(0, int(I.size()), 0, q, f); return o; }
std::vector<std::pair<int, int>> KDTree::pairs(double r) const { std::vector<std::pair<int, int>> o; for (size_t i = 0; i < P.size(); i++) for (int j : within(P[i], r)) if (j > int(i)) o.push_back({int(i), j}); return o; }
std::vector<int> assign(const std::vector<Vec>& a) {   // shortest augmenting paths
    int n = int(a.size()), m = n ? int(a[0].size()) : 0; Vec u(size_t(n + 1)), v(size_t(m + 1)); std::vector<int> p(size_t(m + 1)), w(size_t(m + 1));
    for (int i = 1; i <= n; i++) { p[0] = i; int j0 = 0; Vec mn(size_t(m + 1), 1e300); std::vector<char> us(size_t(m + 1)); do { us[size_t(j0)] = 1; int i0 = p[size_t(j0)], j1 = 0; double d = 1e300; for (int j = 1; j <= m; j++) if (!us[size_t(j)]) { double c = a[size_t(i0 - 1)][size_t(j - 1)] - u[size_t(i0)] - v[size_t(j)]; if (c < mn[size_t(j)]) mn[size_t(j)] = c, w[size_t(j)] = j0; if (mn[size_t(j)] < d) d = mn[size_t(j)], j1 = j; } for (int j = 0; j <= m; j++) if (us[size_t(j)]) u[size_t(p[size_t(j)])] += d, v[size_t(j)] -= d; else mn[size_t(j)] -= d; j0 = j1; } while (p[size_t(j0)]); do { int j1 = w[size_t(j0)]; p[size_t(j0)] = p[size_t(j1)]; j0 = j1; } while (j0); }
    std::vector<int> o(size_t(n), -1); for (int j = 1; j <= m; j++) if (p[size_t(j)]) o[size_t(p[size_t(j)] - 1)] = j - 1; return o;
}
}  // namespace ar
