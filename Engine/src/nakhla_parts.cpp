// The date palm, part 4: trunk, heart, date clusters, desert, plaited border. The same on every sheet.
#include "nakhla_draw.h"
#include <algorithm>
#include <tuple>
namespace ar::nakhla {
static const Str DEEP = "#1d3a2c", GOLD = "#b98a3a";
static Pts back(Pts p) { std::reverse(p.begin(), p.end()); return p; }
static Pts join(Pts a, const Pts& b) { a.insert(a.end(), b.begin(), b.end()); return a; }
static Path turned(const Path& p, double x, double y, double deg_) { Mat m = Mat::Translate(SkScalar(x), SkScalar(y)); m.preRotate(SkScalar(deg_)); return xform(p, m); }
static Path rect_path(double a, double b, double c, double d) { return SkPath::Rect(ltrb(a, b, c, d)); }

void Pen::add(const Path& p, const Str& col, double w, double al, bool gold, bool text) {
    if (p.isEmpty() || !p.isFinite()) return; Op o; o.p = p; o.box = p.getBounds(); o.box.outset(float(w / 2 + .1), float(w / 2 + .1)); o.col = rgb(col); o.w = float(w); o.alpha = float(al); o.gold = gold; o.text = text;
    o.flow = SkColorSetRGB(U8CPU(127.5 + 127 * std::cos(2 * a)), U8CPU(127.5 + 127 * std::sin(2 * a)), U8CPU(20 + 215 * pymod(i, 1))); ops.push_back(std::move(o));
}
void Pen::play(Canvas& c, Pass m) const {
    SkRect see; if (!c.getLocalClipBounds(&see)) return; SkPaint q; q.setAntiAlias(true); q.setStrokeCap(SkPaint::kRound_Cap); q.setStrokeJoin(SkPaint::kRound_Join);
    for (auto& o : ops) {
        if (o.text != (m == Text) && (o.text ? m != Foil : m == Text)) continue; if (!SkRect::Intersects(see, o.box)) continue; float a = o.alpha; SkColor col = o.col;
        if (m == Foil) { if (!o.gold && a <= .6f) continue; col = o.gold ? SK_ColorWHITE : SK_ColorBLACK; } else if (m == Flow) { if (o.w > 0 || a <= .45f) continue; a = 1; col = o.flow; }
        q.setColor(SkColorSetA(col, U8CPU(std::lround(255 * a)))); if (m == Text) q.setStyle(SkPaint::kStrokeAndFill_Style), q.setStrokeWidth(.11f); else if (o.w > 0) q.setStyle(SkPaint::kStroke_Style), q.setStrokeWidth(o.w); else q.setStyle(SkPaint::kFill_Style);
        c.drawPath(o.p, q);
    }
}

void thin_blade(Pen& P, V2 b, V2 u, int sg, double L, double w, const Str& col, PyRandom& r, double sag) {
    Bend m = bend(b, u, sg, sag, L); static const double xs[5] = {0, .16, .42, .74, 1.}, hw[5] = {.25, .8, 1., .62, 0.}; Pts p; for (int i = 0; i < 5; i++) p.push_back({xs[i] * L, -hw[i] * w / 2}); for (int i = 3; i >= 0; i--) p.push_back({xs[i] * L, hw[i] * w / 2});
    P.dir(std::atan2(u.y, u.x), r.random()); Path q = warp(smooth(p, true), m); P.fill(q, col); if (w > 3.4) { PB v; v.moveTo(1, 0); v.quadTo(float(L * .5), 0, float(L * .93), 0); P.line(warp(v.detach(), m), mix(col, "#22331f", .45), .2, false, .6); P.line(q, mix(col, "#22331f", .5), .16, false, .55); }
}

void dates(Pen& P) {
    PyRandom r(int64_t(21)); struct T { int sx; double y, dx, ln; }; for (T t : {T{-1, 37, 53, 78}, T{1, 33, 51, 80}, T{-1, 27, 36, 72}, T{1, 25, 35, 70}}) {
        const double sx = t.sx, x0 = HX + sx * 16, y1 = HY + t.y, ex = HX + sx * t.dx, ey = HY + t.y + 6 + t.dx * .14; Path st = smooth({{x0, y1}, {HX + sx * (t.dx * .52), y1 - 9}, {ex - sx * 5, ey - 8}, {ex, ey + 8}}); P.line(st, "#6d4513", 3.6); P.line(st, "#dba748", 2.7); P.line(st, "#f0cf86", .5, false, .7);
        const int n = 11; struct D { double y, x, a, k, z; }; std::vector<D> items;
        for (int j = 0; j < n; j++) {
            double q = (j + .5) / n * 2 - 1 + r.uniform(-.05, .05), L = t.ln * (1 - .30 * std::pow(std::abs(q), 1.8)); L *= r.uniform(.90, 1.04); double y = ey + r.uniform(0, 7), tx = ex + q * 19 + sx * 2; Vec at{0, .30, .66, 1}, xs{ex + q * 1.4, ex + q * 12, tx, tx + q * .8}, ys{y - 2, y + L * .26, y + L * .64, y + L}, X, Y, z50 = linspace(0, 1, 50); for (double z : z50) X.push_back(interp(z, at, xs)), Y.push_back(interp(z, at, ys));
            Pts C; for (int i = 0; i < 50; i++) { double s = 0; for (int k = -6; k <= 6; k++) s += X[size_t(std::max(0, std::min(49, i + k)))]; C.push_back({s / 13, Y[size_t(i)]}); } Pts c7; for (size_t i = 0; i < 50; i += 7) c7.push_back(C[i]); c7.push_back(C.back()); P.line(smooth(c7), "#7a4f17", .85); P.line(smooth(c7), "#d9a648", .55);
            int m = int(L * .86 / 6.1); for (int z = 0; z <= m; z++) { V2 p = C[size_t(std::min(49, int((.14 + .86 * z / m) * 49)))]; int s2 = (z + j) % 2 ? 1 : -1; bool end = z == m; D d; d.y = p.y + r.uniform(-.8, .8); d.x = p.x + (end ? 0 : s2 * r.uniform(1.5, 2.3)); d.a = end ? 0 : -s2 * r.uniform(12, 26); d.k = r.uniform(.90, 1.10); d.z = r.random(); items.push_back(d); }
        }
        std::sort(items.begin(), items.end(), [](const D& a, const D& b) { return std::tie(a.y, a.x) < std::tie(b.y, b.x); });
        for (auto& d : items) {
            const double k = d.k, z = d.z, a = d.a, x = d.x, y = d.y; Str col = mix(mix("#e2ac45", "#c9812b", std::min(1., z * 1.3)), "#94481c", std::max(0., z - .72) * 2.4); auto pt = [&](std::initializer_list<V2> l) { Pts p; for (V2 v : l) p.push_back(v * k); return turned(smooth(p, true), x, y, a); };
            P.dir(rad(a + 90), z); Path q = pt({{0, -.6}, {1.55, .4}, {1.95, 3.0}, {1.35, 5.6}, {0, 6.5}, {-1.35, 5.6}, {-1.95, 3.0}, {-1.55, .4}}); P.fill(q, col);
            P.fill(pt({{.7, .3}, {1.75, 1.6}, {1.7, 4.0}, {.9, 5.9}, {1.1, 3.2}}), mix(col, "#5a2a0e", .45), false, .60); P.fill(pt({{-1.0, 1.0}, {-.55, 1.3}, {-.60, 3.1}, {-1.05, 3.4}, {-1.25, 2.2}}), "#fbe6b4", false, .72); P.fill(pt({{-.9, -.7}, {0, -1.2}, {.9, -.7}, {.6, .35}, {0, .1}, {-.6, .35}}), "#8c6a2c"); P.line(q, "#4b2a10", .24, false, .9);
        }
    }
}

static const double TY0 = HY + 24, TY1 = 868.;
static double trunk_r(double y) { double t = (y - TY0) / (TY1 - TY0); return 25.5 - 2.8 * std::sin(M_PI * std::min(1., t * 1.05)) + 8.0 * std::pow(std::max(0., (t - .80) / .2), 1.8) + 5.0 * std::pow(std::max(0., (.13 - t) / .13), 1.3); }
static double trunk_x(double y) { return 350 + 1.6 * std::sin((y - TY0) / 92.); }
static Pts wiggly(Pts p, PyRandom& r, double a) { for (auto& v : p) { v.x += r.uniform(-a, a); v.y += r.uniform(-a, a); } return p; }
void trunk(Pen& P) {
    PyRandom r(int64_t(31)); Pts L, R; for (double y : linspace(TY0 - 8, TY1, 40)) L.push_back({trunk_x(y) - trunk_r(y), y}), R.push_back({trunk_x(y) + trunk_r(y), y}); P.dir(M_PI / 2, .4); P.fill(smooth(join(L, back(R)), true), "#4a2f1c"); int row = 0; const double dphi = rad(33);
    for (double y = TY0 - 14; y < TY1 - 2; y += 9.3, row++) {
        double rd = trunk_r(y), off = (row % 2) * .5; for (int j = -3; j < 4; j++) {
            double ph = (j + off) * dphi + std::sin(row * .7) * .03; if (std::abs(ph) > 1.62) continue; double cx = trunk_x(y) + rd * 1.02 * std::sin(ph), fw = std::max(.16, std::cos(ph)), w = rd * .345 * fw + 1.1, h = 9.4 * r.uniform(.94, 1.06), lean = std::sin(ph) * 3.2, tw = .60 * r.uniform(.9, 1.1);
            Pts p = wiggly({{cx - w, y + h * .30}, {cx - w * .78 + lean * .4, y - h * .35}, {cx - w * tw + lean, y - h * .86}, {cx + lean, y - h}, {cx + w * tw + lean, y - h * .84}, {cx + w * .80 + lean * .4, y - h * .33}, {cx + w, y + h * .32}, {cx + w * .45, y + h * .86}, {cx, y + h * 1.12}, {cx - w * .45, y + h * .86}}, r, .28);
            double light = .52 - .48 * std::sin(ph + .55) + r.uniform(-.09, .09); Str col = mix("#5d3c22", "#b98d59", clip(light, 0, 1)); P.dir(M_PI / 2 + std::sin(ph) * .3, r.random()); Path q = smooth(p, true); P.fill(q, col); P.fill(smooth({p[1], p[2], p[3], p[4], p[5], {(p[1].x + p[5].x) / 2, y - h * .50}}, true), mix(col, "#ead0a0", .42));
            for (int z = 0; z < 9; z++) {    // engraved grain
                double u = (z + .5) / 9 * 2 - 1 + r.uniform(-.05, .05), x = cx + u * w * .84, a0 = y - h * (.42 - .12 * std::abs(u)) + r.uniform(0, 2.0), a1 = y + h * (1.0 - .75 * std::abs(u)) - r.uniform(.4, 3.0);
                if (a1 > a0 + 1.2) { PB k; k.moveTo(float(x + lean * .3), float(a0)); k.quadTo(float(x + r.uniform(-.3, .3)), float((a0 + a1) / 2), float(cx + u * w * .52), float(a1)); P.line(k.detach(), z % 3 ? mix(col, "#241207", .62) : mix(col, "#f0d9ae", .5), r.uniform(.16, .36), false, .8); }
            }
            P.line(q, "#2a170b", .42 * r.uniform(.8, 1.3), false, .95);
        }
    }
}
/// The heart of the crown: the leaf bases of the trunk open into a flared bud of fresh green ones.
void boots(Pen& P) {
    PyRandom r(int64_t(41)); P.dir(M_PI / 2, .3); P.fill(smooth({{326, HY + 24}, {319, HY + 14}, {315, HY + 2}, {324, HY - 20}, {340, HY - 38}, {360, HY - 38}, {376, HY - 20}, {385, HY + 2}, {381, HY + 14}, {374, HY + 24}}, true), "#75773c");
    struct B { double dy, rd; int n; Str col; }; int k = 0; for (B b : {B{-30, 15, 4, "#8f9a52"}, B{-19, 25, 5, "#8b9450"}, B{-7, 32, 6, "#8e8c4c"}, B{4, 35, 7, "#97834a"}}) {
        double y = HY + b.dy; std::vector<int> O; for (int j = 0; j < b.n; j++) O.push_back(j); std::stable_sort(O.begin(), O.end(), [&](int a, int c) { return std::abs((a + .5) / b.n * 2 - 1) > std::abs((c + .5) / b.n * 2 - 1); });
        for (int j : O) {
            double u = (j + .5) / b.n * 2 - 1, ph = u * 1.28, cx = 350 + b.rd * std::sin(ph), fw = .45 + .55 * std::cos(ph), w = (b.rd * 1.28 / b.n * 1.25) * fw + 2.2, h = 13.5, ln = std::sin(ph) * (13 - 2.0 * k), tw = .20 + .40 * k / 6; auto A = [&](double px, double py) { return V2{cx + px + ln * (-py / h * .75), y + py}; };
            Pts p = wiggly({A(-w * 1.05, h * .80), A(-w * .90, h * .05), A(-w * (.38 + tw * .5), -h * .80), A(-w * tw * .55, -h * 1.10), A(w * tw * .55, -h * 1.08), A(w * (.38 + tw * .5), -h * .78), A(w * .90, h * .05), A(w * 1.05, h * .80), A(w * .5, h), A(-w * .5, h)}, r, .3); Path q = smooth(p, true); double li = .5 - .42 * std::sin(ph + .5) + r.uniform(-.08, .08); Str col = mix(mix(b.col, "#3f3a1c", .55), mix(b.col, "#d9cf94", .30), clip(li, 0, 1));
            P.dir(M_PI / 2 - ph * .6, r.random()); P.fill(q, col); for (int z = 0; z < 11; z++) { double v = (z + .5) / 11 * 2 - 1; P.line(smooth({A(v * w * .95, h * .75), A(v * w * .74, -h * .1), A(v * w * (.18 + tw * .45), -h * (.98 - .10 * std::abs(v)))}), z % 3 ? mix(col, "#2a2410", .5) : mix(col, "#f0e6b4", .5), r.uniform(.16, .38), false, .7); }
            P.line(q, "#2c2412", .42 * r.uniform(.8, 1.25), false, .95);
        }
        k++;
    }
}

constexpr double OVER = 24;                      // without a frame the desert runs on into the bleed
static Path closed_below(const Pts& top, double x0, double x1, double y) { PB p(smooth(top)); p.lineTo(float(x1), float(y)); p.lineTo(float(x0), float(y)); p.close(); return p.detach(); }
void dunes(Pen& P, bool frame) {
    PyRandom r(int64_t(51)); double X0 = frame ? 29 : -OVER, X1 = frame ? 671 : SHEET_W + OVER, YB = frame ? SHEET_H - 29 : SHEET_H + OVER; struct D { double y0, am; Str col; double ph; }; int j = 0;
    for (D d : {D{806, 17, "#ebe0c8", .4}, D{834, 14, "#e6d8b9", 2.2}}) {
        Vec xs = linspace(X0, X1, 28); Pts t; for (double x : xs) t.push_back({x, d.y0 + d.am * std::sin(x / 105 + d.ph) + d.am * .45 * std::sin(x / 47 + d.ph * 2)}); P.dir(j ? -.12 : .12, .2 + .3 * j); P.fill(closed_below(t, X0, X1, YB), d.col); P.line(smooth(t), mix(d.col, "#8a6a3c", .55), .34, false, .8);
        for (int q = 1; q < 5; q++) { int a = r.randrange(0, 20), b = a + r.randrange(6, 14); Pts l; for (int z = a; z < std::min(28, b); z++) l.push_back({t[size_t(z)].x, t[size_t(z)].y + q * 3.4 + q * q * .3}); P.line(smooth(l), mix(d.col, "#8a6a3c", .38), .22, false, .7); } j++;
    }
}
void foot(Pen& P, bool desert, bool frame) {
    PyRandom r(int64_t(52)); if (!desert) {       // no desert: only the small mound the trunk stands on
        Pts a, b; for (double x : linspace(240, 460, 24)) a.push_back({x, 872 - 10 * std::exp(-std::pow((x - 350) / 52, 2)) + 1.2 * std::sin(x / 21)}), b.push_back({x, 872 + 9 * std::exp(-std::pow((x - 350) / 70, 2)) + 1.0 * std::sin(x / 33 + 2)}); Pts c = back(b); c.pop_back(); c.erase(c.begin()); P.dir(.05, .6); P.fill(smooth(join(a, c), true), "#dccba4"); P.line(smooth(a), "#a98a57", .36, false, .8); return;
    }
    double X0 = frame ? 29 : -OVER, X1 = frame ? 671 : SHEET_W + OVER, YB = frame ? SHEET_H - 29 : SHEET_H + OVER; Vec xs = linspace(X0, X1, 34), ys; Pts t; for (double x : xs) ys.push_back(869 + 7 * std::sin(x / 118 + 4.4) + 3 * std::sin(x / 45 + 1) - 9.5 * std::exp(-std::pow((x - 350) / 58, 2))), t.push_back({x, ys.back()});
    P.dir(.06, .62); P.fill(closed_below(t, X0, X1, YB), "#e0cfa9"); P.line(smooth(t), "#a98a57", .36, false, .8); for (int z = 0; z < 26; z++) { double y = r.uniform(880, 966), x = r.uniform(36, 560), L = r.uniform(50, 110); P.line(smooth({{x, y}, {x + L * .4, y - 1.6}, {x + L, y + .8}}), "#b89c68", .24, false, .45); }
    for (int z = 0; z < 30; z++) { double x = r.uniform(322, 386), y = interp(x, xs, ys) + r.uniform(.6, 3.4), a = r.uniform(5, 16), b = r.uniform(.2, 1.2); P.line(smooth({{x, y}, {x + a, y + b}}), "#8a6a3c", .30, false, .45); }
}

/// Plaited palm-leaf band between hand-ruled gold lines.
void border(Pen& P) {
    PyRandom r(int64_t(61)); const double o = 17, w = 9, W = SHEET_W, H = SHEET_H, hw = w / 2; auto rule = [&](double in, double t) { P.line(rect_path(in, in, W - in, H - in), GOLD, t, true); };
    PB bg; bg.addRect(ltrb(o, o, W - o, H - o)); bg.addRect(ltrb(o + w, o + w, W - o - w, H - o - w)); bg.setFillType(SkPathFillType::kEvenOdd); P.dir(0, .5); P.fill(bg.detach(), "#d9c592"); const Str ST = "#dcc78f", GR = "#6a7f55", DK = "#2f4d3c"; const std::vector<Str> seq{ST, ST, GR, DK, GR, ST, ST, "#cdb374"}, tone{"#efe2bd", "#3a3a1c"};
    for (int side = 0; side < 4; side++) {
        double Ln = (side % 2 ? H : W) - 2 * o - 2 * w; int n = int(pyround(Ln / 3.3 / 8)) * 8; double st = Ln / n; auto T = [&](V2 q) { return side == 0 ? q : side == 1 ? V2{W - q.y, q.x} : side == 2 ? V2{W - q.x, H - q.y} : V2{q.y, H - q.x}; }; auto cl = [&](double u) { return clip(u, o + w, o + w + Ln); }; auto j = [&] { return r.uniform(-.12, .12); };
        for (int i = -3; i <= n; i++) for (int half = 0; half < 2; half++) {
            double u0 = o + w + i * st, g = .20, sh = hw * .98, va = half ? o + w - .15 : o + .15, vb = o + hw; V2 a, b, c, d; a = {cl(u0 + g + j()), va}; b = {cl(u0 + st - g + j()), va}; c = {cl(u0 + st - g + sh + j()), vb}; d = {cl(u0 + g + sh + j()), vb}; if (b.x - a.x + c.x - d.x < .8) continue;
            P.dir((half ? -.8 : .8) + (side % 2 ? M_PI / 2 : 0), r.random()); Path q = poly({T(a), T(b), T(c), T(d)}); const Str& base = seq[size_t(((i % 8) + 8) % 8)]; Str t = r.choice(tone); P.fill(q, mix(base, t, r.uniform(0, .16))); P.line(q, "#4a3d20", .17, false, .8); P.line(poly({T((a + b) / 2), T((c + d) / 2)}, false), mix(base, "#fff4d0", .4), .18, false, .5);
        }
    }
    for (double x : {o + w / 2, W - o - w / 2}) for (double y : {o + w / 2, H - o - w / 2}) { P.fill(rect_path(x - w / 2, y - w / 2, x + w / 2, y + w / 2), DEEP); P.fill(poly({{x, y - w * .40}, {x + w * .40, y}, {x, y + w * .40}, {x - w * .40, y}}), GOLD, true); }
    rule(o - 1.3, .9); rule(o + w + 1.3, .9); rule(o + w + 3.6, .28);
}

/// The word above the title, Amiri Bold in a thousand units, with the shadda set by hand one dot above the jeem.
Path mushajjara(double size, double cx, double cy) {
    static const char W[] =
    "M-915 -458Q-926 -461 -932 -453L-963 -407Q-989 -426 -1019 -436Q-1030 -439 -1036 -431L-1084 -359Q-1088 -353 -1087 -349Q-1086 -345 -1081 -342Q-1050 -323 -1031 -312Q-1013 -301 -1008 -297Q-1002 -293 -997 -294Q-993 -295 -990 -299L-957 -"
    "353Q-935 -340 -921 -332Q-908 -323 -904 -319Q-899 -315 -894 -315Q-890 -316 -886 -321L-838 -397Q-833 -407 -841 -415Q-857 -429 -876 -440Q-895 -451 -915 -458ZM-52 -421Q-48 -443 -35 -442Q-20 -440 -19 -424Q-19 -423 -19 -423Q-20 -422 -20"
    " -420Q-22 -378 -36 -347Q-52 -310 -84 -307Q-103 -307 -120 -323Q-125 -315 -132 -309Q-139 -302 -148 -298Q-171 -287 -191 -295Q-241 -316 -204 -414Q-197 -431 -183 -427Q-182 -427 -182 -426Q-181 -426 -180 -426Q-168 -419 -172 -402Q-173 -39"
    "8 -174 -394Q-176 -390 -176 -386Q-180 -360 -165 -358Q-144 -355 -130 -395Q-128 -401 -126 -407Q-124 -412 -123 -419Q-118 -435 -105 -434L-104 -434Q-91 -431 -92 -419L-92 -417Q-93 -414 -94 -410Q-94 -407 -94 -403Q-94 -383 -81 -381L-78 -38"
    "1Q-59 -381 -53 -411Q-52 -414 -52 -416Q-52 -419 -52 -421ZM427 -412Q433 -420 444 -417Q464 -410 483 -399Q501 -388 517 -374Q525 -366 520 -356L472 -280Q469 -276 465 -275Q460 -274 454 -278Q444 -286 382 -323Q377 -326 376 -330Q375 -334 37"
    "8 -339L427 -412ZM497 -300Q503 -309 515 -305Q535 -298 554 -287Q572 -276 588 -262Q596 -254 591 -244L543 -168Q539 -162 534 -162Q530 -162 526 -165Q522 -169 510 -177Q498 -184 480 -195L449 -146Q442 -136 431 -143Q426 -147 408 -159Q389 -1"
    "70 358 -189Q354 -192 353 -196Q352 -200 355 -205L403 -277Q415 -294 469 -258L497 -300ZM-933 -172Q-964 -190 -990 -173Q-999 -168 -1001 -142Q-1043 -85 -1068 4Q-1092 90 -1072 147Q-1052 203 -974 203Q-864 201 -832 64Q-816 -4 -840 -68Q-864"
    " -132 -933 -172ZM1086 15Q1058 -167 984 -169Q940 -169 901 -99Q877 -56 862 -31Q846 -5 841 3Q806 55 752 59Q691 53 660 -30Q656 -42 642 -42Q628 -42 625 -28Q615 22 602 40Q590 56 553 52Q516 48 514 26Q514 18 523 -6Q532 -29 515 -37Q508 -41"
    " 502 -39Q494 -36 488 -23Q441 76 333 37L342 19Q352 -2 345 -12Q342 -16 337 -18Q329 -21 323 -19Q315 -16 310 -3Q290 52 183 59Q177 59 170 61Q65 62 59 36Q57 32 59 27Q74 28 91 29Q108 30 128 32Q150 33 156 16L178 -58Q181 -69 177 -75Q171 -8"
    "3 152 -80Q113 -76 73 -77Q33 -78 -8 -84Q-49 -90 -81 -99Q-113 -108 -137 -119Q-186 -143 -223 -155Q-260 -166 -284 -166Q-388 -166 -415 -58Q-421 -32 -411 -28Q-402 -24 -383 -34Q-327 -63 -186 -16Q-205 -11 -229 -3Q-253 6 -284 19Q-343 44 -4"
    "28 59Q-458 56 -464 48Q-467 43 -472 33Q-478 23 -486 7Q-494 -9 -502 -9Q-510 -8 -517 9L-554 96Q-563 117 -546 134Q-503 177 -505 190Q-510 222 -576 291Q-643 361 -728 382Q-776 394 -834 379Q-850 374 -855 385Q-861 395 -846 404L-820 417Q-80"
    "2 426 -771 440Q-711 466 -649 457Q-588 448 -528 370Q-498 331 -480 283Q-463 235 -459 179L-427 179Q-387 180 -296 135Q-251 112 -210 94Q-170 77 -135 64Q-66 38 16 30Q-16 146 53 171Q104 189 185 179Q185 179 185 179Q205 178 225 170Q245 162"
    " 264 146Q296 178 351 178Q406 178 446 141Q484 188 554 185Q584 183 599 154Q607 138 615 118Q623 99 630 77Q662 178 751 179Q751 179 751 179Q751 179 751 179Q752 179 752 179Q754 179 756 179Q823 173 863 47Q915 99 996 119Q1018 123 1031 107"
    "L1080 43Q1089 32 1086 15ZM1002 -10Q947 -22 912 -56Q943 -81 973 -67Q1003 -53 1002 -10ZM-979 -18Q-918 -16 -881 42Q-911 63 -966 63Q-1014 63 -1024 43Q-1032 28 -1018 3Q-1006 -20 -979 -18ZM-139 189Q-150 186 -156 194L-205 266Q-208 270 -2"
    "07 274Q-207 279 -201 283Q-139 320 -129 328Q-123 332 -118 331Q-114 330 -111 326L-63 250Q-58 240 -66 232Q-82 218 -100 207Q-119 196 -139 189Z";
    PB p; const char* c = W; auto num = [&] { while (*c == ' ') c++; bool neg = *c == '-'; if (neg) c++; double v = 0; while (*c >= '0' && *c <= '9') v = v * 10 + (*c++ - '0'); return float((neg ? -v : v) * size / 1000); };
    while (*c) { char k = *c++; if (k == 'Z') { p.close(); continue; } float a = num() + float(cx), b = num() + float(cy); if (k == 'M') p.moveTo(a, b); else if (k == 'L') p.lineTo(a, b); else { float d = num() + float(cx), e = num() + float(cy); if (k == 'Q') p.quadTo(a, b, d, e); else { float f = num() + float(cx), g = num() + float(cy); p.cubicTo(a, b, d, e, f, g); } } }
    p.setFillType(SkPathFillType::kEvenOdd); return p.detach();
}
}  // namespace ar::nakhla
