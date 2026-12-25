#include "tree_art.h"
#include <array>
namespace ar::tree {
using namespace kit;
static const Str GY = "#efe5d0", GY2 = "#dccbaa", RED = "#8f3320", YEL = "#d29a35", GRN = "#3f5a3a", BLK = "#1d1410", CLAY = "#b98a5e";
static Path tri(double x, double y, double w, double h, int up = 1) { return poly({{x - w / 2, y}, {x + w / 2, y}, {x, y - h * up}}); }
static void saw(Rec& c, double x0, double x1, double y, double h, int n, const Str& col, int up, double z) {
    c.seth(z); double w = (x1 - x0) / n; PyRandom r(int64_t(y * 7)); for (int i = 0; i < n; i++) { c.setdir(M_PI / 2, r.random()); double x = x0 + w * (i + .5) + r.gauss(0, .15), yy = y + r.gauss(0, .12), ww = w * r.uniform(.93, .99); c.fill(tri(x, yy, ww, h * r.uniform(.95, 1.03), up), col); } c.seth(0);
}
static Path petal6(double R, double w) { PB q; q.moveTo(0, 0); q.quadTo(SkScalar(R * .5), SkScalar(-R * w * .62), SkScalar(R), 0); q.quadTo(SkScalar(R * .5), SkScalar(R * w * .62), 0, 0); q.close(); return q.detach(); }
static Path turned(const Path& p, double x, double y, double a) { Mat m = Mat::Translate(SkScalar(x), SkScalar(y)); m.preRotate(SkScalar(deg(a))); return xform(p, m); }
static void roundel(Rec& c, double x, double y, double R, const std::array<Str, 6>& col, int64_t seed) {   // compass rosette of painted doors: drawn with a cord and a nail, filled by hand
    PyRandom r(seed); double a0 = r.uniform(-.05, .05); const int n = 6; const double F[4] = {1, .90, .80, .74}; for (int q = 0; q < 4; q++) { c.setdir(.6 + q, r.random()); double u = x + r.gauss(0, .1), v = y + r.gauss(0, .1); c.circle(u, v, R * F[q], col[size_t(q)]); }
    for (int i = 0; i < n; i++) { double a = a0 + 2 * M_PI * i / n - M_PI / 2, b = a + M_PI / n; c.setdir(a, r.random()); c.fill(turned(petal6(R * .72, .52), x, y, a + r.gauss(0, .015)), col[4]); c.fill(turned(petal6(R * .70, .24), x, y, b + r.gauss(0, .015)), col[5]); }
    for (int i = 0; i < n * 4; i++) { double b = a0 + 2 * M_PI * (i + .5) / (n * 4); c.circle(x + std::cos(b) * R * .85, y + std::sin(b) * R * .85, R * .028 * r.uniform(.8, 1.2), col[5]); } c.circle(x, y, R * .12, col[1]); c.circle(x, y, R * .06, col[5]);
}
static void lattice(Rec& c, double x0, double y0, double w, double h, int n, int m, const Str& a, const Str& b, const Str& line) {   // hand-cut lozenge field
    PyRandom r(int64_t(x0 + y0)); double dx = w / n, dy = h / m; const double g = .42; const V2 P[4] = {{0, -g}, {g, 0}, {0, g}, {-g, 0}}; c.setdir(0, .3); c.rect(x0, y0, x0 + w, y0 + h, line);
    for (int i = 0; i < n; i++) for (int j = 0; j < m; j++) { V2 o{x0 + dx * (i + .5), y0 + dy * (j + .5)}; for (int k = 0; k < 4; k++) { V2 p = P[k], q = P[(k + 1) % 4]; c.setdir((q - p).ang(), r.random()); c.fill(poly({o, {o.x + p.x * dx, o.y + p.y * dy}, {o.x + q.x * dx, o.y + q.y * dy}}), p.cross(q) > 0 && (p.x + q.x) * (p.y + q.y) > 0 ? a : b); } }
}
void najd_frieze(Rec& c, double W, double y0, double y1) {
    const double m = 26, h = y1 - y0; c.seth(.55); c.setdir(0, .2); c.rect(m, y0, W - m, y1, BLK); { PyRandom r(int64_t(3)); double a = y0 + 1.2, L = (h - 2.4) / 7; for (int i = 0; i < 7; i++) { c.setdir(0, r.random()); Str col = mix("#4a2d1a", "#5d3a20", r.random()); c.rect(m + 1.2, a + L * i, W - m - 1.2, a + L * (i + 1) - .5, col); } }
    for (double yy : {y0 + 6.2, y1 - 6.2}) { c.setdir(0, .5); c.rect(m + 3, yy - 3.8, W - m - 3, yy + 3.8, BLK); const int n = 66; double w = (W - 2 * m - 8) / n; PyRandom r{int64_t(yy)}; for (int i = 0; i < n; i++) { c.setdir(1.2, r.random()); c.fill(tri(m + 4 + w * (i + .5), yy + 3.1, w * .92, 6.0), i % 2 ? GY : YEL); } }
    const int N = 9; double cw = (W - 2 * m - 10) / N;
    for (int i = 0; i < N; i++) {
        double cx = m + 5 + cw * (i + .5), cy = (y0 + y1) / 2, R = std::min(cw, h - 25) / 2 - 1.4; bool q = i % 4; if (i % 2 == 0) roundel(c, cx, cy, R, {BLK, q ? YEL : GY, q ? RED : GRN, q ? GY2 : GY, q ? BLK : RED, q ? RED : YEL}, i); else lattice(c, cx - R * .94, cy - R * .94, R * 1.88, R * 1.88, 3, 3, i % 4 == 1 ? GY : YEL, i % 4 == 1 ? RED : GRN, BLK);
        if (i) { double x = m + 5 + cw * i; c.setdir(M_PI / 2, .4); c.rect(x - 1.7, y0 + 11.5, x + 1.7, y1 - 11.5, BLK); for (int j = 0; j < 7; j++) c.circle(x, y0 + 16 + (h - 32) * j / 6, .95, GY); }
    }
    c.seth(0);
}
void najd_parapet(Rec& c, double W) {   // crenellations and a carved gypsum band with the three-triangle vents
    c.seth(.9); c.setdir(0, .4); c.rect(26, 58, W - 26, 64, GY); const int n = 18; double w = (W - 52) / n;
    for (int i = 0; i < n; i++) { double x = 26 + w * (i + .5); PyRandom r{int64_t(i)}; for (auto [s, dy] : {std::pair{1.0, 0.0}, {.66, 9.5}, {.34, 19.0}}) { c.setdir(M_PI / 2, r.random()); double q = w * .47 * s; c.fill(poly({{x - q, 58.4 - dy}, {x + q, 58.4 - dy}, {x + q * .80, 48.9 - dy}, {x - q * .80, 48.9 - dy}}), GY); } }
    c.seth(0); saw(c, 42, W - 42, 68.2, 7.2, 52, GY, -1, .8);
}
void najd_jambs(Rec& c, double y0, double y1) {
    for (int sg : {-1, 1}) { double x = 350 + sg * 317; c.seth(.8); c.setdir(M_PI / 2, .4); c.rect(x - 7, y0 - 1, x + 7, y1, GY); c.seth(.35); int n = int((y1 - y0 - 16) / 13.7); double st = (y1 - y0 - 16) / n; for (int i = 0; i < n; i++) c.fill(tri(x, y0 + 8 + st * (i + .5) + 5.4, 9.6, 10.6), CLAY); } c.seth(0);
}
void najd_bands(Rec& c, double cy, double from) {
    if (from > 250) return; for (int sg : {-1, 1}) {
        double x0 = 350 + sg * from, x1 = 350 + sg * 296; c.seth(.8); int n = std::max(3, int(pyround(std::abs(x1 - x0) / 20.5))); double w = std::abs(x1 - x0) / n; for (double yy : {cy - 13, cy + 13}) { c.setdir(0, .2); c.rect(std::min(x0, x1), yy - .9, std::max(x0, x1), yy + .9, GY); }
        for (int i = 0; i < n; i++) { double x = x0 + sg * w * (i + .5); for (auto [a, top] : {std::pair{0.0, true}, {-w * .26, false}, {w * .26, false}}) { c.setdir(M_PI / 2, pymod(i * .37, 1)); c.fill(tri(x + a, cy + (top ? -.8 : 8.6), w * .40, 8.2), GY); } }
    }
}
void najd_ground(Rec& c, double y) { c.seth(.8); c.setdir(0, .3); c.rect(94, y, 606, y + 2.0, GY); c.seth(0); saw(c, 94, 606, y + 3.6, 6.6, 44, GY, -1, .7); }   // low carved ground line instead of roots
static Path plank(double w, double h, double d) {   // straight edges, both ends cut into three triangles
    const int T = 3; Pts P{{-w + d, -h}, {w - d, -h}}; auto tip = [&](int i) { return std::abs((i + .5) / T - .5) * 2 * d * .55; }; for (int i = 0; i < T; i++) { double y0 = -h + 2 * h * i / T, y1 = -h + 2 * h * (i + 1) / T; P.push_back({w - tip(i), (y0 + y1) / 2}); P.push_back({w - d, y1}); } P.back() = {w - d, h}; P.push_back({-w + d, h});
    for (int i = T; i-- > 0;) { double y0 = -h + 2 * h * i / T, y1 = -h + 2 * h * (i + 1) / T; P.push_back({-w + tip(i), (y0 + y1) / 2}); P.push_back({-w + d, y0}); } P.pop_back(); return poly(P);
}
Two board_lines(const Person& p, const Str& font) { const double h = p.r * .94, d = .5 + (p.gen == 2 ? h * .15 : h * .09); return two_lines(p.name, font, p.mem, p.note, [&](double x) { return std::abs(x) > p.w - h * .46 - d ? 0 : h - d - 1.0; }); }
void najd_board(Rec& c, const Person& p, const Str& font, bool late) {   // whitewashed for those who passed away; the founder's sons carry a red band
    PyRandom r(int64_t(p.id)); double w = p.w, h = p.r * .94; bool g2 = p.gen == 2; auto K = [&](double d) { return place(plank(w - d, h - d, h * .40), p.x, p.y); }; c.setdir(0, r.random()); c.seth(1); c.fill(K(-.35), BLK); c.fill(K(.5), g2 ? RED : late ? GY : Str("#8a5a34")); double d = .5 + (g2 ? h * .15 : h * .09); c.fill(K(d), BLK); c.setdir(0, r.random()); c.fill(K(d + .45), late ? "#f4ecdb" : "#4a2c18");
    if (!p.note.empty()) { const Two t = board_lines(p, font); for (int i : {0, 1}) { TextOpt o; o.size = i ? t.em2 : t.em; o.cx = p.x; o.cy = p.y + (i ? t.y2 : t.y); c.letter(text_path(i ? p.note : p.name, i ? t.font2 : font, o), late ? "#2a180d" : "#f8eed6"); } c.seth(0); return; }
    TextOpt o; o.size = p.mem * plate_scale(p.name, font, p.mem, w - h * .42, h, (d + .7) / h); o.cx = p.x; o.cy = p.y; c.letter(text_path(p.name, font, o), late ? "#2a180d" : "#f8eed6"); c.seth(0);
}
void najd_founder_board(Rec& c, double x, double y, double w, double h) {   // a wide plank with the painted triangles of a Najdi door at both ends
    auto K = [&](double d) { return place(plank(w - d, h - d, 9), x, y); }; c.seth(1); c.setdir(0, .4); c.fill(K(-.6), BLK); c.fill(K(.4), YEL); c.fill(K(2.2), BLK); c.setdir(0, .7); c.fill(K(2.8), RED); c.seth(0);
    for (int sg : {-1, 1}) { double x0 = x + sg * (w - 13.5); c.setdir(M_PI / 2, .3); c.rect(x0 - 4.6, y - h + 3.4, x0 + 4.6, y + h - 3.4, BLK); const int n = 5; double st = (2 * h - 8.4) / n; for (int i = 0; i < n; i++) { double yy = y - h + 4.2 + st * (i + .5); c.fill(poly({{x0 - sg * 4.0, yy - st * .46}, {x0 - sg * 4.0, yy + st * .46}, {x0 + sg * 3.4, yy}}), i % 2 ? GY : YEL); } }
}
}  // namespace ar::tree
