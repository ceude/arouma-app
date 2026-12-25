// Shapes shared by the placement solver and the drawing code.
#pragma once
#include "person.h"
#include <array>
namespace ar {
struct Leaf3 { Path upper, lower, whole; };
Leaf3 leaf_shape(double L, double W, double shift = -.06);          // treeart.leaf_shape: base at -L/2, tip at +L/2
double half_width(double x, double L, double W);                     // treeart.half_width
Path toranj(double w, double h);                                     // tree_common.toranj: lobed plate, half sizes
Path ribbon(const Pts& C, const Pts& N, const Vec& off, const Vec& w);   // treeart.ribbon
struct Fonts { std::string name, title, small, arabic; };            // FN, FA, small lines, AB
Fonts fonts(bool latin);
}  // namespace ar
