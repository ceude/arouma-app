// The date palm, part 5: the family's own part of the picture, the lettering, and the class behind make_nakhla.
#include "nakhla_draw.h"
#include "kit.h"
#include "tree_art.h"
#include "nlohmann/json.hpp"
#include <algorithm>
#include <mutex>
namespace ar::nakhla {
namespace {
using json = nlohmann::json; using Cols = std::vector<Str>;
const Str INK = "#22301f", DEEP = "#1d3a2c", PEARL = "#f4eddc", SEPIA = "#3a2415", GROUND = "#dab868", BRONZE = "#8a6124", RIM = "#2b5140", DARK = "#13231a", GOLD = "#b98a3a";
const Cols GREENS{"#2e5642", "#3a5f3c", "#2a5350", "#45623a", "#33594a"};
constexpr int YS = 180;                                       // lowest y of a leaf tip at the top of the crown

double soft(double x, double g) { return std::pow(std::max(0., x), g); }

struct Painting {
    Pen& P; const Grove& G; const Wishes& w; bool late;
    double rach_w(double s, double e) const { return (.55 + 2.75 * soft(1 - s / e, 1.25)) * (1 + .25 * (G.P.SCG - 1) / .3); }
    bool isl(const Person* p) const { return p->late && late; }
    /// How much of a leaf of length L fits between the borders of the crown.
    static double room(V2 b, V2 u, double L, double top) { return std::min({u.x > 0 ? (656 - b.x) / std::max(1e-6, u.x * L) : (b.x - 44) / std::max(1e-6, -u.x * L), u.y < 0 ? (b.y - top) / std::max(1e-6, -u.y * L) : 1., 1.}); }

