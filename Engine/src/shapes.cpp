#include "shapes.h"
namespace ar {
Leaf3 leaf_shape(double L, double W, double sh) {
    double a = L / 2; V2 u[7] = {{-a, 0}, {-a * .70, -W * .20}, {-a * .44, -W * .50}, {-a * .02 + sh * L, -W * .50}, {a * .44, -W * .50}, {a * .72, -W * .17}, {a, 0}}; auto m = [](V2 p, double s) { return SkPoint{SkScalar(p.x), SkScalar(s * p.y)}; };
    auto half = [&](double s) { PB p; p.moveTo(SkScalar(-a), 0); p.cubicTo(m(u[1], s), m(u[2], s), m(u[3], s)); p.cubicTo(m(u[4], s), m(u[5], s), {SkScalar(a), 0}); p.close(); return p.detach(); };
    PB w; w.moveTo(SkScalar(-a), 0); w.cubicTo(m(u[1], 1), m(u[2], 1), m(u[3], 1)); w.cubicTo(m(u[4], 1), m(u[5], 1), {SkScalar(a), 0}); w.cubicTo(m(u[5], -1), m(u[4], -1), m(u[3], -1)); w.cubicTo(m(u[2], -1), m(u[1], -1), {SkScalar(-a), 0}); w.close(); return {half(1), half(-1), w.detach()};
}
double half_width(double x, double L, double W) { double t = clip((x + L / 2) / L, 0, 1); return W / 2 * std::pow(std::sin(M_PI * std::pow(t, .86)), .92); }
Path toranj(double w, double h) {
    PB p; auto c = [&](double a, double b, double d, double e, double f, double g) { p.cubicTo(SkScalar(a), SkScalar(b), SkScalar(d), SkScalar(e), SkScalar(f), SkScalar(g)); }; bool wide = w > h * 1.3; p.moveTo(SkScalar(-w), 0);
    c(-w + h * .20, -h * .10, -w + h * .24, -h * .42, -w + h * .52, -h * .60); c(-w + h * .62, -h * .96, -w + h, -h, wide ? -w + h * 1.18 : -h * .12, -h); p.lineTo(SkScalar(wide ? w - h * 1.18 : h * .12), SkScalar(-h));
    if (wide) c(w - h, -h, w - h * .62, -h * .96, w - h * .52, -h * .60); else c(h * .5, -h, w - h * .62, -h * .96, w - h * .52, -h * .60);
    c(w - h * .24, -h * .42, w - h * .20, -h * .10, w, 0); p.close(); Path a = p.detach(), b = xform(a, Mat::Scale(1, -1)); auto r = op(a, b, kUnion_SkPathOp); return r ? *r : a;
}
Path ribbon(const Pts& C, const Pts& N, const Vec& o, const Vec& w) { size_t n = C.size(); PB p; for (size_t i = 0; i < n; i++) { V2 q = C[i] + N[i] * (o[i] - w[i] / 2); i ? p.lineTo(sp(q)) : p.moveTo(sp(q)); } for (size_t i = n; i-- > 0;) p.lineTo(sp(C[i] + N[i] * (o[i] + w[i] / 2))); p.close(); return p.detach(); }
Fonts fonts(bool la) { return la ? Fonts{"Fondamento-Italic.ttf", "Fondamento-Regular.ttf", "Fondamento-Regular.ttf", "Amiri-Bold.ttf"} : Fonts{"Amiri-Bold.ttf", "Amiri-Regular.ttf", "Amiri-Bold.ttf", "Amiri-Bold.ttf"}; }
}  // namespace ar
