// Ornament of the shamsa in Gulf dress: palm fronds, palm trees, woven palm-leaf band, rows of Najdi triangles, plaited ring.
// Everything goes through Hand::put, so that every pass (colour, foil, flow, text) is served by the same drawing.
#pragma once
#include "shamsa.h"
namespace ar::shamsa {
using Str = std::string;
inline const Str NIGHT = "#14233c", LAPIS = "#1b3963", BLUE = "#33608f", IVO = "#f7efdc", INK = "#1d1610", GROUND = "#d9c08d", SAND = "#dcc38f", SAND2 = "#e6d3a8", SANDD = "#c3a164", GREEN = "#1f4a3b", GREEN2 = "#2f6350", GREEND = "#163529", FIELD = "#1a4135", SAGE = "#8fa878", SAGED = "#6f8f68", UMBER = "#3b2414", UMBERL = "#6b4526", DATE = "#a4562a", OCH = "#b9883c", DARK = "#16233f", LEAF = "#3d7560";
enum class Pass { Color, Foil, Flow, Text };
struct Ink { Str col = "#000000"; bool gold = false; double w = 0, a = 1; bool txt = false; double fl = 0; bool round = false; V2 cen; double jit = .035, dab = 0; };   // w: line width, 0 = filled. fl: brush direction (radians), or round = brush goes round cen. dab: area of one loose brush mark
inline Ink dye(const Str& c, double fl = 0, double jit = .035) { Ink i; i.col = c; i.fl = fl; i.jit = jit; return i; }
inline Ink pen_line(const Str& c, double w, double a = 1) { Ink i; i.col = c; i.w = w; i.a = a; return i; }
inline Ink leaf_gold(double w = 0, double fl = 0) { Ink i; i.gold = true; i.w = w; i.fl = fl; return i; }
using Map2 = std::function<V2(double, double)>;            // along the band, across the band -> sheet
struct Fan { std::vector<Str> cols{SAGE, SAGED}; Str rib = SAND, line; double w0 = .95, w1 = .35, open0 = 58, open1 = 24, foot = .10; };

struct Hand {
    Canvas& c; Pass mode; PyRandom r{int64_t(5)};
    Hand(Canvas& c_, Pass m) : c(c_), mode(m) {}
    void put(const Path& p, const Ink& i);
    void circ(double x, double y, double rad_, const Ink& i) { put(Path::Circle(SkScalar(x), SkScalar(y), SkScalar(rad_)), i); }
    void blade(double x, double y, double a, double L, double w, const Str& col, const Str& line = "", double bend = 0);
    void frond(const Pts& p, int n, double L, double w, const Fan& f);
    void palm(double s, const Str& line, const std::vector<Str>& cols, const Str& rib);
    void weave(const Map2& xy, double L, double w, int rows, double step, bool closed = true);
    void triangles(const Map2& xy, double L, double h, double step, const Str& col, double o0, int up, double fill_, const Str& inner = "");
    void plait(const Map2& xy, double L, double A, int k, double w, int n_per, double ow);   // four strands, over and under by turns
private:
    void raw(const Path& p, const Str& col, bool gold, double w);
};
Map2 round_band(double cx, double cy, double r);
Map2 straight_band(double x0, double y0, double ang);
Pts curve(const Pts& p, int n);
Str flow_colour(double a, double rnd);
}  // namespace ar::shamsa