    void backfronds() {
        PyRandom r(int64_t(9)); const double R = G.rich, pw = 1 + .9 * R; for (auto& f : G.fillers) {
            const Pts& C = f.c; int k0 = f.from, n = int(C.size()), k = std::min(n - 1, 150); while (k > k0 + 10 && !(C[size_t(k)].x > 58 && C[size_t(k)].x < 642 && C[size_t(k)].y > 202 && C[size_t(k)].y < 812)) k--; if (k < k0 + 20) continue;
            Pts d = gradient(C), up, dn; Vec ph; for (V2 v : d) ph.push_back(std::atan2(-v.y, v.x)); double e = k * DS; std::vector<int> J; for (int j = k0; j < k - 1; j += 5) J.push_back(j); J.push_back(k);
            for (int j : J) { V2 nn = V2{-d[size_t(j)].y, d[size_t(j)].x}.unit(); double wd = .5 + (1.0 + 1.6 * R) * std::pow(clip(1 - double(j) / k, 0, 1), 1.2); up.push_back(C[size_t(j)] - nn * wd); dn.push_back(C[size_t(j)] + nn * wd); }
            up.insert(up.end(), dn.rbegin(), dn.rend()); Path q = smooth(up, true); P.dir(-ph[size_t(k0 + (k - k0) / 4)], r.random()); P.fill(q, mix("#b9b585", "#85864a", R)); P.line(q, mix("#a5a077", "#4a4a26", R), .2, false, .8);
            for (double s = std::max(k0 * DS, 96.); s < e;) {
                double t = (s - 90) / (e - 90); size_t j = size_t(s / DS); for (int sg : {1, -1}) {
                    double a = ph[j] + sg * rad(56 - 32 * t + r.uniform(-4, 4)); V2 u{std::cos(a), -std::sin(a)}; double L = (24 + (26 + 12 * R) * std::sin(M_PI * std::min(1., .16 + t * .72))) * r.uniform(.88, 1.08) * (1 - .35 * std::max(0., t - .8) / .2); L *= std::max(.35, room(C[j], u, L, YS)); double tx = C[j].x + u.x * L; if (tx <= 40 || tx >= 660) continue;
                    double wd = r.uniform(2.2, 3.0) * pw; Str c1 = r.choice(Cols{"#d9d3b0", "#aab594"}); double c2 = r.uniform(0, .5); Str c3 = r.choice(Cols{"#6f8f66", "#5f8260", "#7f9a68"}); thin_blade(P, C[j], u, sg, L, wd, mix(mix("#cfcfb2", c1, c2), c3, R * .86), r);
                }
                s += (4.6 + r.uniform(-.5, .5)) * (1 + .35 * R);
            }
            for (int g : {-10, 0, 10}) { double a = ph[size_t(k)] + rad(g); double L = r.uniform(18, 24); thin_blade(P, C[size_t(k)], {std::cos(a), -std::sin(a)}, g > 0 ? 1 : -1, L, 2.5 * pw, mix("#c3c8a6", "#6f8f66", R), r); }
        }
    }
    /// Nameless leaflets: the soft body of every frond, left out on the bare stem before a father.
    void ghost() {
        PyRandom r(int64_t(5)); const double R = G.rich, pw = 1 + .75 * R; for (size_t i = 0; i < G.ends.size(); i++) {
            auto& S = G.P.stems[i]; if (S.fork && S.items.empty() && !G.P.goes_on(int(i))) continue; bool own = !S.items.empty(); double e = G.ends[i], last = own ? G.last[i] : S.rm, den = std::max(10., e - 90); bool inner = G.P.hubs[size_t(S.hub)].stem >= 0;
            for (double s = std::min(inner ? 30. : 60., e * .4); s < e - 1;) {
                double t = std::max(0., (s - 90) / den); int k = int(s / DS); V2 b{S.x[k], S.y[k]}; for (int sg : {1, -1}) {
                    bool nak = false; for (auto& q : G.bare[i]) nak |= q.first < s && s < q.second; if (nak || r.random() < .03) continue;
                    double d = 58 - 34 * t + r.uniform(-4, 4), L = (24 + (26 + 10 * R) * std::sin(M_PI * std::min(1., .16 + t * .72))) * r.uniform(.88, 1.08) * (1 - .35 * std::max(0., t - .8) / .2), a = S.ph[k] + sg * rad(d); V2 u{std::cos(a), -std::sin(a)};
                    double f = clip((s - last - 14) / 22, 0, 1) * (own ? 1 : .30 + .70 * R); f = std::max(f, .42 * R); Str base = mix("#c3c4a3", mix("#6f8761", "#4d7355", R), f * .88), c1 = r.choice(R > 0 ? Cols{"#93a27c", "#5d8260", "#7f9a68"} : Cols{"#d6cfa9", "#93a27c", "#b7bd97"}); double c2 = r.uniform(0, .45); Str col = mix(base, c1, c2 * (1 - f * .4));
                    L *= std::max(.35, room(b, u, L, 179)); V2 tip = b + u * L; if (!(tip.x > 38 && tip.x < 662 && tip.y > 174)) continue; double wd = r.uniform(2.3, 3.3) * pw; thin_blade(P, b, u, sg, L, wd, col, r);
                    if (pw < 1.3) { PB q; q.moveTo(1, 0); q.quadTo(float(L * .5), 0, float(L * .93), 0); P.line(warp(q.detach(), bend(b, u, sg, 2.2, L)), mix(col, "#5d6b48", .5), .16, false, .7); }
                }
                s += (4.3 + r.uniform(-.5, .5)) * (1 + .30 * R);
            }
            int k = std::max(1, int(e / DS) - 1); V2 b{S.x[k], S.y[k]}; for (int g : {-9, 2, 12}) { double a = S.ph[k] + rad(g), L = r.uniform(19, 25); V2 u{std::cos(a), -std::sin(a)}; double fit_ = room(b, u, L, 176); if (fit_ < .3) { r.random(); continue; } thin_blade(P, b, u, g > 0 ? 1 : -1, L * fit_, 2.5 * pw, "#7d9069", r); }
        }
    }
    /// The stout leaf base that carries each son of the founder out of the crown.
    void petioles() {
        PyRandom r(int64_t(8)); for (auto& h : G.P.hubs) {
            if (!h.p || h.stem >= 0) continue; V2 H{HX, HY}, o{h.x, h.y}, v = o - H; double L = v.len(); v = v / L; V2 n = v.perp(), a = H + v * 6; const double w[4] = {15, 13.2, 11, 10.4}; Path q = smooth({a + n * w[0], a + v * L * .35 + n * w[1], o - v * 8 + n * w[2], o + n * w[3], o - n * w[3], o - v * 8 - n * w[2], a + v * L * .35 - n * w[1], a - n * w[0]}, true);
            P.dir(v.ang(), r.random()); P.fill(q, "#87894a"); for (int z = 0; z < 13; z++) { double t = (z + .5) / 13 * 2 - 1; P.line(smooth({a + n * w[0] * t * .95, a + v * L * .4 + n * w[1] * t * .95, o + n * w[3] * t * .95}), z % 3 ? mix("#87894a", "#2a2410", .5) : mix("#87894a", "#f0e6b4", .5), r.uniform(.18, .4), false, .7); } P.line(q, "#2c2412", .42, false, .95);
        }
    }
    void rachis() {
        PyRandom r(int64_t(6)); std::vector<int> O; for (size_t i = 0; i < G.ends.size(); i++) O.push_back(int(i)); auto flat = [&](int i) { return std::abs(std::cos(G.P.stems[size_t(i)].ph[20])); }; std::stable_sort(O.begin(), O.end(), [&](int a, int b) { bool ia = G.P.hubs[size_t(G.P.stems[size_t(a)].hub)].stem >= 0, ib = G.P.hubs[size_t(G.P.stems[size_t(b)].hub)].stem >= 0; return ia != ib ? ia > ib : flat(a) > flat(b); });
        for (int i : O) {
            auto& S = G.P.stems[size_t(i)]; double e = G.ends[size_t(i)], thin = G.P.hubs[size_t(S.hub)].stem >= 0 ? .82 : 1; int k = std::min(M, int(e / DS) + 1); Pts C; for (int z = 0; z < k; z++) C.push_back({S.x[z], S.y[z]}); if (k < 4) continue; Pts d = gradient(C); std::vector<int> J; for (int z = 0; z < k - 1; z += 5) J.push_back(z); J.push_back(k - 1);
            auto side = [&](double f) { Pts q; for (int z : J) { double s = z * DS, wd = rach_w(s, S.fork && S.items.empty() && !G.P.goes_on(i) ? e * 2.2 : e) * thin * (1 + .04 * std::sin(s * .13 + i)); q.push_back(C[size_t(z)] + d[size_t(z)].unit().perp() * wd * f); } return q; }; auto both = [](Pts a, const Pts& b) { a.insert(a.end(), b.rbegin(), b.rend()); return smooth(a, true); };
            P.dir(-S.ph[30], r.random()); Path q = both(side(-1), side(1)); P.fill(q, "#8f8a4c"); P.fill(both(side(.15), side(1)), "#6f6d38"); P.line(smooth(side(-.45)), "#c4bb7c", .35, false, .8); P.line(q, "#4a4a26", .26, false, .9);
        }
    }
    void blade(const Blade& b, const Str& col, bool gold, PyRandom& r) {
        const double L = b.L; double a = std::atan2(b.u.y, b.u.x); P.dir(a, b.seed); P.fill(b.path, col); V2 up = b.map({L / 2, -3}) - b.map({L / 2, 3}); const Pts& sd = up.dot({-.55, -.62}) > 0 ? b.dn : b.up;
        Pts sh{{0, 0}}; sh.insert(sh.end(), sd.begin() + 1, sd.end() - 1); sh.push_back({L, 0}); sh.push_back({L * .5, 0}); Path w1 = warp(smooth(sh, true), b.map); if (auto c = op(w1, b.path, kIntersect_SkPathOp)) w1 = *c; P.dir(a, pymod(b.seed + .31, 1)); P.fill(w1, gold ? mix(col, "#7a5420", .20) : mix(col, "#0b1a12", .27));
        for (int g : {-1, 1}) for (int j = 1; j < 4; j++) { double y = g * b.W / 2 * (j / 4.2) * r.uniform(.92, 1.06), x0 = L * (.10 + .05 * j), x1 = L * (.93 - .10 * j); PB q; q.moveTo(float(x0), float(y * .55)); q.cubicTo(float(L * .3), float(y), float(L * .6), float(y), float(x1), float(y * .55)); double t = gold ? .16 : r.uniform(.12, .20); P.line(warp(q.detach(), b.map), gold ? mix(col, "#6d4a1c", .45) : mix(col, "#dcd9a6", j % 2 ? .42 : .25), t, false, gold ? .45 : .55); }
        if (!gold) {                                                    // the midrib keeps off the name
            Pts seg; auto flush = [&] { if (seg.size() > 2) P.line(smooth(seg), mix(col, "#dcd9a6", .55), .26, false, .9); seg.clear(); };
            for (double z : linspace(0, 1, 40)) { V2 p = b.map({z * L, 0}); bool ok = true; for (auto& c : b.ink) { if (!ok) break; for (size_t k = 0; k < c.size(); k++) if (seg_dist(p, c[k], c[(k + 1) % c.size()]) <= 1) { ok = false; break; } } if (ok) seg.push_back(p); else flush(); } flush();
        }
        P.line(b.path, gold ? "#5b3b16" : mix(col, "#07110b", .72), gold ? .34 : .30);
    }
    void named() {
        PyRandom r(int64_t(7)); std::vector<const Blade*> O; for (auto& b : G.blades) O.push_back(&b); std::stable_sort(O.begin(), O.end(), [](auto* a, auto* b) { return a->s < b->s; });
        for (auto* b : O) {
            Str col; if (isl(b->p)) col = mix("#d3ab58", "#c79c4a", r.random()); else { Str g = r.choice(Cols{"#5b743f", "#2b5344", "#53704f"}); double t = r.uniform(.05, .42); col = mix(mix(GREENS[size_t(G.P.stems[size_t(b->stem)].son) % GREENS.size()], g, t), mix("#1d4033", "#6f8453", r.random()), .14); }
            blade(*b, col, isl(b->p), r); P.text(b->text, isl(b->p) ? "#241a0c" : "#fffaea");
        }
    }
    void sample(double x, double y, int sg) {
        PyRandom r(int64_t(3)); Blade b; b.L = 16; b.W = 6.4; b.u = {double(sg), 0}; b.seed = .4; b.map = bend({x - sg * b.L / 2, y}, b.u, 1, .8, b.L); for (size_t k = 0; k < XS.size(); k++) b.up.push_back({XS[k] * b.L, -RS[k] * b.W / 2 * (1 + r.uniform(-.03, .03))}); for (size_t k = 0; k < XS.size(); k++) b.dn.push_back({XS[k] * b.L, RS[k] * b.W / 2 * (1 + r.uniform(-.03, .03))});
        Pts p = b.up; for (size_t k = b.dn.size() - 1; k-- > 1;) p.push_back(b.dn[k]); b.path = warp(smooth(p, true), b.map); blade(b, "#cfa653", true, r);
    }
    /// Ivory with a green edge for the living, gold ground for those who passed away.
    void cart(const Plaque& m, PyRandom& r) {
        bool l = isl(m.p); Str ln = l ? SEPIA : DARK; double rim = G.rim(m.rank), band = G.band(m.rank); P.dir(0, r.random()); P.fill(plate(m, .35), ln); P.fill(plate(m, 0), l ? BRONZE : RIM); P.fill(plate(m, -rim - .05), ln);
        if (band > 0) { P.dir(0, r.random()); P.fill(plate(m, -rim - .35), l ? DEEP : "#b9b27a"); P.fill(plate(m, -rim - .35 - band), ln); rim += band + .3; } double a = r.uniform(-.2, .2); P.dir(a, r.random()); P.fill(plate(m, -rim - .35), l ? GROUND : PEARL); P.text(m.text, l ? "#231a0c" : INK); P.text(m.sub, l ? "#231a0c" : INK);
    }

