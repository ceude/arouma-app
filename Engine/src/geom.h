// Plane geometry (what the reference engine took from Shapely, SciPy and OpenCV polygons).
#pragma once
#include "gfx.h"
#include <cstdint>
namespace ar {
struct Box { double x0 = 1e300, y0 = 1e300, x1 = -1e300, y1 = -1e300;
    void add(V2 p) { x0 = std::min(x0, p.x); y0 = std::min(y0, p.y); x1 = std::max(x1, p.x); y1 = std::max(y1, p.y); }
    void add(const Box& b) { x0 = std::min(x0, b.x0); y0 = std::min(y0, b.y0); x1 = std::max(x1, b.x1); y1 = std::max(y1, b.y1); }
    Box grown(double g) const { return {x0 - g, y0 - g, x1 + g, y1 + g}; } bool hits(const Box& b) const { return x0 <= b.x1 && b.x0 <= x1 && y0 <= b.y1 && b.y0 <= y1; }
    double w() const { return x1 - x0; } double h() const { return y1 - y0; } V2 mid() const { return {(x0 + x1) / 2, (y0 + y1) / 2}; } };
Box bounds(const Pts& p);
double area(const Pts& ring);                       // signed
V2 centroid(const Pts& ring);
bool inside(const Pts& ring, V2 p);
double seg_dist(V2 p, V2 a, V2 b);
double line_dist(const Pts& line, V2 p);            // distance to an open polyline
double line_len(const Pts& line);
bool lines_cross(const Pts& a, const Pts& b, V2* at = nullptr);   // proper crossing of two polylines
V2 line_at(const Pts& line, double dist);           // point at arc length

/// A filled area: outer rings and holes (Shapely Polygon / MultiPolygon). Rings are open (last point is not repeated).
class Region {
public:
    std::vector<Pts> r;
    static Region from(const Pts& ring);                              // self-crossings are cleaned like buffer(0)
    static Region from(const std::vector<Pts>& rings);                // even-odd
    static Region from(const Path& p);                                // flattened skia path (its own fill rule)
    static Region rect(double x0, double y0, double x1, double y1);
    static Region ellipse(V2 c, double rx, double ry, int quad_segs = 16);
    static Region circle(V2 c, double rad_, int quad_segs = 16) { return ellipse(c, rad_, rad_, quad_segs); }
    static Region line(const Pts& l, double d, bool round_cap = true, int quad_segs = 8);   // LineString.buffer
    static Region unite(const std::vector<Region>& v);
    Region operator+(const Region& o) const; Region operator-(const Region& o) const; Region operator&(const Region& o) const;
    Region buffer(double d, bool round_join = true, int quad_segs = 16) const;
    bool empty() const { return r.empty(); }
    double area() const; V2 centroid() const; Box bounds() const; double perimeter() const;
    bool contains(V2 p) const;
    double dist(V2 p) const;                                           // 0 inside
    double edge_dist(V2 p) const;                                      // to the outline, inside or outside
    bool intersects(const Region& o) const;
    double dist(const Region& o) const;
    double inside_len(const Pts& line) const;                          // length of the polyline that lies inside
    bool hits(const Pts& line) const;
    std::vector<Region> parts() const;                                 // connected pieces, each with its holes
    Region largest() const;
    Region segmentize(double max_len) const;
    Region map(const std::function<V2(V2)>& f) const;
    Region moved(double dx, double dy) const { return map([=](V2 p) { return V2{p.x + dx, p.y + dy}; }); }
    Region rotated(double radians, V2 o = {}) const; Region scaled(double sx, double sy, V2 o = {}) const;
    Region simplified(double tol) const;
    Path path() const;
    Pts min_rect() const;                                              // 4 corners of the smallest rotated rectangle
    Pts hull() const;
};
/// Boxes in a uniform grid: which boxes touch this one? (STRtree.query)
class BoxIndex { public: explicit BoxIndex(const std::vector<Box>& b); std::vector<int> query(const Box& b) const; private: std::vector<Box> B; double x0 = 0, y0 = 0, c = 1; int nx = 1, ny = 1; std::vector<std::vector<int>> G; };
/// Points in a kd-tree (cKDTree).
class KDTree { public:
    explicit KDTree(const Pts& p); std::pair<int, double> nearest(V2 q) const; std::vector<std::pair<int, double>> nearest(V2 q, int k) const;
    std::vector<int> within(V2 q, double r) const; std::vector<std::pair<int, int>> pairs(double r) const; size_t size() const { return P.size(); }
private: Pts P; std::vector<int> I; void build(int a, int b, int ax); template <class F> void walk(int a, int b, int ax, V2 q, F&& f) const; };
/// linear_sum_assignment: for every row the chosen column (rows <= cols).
std::vector<int> assign(const std::vector<Vec>& cost);
}  // namespace ar
