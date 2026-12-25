// The Arabic family name of the woven sheet: an angular alphabet of strokes one unit thick with cut corners, drawn for wool cord.
// Letter space: 1 = width of a stroke, x grows to the LEFT from the right edge of the letter, y grows up, the base stroke lies between 0 and 1.
#include "sadu.h"
#include <algorithm>
#include <climits>
#include <cmath>
namespace ar::sadu {
namespace {
constexpr double A = 5.5, TOOTH = 2.7, EYE = 2.75, EYEH = 2.9, DOT = .80, AIR = .45;   // alif, tooth, eye, dot, air under a dot
enum Skel { ALIF, BA, JIM, DAL, RA, SIN, SAD, TA, AIN, FA, QAF, KAF, LAM, MIM, NUN, HA, WAW, YA, HAMZA, LINE, LAMALIF };
enum Mark { NONE, A1, A2, A3, B1, B2, B3, HA_UP, HA_DOWN, MADDA };
struct Letter { char32_t c; Skel s; Mark m; };
const Letter TAB[] = {
    {0x627, ALIF, NONE}, {0x671, ALIF, NONE}, {0x623, ALIF, HA_UP}, {0x625, ALIF, HA_DOWN}, {0x622, ALIF, MADDA}, {0x628, BA, B1}, {0x67E, BA, B3}, {0x62A, BA, A2}, {0x62B, BA, A3}, {0x66E, BA, NONE},
    {0x62C, JIM, B1}, {0x686, JIM, B3}, {0x62D, JIM, NONE}, {0x62E, JIM, A1}, {0x62F, DAL, NONE}, {0x630, DAL, A1}, {0x631, RA, NONE}, {0x632, RA, A1}, {0x698, RA, A3}, {0x633, SIN, NONE}, {0x634, SIN, A3},
    {0x635, SAD, NONE}, {0x636, SAD, A1}, {0x637, TA, NONE}, {0x638, TA, A1}, {0x639, AIN, NONE}, {0x63A, AIN, A1}, {0x641, FA, A1}, {0x6A4, FA, A3}, {0x642, QAF, A2}, {0x643, KAF, NONE}, {0x6A9, KAF, NONE}, {0x6AF, KAF, HA_UP},
    {0x644, LAM, NONE}, {0x645, MIM, NONE}, {0x646, NUN, A1}, {0x647, HA, NONE}, {0x6C1, HA, NONE}, {0x629, HA, A2}, {0x648, WAW, NONE}, {0x624, WAW, HA_UP}, {0x64A, YA, B2}, {0x649, YA, NONE}, {0x6CC, YA, NONE}, {0x626, YA, HA_UP}, {0x621, HAMZA, NONE}, {0x640, LINE, NONE}};
const Letter* find(char32_t c) { for (auto& l : TAB) if (l.c == c) return &l; return nullptr; }
bool joins_left(Skel s) { switch (s) { case ALIF: case DAL: case RA: case WAW: case HAMZA: case LAMALIF: return false; default: return true; } }
bool silent(char32_t c) { return (c >= 0x64B && c <= 0x65F) || c == 0x670 || (c >= 0x200B && c <= 0x200F) || c == 0xFEFF; }     // vowel signs and invisible characters
/// Polygons of one letter, already in drawing coordinates (x to the right, y down).
struct Shape {
    std::vector<Pts> add, cut, dots; double adv = 0; V2 up, down;      // adv: where the next letter starts; up, down: where dots sit
    /// Stroke with mitred joints; ends: 'b' square, 's' and 'z' slanted either way.
    void bar(std::initializer_list<V2> p, char c0 = 'b', char c1 = 'b', double w = 1, bool dot = false) {
        Pts P; for (V2 v : p) P.push_back({-v.x, -v.y}); size_t n = P.size(); Pts T, N, l, r; for (size_t i = 0; i + 1 < n; i++) { T.push_back((P[i + 1] - P[i]).unit()); N.push_back({-T[i].y, T[i].x}); }
        auto cut_ = [&](char c) { return c == 'b' ? 0 : c == 's' ? w / 2 : -w / 2; };
        for (size_t i = 0; i < n; i++) {
            if (i == 0) { V2 e = T[0] * cut_(c0); l.push_back(P[0] + N[0] * (w / 2) - e); r.push_back(P[0] - N[0] * (w / 2) + e); }
            else if (i == n - 1) { V2 e = T[i - 1] * cut_(c1); l.push_back(P[i] + N[i - 1] * (w / 2) + e); r.push_back(P[i] - N[i - 1] * (w / 2) - e); }
            else { V2 m = (N[i - 1] + N[i]).unit(); double k = 1 / m.dot(N[i]); l.push_back(P[i] + m * (k * w / 2)); r.push_back(P[i] - m * (k * w / 2)); }
        }
        std::reverse(r.begin(), r.end()); l.insert(l.end(), r.begin(), r.end()); (dot ? dots : add).push_back(l);
    }
    static Pts flip(std::initializer_list<V2> p) { Pts o; for (V2 v : p) o.push_back({-v.x, -v.y}); return o; }
    void plate(std::initializer_list<V2> p) { add.push_back(flip(p)); }
    /// Closed eye with cut corners, right edge at x, lower edge at y.
    void ring(double x, double w = EYE, double h = EYEH, double y = 0) {
        const double c = .84, d = .26; add.push_back(flip({{x + c, y}, {x + w - c, y}, {x + w, y + c}, {x + w, y + h - c}, {x + w - c, y + h}, {x + c, y + h}, {x, y + h - c}, {x, y + c}}));
        cut.push_back(flip({{x + 1 + d, y + 1}, {x + w - 1 - d, y + 1}, {x + w - 1, y + 1 + d}, {x + w - 1, y + h - 1 - d}, {x + w - 1 - d, y + h - 1}, {x + 1 + d, y + h - 1}, {x + 1, y + h - 1 - d}, {x + 1, y + 1 + d}}));
    }
    void line(double a, double b) { if (b > a) bar({{a, .5}, {b, .5}}); }
    void dia(double x, double y) { dots.push_back(flip({{x + DOT, y}, {x, y + DOT}, {x - DOT, y}, {x, y - DOT}})); }
    void hamza(double cx, double y0, double k, bool dot) { auto q = [&](double x, double y) { return V2{cx + (x - .85) * k, y0 + y * k}; }; bar({q(.25, 1.55), q(1.05, 1.55), q(1.4, 1.2), q(1.4, 1.0), q(1.1, .7)}, 'b', 'b', .5 * k, dot); bar({q(.05, .25), q(.5, .25), q(1.0, .62), q(1.75, .62)}, 'b', 'b', .5 * k, dot); }
    void mark(Mark m) {
        const double s = .95; double u = up.y + AIR + DOT, d = down.y - AIR - DOT;
        switch (m) {
            case A1: dia(up.x, u); break; case A2: dia(up.x - s, u); dia(up.x + s, u); break; case A3: dia(up.x - s, u); dia(up.x + s, u); dia(up.x, u + 1.2); break;
            case B1: dia(down.x, d); break; case B2: dia(down.x - s, d); dia(down.x + s, d); break; case B3: dia(down.x - s, d); dia(down.x + s, d); dia(down.x, d - 1.2); break;
            case HA_UP: hamza(up.x, up.y + .4, 1, true); break; case HA_DOWN: hamza(down.x, down.y - .4 - 1.8, 1, true); break;
            case MADDA: bar({{up.x - 1.25, up.y + .52}, {up.x + 1.25, up.y + .52}}, 'z', 'z', .52, true); break; default: break;
        }
    }
};
/// j: joined to the letter before (on its right), k: joined to the next one.
Shape draw(Skel s, Mark m, bool j, bool k) {
    Shape o; const double in = j ? 0 : .5; const double c = .55;           // c: cut of a corner
    auto stem = [&](double top) { if (j) { o.bar({{.5, top}, {.5, .5}}, 's', 'b'); o.bar({{.5, 1}, {.5, 0}}); } };   // upright on a running base stroke
    auto bowl = [&](double x, double top, double len) { o.bar({{x, top}, {x, -.35}, {x + c, -.9}, {x + len - c, -.9}, {x + len, -.35}, {x + len, 1.5}}, 's', 's'); };
    o.down = {.5, 0};
    switch (s) {
    case ALIF: o.bar({{.5, 0}, {.5, A}}, 'b', 's'); o.line(0, in ? 0 : .5); o.up = {.5, A + .5}; o.adv = 1; break;
    case LINE: o.line(0, 1.6); o.adv = 1.6; break;
    case BA: case NUN: case YA:
        if (k) { stem(TOOTH); if (!j) o.bar({{.5, TOOTH}, {.5, 1}, {1, .5}, {1.95, .5}}, 's'); else o.line(0, 1.95); o.up = {.5, TOOTH + .25}; o.adv = 1.95; break; }
        if (s == BA) { stem(TOOTH); if (j) o.bar({{0, .5}, {5.4, .5}, {5.4 + c, 1.0}, {5.4 + c, 1.8}}, 'b', 's'); else o.bar({{.5, TOOTH}, {.5, 1}, {1, .5}, {5.4, .5}, {5.4 + c, 1.0}, {5.4 + c, 1.8}}, 's', 's'); o.up = {3.2, 1.0}; o.down = {3.2, 0}; o.adv = 6.45; break; }
        if (s == NUN) { o.line(0, in ? 0 : .5); bowl(.5, TOOTH, 3.5); o.up = {2.25, .9}; o.adv = 4.5; break; }
        if (j) { o.bar({{0, .5}, {.75, .5}, {1.3, -.05}, {1.3, -.35}, {1.3 + c, -.9}, {5.1, -.9}, {5.1 + c, -.35}, {5.1 + c, .9}}, 'b', 's'); o.down = {3.4, -1.4}; o.up = {3.4, .1}; o.adv = 6.15; }
        else { o.bar({{.45, 3.15}, {1.75, 3.15}, {2.3, 2.6}, {2.3, 1.95}, {1.75, 1.4}, {1.05, 1.4}, {.5, .85}, {.5, -.35}, {.5 + c, -.9}, {5.0, -.9}, {5.0 + c, -.35}, {5.0 + c, .9}}, 'b', 's'); o.down = {3.2, -1.4}; o.up = {1.4, 3.65}; o.adv = 6.05; }
        break;
    case JIM: {
        const double x = j ? .55 : 0; if (k) { o.plate({{x, 0}, {x, .55}, {x + 2.45, 3.0}, {x + 3.86, 3.0}, {x + 1.86, 1.0}, {x + 1.86, 0}}); o.line(j ? 0 : x + .5, x + 3.9); o.up = {x + 2.6, 3.0}; o.down = {x + 1.6, 0}; o.adv = x + 3.95; break; }
        o.plate({{x, 0}, {x, .55}, {x + 2.45, 3.0}, {x + 3.86, 3.0}, {x + 1.86, 1.0}, {x + 1.86, 0}}); if (j) o.line(0, x + 1); const double low = m == B1 || m == B3 ? -2.6 : -2.0; o.bar({{x + .8, .5}, {x + 2.5, .5}, {x + 2.5 + c, -.05}, {x + 2.5 + c, low + c}, {x + 2.5, low}, {x + .2, low}}, 'b', 'z'); o.up = {x + 2.6, 3.0};
        o.down = {x + 1.15, .22}; o.adv = x + 3.86; break; }
    case DAL: { const double x = j ? .45 : 0; o.bar({{x + 2.55, 2.5}, {x + .5 + c, 2.5}, {x + .5, 2.5 - c}, {x + .5, .5 + c}, {x + .5 + c, .5}, {x + 3.3, .5}}, 'z', 's'); if (j) o.line(0, x + 1); o.up = {x + 1.5, 3.0}; o.adv = x + 3.6; break; }
    case RA: if (j) o.bar({{0, .5}, {.45, .5}, {1.0, -.05}, {1.0, -.35}, {1.0 + c, -.9}, {3.2, -.9}}, 'b', 's'); else o.bar({{.5, TOOTH}, {.5, -.35}, {.5 + c, -.9}, {2.7, -.9}}, 's', 's'); o.up = {j ? .9 : .5, j ? 1.0 : TOOTH + .25}; o.adv = j ? 2.0 : 1; break;
    case SIN: { const double t = 1.65; for (int i = 0; i < 3; i++) if (i || j) o.bar({{.5 + t * i, i < 2 ? 2.4 : 2.7}, {.5 + t * i, .4}}, 's', 'b'); o.up = {.5 + t, 2.7}; if (!j) o.bar({{.5, 2.4}, {.5, 1}, {1, .5}, {2 * t + .5, .5}}, 's'); else o.line(0, 2 * t + .5); if (k) { o.line(1, 2 * t + 2); o.adv = 2 * t + 1.95; } else { bowl(.5 + 2 * t, 2.7, 3.2); o.adv = 2 * t + 4.2; } break; }
    case SAD: case TA: {
        const double x = j ? .35 : 0, w = s == SAD ? 4.3 : 4.0; o.ring(x, w, EYEH); if (j) o.line(0, x + .8); o.up = {x + (s == SAD ? 1.9 : 1.5), EYEH}; o.plate({{x + w, 1.2}, {x + w, EYEH - .2}, {x + w - 1, EYEH - .2}, {x + w - 1, 1.2}});
        if (s == TA) { o.bar({{x + 3.5, 2.4}, {x + 3.5, A}}, 'b', 's'); o.bar({{x + 3, .5}, {x + (k ? 5.0 : 5.2), .5}}, 'b', k ? 'b' : 's'); o.adv = x + (k ? 4.95 : 5.5); break; }
        o.bar({{x + w - .5, 1.5}, {x + w - .5, 3.4}}, 'b', 's'); if (k) { o.line(x + w - 1, x + w + 1); o.adv = x + w + .95; } else { bowl(x + w - .5, 1.6, 3.4); o.adv = x + w + 3.4; } break; }
    case AIN: {
        if (!j) { const double h = k ? 2.9 : 3.3; if (k) { o.bar({{.55, h}, {1.75, h}, {2.3, h - c}, {2.3, .6}}, 's'); o.line(0, 3.3); o.up = {1.5, h + .5}; o.adv = 3.3; break; }
            o.bar({{.55, h}, {1.75, h}, {2.3, h - c}, {2.3, 1.2}}, 's'); o.bar({{.5, .9}, {2.75, .9}, {2.75 + c, .35}, {2.75 + c, -1.45}, {2.75, -2.0}, {.35, -2.0}}, 's', 'z'); o.up = {1.5, h + .5}; o.adv = 3.8; break; }
        const double x = .35; o.plate({{x, 3.2}, {x + 3.7, 3.2}, {x + 3.7, 2.6}, {x + 2.4, 1.0}, {x + 2.4, 0}, {x + 1.3, 0}, {x + 1.3, 1.0}, {x, 2.6}}); o.cut.push_back(Shape::flip({{x + 1.2, 2.35}, {x + 2.5, 2.35}, {x + 1.85, 1.5}})); o.up = {x + 1.85, 3.2};
        if (k) { o.line(0, x + 4.1); o.adv = x + 4.1; } else { o.bar({{0, .5}, {x + 2.5, .5}, {x + 2.5 + c, -.05}, {x + 2.5 + c, -1.45}, {x + 2.5, -2.0}, {x + .2, -2.0}}, 'b', 'z'); o.adv = x + 3.7; } break; }
    case FA: { const double x = j ? .35 : 0; o.ring(x); if (j) o.line(0, x + .8); o.up = {x + EYE / 2, EYEH}; if (k) { o.line(x + 1, x + EYE + .95); o.adv = x + EYE + .95; } else { o.bar({{x + 1, .5}, {x + 6, .5}, {x + 6.5, 1.0}, {x + 6.5, 2.0}}, 'b', 's'); o.adv = x + 7; } break; }
    case QAF: { const double x = j ? .35 : 0; o.ring(x); if (j) o.line(0, x + .8); o.up = {x + EYE / 2, EYEH}; if (k) { o.line(x + 1, x + EYE + .95); o.adv = x + EYE + .95; } else { o.bar({{x + .5, 1.2}, {x + .5, -.35}, {x + .5 + c, -.9}, {x + 4.0, -.9}, {x + 4.0 + c, -.35}, {x + 4.0 + c, 1.5}}, 'b', 's'); o.adv = x + 5.05; } break; }
    case WAW: { const double x = j ? .35 : 0; o.ring(x); if (j) o.line(0, x + .8); o.bar({{x + .5, 1.2}, {x + .5, -.35}, {x + .5 + c, -.9}, {x + 3.05, -.9}}, 'b', 's'); o.up = {x + EYE / 2, EYEH}; o.adv = x + EYE; break; }
    case MIM: { const double x = j ? .35 : 0; o.ring(x); if (j) o.line(0, x + .8); o.plate({{x + EYE - .8, EYEH - .04}, {x + EYE / 2, EYEH + .56}, {x + .8, EYEH - .04}}); if (k) { o.line(x + 1, x + EYE + .95); o.adv = x + EYE + .95; } else { o.bar({{x + 1, .5}, {x + 4.5, .5}}, 'b', 's'); o.adv = x + 5; } break; }
    case KAF: { const double x = j ? .45 : 0; o.bar({{x + 2.9, 2.5}, {x + .5 + c, 2.5}, {x + .5, 2.5 - c}, {x + .5, .5 + c}, {x + .5 + c, .5}, {x + 2.5, .5}}); o.plate({{x + 3.9, 2.0}, {x + 2.5, 2.0}, {x + .55, 3.95}, {x + .55, 5.35}}); if (j) o.line(0, x + 1); if (m == HA_UP) o.plate({{x + 3.9, 3.6}, {x + 3.2, 3.6}, {x + 1.25, 5.55}, {x + 1.25, 6.25}}); if (k) { o.line(x + 1, x + 4.3); o.adv = x + 4.3; } else { o.bar({{x + 1, .5}, {x + 4.2, .5}}, 'b', 's'); o.adv = x + 4.6; } break; }
    case LAM: stem(A); if (k) { if (!j) o.bar({{.5, A}, {.5, 1}, {1, .5}, {1.95, .5}}, 's'); else o.line(0, 1.95); o.adv = 1.95; } else { if (j) o.bar({{0, .5}, {2.55, .5}, {3.05, 1}, {3.05, 2}}, 'b', 's'); else o.bar({{.5, A}, {.5, 1}, {1, .5}, {2.55, .5}, {3.05, 1}, {3.05, 2}}, 's', 's'); o.adv = 3.55; } o.up = {.5, A + .5}; break;
    case LAMALIF: { const double x = j ? .35 : 0; o.ring(x, 3.2, 2.7); if (j) o.line(0, x + .8); o.bar({{x + .5, A}, {x + .5, 1.6}}, 's'); o.bar({{x + 2.7, 1.6}, {x + 2.7, A}}, 'b', 's'); o.up = {x + 2.7, A + .5}; o.down = {x + 2.2, 0}; o.adv = x + 3.2; break; }
    case HA:
        if (k) { const double x = j ? .35 : 0; o.ring(x, 3.0, 5.0, -2.0); o.cut.back() = Shape::flip({{x + 1, 1}, {x + 2, 1}, {x + 2, 1.74}, {x + 1.74, 2}, {x + 1.26, 2}, {x + 1, 1.74}}); o.cut.push_back(Shape::flip({{x + 1, 0}, {x + 2, 0}, {x + 2, -.74}, {x + 1.74, -1}, {x + 1.26, -1}, {x + 1, -.74}})); o.line(j ? 0 : x + .5, x + 3.95); o.up = {x + 1.5, 3.0}; o.adv = x + 3.95; break; }
        if (j) { o.ring(.35, EYE, EYEH); o.line(0, 1.1); if (m == NONE) o.bar({{.85, 1.4}, {.85, 3.9}}, 'b', 's'); o.up = {.35 + EYE / 2, EYEH}; o.adv = .35 + EYE; } else { o.ring(0, 3.0, 3.1); o.up = {1.5, 3.1}; o.adv = 3.0; } break;
    case HAMZA: o.hamza(1.35, 0, 1.6, false); o.adv = 2.8; break;
    }
    if (s != KAF) o.mark(m); if (j) o.line(-.15, .1); return o;
}
// ---------------------------------------------------------------- setting a line
constexpr int LO = -60, HI = 100;                                      // rows of a tenth of a unit, from y = LO / 10
struct Rows { std::vector<double> l = std::vector<double>(HI - LO, -1e9), r = std::vector<double>(HI - LO, 1e9); };   // reach to the left (x) and to the right
void scan(Rows& R, const std::vector<Pts>& v, double x) {
    for (auto& p : v) for (size_t i = 0, n = p.size(); i < n; i++) { V2 a = p[i], b = p[(i + 1) % n]; a = {-a.x + x, -a.y}; b = {-b.x + x, -b.y}; if (a.y > b.y) std::swap(a, b); for (int q = std::max(LO, int(std::floor(a.y * 10 + 1e-6))); q <= std::min(HI - 1, int(std::floor(b.y * 10 - 1e-6))); q++) { double y0 = clip(q / 10., a.y, b.y), y1 = clip((q + 1) / 10., a.y, b.y); for (double y : {y0, y1}) { double t = b.y - a.y < 1e-9 ? 0 : (y - a.y) / (b.y - a.y), xx = a.x + (b.x - a.x) * t; auto k = size_t(q - LO); R.l[k] = std::max(R.l[k], xx); R.r[k] = std::min(R.r[k], xx); if (b.y - a.y < 1e-9) R.l[k] = std::max(R.l[k], b.x), R.r[k] = std::min(R.r[k], b.x); } } }
}
/// How far `b` has to move left to keep d clear of `a`; v rows are looked at up and down; the rows of the base stroke may be left out.
double push(const Rows& a, const Rows& b, double d, int v, bool skip_base) { double o = -1e9; for (int i = 0; i < HI - LO; i++) { if (b.r[size_t(i)] > 1e8 || (skip_base && i + LO >= -1 && i + LO <= 11)) continue; for (int q = std::max(0, i - v); q <= std::min(HI - LO - 1, i + v); q++) if (a.l[size_t(q)] > -1e8 && !(skip_base && q + LO >= -1 && q + LO <= 11)) o = std::max(o, a.l[size_t(q)] + d - b.r[size_t(i)]); } return o; }
std::vector<std::u32string> words(const std::string& s) {
    std::vector<std::u32string> o(1); for (size_t i = 0; i < s.size();) { uint8_t c = uint8_t(s[i]); size_t n = c < 0x80 ? 1 : c < 0xE0 ? 2 : c < 0xF0 ? 3 : 4; char32_t u = n == 1 ? c : c & (0xFF >> (n + 1)); for (size_t k = 1; k < n && i + k < s.size(); k++) u = (u << 6) | (uint8_t(s[i + k]) & 0x3F); i += n; if (u == ' ' || u == 0xA0 || u == '\t') { if (!o.back().empty()) o.push_back({}); } else if (!silent(u)) o.back() += u; }
    if (o.back().empty()) o.pop_back(); return o;
}
}  // namespace
bool kufic_covers(const std::string& t) { auto w = words(t); for (auto& q : w) for (char32_t c : q) if (!find(c)) return false; return !w.empty(); }
Path kufic_title(const std::string& t) {
    if (!kufic_covers(t)) return thread_text(t, 100, 0, 0, 700);
    std::vector<Path> on, off; Rows body, dots; bool first = true; double at = 0;                       // everything set so far
    for (auto& w : words(t)) {
        struct Item { Skel s; Mark m; }; std::vector<Item> L; for (size_t i = 0; i < w.size(); i++) { auto* a = find(w[i]); auto* b = i + 1 < w.size() ? find(w[i + 1]) : nullptr; if (a->s == LAM && b && b->s == ALIF) { L.push_back({LAMALIF, b->m}); i++; } else L.push_back({a->s, a->m}); if (a->c == 0x6CC && i + 1 < w.size()) L.back().m = B2; }
        bool space = !first;
        for (size_t i = 0; i < L.size();) {
            // one connected group
            std::vector<std::pair<Shape, double>> G; Rows gb, gd; double x = 0; size_t e = i; bool j = false;
            for (;; e++) {
                const bool k = joins_left(L[e].s) && e + 1 < L.size() && L[e + 1].s != HAMZA; Shape s = draw(L[e].s, L[e].m, j, k); Rows b, d; scan(b, s.add, 0); scan(d, s.dots, 0);
                double sh = x; if (e > i) { sh = std::max({x, push(gd, d, .7, 3, false), push(gd, b, .4, 3, true), push(gb, d, .4, 3, true), push(gb, b, .75, 3, true)}); if (sh > x) { Shape c; c.line(x - .1, sh + .1); on.reserve(on.size() + 1); G.push_back({c, 0}); } }
                scan(gb, s.add, sh); scan(gd, s.dots, sh); x = sh + s.adv; G.push_back({std::move(s), sh}); j = k; if (!k) break;
            }
            double sh = 0; if (!first) { const double d = space ? 1.8 : .95; const int v = space ? 12 : 3; sh = std::max({push(body, gb, d, v, false), push(body, gd, space ? 1.4 : .5, v, false), push(dots, gb, space ? 1.4 : .5, v, false), push(dots, gd, space ? 1.4 : .45, v, false), at + 1.6}); }
            for (auto& [s, dx] : G) { scan(body, s.add, sh + dx); scan(dots, s.dots, sh + dx); auto put = [&](std::vector<Path>& v, const std::vector<Pts>& p) { for (auto q : p) { for (auto& c : q) c.x -= sh + dx; v.push_back(poly(q)); } }; put(on, s.add); put(on, s.dots); put(off, s.cut); }
            at = sh; first = false; space = false; i = e + 1;
        }
    }
    Path p = unite(on); for (auto& c : off) p = op(p, c, kDifference_SkPathOp).value_or(p); return p;
}
}  // namespace ar::sadu