    // ---- lettering
    /// Letters at size 1. A long Latin line is written word by word, which is many times faster; a number stays with its neighbour, alone it would run from right to left.
    static Shaped written(const Str& t, const Str& f) {
        if (!has_latin(t) || has_arabic(t)) return shape(t, f); if (t.size() < 34) return pen(t, f); Shaped z = shape(t, f, {}, {}, false); PB q; size_t i = 0;
        while (i < t.size()) { size_t j = std::min(t.find(' ', i), t.size()); while (j < t.size()) { size_t k = std::min(t.find(' ', j + 1), t.size()); if (has_latin(t.substr(i, j - i)) && has_latin(t.substr(j, k - j))) break; j = k; } if (j > i) q.addPath(moved(pen(t.substr(i, j - i), f).path, i ? shape(t.substr(0, i), f, {}, {}, false).advance : 0, 0)); i = j + 1; }
        z.path = q.detach(); z.box = tight(z.path); return z;
    }
    static double wide(const Str& t, const Str& f) { return written(t, f).box.width(); }
    static Path row(const Str& t, const Str& f, double size, double x, double y) { Shaped z = written(t, f); Mat m = Mat::Translate(SkScalar(x), SkScalar(y)); m.preScale(SkScalar(size), SkScalar(size)); m.preTranslate(-z.box.centerX(), -z.box.centerY()); return xform(z.path, m); }
    static Str trim(Str s) { while (!s.empty() && (s.back() == ' ' || s.back() == '\n' || s.back() == '\r')) s.pop_back(); size_t i = 0; while (i < s.size() && (s[i] == ' ' || s[i] == '\n')) i++; return s.substr(i); }
    /// One row if it is not wider than `max` (a little smaller is allowed), else two rows of about the same width, at the end of a sentence if there is one.
    static Cols rows(const Str& t0, const Str& f, double size, double max, double shrink = .92) {
        Str t = trim(t0); if (t.empty()) return {}; if (size_t n = t.find('\n'); n != Str::npos) { Cols o{trim(t.substr(0, n))}; for (auto& s : rows(t.substr(n + 1), f, size, 1e9)) o.push_back(s); return o; }
        double all = wide(t, f); if (all * size * shrink <= max) return {t}; if (size_t n = t.find(" * "); n != Str::npos) return {trim(t.substr(0, n)), trim(t.substr(n + 3))}; double best = 1e300; size_t cut = 0; for (size_t i = 1; i + 1 < t.size(); i++) if (t[i] == ' ') { bool stop = t[i - 1] == '.' || (i > 1 && t.compare(i - 2, 2, "؛") == 0); double a = double(i) / double(t.size()), c = std::max(a, 1 - a) - (stop && a > .3 && a < .75 ? .5 : 0); if (c < best) best = c, cut = i; } if (!cut) return {t};
        return {trim(t.substr(0, cut)), trim(t.substr(cut))};
    }
    static double fit(const Cols& L, const Str& f, double size, double max) { double k = 1e-6; for (auto& s : L) k = std::max(k, wide(s, f)); return std::min(size, max / k); }
    Str face_of(const Str& t, bool strong) const { static const char* Q[] = {"ۖ", "ۗ", "ۘ", "ۙ", "ۚ", "ۛ", "ۜ", "۞", "۟", "۠", "ۡ", "ۢ", "ۣ", "ۤ", "ۥ", "ۦ", "ۧ", "ۨ", "۩", "۪", "۫", "۬", "ۭ", "۝", "ٱ"}; if (has_arabic(t)) { for (auto q : Q) if (t.find(q) != Str::npos) return kit::face(t, "AmiriQuran-Regular.ttf"); return kit::face(t, strong ? "Amiri-Bold.ttf" : "Amiri-Regular.ttf"); } return kit::face(t, G.P.FA); }

