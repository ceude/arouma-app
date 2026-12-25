// text_test <font dir> <out prefix> : letters and polygons against the reference engine (prints numbers, writes a grey picture)
#include "gfx.h"
#include "geom.h"
#include "include/core/SkSurface.h"
#include <cstdio>
#include <fstream>
using namespace ar;
int main(int argc, char** argv) {
    set_font_dir(argv[1]); struct T { const char *t, *f; double s; double a; Feats ft; }; std::vector<T> L{{"راشد", "Amiri-Bold.ttf", 60, 0, {}}, {"عبدالعزيز", "Amiri-Bold.ttf", 60, 12, {}}, {"Raşit İbrahim", "Fondamento-Italic.ttf", 50, 0, {}}, {"رحم الله أمواتنا، وحفظ أحياءنا، وبارك في ذرياتنا", "Amiri-Bold.ttf", 26, 0, {}}, {"وارف", "NewMadina.otf", 80, 0, {{"cv01", {3, 4}, 5}}}, {"حُرِّرت في رجب ١٤٤٨هـ، ٣٠٠ اسم", "Amiri-Bold.ttf", 30, 0, {}}};
    auto s = SkSurfaces::Raster(SkImageInfo::MakeN32Premul(800, 700)); auto* c = s->getCanvas(); c->clear(SK_ColorWHITE); double y = 60;
    for (auto& t : L) { TextOpt o; o.size = t.s; o.cx = 400; o.cy = y; o.angle = t.a; o.feats = t.ft; Path p = text_path(t.t, t.f, o); auto b = tight(p); Region g = Region::from(p); printf("%.2f %.2f %.2f %.2f area %.1f\n", b.left(), b.top(), b.right(), b.bottom(), g.area()); c->drawPath(p, fill("#111111")); y += 110; }
    Region a = Region::circle({0, 0}, 10), b = Region::rect(5, -3, 30, 3); printf("%.4f %.4f %.4f %.4f %.4f\n", (a - b).area(), (a & b).area(), (a + b).area(), a.buffer(2).area(), Region::line({{0, 0}, {10, 0}, {10, 10}}, 1).area());
    SkPixmap pm; s->peekPixels(&pm); std::ofstream f(std::string(argv[2]) + ".pgm", std::ios::binary); f << "P5\n800 700\n255\n"; for (int j = 0; j < 700; j++) for (int i = 0; i < 800; i++) f.put(char(SkColorGetR(pm.getColor(i, j))));
}
