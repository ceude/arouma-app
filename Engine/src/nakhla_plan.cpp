// The date palm, part 1: sizes of leaflets and plaques, and which man gets which frond.
#include "nakhla.h"
#include "kit.h"
#include "shapes.h"
#include <algorithm>
#include <array>
#include <map>
namespace ar::nakhla {
const Vec XS{0, .07, .17, .28, .40, .52, .64, .76, .87, .95, 1.}, RS{.10, .40, .76, .96, 1., 1., .96, .80, .52, .24, 0.};

Path toranj(double w, double h) {
    double e = h * .62, f = w - e; PB p; auto c = [&](double a, double b, double d, double g, double x, double y) { p.cubicTo(SkScalar(a), SkScalar(b), SkScalar(d), SkScalar(g), SkScalar(x), SkScalar(y)); };
    p.moveTo(SkScalar(-w), 0); c(-w + e * .34, -h * .05, -w + e * .36, -h * .30, -w + e * .44, -h * .48); c(-w + e * .62, -h * .86, -f + e * .02, -h, -f + e * .55, -h); p.lineTo(SkScalar(f - e * .55), SkScalar(-h));
    c(f - e * .02, -h, w - e * .62, -h * .86, w - e * .44, -h * .48); c(w - e * .36, -h * .30, w - e * .34, -h * .05, w, 0); c(w - e * .34, h * .05, w - e * .36, h * .30, w - e * .44, h * .48); c(w - e * .62, h * .86, f - e * .02, h, f - e * .55, h);
    p.lineTo(SkScalar(-f + e * .55), SkScalar(h)); c(-f + e * .02, h, -w + e * .62, h * .86, -w + e * .44, h * .48); c(-w + e * .36, h * .30, -w + e * .34, h * .05, -w, 0); p.close(); return p.detach();
}

/// The highest and lowest points of a name in narrow columns: all that counts for its distance to the edge of a leaflet. Letters with few points are left alone.
Pts skyline(const Pts& p) {
    if (p.size() < 260) return p; double a = 1e9, b = -1e9; for (auto v : p) a = std::min(a, v.x), b = std::max(b, v.x); const int n = 72; std::vector<int> lo(n, -1), hi(n, -1); Pts o; int ia = 0, ib = 0;
    for (int i = 0; i < int(p.size()); i++) { V2 v = p[size_t(i)]; if (v.x < p[size_t(ia)].x) ia = i; if (v.x > p[size_t(ib)].x) ib = i; size_t k = size_t(std::min(n - 1, int((v.x - a) / (b - a + 1e-9) * n))); if (lo[k] < 0 || v.y < p[size_t(lo[k])].y) lo[k] = i; if (hi[k] < 0 || v.y > p[size_t(hi[k])].y) hi[k] = i; }
    o = {p[size_t(ia)], p[size_t(ib)]}; for (int k = 0; k < n; k++) { if (lo[size_t(k)] >= 0) o.push_back(p[size_t(lo[size_t(k)])]); if (hi[size_t(k)] >= 0 && hi[size_t(k)] != lo[size_t(k)]) o.push_back(p[size_t(hi[size_t(k)])]); } return o;
}
/// The blank that cuts a name into two rows of nearly the same width, 0 if there is none.
static size_t middle_blank(const std::string& t, const std::string& f) {
    double best = 1e9; size_t cut = 0; for (size_t i = 1; i + 1 < t.size(); i++) if (t[i] == ' ') { double w = std::max(ink(t.substr(0, i), f).width(), ink(t.substr(i + 1), f).width()); if (w < best) best = w, cut = i; } return cut;
}
/// Rows of letters at size 1 or smaller, one below the other.
static Path below(const Path& a, const Path& b, double air) { double ha = tight(a).height(), hb = tight(b).height(), top = -(ha + air + hb) / 2; PB q; q.addPath(place(a, 0, top + ha / 2, 1)); q.addPath(place(b, 0, top + ha + air + hb / 2, 1)); return q.detach(); }
/// Height of the letters without strokes of a small line, for a name of size 1, when the name will be written `em` high: 2.7 mm on paper, but never larger than three quarters of the name.
static double small_size(const std::string& note, const std::string& g, double em, double& body) { body = std::max(.2, double(has_arabic(note) ? ink("سد", g).height() : ink("x", g).height())); return clip(2.7 / (body * em), .5, .74); }
double small_line(const std::string& note, const std::string& font, double em) { double body; const double k = small_size(note, kit::face(note, font), em, body); return k * body; }
Path lettering(const std::string& name, const std::string& note, const std::string& font, double em, bool two) {
    const std::string f = kit::face(name, font); TextOpt o; o.size = 1; Path t = text_path(name, f, o); if (size_t cut = two ? middle_blank(name, f) : 0) t = below(text_path(name.substr(0, cut), f, o), text_path(name.substr(cut + 1), f, o), .12);
    if (note.empty()) return t; const std::string g = kit::face(note, font); double body;
    o.size = small_size(note, g, em, body); Path n = text_path(note, g, o); if (double most = std::max(3.5, tight(t).width() * 1.2); tight(n).width() > most) { if (size_t cut = middle_blank(note, g)) n = below(text_path(note.substr(0, cut), g, o), text_path(note.substr(cut + 1), g, o), .09); } return below(t, n, .22);
}
// Leaflet sized to its name: every stroke and dot stays 1.15 mm inside the edge. A long name gets a longer leaflet first, then a slightly wider one, and only then smaller letters.
Fit fit_leaf(const Path& words, bool la, bool tall) {
    const double EM = 8.2, mg = 1.15; Pts P1 = skyline(control_points(words)); double x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9; for (auto p : P1) x0 = std::min(x0, p.x), x1 = std::max(x1, p.x), y0 = std::min(y0, p.y), y1 = std::max(y1, p.y); const double q = tall ? 2 : 1;      // two rows have many more shapes to try: coarser steps
    auto tryfit = [&](double emin, double lmax, double wmax, Fit& out) {
        double best = 1e300; bool found = false; const int n = 161; double rr[n], r[n];
        for (double em : arange(EM, emin - .01, -.1 * q)) {
            double w = (x1 - x0) * em;
            for (double W : arange(11.2, wmax + .01, .2 * q)) if ((y1 - y0) * em + 2 * mg <= W) for (double L : arange(std::max({32.5, w + 2 * mg + 3, tall ? 2.6 * W : 0.}), lmax + .01, .75 * q)) {
                double c = L * W + (EM - em) * 190 + (W - 11.2) * 34 + std::max(0., L - 44) * 9; if (found && c >= best) continue;
                double st = L / (n - 1); for (int i = 0; i < n; i++) r[i] = interp(double(i) / (n - 1), XS, RS) * W / 2;
                for (int i = 0; i < n; i++) { double sl = i == 0 ? (r[1] - r[0]) / st : i == n - 1 ? (r[n - 1] - r[n - 2]) / st : (r[i + 1] - r[i - 1]) / (2 * st); rr[i] = std::max(0., r[i] - mg * std::sqrt(1 + sl * sl)); }
                bool ok = false;
                for (double dx : {.485, .47, .50, .455, .515, .44}) {
                    if (x0 * em + dx * L < 0 || x1 * em + dx * L > L) continue; double lo = -1e9, hi = 1e9;
                    for (auto p : P1) { double u = (p.x * em + dx * L) / st; int i = std::min(n - 2, int(u)); double lim = rr[i] + (rr[i + 1] - rr[i]) * (u - i), y = p.y * em; lo = std::max(lo, -lim - y); hi = std::min(hi, lim - y); if (lo > hi) break; }
                    if (lo <= hi) { ok = true; best = c; found = true; out = {L, W, em}; break; }
                }
                if (ok) break;
            }
        }
        return found;
    };
    Fit f{52, 13.4, 5}; if (tall && (tryfit(7.2, 58, 21, f) || tryfit(6, 66, 22, f) || tryfit(4.6, 84, 23, f))) return f;
    if (tryfit(la ? 7.3 : 7.5, 52, 13.4, f) || tryfit(6.2, 60, 14.2, f) || tryfit(5.7, 84, 15, f) || tryfit(4.6, 84, 15, f)) return f;
    f.L = 84; f.W = 15; f.em = std::max(2., 72 / std::max(1e-6, x1 - x0)); return f;      // a whole sentence: the letters shrink until it fits
}

/// Smallest plaque that keeps the name `need` mm off its outer edge; only when even the widest plaque is too tight the letters get smaller.
Seat fit_plaque(const Path& words, double em, double emin, double h, double wmin, double wmax, double need, double tall) {
    Region q; q.r = {control_points(words)}; Pts Q = q.hull(); double e = em, xa = 1e9, xb = -1e9, my = 0; for (auto p : Q) xa = std::min(xa, p.x), xb = std::max(xb, p.x), my = std::max(my, std::abs(p.y));
    for (;;) {
        if (my * e < h - need * .9) for (double w : arange(std::max(wmin, (xb - xa) * e / 2 + need * .8), wmax + .01, .35)) {
            Pts R = along(toranj(w, h), 160); double lim2 = need * need; bool ok = true;
            for (auto p : Q) { V2 u = p * e; for (size_t i = 0; i < R.size() && ok; i++) { V2 a = R[i], d = R[(i + 1) % R.size()] - a; double t = clip((u - a).dot(d) / (d.dot(d) + 1e-12), 0, 1); V2 g = u - (a + d * t); if (g.dot(g) < lim2) ok = false; } if (!ok) break; }
            if (ok) return {e, w, h};
        }
        if (e <= emin) { if (tall <= 0) return {e, wmax, h}; h += .3; tall -= 1; e = em; continue; }
        e -= .1;
    }
}

/// Length of stem a man and his leaflets need at scale sc.
static double run_len(const Person* g, double sc) { size_t n = g->kids.size(); return 12.2 + 23 * std::min(sc, 1.6) + (n ? 4 + 14 * sc * double((n + 1) / 2 - 1) : 0.); }

void Plan::build(const Family& f, bool la) {
    latin = la; FN = fonts(la).name; FA = la ? "Fondamento-Regular.ttf" : "Amiri-Regular.ttf"; Person* R = f.root(); if (!R) throw std::runtime_error("the family is empty"); most = clip(1.92 + .9 * (26 - double(f.size())) / 19, 1.92, 2.82);
    trunk.clear(); for (Person* p = R;; p = p->kids[0]) { trunk.push_back(p); if (p->kids.size() != 1) break; }
    // stems are numbered from right to left round every plaque: that is the order of brothers in Arabic; in Latin letters the eldest stands at the left
    auto& all = trunk.back()->kids; int G = int(all.size()); std::vector<Person*> sons = all; if (la) std::reverse(sons.begin(), sons.end()); struct Cut { Fit f; int word; }; std::map<std::string, Cut> cache; words.clear(); line.clear();
    // a very long name takes two rows as soon as its letters would become much smaller than those of its neighbours
    auto cut = [&](const Person* p, double sc) { Path one = lettering(p->name, p->note, FN, 8 * sc), two; Fit f = fit_leaf(one, la, !p->note.empty()); if (f.em < 6.6) if (Fit g = fit_leaf(two = lettering(p->name, p->note, FN, 8 * sc, true), la, true); g.em > f.em * 1.04) f = g, one = two; words.push_back(one); double em = 8 * sc;
        if (!p->note.empty() && f.em < 7.6) { const bool rows = f.em > 0 && tight(one).height() > tight(lettering(p->name, p->note, FN, em)).height() + .3; em = f.em * sc; const Path t = lettering(p->name, p->note, FN, em, rows); f = fit_leaf(t, la, true); words.back() = t; }      // the name came out smaller than planned: the small line is set for the size it really has
        line.push_back(p->note.empty() ? 0 : small_line(p->note, FN, em)); return Cut{f, int(words.size()) - 1}; };
    auto leaf_at = [&](Person* p, double sc) { std::string key = p->name; if (!p->note.empty()) key += "\n" + p->note + "\n" + std::to_string(int(sc * 1000)); auto i = cache.find(key); if (i == cache.end()) i = cache.emplace(key, cut(p, sc)).first; const Fit& f = i->second.f; Item t; t.p = p; t.word = i->second.word; t.a = t.a0 = f.L; t.b = t.b0 = f.W; t.em = t.em0 = f.em; return t; };
    auto framed = [](const Person* p) { return !p->kids.empty(); }; auto deep = [&](const Person* p) { return std::any_of(p->kids.begin(), p->kids.end(), framed); };
    // level 0: every grandson has his own frond. 1: sons without framed children carry their own frond instead of standing in the crown. 2: grandsons share fronds. 3: longer rows of brothers.
    double sc = 1; int level = G > 7 ? 1 : 0;
    for (int round = 0; round < 7; round++) {
        hubs.clear(); stems.clear(); const double most = level > 2 ? 230 : 175;
        auto leaf = [&](Person* p) { return leaf_at(p, std::max(1., std::floor(sc * 6)) / 6); }; auto leaves = [&](Stem& s, Person* p) { for (auto* k : p->kids) if (!framed(k)) s.items.push_back(leaf(k)); };
        std::function<void(Person*, int, int, bool)> fan;
        /// One stem: brothers one behind the other, each followed by his leaflets. A man with framed children stands alone on his; their stems start at his plaque.
        auto stem = [&](const std::vector<Person*>& row, int hub, int son) {
            Stem s; s.head = row[0]; s.hub = hub; s.son = son; s.fork = deep(row[0]); leaves(s, row[0]); for (size_t i = 1; i < row.size(); i++) { Item t; t.p = row[i]; t.plaque = true; s.items.push_back(t); leaves(s, row[i]); }
            bool fork = s.fork; stems.push_back(std::move(s)); if (!fork) return; Hub h; h.p = row[0]; h.stem = int(stems.size()) - 1; hubs.push_back(h); fan(row[0], int(hubs.size()) - 1, son, true);
        };
        fan = [&](Person* p, int hub, int son, bool share) {
            std::vector<std::vector<Person*>> rows; double L = 0; for (auto* k : p->kids) if (framed(k) || hub <= G) {
                if (!framed(k) && share) continue; double l = run_len(k, sc); if (share && !deep(k) && !rows.empty() && !deep(rows.back()[0]) && L + l <= most) rows.back().push_back(k), L += l; else rows.push_back({k}), L = l; }
            if (la) std::reverse(rows.begin(), rows.end()); for (auto& r : rows) stem(r, hub, son);
        };
        Hub heart; hubs.push_back(heart); crown = 0; for (int g = 0; g < G; g++) { Hub h; h.p = sons[size_t(g)]; hubs.push_back(h); crown++; }
        for (int g = 0; g < G; g++) {
            Person* s = sons[size_t(g)]; int lot = la ? G - 1 - g : g; if (level >= 1 && !deep(s) && framed(s)) { hubs[size_t(g + 1)].p = nullptr; stem({s}, 0, lot); continue; }
            if (s->kids.empty()) { Stem e; e.hub = g + 1; e.son = lot; stems.push_back(std::move(e)); continue; }
            size_t bare = 0; for (auto* k : s->kids) bare += !framed(k); bool share = level >= 2;
            if (share && bare) { Stem e; e.hub = g + 1; e.son = lot; leaves(e, s); stems.push_back(std::move(e)); }
            fan(s, g + 1, lot, share);
        }
        total = 0; for (auto& s : stems) total += int(s.items.size()); int N = int(stems.size()); if (N > (level < 2 ? 26 : 44) && level < 3) { level++; continue; }
        double need = std::min(most, std::sqrt(165000. / std::max(1., load()))); if (need < sc * .93 && round < 6) { sc = need; continue; } break;      // smaller lettering: a frond holds more
    }
    kids.assign(stems.size(), 0); for (auto& s : stems) if (int j = hubs[size_t(s.hub)].stem; j >= 0) kids[size_t(j)]++;
    // very few fronds: nameless ones stand between and beside them so that the crown is full
    std::vector<int> top; for (int i = 0; i < int(stems.size()); i++) if (hubs[size_t(stems[size_t(i)].hub)].stem < 0) top.push_back(i); size_t n = top.size();
    if (n < 6) {
        static const std::vector<std::vector<int>> at{{}, {3}, {2, 4}, {1, 3, 5}, {1, 2, 4, 5}, {1, 2, 3, 4, 5}}; std::vector<Stem> more; std::vector<int> own, now(stems.size(), 0); size_t k = 0; top.push_back(int(stems.size()));
        for (int i = 0; i < 7; i++) if (k < n && at[n][k] == i) { for (int j = top[k]; j < top[k + 1]; j++) now[size_t(j)] = int(more.size()), own.push_back(kids[size_t(j)]), more.push_back(stems[size_t(j)]); k++; } else { Stem e; e.hub = 0; e.son = i % 5; own.push_back(0); more.push_back(e); }
        for (auto& h : hubs) if (h.stem >= 0) h.stem = now[size_t(h.stem)]; stems = std::move(more); kids = own;
    }
    full = true; for (auto& s : stems) if (s.fork) full = false; if (stems.size() > 26) full = false;
    if (stems.size() > 250) throw TooLarge();
}
double Plan::load() const { double a = 0; for (auto& s : stems) { if (s.head) a += s.fork ? 2200 : 1500; for (auto& t : s.items) a += t.plaque ? 850 : t.a0 * t.b0; } return a; }

void Plan::size(double sc) {
    SC = sc; SCG = std::min(1.46 * std::pow(most / 1.92, .6), std::pow(sc, .6)); double k8 = std::pow(SCG, .8), z = std::min(SC, 1.6 * most / 1.92); son_w = 17.8 * k8; son_h = 10.9 * k8; g_h = 8.2 * SCG; k_h = (latin ? 6.8 : 7.1) * z; std::map<std::string, Seat> c1, c2;
    // clearances shrink with the plaques once the lettering is smaller than on the standard sheet
    double nh = SCG >= .9 ? 1.2 + 1.3 * SCG : 2.37 * SCG / .9, nk = SC >= .9 ? 1.05 + 1.1 * z : 2.04 * SC / .9;
    // a plaque with a small line is as much higher as the line needs; the name keeps its size
    auto key = [](const Person* p) { return p->note.empty() ? p->name : p->name + "\n" + p->note; }; auto more = [&](const Person* p, double em) { return p->note.empty() ? 0. : (tight(lettering(p->name, p->note, FN, em)).height() - tight(lettering(p->name, "", FN, em)).height()) * em / 2; };
    auto seat = [&](const Person* p, double em, double low, double least, double h, double wmin, double wm, double need, double tall) { h += more(p, em); const Path t = lettering(p->name, p->note, FN, em); Seat q = fit_plaque(t, em, low, h, wmin, wm, need, tall); if (q.w >= wm - 1e-9 && (tall <= 0 || q.em <= low)) q = fit_plaque(t, low, least, h, wm, wm * 1.35, need);
        if (q.em < em * .78 && p->name.find(' ') != std::string::npos) { const Path two = lettering(p->name, p->note, FN, em, true); const double up = (tight(two).height() - tight(t).height()) * em * .84 / 2; if (Seat z2 = fit_plaque(two, em * .9, em * .7, h + std::max(0., up), wmin, wm * 1.15, need); z2.em > q.em * 1.15) q = z2; }      // two rows in a higher plaque rather than small letters in a long one
        return q; };
    // a double-rimmed plaque has one size; only a name that would become too small in it makes it wider
    std::map<std::string, std::array<double, 2>> c3; auto wide = [&](const Person* p) { auto i = c3.find(key(p)); if (i != c3.end()) return i->second; double em = 13.2 * k8, nd = 4.3 * std::min(1., SC / .95), low = .66 * em, up = more(p, em); Seat q = fit_plaque(lettering(p->name, p->note, FN, em), low, low - .01, son_h + up, son_w, son_w * 1.5, nd); std::array<double, 2> w{q.w / son_w, up}; c3.emplace(key(p), w); return w; };
    for (auto& s : stems) {
        if (!s.head) { s.gw = 2; s.gh = g_h; s.gem = 1; }
        else if (s.fork) { auto w = wide(s.head); s.gw = son_w * .92 * w[0]; s.gh = son_h * .92 + w[1]; s.gem = 12 * k8; }
        else { auto i = c1.find(key(s.head)); if (i == c1.end()) i = c1.emplace(key(s.head), seat(s.head, (latin ? 8.4 : 9.4) * SCG, 7.6 * SCG, 5.2 * SCG, g_h, 12. * SCG, (latin ? 21 : 18.5) * SCG, nh, 0)).first; s.gem = i->second.em; s.gw = i->second.w; s.gh = i->second.h; }
        for (auto& t : s.items) {
            if (!t.plaque) { t.a = t.a0 * SC; t.b = t.b0 * SC; t.em = t.em0 * SC; continue; }
            auto i = c2.find(key(t.p)); if (i == c2.end()) i = c2.emplace(key(t.p), seat(t.p, (latin ? 7.2 : 8.1) * z, (latin ? 6.8 : 7.5) * z, 5. * z, k_h, 9.2 * z, (latin ? 20. : 19.) * z, nk, 3)).first; t.a = i->second.w; t.b = i->second.h; t.em = i->second.em;
        }
    }
    for (auto& h : hubs) if (h.p && h.stem < 0) { auto w = wide(h.p); h.w = son_w * w[0]; h.h = son_h + w[1]; } else if (h.stem >= 0) h.w = stems[size_t(h.stem)].gw, h.h = stems[size_t(h.stem)].gh;
}

void hub_place(const Plan& p, Hub& h) {       // a son's plaque sits on an ellipse round the heart, a little higher at the very top
    double q = std::pow(p.SCG, .6), m = h.m / 57.29577951, z = (h.m - 90) / 26; h.x = HX + 55 * q * h.rad * std::cos(m); h.y = HY - (53 * q * h.rad + 15 * std::exp(-z * z)) * std::sin(m);
}
void stem_curve(const Plan& p, Stem& s) {
    static const std::array<double, M> PW = [] { std::array<double, M> a; for (int k = 0; k < M; k++) a[size_t(k)] = std::pow(k * DS / 330., 1.7); return a; }();
    const Hub& h = p.hubs[size_t(s.hub)]; double sg = std::cos(s.th / 57.29577951) >= 0 ? 1 : -1, x = h.x, y = h.y, pc = 0, ps = 0;
    for (int k = 0; k < M; k++) { double a = (s.th - sg * s.D * PW[size_t(k)]) / 57.29577951, c = std::cos(a), n = -std::sin(a); if (k) x += (c + pc) / 2 * DS, y += (n + ps) / 2 * DS; pc = c; ps = n; s.x[k] = x; s.y[k] = y; s.ph[k] = a; }
}
void Plan::curves() {
    for (auto& h : hubs) if (h.p && h.stem < 0) hub_place(*this, h);
    for (auto& s : stems) { Hub& h = hubs[size_t(s.hub)]; if (h.stem >= 0) { auto& f = stems[size_t(h.stem)]; int k = int(f.rm / DS); h.x = f.x[k]; h.y = f.y[k]; } stem_curve(*this, s); }      // a fork always comes before the fronds that start at it
}
double Plan::aside(int i) const { auto& s = stems[size_t(i)]; auto& f = stems[size_t(hubs[size_t(s.hub)].stem)]; return std::remainder(s.th - f.ph[int(f.rm / DS)] * 57.29577951, 360.); }
bool Plan::disorder(int i, int j) const { if (i > j) std::swap(i, j); int h = stems[size_t(i)].hub; return h && h == stems[size_t(j)].hub && (hubs[size_t(h)].stem < 0 ? stems[size_t(j)].th < stems[size_t(i)].th : aside(j) < aside(i)); }
std::vector<std::array<double, 3>> Plan::obstacles() const {
    std::vector<std::array<double, 3>> o; for (int y = 6; y < 330; y += 14) o.push_back({HX, HY + y, 35}); for (int x : {-36, -18, 18, 36}) o.push_back({HX + x, 718, 25}); for (double x = 54; x < fw + 5; x += 18) for (double s : {-1., 1.}) o.push_back({HX + s * std::min(x, fw - 12), 718, 25}); for (int s : {-1, 1}) for (auto& d : {std::array<double, 3>{50, 62, 17}, {56, 84, 20}, {56, 106, 20}, {54, 126, 17}}) o.push_back({HX + s * d[0], HY + d[1], d[2]}); return o;
}
}  // namespace ar::nakhla
