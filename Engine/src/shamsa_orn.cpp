#include "shamsa_orn.h"
namespace ar::shamsa {
using S = size_t;
Str flow_colour(double a, double q) { char s[8]; snprintf(s, sizeof s, "#%02x%02x%02x", int(127.5 + 127 * std::cos(2 * a)), int(127.5 + 127 * std::sin(2 * a)), int(20 + 215 * pymod(q, 1))); return s; }
Map2 round_band(double cx, double cy, double r) { return [=](double s, double o) { return V2{cx + (r + o) * std::cos(-s / r), cy + (r + o) * std::sin(-s / r)}; }; }
Map2 straight_band(double x0, double y0, double a) { double ca = std::cos(a), sa = std::sin(a); return [=](double s, double o) { return V2{x0 + s * ca - o * sa, y0 + s * sa + o * ca}; }; }
Pts curve(const Pts& p, int n) { return along(smooth(p), n, false); }
static Pts normals(const Pts& P) { Pts d = gradient(P); for (auto& v : d) { double l = v.len() + 1e-9; v = V2{-v.y / l, v.x / l}; } return d; }

void Hand::put(const Path& p, const Ink& i) {
    double j = r.uniform(-1, 1), id = r.random(); if (mode == Pass::Text) { if (i.txt && !i.gold) c.drawPath(p, i.w > 0 ? stroke(i.col, i.w) : fill(i.col)); return; } if (i.txt && !i.gold) return;
    if (mode == Pass::Foil) { if (i.a < .55) return; Str k = i.gold ? "#ff0000" : "#000000"; c.drawPath(p, i.w > 0 ? stroke(k, i.w) : fill(k)); return; }   // red: gold that never wears, a dark speck beside a letter would read as a dot
    if (mode == Pass::Flow) {
        if (i.a < .55) return; sk_sp<SkShader> sh; Str q = "#808080"; if (i.round) { std::vector<Str> C; for (int n = 0; n <= 48; n++) C.push_back(flow_colour(2 * M_PI * n / 48 + M_PI / 2, id)); sh = sweep(i.cen, C); } else { Mat m = c.getLocalToDeviceAs3x3(); q = flow_colour(i.fl + std::atan2(m.getSkewY(), m.getScaleX()), id); }
        SkPaint pt = i.w > 0 ? stroke(q, i.w, 1, sh) : fill(q, 1, sh); pt.setAntiAlias(false); c.drawPath(p, pt); if (i.dab <= 0) return;
        PyRandom R{int64_t(id * 1e6)}; SkRect b = p.getBounds(); c.save(); c.clipPath(p, SkClipOp::kIntersect, false);   // broad grounds: loose overlapping brush directions instead of a lathe-turned circle
        for (int n = int(double(b.width()) * b.height() / i.dab); n-- > 0;) { double x = R.uniform(b.left(), b.right()), y = R.uniform(b.top(), b.bottom()), a = (i.round ? std::atan2(y - i.cen.y, x - i.cen.x) + M_PI / 2 : i.fl) + R.gauss(0, .42), L = R.uniform(5, 12); SkPaint d = fill(flow_colour(a, id)); d.setAntiAlias(false); c.save(); c.translate(SkScalar(x), SkScalar(y)); c.rotate(SkScalar(deg(a))); c.drawOval(SkRect::MakeLTRB(SkScalar(-L), SkScalar(-L * .42), SkScalar(L), SkScalar(L * .42)), d); c.restore(); }
        c.restore(); return;
    }
    Str col = mix(i.gold ? OCH : i.col, j > 0 ? "#ffffff" : "#0a1226", std::abs(j) * i.jit); c.drawPath(p, i.w > 0 ? stroke(col, i.w, i.a) : fill(col, i.a));
}
/// One leaflet: slim, pointed, drawn with a single loaded stroke.
void Hand::blade(double x, double y, double a, double L, double w, const Str& col, const Str& line, double bend) {
    double ca = std::cos(a), sa = std::sin(a), b = bend * L; auto T = [&](double u, double v) { return SkPoint{SkScalar(x + u * ca - v * sa), SkScalar(y + u * sa + v * ca)}; }; PB q; q.moveTo(T(0, -w * .18)); q.cubicTo(T(L * .22, -w * .62 + b * .1), T(L * .62, -w * .50 + b * .5), T(L, b)); q.cubicTo(T(L * .60, w * .42 + b * .5), T(L * .24, w * .50 + b * .1), T(0, w * .18)); q.close();
    Path p = q.detach(); if (!line.empty()) put(p, pen_line(line, .32)); put(p, dye(col, a, .09));
}
/// A palm frond along p: paired leaflets, long in the lower middle, closing up toward the tip.
void Hand::frond(const Pts& P, int n, double L, double w, const Fan& f) {
    Pts d = gradient(P); int N = int(P.size()); struct B { double x, y, a, l, w; Str col; double bend; }; std::vector<B> V;
    for (int i = 0; i < n; i++) { double t = f.foot + (1 - f.foot) * (i + .5) / n; for (int sg : {-1, 1}) {
        double tt = std::min(.995, std::max(0., t + r.gauss(0, .10 / n) + sg * .12 / n)), j = tt * (N - 1); int a = int(j); double u = j - a; int b = std::min(N - 1, a + 1); V2 q = P[S(a)] * (1 - u) + P[S(b)] * u; double an = std::atan2(d[S(a)].y, d[S(a)].x), op = rad(f.open0 + (f.open1 - f.open0) * std::pow(tt, 1.2)) * (1 + r.gauss(0, .04));
        double prof = std::pow(std::sin(M_PI * std::pow(std::min(1., .16 + .84 * tt), .78)), .62) * (1 - .18 * tt), ll = L * std::max(.24, prof) * (1 + r.gauss(0, .035)); V.push_back({q.x, q.y, an + sg * op, ll, w * (.72 + .28 * prof), f.cols[S(i + (sg > 0)) % f.cols.size()], -sg * .10});
    } }
    for (auto& b : V) blade(b.x, b.y, b.a, b.l, b.w, b.col, f.line, b.bend); blade(P.back().x, P.back().y, std::atan2(d.back().y, d.back().x), L * .42, w * .8, f.cols[0], f.line);
    V2 e = P.back() - P[0]; put(ribbon(P, normals(P), Vec(S(N), 0.), linspace(f.w0, f.w1, N)), dye(f.rib, std::atan2(e.y, e.x)));
}
/// A date palm standing at 0,0 and growing to -y; total height about 46·s.
void Hand::palm(double s, const Str& line, const std::vector<Str>& cols, const Str& rib) {
    auto tw = [&](double t) { return (4.6 - 1.7 * t) * s; }; double h = 24.5 * s; Vec Y = linspace(0, -h, 20), sw, tt = linspace(0, 1, 20); for (double q : linspace(0, 2.6, 20)) sw.push_back(.5 * s * std::sin(q)); Pts o; for (S i = 0; i < 20; i++) o.push_back({sw[i] - tw(tt[i]) / 2, Y[i]}); for (S i = 20; i-- > 0;) o.push_back({sw[i] + tw(tt[i]) / 2, Y[i]});
    Path tr = poly(o); put(tr, pen_line(line, .8 * s)); put(tr, dye(UMBERL, M_PI / 2));
    for (int i = 0; i < 8; i++) { double y = -h * (i + .35) / 8.1, w = tw(i / 8.) / 2, x0 = .5 * s * std::sin(2.6 * i / 8); for (int sg : {-1, 1}) put(poly({{x0, y - 1.0 * s}, {x0 + sg * w * 1.10, y - 2.5 * s}, {x0 + sg * w * 1.02, y - .7 * s}, {x0, y + .75 * s}}), dye(i % 2 ? SANDD : SAND, sg * .7, .06)); }   // the stubs of old fronds, laid like tiles
    V2 t{sw.back(), -h};
    for (int sg : {-1, 1}) {   // hanging date clusters
        Pts q = curve({{t.x, t.y + .6 * s}, {t.x + sg * 3.6 * s, t.y - 1.6 * s}, {t.x + sg * 6.0 * s, t.y + 2.6 * s}, {t.x + sg * 6.3 * s, t.y + 5.6 * s}}, 24); put(ribbon(q, normals(q), Vec(24, 0.), Vec(24, .6 * s)), dye(SANDD));
        for (int j = 0; j < 15; j++) { double rr = 3.1 * s * std::sqrt((j + .5) / 15), a = j * 2.4, z = .62 * s * (1 + r.gauss(0, .08)); circ(t.x + sg * 6.3 * s + rr * .62 * std::cos(a), t.y + 8.6 * s + rr * 1.05 * std::sin(a), z, dye(j % 3 ? DATE : "#c98a3c", 0, .10)); }
    }
    Fan f; f.rib = rib; f.line = line; f.w0 = .75 * s; f.w1 = .28 * s; double A[5][2] = {{118, 15.5}, {92, 17.5}, {64, 19.0}, {37, 20.5}, {12, 21.5}};
    for (auto& q : A) for (int sg : {-1, 1}) { double a = q[0], L = q[1], a0 = rad(a * .62) * sg, e = rad(a) * sg; auto X = [&](double u, double an) { return V2{t.x + u * s * std::sin(an), t.y - u * s * std::cos(an)}; }; V2 z = X(L, e); z.y += (a > 50 ? 1.5 : 0) * s; f.cols = cols; if (a == 64) std::reverse(f.cols.begin(), f.cols.end()); f.open0 = 56; f.open1 = 26; f.foot = .16; frond(curve({t, X(L * .36, a0 * .92), X(L * .72, a0 * 1.16), z}, 40), 11, 5.6 * s, 1.35 * s, f); }
    f.cols = cols; f.open0 = 50; f.open1 = 24; f.foot = .18; frond(curve({t, {t.x + .3 * s, t.y - 11 * s}, {t.x, t.y - 22 * s}}, 30), 11, 5.4 * s, 1.35 * s, f); circ(t.x, t.y + .2 * s, 1.5 * s, dye(UMBERL));
}
/// Flat plait of palm-leaf strips: rows of slanted strips, leaning by turns, with dyed strips that run through as a zigzag.
void Hand::weave(const Map2& xy, double Lg, double w, int rows, double step, bool closed) {
    int n = int(pyround(Lg / step)); if (closed) n -= n % 12; double st = Lg / n, h = w / rows, g = .13; Pts o; for (double s : linspace(0, Lg, 400)) o.push_back(xy(s, -w / 2)); for (double s : linspace(Lg, 0, 400)) o.push_back(xy(s, w / 2)); put(poly(o), dye(UMBER)); const Str third[3] = {SAND, SAND2, mix(SAND, SANDD, .45)};
    for (int j = 0; j < rows; j++) { double o0 = -w / 2 + j * h + g * .6, o1 = -w / 2 + (j + 1) * h - g * .6, sl = h * .92; for (int i = 0; i < n; i++) {
        double s0 = i * st + r.gauss(0, .05), a = j % 2 ? s0 : s0 + sl, b = j % 2 ? s0 + sl : s0; V2 q[4] = {{a + g / 2, o0}, {a + st - g / 2, o0}, {b + st - g / 2, o1}, {b + g / 2, o1}}; Pts Q; for (auto& t : q) { if (!closed) t.x = clip(t.x, 0, Lg); Q.push_back(xy(t.x, t.y)); }
        int m = i % 12; V2 d = Q[3] - Q[0]; put(poly(Q), dye(m < 2 ? GREEN : m == 6 ? UMBERL : third[(i * 7 + j * 3) % 3], std::atan2(d.y, d.x), .10));
    } }
}
/// A row of Najdi triangles standing on the line o = o0.
void Hand::triangles(const Map2& xy, double Lg, double h, double step, const Str& col, double o0, int up, double fl, const Str& inner) {
    int n = int(pyround(Lg / step)); double st = Lg / n; auto j = [&] { return r.gauss(0, .045 * h * .6); };
    for (int i = 0; i < n; i++) {
        double s = (i + .5) * st, hw = st * fl / 2, a = s - hw + j(), b = s + hw + j(), m = s + j(), p = o0 + j() * .3, q = o0 + j() * .3, t = o0 + up * h * (1 + r.gauss(0, .025)); Pts Q{xy(a, p), xy(b, q), xy(m, t)}; V2 d = Q[1] - Q[0]; put(poly(Q), dye(col, std::atan2(d.y, d.x), .07));
        if (!inner.empty()) { V2 o = (Q[0] + Q[1]) / 2 * .62 + Q[2] * .38, mean = (Q[0] + Q[1] + Q[2]) / 3; Pts I; for (auto& v : Q) I.push_back(o + (v - mean) * .42); put(poly(I), dye(inner)); }
    }
}
void Hand::raw(const Path& p, const Str& col, bool gold, double w) { if (mode == Pass::Text) return; Str q = mode == Pass::Foil ? (gold ? "#ffffff" : "#000000") : mode == Pass::Flow ? flow_colour(0, .5) : gold ? OCH : col; c.drawPath(p, stroke(q, w, 1, nullptr, false)); }
void Hand::plait(const Map2& xy, double L, double A, int k, double w, int n_per, double ow) {
    int m = k * n_per; double ph[4] = {0, M_PI / 2, M_PI, 3 * M_PI / 2}; auto off = [&](int j, double q) { return A * std::sin(2 * M_PI * k * q / L + ph[j]); }; auto seg = [&](int j, double a, double b, int n) { Pts P; for (double q : linspace(a, b, n)) P.push_back(xy(q, off(j, q))); return smooth(P); };
    for (int j = 0; j < 4; j++) { Path p = seg(j, 0, L, m); raw(p, DARK, false, w + 2 * ow); raw(p, "", true, w); }
    struct X { double q; int a, b; }; std::vector<X> cr; for (int a = 0; a < 4; a++) for (int b = a + 1; b < 4; b++) { double mid = (ph[a] + ph[b]) / 2; for (int n = -2; n < 2 * k + 3; n++) { double q = (M_PI / 2 - mid + n * M_PI) * L / (2 * M_PI * k); if (q >= -1e-6 && q < L - 1e-6) cr.push_back({q, a, b}); } }
    std::sort(cr.begin(), cr.end(), [](const X& a, const X& b) { return a.q != b.q ? a.q < b.q : a.a != b.a ? a.a < b.a : a.b < b.b; }); double half = L / k * .105;
    for (auto& x : cr) {   // the strand that is moving outward goes over on the outer and the inner third, under in the middle
        double o = off(x.a, x.q), da = std::cos(2 * M_PI * k * x.q / L + ph[x.a]); int out = da > 0 ? x.a : x.b, in = da > 0 ? x.b : x.a, top = std::abs(o) <= 1e-6 ? in : out; raw(seg(top, x.q - half, x.q + half, 9), DARK, false, w + 2 * ow); raw(seg(top, x.q - half * 1.14, x.q + half * 1.14, 9), "", true, w);
    }
}
}  // namespace ar::shamsa
