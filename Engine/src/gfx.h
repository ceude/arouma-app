// Drawing helpers over Skia with the same names and meaning as the reference engine (core.py). Units: millimetres, y down.
#pragma once
#include "include/core/SkCanvas.h"
#include "include/core/SkPaint.h"
#include "include/core/SkPath.h"
#include "include/core/SkPathBuilder.h"
#include "include/core/SkPathMeasure.h"
#include "include/core/SkPathIter.h"
#include "include/core/SkMatrix.h"
#include "include/core/SkShader.h"
#include "include/core/SkSurface.h"
#include "include/pathops/SkPathOps.h"
#include <functional>
#include <memory>
#include <optional>
#include <string>
#include <utility>
#include <vector>
#include <cmath>
namespace ar {
using Canvas = SkCanvas;
using Path = SkPath;               // immutable
using PB = SkPathBuilder;          // for building
using Mat = SkMatrix;

struct V2 { double x = 0, y = 0;
    V2 operator+(V2 o) const { return {x + o.x, y + o.y}; } V2 operator-(V2 o) const { return {x - o.x, y - o.y}; } V2 operator*(double k) const { return {x * k, y * k}; } V2 operator/(double k) const { return {x / k, y / k}; } V2 operator-() const { return {-x, -y}; }
    V2& operator+=(V2 o) { x += o.x; y += o.y; return *this; } V2& operator-=(V2 o) { x -= o.x; y -= o.y; return *this; } V2& operator*=(double k) { x *= k; y *= k; return *this; }
    double dot(V2 o) const { return x * o.x + y * o.y; } double cross(V2 o) const { return x * o.y - y * o.x; } double len() const { return std::hypot(x, y); } V2 perp() const { return {-y, x}; } V2 unit() const { double l = len() + 1e-12; return {x / l, y / l}; } double ang() const { return std::atan2(y, x); } };
inline V2 operator*(double k, V2 v) { return v * k; }
inline V2 polar(double a, double r = 1) { return {r * std::cos(a), r * std::sin(a)}; }
using Pts = std::vector<V2>;
using Vec = std::vector<double>;
inline SkPoint sp(V2 v) { return {SkScalar(v.x), SkScalar(v.y)}; }
inline double deg(double r) { return r * 180.0 / M_PI; }
inline double rad(double d) { return d * M_PI / 180.0; }

// ---- numeric helpers with NumPy meaning
Vec linspace(double a, double b, int n, bool endpoint = true);
Vec arange(double a, double b, double step);
double interp(double x, const Vec& xp, const Vec& fp);
Vec interp(const Vec& x, const Vec& xp, const Vec& fp);
Vec gradient(const Vec& f); Pts gradient(const Pts& f);
Vec cumsum(const Vec& v); double sum(const Vec& v); double median(Vec v); double percentile(Vec v, double q);
inline double clip(double x, double a, double b) { return x < a ? a : x > b ? b : x; }
inline double pymod(double a, double b) { double r = std::fmod(a, b); return r != 0 && ((r < 0) != (b < 0)) ? r + b : r; }   // Python's % for floats
inline double pyround(double x) { return std::nearbyint(x); }                                                                  // half to even, like Python/NumPy
double round_n(double x, int n);
std::pair<Pts, double> resample(const Pts& c, int n);                                                                          // layout.resample: n points at equal arc length, total length

// ---- colours ('#rrggbb')
SkColor rgb(const std::string& hex, double a = 1);
std::string mix(const std::string& a, const std::string& b, double t);

// ---- paints
SkPaint fill(const std::string& c, double a = 1, sk_sp<SkShader> sh = nullptr);
SkPaint stroke(const std::string& c, double w, double a = 1, sk_sp<SkShader> sh = nullptr, bool round_cap = true);
sk_sp<SkShader> lin(V2 a, V2 b, const std::vector<std::string>& cols, const Vec& pos = {});
sk_sp<SkShader> radial(V2 c, double r, const std::vector<std::string>& cols, const Vec& pos = {});
sk_sp<SkShader> sweep(V2 c, const std::vector<std::string>& cols, const Vec& pos = {});

// ---- paths
Path poly(const Pts& p, bool close = true);
Path smooth(const Pts& p, bool close = false);                      // Catmull-Rom through the points
Path xform(const Path& p, const Mat& m);
Path moved(const Path& p, double dx, double dy);                    // path.offset
Path place(const Path& p, double x, double y, double s = 1);
Path scale_about(const Path& p, double x, double y, double sx, double sy);
Path rotated(const Path& p, double degrees);
Path mirrored(const Path& p);                                       // x -> -x
std::optional<Path> op(const Path& a, const Path& b, SkPathOp o);   // empty result -> nullopt, as `skia.Op(...)` being None/empty in Python
Path unite(const std::vector<Path>& v);
Path outline(const Path& p, const SkPaint& stroke);                 // paint.getFillPath
Path warp(const Path& p, const std::function<V2(V2)>& fn);          // moves every control point (conics become quads, as in the reference)
Pts control_points(const Path& p);                                  // hand._pts: all points of all verbs, start points included
Pts along(const Path& p, int n, bool closed_step = true);           // n points at length*i/n (closed_step) or length*i/(n-1)
std::vector<Pts> rings(const Path& p, int quad = 8, int cubic = 12);   // flattened contours
Path ring_path(const std::vector<Pts>& rings, SkPathFillType ft = SkPathFillType::kEvenOdd);
SkRect tight(const Path& p);

// ---- lettering
struct Shaped { Path path; double advance = 0; SkRect box = SkRect::MakeEmpty(); };   // 1 em = 1 unit, baseline at y 0
struct Feature { std::string tag; std::vector<int> at; int value = 1; };              // at empty: whole text; at {a,b}: characters a..b
using Feats = std::vector<Feature>;
using FontVar = std::vector<std::pair<std::string, double>>;
/// Fonts are looked up by file name in this folder (the app's bundle, or Engine/fonts for tests).
void set_font_dir(const std::string& dir);
const std::string& font_dir();
bool has_latin(const std::string& t); bool has_arabic(const std::string& t);
Shaped shape(const std::string& text, const std::string& font, const Feats& f = {}, const FontVar& v = {}, bool unite_glyphs = true);
Shaped pen(const std::string& text, const std::string& font, double grow = .013, double wob = 1.0);   // Latin names in the reed-pen hand
struct TextOpt { double size = 0, width = 0, height = 0, cx = 0, cy = 0, angle = 0; Feats feats; FontVar var; bool baseline = false; };
Path text_path(const std::string& text, const std::string& font, const TextOpt& o);
SkRect ink(const std::string& text, const std::string& font, const Feats& f = {});
bool font_covers(const std::string& text, const std::string& font);   // every character has a glyph
std::string printable(const std::string& text);          // the text with only such characters as the fonts hold: accents composed, old Arabic forms made plain, emoji dropped
std::vector<uint32_t> code_points(const std::string& utf8); std::string to_utf8(const std::vector<uint32_t>& c); bool has_arabic_letter(const std::string& t);
}  // namespace ar