    void head() {
        Str v = trim(w.verse), src = trim(w.verse_source); bool verse = w.on("verse") && !(v + src).empty(); double dy = verse ? 0 : 9;          // without a verse title and word move down into the free space
        if (w.on("word")) {
            if (!w.latin()) P.text(mushajjara(14.5, 350, 44 + dy * .6), "#7a5a24"); else { bool tr = false; for (auto& t : {w.title, w.count, w.late_line, w.guide_line}) for (auto c : {"ı", "ş", "ğ", "İ", "Ş", "Ğ"}) tr |= t.find(c) != Str::npos; P.text(row(tr ? "Soyağacı" : "Family tree", G.P.FN, 15, 350, 46 + dy * .6), "#7a5a24"); }
        }
        if (!w.title.empty()) P.text(tree::brush_title(w.title, 350, (has_arabic(w.title) ? 95 : 96) + dy, {58, 430, 74, 1.15}, 1.0, 43.2), DEEP);
        if (!verse) return; Cols half; for (Str s : {Str("\n"), Str(" / ")}) if (half.empty()) if (size_t n = v.find(s); n != Str::npos && n > 0) half = {trim(v.substr(0, n)), trim(v.substr(n + s.size()))}; const Str f = face_of(v, true); double y = 149, low = 0; auto say = [&](const Str& t, double size, double x, double yy) { Path p = row(t, f, size, x, yy); low = std::max(low, double(tight(p).bottom())); P.text(p, INK); };
        if (half.size() == 2 && !half[1].empty()) {       // two halves of a line of poetry stand side by side, uneven or long ones below each other
            double a = wide(half[0], f), b = wide(half[1], f), size = std::min(12.4, 545 / (a + b + 1e-9)), sx = has_arabic(v) ? 1 : -1;
            if (size >= 9 && std::max(a, b) < 1.6 * std::min(a, b)) { double c = std::max(90., std::max(a, b) * size / 2 + 16); say(half[0], size, 350 + sx * c, y); say(half[1], size, 350 - sx * c, y); P.fill(poly({{350, 145.8}, {352.9, 149}, {350, 152.2}, {347.1, 149}}), GOLD, true); low = 0; }
            else { size = fit(half, f, 11.4, 520); say(half[0], size, 350, 142.4); say(half[1], size, 350, 157.4); }
        } else if (!v.empty()) {
            Str one = v; for (auto& c : one) if (c == '\n') c = ' '; Cols L = rows(one, f, 12.4, 500, .84); if (L.size() == 1) say(L[0], fit(L, f, 12.4, 500), 350, y - 1.5); else { double size = fit(L, f, 11.4, 520); say(L[0], size, 350, 142); say(L[1], size, 350, 157); }
        }
        if (!src.empty()) { Str g = face_of(src, false); Path p = row(src, g, fit({src}, g, 8.8, 420), 350, 161.5); double over = low + 3.4 - tight(p).top(); P.text(over > 0 ? moved(p, 0, over) : p, "#7a5a24"); }
    }
    /// Dua, count line, reading guide and the line about the gold ground, evenly set; what is empty or switched off closes up.
    void feet() {
        struct R { Str t, font, kind; double size, y; }; std::vector<R> L; const Str FA = G.P.FA, AB = kit::phrase_face(w.dua); Cols guide = w.on("guide") && G.guided() ? rows(w.guide_line, face_of(w.guide_line, false), 9.6, 470, .97) : Cols(); if (guide.size() > 2) guide.resize(2);
        Cols dua = w.on("dua") ? rows(w.dua, AB, 16.5, 520, .86) : Cols(); double y = guide.empty() ? 909 : guide.size() == 1 ? 903 : 896; const double c0 = guide.empty() ? 929.75 : guide.size() == 1 ? 930.1 : 927.5;
        if (dua.size() == 1) L.push_back({dua[0], AB, "dua", fit(dua, AB, 16.5, 560), y}); else if (dua.size() == 2) { double s = fit(dua, AB, 12.8, 540); L.push_back({dua[0], AB, "dua", s, y - 12}); L.push_back({dua[1], AB, "dua", s, y + 5}); }
        if (w.on("count") && !trim(w.count).empty()) { Str t = trim(w.count), f = face_of(t, false); L.push_back({t, f, "count", fit({t}, f, 10.6, 590), guide.empty() ? 932. : guide.size() == 1 ? 924.5 : 917.5}); }
        if (guide.size() == 1) { Str f = face_of(guide[0], false); L.push_back({guide[0], f, "guide", fit(guide, f, 9.6, 590), 940.8}); } else for (size_t i = 0; i < guide.size(); i++) { Str f = face_of(guide[i], false); L.push_back({guide[i], f, "guide", fit(guide, f, 8.5, 590), i ? 944.4 : 933.}); }
        if (late && !trim(w.late_line).empty()) { Str t = trim(w.late_line), f = face_of(t, false); L.push_back({t, f, "late", fit({t}, f, 9.6, 520), guide.empty() ? 950.5 : guide.size() == 1 ? 957.2 : 959.}); } if (L.empty()) return;
        // the gaps of the full foot, without the rows that are missing
        Vec Y; for (size_t i = 0; i < L.size(); i++) { if (!i) { Y.push_back(0); continue; } const Str &a = L[i - 1].kind, &b = L[i].kind; double g = L[i].y - L[i - 1].y; if (a == "dua" && b != "dua" && b != "count") g = dua.size() == 2 ? 18 : 21.5; else if (a == "count" && b == "late" && !guide.empty()) g = 18.5; Y.push_back(Y.back() + g); } const double shift = c0;
        bool full = dua.size() == 1 && w.on("count") && !trim(w.count).empty() && late && !trim(w.late_line).empty(); for (size_t i = 0; i < L.size(); i++) if (!full) L[i].y = shift - Y.back() / 2 + Y[i];
        for (auto& l : L) {
            Path t = row(l.t, l.font, l.size, 350, l.y); double hw = tight(t).width() / 2; P.text(t, l.kind == "dua" ? INK : Str("#4d3a1a"));
            if (l.kind == "count" && hw < 240) { double e = std::min(82., 310 - hw); for (int s : {-1, 1}) P.line(smooth({{350 + s * (hw + 12), l.y - .5}, {350 + s * (hw + 12 + (e - 12) * .457), l.y - .2}, {350 + s * (hw + e), l.y - .5}}), "#7a5a24", .32); }
            if (l.kind == "late" && hw < 280) for (int s : {-1, 1}) sample(350 + s * (hw + 14), l.y, s);
        }
    }
    void all() {
        PyRandom r(int64_t(71)); bool frame = w.on("frame"), desert = w.on("dunes"); if (desert) dunes(P, frame); backfronds(); ghost(); if (w.on("dates")) dates(P); petioles(); rachis(); boots(P); trunk(P); foot(P, desert, frame); named(); for (auto& m : G.plaques) cart(m, r); head(); feet(); if (frame) border(P);
    }
};

/// Counts up when plates, leaflets or the order of fronds change their size or meaning: a placement kept by an earlier version is then made anew.
constexpr int PLAN = 3;

class Palm : public Artwork {
public:
    Palm(Family&& f, const Wishes& w) : F(std::move(f)), W(w) { P.build(F, W.latin()); }
    void solve(const Progress& cb) override { Plan q; q.build(F, W.latin()); q.fw = founder_plaque(*F.root(), W.founder, W.founder_note, F.size(), q.FN); rep = settle(q, W.seed, cb, [this](const Plan& p) { int n = 0; for (auto& [k, v] : Grove(p, int(F.size()), W.founder, W.founder_note).faults(F, true)) n += v; return n; }); std::lock_guard<std::mutex> g(mx); P = std::move(q); ready(); }
    json layout_json() const override {
        if (!placed) throw std::runtime_error("the family has not been placed yet"); json S = json::array(), H = json::array(); auto r = [](double v) { return std::round(v * 1e6) / 1e6; };
        for (auto& h : P.hubs) H.push_back({r(h.m), r(h.rad)}); for (auto& s : P.stems) { json I = json::array(); for (auto& t : s.items) I.push_back({t.p->id, r(t.s), t.sd, r(t.dl), r(t.th)}); S.push_back({{"head", s.head ? s.head->id : -1}, {"th", r(s.th)}, {"bend", r(s.D)}, {"plate", r(s.rm)}, {"items", I}}); }
        return {{"art", "nakhla"}, {"plan", PLAN}, {"people", F.size()}, {"scale", r(P.SC)}, {"hubs", H}, {"stems", S}};
    }
    void load_layout(const json& j) override {
        const char* no = "layout belongs to another family"; if (j.value("art", "") != "nakhla") throw std::runtime_error("layout belongs to another artwork"); if (j.value("plan", 1) != PLAN) throw std::runtime_error("layout belongs to an earlier way of placing"); Plan q; q.build(F, W.latin()); q.fw = founder_plaque(*F.root(), W.founder, W.founder_note, F.size(), q.FN); auto& S = j.at("stems"); auto& H = j.at("hubs"); if (j.at("people").get<size_t>() != F.size() || S.size() != q.stems.size() || H.size() != q.hubs.size()) throw std::runtime_error(no); q.size(j.at("scale").get<double>());
        for (size_t i = 0; i < H.size(); i++) { q.hubs[i].m = H[i][0].get<double>(); q.hubs[i].rad = H[i][1].get<double>(); }
        for (size_t i = 0; i < S.size(); i++) { auto& s = q.stems[i]; auto& a = S[i]; auto& I = a.at("items"); if (a.at("head").get<int>() != (s.head ? s.head->id : -1) || I.size() != s.items.size()) throw std::runtime_error(no); s.th = a.at("th").get<double>(); s.D = a.at("bend").get<double>(); s.rm = clip(a.at("plate").get<double>(), 0, (M - 2) * DS); for (size_t k = 0; k < I.size(); k++) { auto& t = s.items[k]; if (I[k][0].get<int>() != t.p->id) throw std::runtime_error(no); t.s = I[k][1].get<double>(); t.sd = I[k][2].get<int>(); t.dl = I[k][3].get<double>(); t.th = I[k][4].get<double>(); } }
        q.curves(); std::lock_guard<std::mutex> g(mx); P = std::move(q); ready();
    }
    Sheet sheet() override {
        std::shared_ptr<Pen> pen; { std::lock_guard<std::mutex> g(mx); need(); if (!pic) { pic = std::make_shared<Pen>(); Painting{*pic, *grove, W, W.on("late")}.all(); } pen = pic; }
        Sheet s; s.W = SHEET_W; s.H = SHEET_H; s.paper = paper("pearl"); auto pass = [pen](Pen::Pass m) { return [pen, m](Canvas& c) { pen->play(c, m); }; }; s.color = pass(Pen::Color); s.foil = pass(Pen::Foil); s.flow = pass(Pen::Flow); s.text = pass(Pen::Text); return s;
    }
    std::vector<NameBox> names() const override {
        need(); std::vector<NameBox> v; for (auto& b : grove->blades) { V2 c = b.map({b.L / 2, 0}); double a = std::atan2(b.u.y, b.u.x); if (std::cos(a) < 0) a = std::remainder(a + M_PI, 2 * M_PI); v.push_back({b.p->id, c.x, c.y, b.L, b.W, a}); } for (auto& m : grove->plaques) v.push_back({m.p->id, m.x, m.y, 2 * m.w, 2 * m.h, 0}); return v;
    }
    std::map<std::string, int> faults() const override { need(); return grove->faults(F, W.on("late")); }
private:
    Family F; Wishes W; Plan P; Report rep; std::unique_ptr<Grove> grove; std::shared_ptr<Pen> pic; bool placed = false; std::mutex mx;
    void need() const { if (!placed) throw std::runtime_error("the family has not been placed yet"); }
    void ready() { pic.reset(); grove = std::make_unique<Grove>(P, int(F.size()), W.founder, W.founder_note); placed = true; }
};
}  // namespace
}  // namespace ar::nakhla
namespace ar { std::unique_ptr<Artwork> make_nakhla(Family&& f, const Wishes& w) { return std::make_unique<nakhla::Palm>(std::move(f), w); } }
