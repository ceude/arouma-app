// The date palm, part 2: angles and bends of the fronds, every plaque and every leaflet. A few fronds at a time are taken off the sheet, bent
// differently and filled again from the crown outwards; better or slightly worse sheets are kept while the search cools down.
#include "nakhla.h"
#include "rng.h"
#include <array>
#include <cstring>
namespace ar::nakhla {
namespace {
constexpr int GW = 720, GH = 860, NU = 9, NT = 13;                                                        // raster of the sheet, 1 mm cells
constexpr double UK[NU] = {.07, .17, .28, .40, .52, .64, .76, .87, .955}, RK[NU] = {.40, .76, .96, 1., 1., .96, .80, .52, .24};
constexpr double UT[NT] = {.05, .12, .20, .28, .36, .44, .52, .60, .68, .76, .84, .91, .97}, RT[NT] = {.31, .55, .81, .95, .99, 1., 1., .98, .92, .79, .62, .40, .15};
constexpr double R2D = 57.29577951, BX0 = 41, BX1 = 659, BY0 = 178, BY1 = 806, FAIL = 260;
double rd(double px, double py, double cx, double cy, double w, double h) { double dx = std::fabs(px - cx) - w, dy = std::fabs(py - cy) - h; if (dx < 0) dx = 0; if (dy < 0) dy = 0; return std::sqrt(dx * dx + dy * dy); }
double rr(double ax, double ay, double aw, double ah, double bx, double by, double bw, double bh) { double dx = std::fabs(ax - bx) - aw - bw, dy = std::fabs(ay - by) - ah - bh, ex = dx > 0 ? dx : 0, ey = dy > 0 ? dy : 0; if (dx < 0 && dy < 0) return std::max(dx, dy); return std::sqrt(ex * ex + ey * ey); }

struct Packer {
    Plan& P; int N, G; std::vector<std::array<double, 3>> obs; Report rep;
    std::vector<uint8_t> GP, GL, GO, GS; std::vector<uint16_t> GI; std::vector<uint32_t> stamp; uint32_t tick = 0;   // plaques and trunk; leaflets and inner plaques; whose; stems per cell; sum of their numbers
    struct Span { int16_t y, a, b; };
    struct Extra { std::vector<int> cells; std::vector<Span> ink; int placed = 0; double grow = 0, U = 0; Box box; int K = 160; };
    std::vector<Extra> X; std::vector<double> PC, HC; double hubs2 = 0, total = 0; std::vector<double> TH0, D0, RM0; std::vector<int> sec; std::vector<std::vector<int>> below;
    double gap, bare, after = 2.4, sibgap, ggap, step, anch, sk, rmlo, rmhi, tight;

    explicit Packer(Plan& p) : P(p), N(int(p.stems.size())), G(int(p.hubs.size())), obs(p.obstacles()) {
        GP.assign(GW * GH, 0); GL = GO = GS = GP; GI.assign(GW * GH, 0); stamp.assign(GW * GH, 0); X.resize(size_t(N)); PC.assign(size_t(N * N), 0); HC.assign(size_t(G * G), 0); sec.assign(size_t(N), -1); below.resize(size_t(N));
        int s = -1; for (int i = 0; i < N; i++) { auto& a = P.stems[size_t(i)]; if (crown(i)) { if (i == 0 || a.hub == 0 || P.stems[size_t(last)].hub != a.hub) s++; sec[size_t(i)] = s; last = i; } else { int f = P.hubs[size_t(a.hub)].stem; below[size_t(f)].push_back(i); } }
        nsec = s + 1; sizes();
    }
    int last = 0, nsec = 0;
    bool crown(int i) const { return P.hubs[size_t(P.stems[size_t(i)].hub)].stem < 0; }
    void sizes() {
        double S = P.SC, g = P.SCG, sm = P.small(), k = std::min(1., S); gap = .9 + .9 * (S - 1); if (S < 1) gap = std::max(.55, .9 * S); bare = 12.2 * std::max(.72, k); sibgap = 12.5 * std::max(.6, k); after = 2.4 * k; ggap = std::min(14., 264. / std::max(1, nsec) * .62); step = sm * 8 * S + 1; anch = .10 * sm; sk = std::max(.55, k); rmlo = 42 * g; rmhi = 140 * std::min(1.1, g);
        tight = std::min(1., 26. / std::max(1, N));
        for (int i = 0; i < N; i++) {
            auto& s = P.stems[size_t(i)]; int K = 160; if (!P.full) { double L = 0; int lf = 0; for (auto& t : s.items) if (t.plaque) L += bare + 1.9 * t.a + after + 6 * k * ((lf + 1) / 2) * 2, lf = 0; else lf++; L += 6 * k * ((lf + 1) / 2) * 2; reach.resize(size_t(N)); reach[size_t(i)] = s.items.empty() ? 12 : L * 1.25 + 26; K = 0; } X[size_t(i)].K = K;
        }
    }
    Vec reach;
    int used(int i) const { if (P.full) return 160; return std::min(160, int((P.stems[size_t(i)].rm + reach[size_t(i)]) / DS)); }
    double smax(int i) const { return P.full ? 352 : std::min(352., used(i) * DS); }
    // ---- raster
    template <class F> static void disk(double x, double y, double r, F&& f) { int y0 = std::max(0, int(std::ceil(y - r))), y1 = std::min(GH - 1, int(std::floor(y + r))); for (int j = y0; j <= y1; j++) { double h = r * r - (j - y) * (j - y); if (h < 0) continue; h = std::sqrt(h); int a = std::max(0, int(std::ceil(x - h))), b = std::min(GW - 1, int(std::floor(x + h))); for (int i = a; i <= b; i++) f(j * GW + i); } }
    template <class F> static void rect(double x, double y, double w, double h, F&& f) { int y0 = std::max(0, int(std::ceil(y - h))), y1 = std::min(GH - 1, int(std::floor(y + h))), a = std::max(0, int(std::ceil(x - w))), b = std::min(GW - 1, int(std::floor(x + w))); for (int j = y0; j <= y1; j++) for (int i = a; i <= b; i++) f(j * GW + i); }
    void head(int i, int d) { auto& s = P.stems[size_t(i)]; if (!s.head) return; int k = int(s.rm / DS); rect(s.x[k], s.y[k], s.gw + 1.1, s.gh + 1.1, [&](int c) { GP[size_t(c)] = uint8_t(GP[size_t(c)] + d); }); }
    void hub(int g, int d) { auto& h = P.hubs[size_t(g)]; if (!h.p || h.stem >= 0) return; rect(h.x, h.y, h.w + 1.1, h.h + 1.1, [&](int c) { GP[size_t(c)] = uint8_t(GP[size_t(c)] + d); }); }
    void spans(int i, const std::vector<Span>& v, size_t from, int d) { for (size_t q = from; q < v.size(); q++) { uint8_t* p = &GL[size_t(v[q].y * GW)]; for (int x = v[q].a; x <= v[q].b; x++) p[x] = uint8_t(p[x] + d); if (d > 0) std::memset(&GO[size_t(v[q].y * GW + v[q].a)], i + 1, size_t(v[q].b - v[q].a + 1)); } }
    void item(int i, const Item& t) {         // marks a name just hung, grown by the clearance
        auto& s = P.stems[size_t(i)]; auto& ink = X[size_t(i)].ink; size_t n0 = ink.size(); int k = int(t.s / DS + .01); auto clampy = [](double v) { return std::max(0, std::min(GH - 1, int(v))); };
        if (t.plaque) { int a = std::max(0, int(std::ceil(s.x[k] - t.a - 1.1))), b = std::min(GW - 1, int(std::floor(s.x[k] + t.a + 1.1))); for (int y = clampy(std::ceil(s.y[k] - t.b - 1.1)); y <= clampy(s.y[k] + t.b + 1.1); y++) ink.push_back({int16_t(y), int16_t(a), int16_t(b)}); spans(i, ink, n0, 1); return; }
        double ux = std::cos(t.th), uy = -std::sin(t.th), fx = -t.sd * uy, fy = t.sd * ux, bx = s.x[k], by = s.y[k], px = 0, py = 0; float lo[GH], hi[GH]; int y0 = GH, y1 = -1;
        auto dot = [&](double x, double y, double r) { int a = std::max(0, int(std::ceil(y - r))), b = std::min(GH - 1, int(std::floor(y + r))); for (int j = a; j <= b; j++) { double h = r * r - (j - y) * (j - y); if (h < 0) continue; h = std::sqrt(h); float u = float(x - h), v = float(x + h); while (j < y0) { if (y1 < 0) y1 = j - 1, y0 = j; else y0--; lo[y0] = 1e9f; hi[y0] = -1e9f; } while (j > y1) { y1++; lo[y1] = 1e9f; hi[y1] = -1e9f; } lo[j] = std::min(lo[j], u); hi[j] = std::max(hi[j], v); } };
        for (int e = 0; e < NU; e++) { double B = -1.8 * 4 * UK[e] * (1 - UK[e]), x = bx + ux * (1 + UK[e] * t.a) + fx * B, y = by + uy * (1 + UK[e] * t.a) + fy * B; if (e) dot((x + px) / 2, (y + py) / 2, (RK[e] + RK[e - 1]) * t.b / 4 + gap); dot(x, y, RK[e] * t.b / 2 + gap); px = x; py = y; }
        for (int j = y0; j <= y1; j++) { int a = std::max(0, int(std::ceil(lo[j]))), b = std::min(GW - 1, int(std::floor(hi[j]))); if (b >= a) ink.push_back({int16_t(j), int16_t(a), int16_t(b)}); } spans(i, ink, n0, 1);
    }
    void items(int i, int d) { spans(i, X[size_t(i)].ink, 0, d); }
    void stem(int i, int d) {
        auto& s = P.stems[size_t(i)]; auto& c = X[size_t(i)].cells; if (d > 0) { c.clear(); tick++; int K = P.full ? 164 : used(i); double e = P.full ? 165. : 165.; for (int z = crown(i) ? 8 : 3; z < K; z++) if (z < 80 || !(z & 1)) disk(s.x[z], s.y[z], 1.5 + sk * 2.6 * std::pow(1 - z / e, 1.25), [&](int q) { if (stamp[size_t(q)] != tick) { stamp[size_t(q)] = tick; c.push_back(q); } }); }
        for (int q : c) { GS[size_t(q)] = uint8_t(GS[size_t(q)] + d); GI[size_t(q)] = uint16_t(GI[size_t(q)] + d * (i + 1)); }
    }
    bool hit(double x, double y, int id) const { int i = int(x + .5), j = int(y + .5); if (i < 0 || j < 0 || i >= GW || j >= GH) return true; size_t k = size_t(j * GW + i); return GP[k] || GL[k] || (GS[k] && !(GS[k] == 1 && GI[k] == id)); }
    // ---- cost of the skeleton
    double plate_gap(const Stem& s, int K, double x, double y, double w, double h) const { double m = 1e9; for (int k = 0; k < K; k += 2) m = std::min(m, rd(s.x[k], s.y[k], x, y, w, h)); return m; }
    static double under(double m) { return m < 4 ? 12 + (4 - m) * 28 + (m < 1.2 ? 420 + (1.2 - m) * 60 : 0) : 0; }      // a stem close to or behind a foreign plaque
    void unarybox(int i) { auto& s = P.stems[size_t(i)]; Box b; int K = used(i); for (int k = 0; k < K; k += 4) b.add(V2{s.x[k], s.y[k]}); b.add(V2{s.x[K - 1], s.y[K - 1]}); X[size_t(i)].box = b; }
    double unary(int i) {
        unarybox(i); auto& s = P.stems[size_t(i)]; auto& x = X[size_t(i)]; double c = 0; int k0 = int(s.rm / DS), K = std::min(150, used(i)); double qx = s.x[k0], qy = s.y[k0];
        for (int g = 1; g < G; g++) { auto& h = P.hubs[size_t(g)]; if (!h.p || h.stem >= 0) continue; if (s.head) { double d = rr(qx, qy, s.gw, s.gh, h.x, h.y, h.w, h.h), need = s.hub == g ? 13 * sk : 9 * sk; if (d < need) c += (need - d) * 22; } if (s.hub != g && x.box.grown(4).hits({h.x - h.w, h.y - h.h, h.x + h.w, h.y + h.h})) c += under(plate_gap(s, K, h.x, h.y, h.w, h.h)); }
        if (s.head) for (auto& o : obs) { double d = rd(o[0], o[1], qx, qy, s.gw, s.gh) - o[2]; if (d < 2) c += (2 - d) * 15; }
        if (s.head) { double e = std::max(std::max(BX0 + 2 + s.gw - qx, qx + s.gw - BX1 + 2), std::max(BY0 + s.gh - qy, qy + s.gh - BY1)); if (e > 0) c += 60 + e * 20; }
        for (int k = 20; k < K; k += 4) { double u = s.x[k], v = s.y[k], e = std::max(std::max(BX0 + 14 - u, u - BX1 + 14), std::max(BY0 + 10 - v, v - BY1 - 6)); if (e > 0) c += e * e * (.05 + anch * 2); for (auto& o : obs) { double d = std::hypot(u - o[0], v - o[1]) - o[2]; if (d < 0 && (k * DS > 30 || !crown(i))) c += d * d * .03; } }
        if (s.D < 26) c += (26 - s.D) * (26 - s.D) * .15;
        if (anch > 0) c += anch * ((s.th - TH0[size_t(i)]) * (s.th - TH0[size_t(i)]) + .25 * (s.D - D0[size_t(i)]) * (s.D - D0[size_t(i)]) + .02 * (s.rm - RM0[size_t(i)]) * (s.rm - RM0[size_t(i)]));
        auto& h = P.hubs[size_t(s.hub)]; if (h.stem >= 0) { auto& f = P.stems[size_t(h.stem)]; double a = std::remainder(s.th - f.ph[int(f.rm / DS)] * R2D, 360.), d = rr(qx, qy, s.gw, s.gh, h.x, h.y, h.w, h.h); if (std::fabs(a) > 78) c += (std::fabs(a) - 78) * (std::fabs(a) - 78) * .5; if (s.head && d < 13 * sk) c += (13 * sk - d) * 22; }
        return c;
    }
    double pair(int i, int j) {                                 // i < j
        auto& a = P.stems[size_t(i)]; auto& b = P.stems[size_t(j)]; auto& A = X[size_t(i)]; auto& B = X[size_t(j)]; bool same = a.hub == b.hub && a.hub != 0, kin = P.hubs[size_t(b.hub)].stem == i || P.hubs[size_t(a.hub)].stem == j; double c = 0; int ka = int(a.rm / DS), kb = int(b.rm / DS), Ka = used(i), Kb = used(j);
        if (a.head && b.head && !kin) { double d = rr(a.x[ka], a.y[ka], a.gw, a.gh, b.x[kb], b.y[kb], b.gw, b.gh), need = same ? sibgap : 9 * sk; if (d < need) c += (need - d) * 22; }
        if (b.head && P.hubs[size_t(a.hub)].stem != j && A.box.grown(4).hits({b.x[kb] - b.gw, b.y[kb] - b.gh, b.x[kb] + b.gw, b.y[kb] + b.gh})) c += under(plate_gap(a, std::min(150, Ka), b.x[kb], b.y[kb], b.gw, b.gh));
        if (a.head && P.hubs[size_t(b.hub)].stem != i && B.box.grown(4).hits({a.x[ka] - a.gw, a.y[ka] - a.gh, a.x[ka] + a.gw, a.y[ka] + a.gh})) c += under(plate_gap(b, std::min(150, Kb), a.x[ka], a.y[ka], a.gw, a.gh));
        bool near = same || kin || (a.hub == 0 && b.hub == 0); if (A.box.grown(15).hits(B.box)) {
            auto run = [&](const Stem& u, const Stem& v, int Ku, int Kv) { double w = 0; for (int k = near ? 20 : 6; k < std::min(152, Ku); k += 6) { double s = k * DS, need = (near ? std::min(11., s * .13) : std::min(15., 6 + s * .12)) * tight, m = 1e9; for (int z = near && !kin ? 16 : 0; z < Kv; z += 4) { double dx = u.x[k] - v.x[z], dy = u.y[k] - v.y[z], d = dx * dx + dy * dy; if (d < m) m = d; else if (d > m + 40000) break; } m = std::sqrt(m); if (m < need) w += (need - m) * (need - m) * .7; } return w; };
            c += kin && P.hubs[size_t(a.hub)].stem == j ? run(a, b, Ka, Kb) : kin || !P.full ? run(b, a, Kb, Ka) : run(a, b, Ka, Kb); }
        if (sec[size_t(i)] >= 0 && sec[size_t(j)] >= 0) { int gd = sec[size_t(j)] - sec[size_t(i)]; if (gd <= 1) { double d = gd ? b.th - a.th : std::fabs(b.th - a.th), need = gd ? ggap : 6.5 * tight; if (d < need) c += (need - d) * (need - d) * 3; } }
        else if (same) { double d = std::fabs(std::remainder(b.th - a.th, 360.)); if (d < 16) c += (16 - d) * (16 - d) * 1.5; }
        return c;
    }
    double hubpair(int g, int h) const { auto &a = P.hubs[size_t(g)], &b = P.hubs[size_t(h)]; if (!a.p || !b.p || a.stem >= 0 || b.stem >= 0) return 0; double d = rr(a.x, a.y, a.w, a.h, b.x, b.y, b.w, b.h), n = 7 * sk; return d < n ? (n - d) * 25 : 0; }
    double hubself(int g) const {       // a son's plaque stays in the middle of his fronds
        auto& h = P.hubs[size_t(g)]; if (!h.p || h.stem >= 0) return 0; double a = 1e9, b = -1e9; for (auto& s : P.stems) if (s.hub == g) a = std::min(a, s.th), b = std::max(b, s.th); double d = h.m - (a + b) / 2, c = d * d * .4 + (h.rad - 1) * 30;
        if (nsec > 6) for (auto& o : obs) if (o[1] > HY + 40) { double e = rd(o[0], o[1], h.x, h.y, h.w, h.h) - o[2]; if (e < 0) c += -e * 15; } return c; }
    double hubcost() const { double c = 0; for (int g = 1; g < G; g++) { c += hubself(g); for (int h = g + 1; h < G; h++) c += hubpair(g, h); } return c; }
    // ---- leaflets and inner plaques of the fronds in A, all growing outwards together
    struct Run { int i, nx = 0; double last = 0, cur[2] = {0, 0}, pdl[2] = {-1, -1}, cost = 0; bool done = false; };
    bool grow(const std::vector<int>& A, double base, double limit) {
        std::vector<Run> R; double sum = base; for (int i : A) { Run r; r.i = i; auto& s = P.stems[size_t(i)]; int k = int(s.rm / DS); double p = s.ph[k], e = std::min(s.gw / std::max(.02, std::fabs(std::cos(p))), s.gh / std::max(.02, std::fabs(std::sin(p)))); r.cur[0] = r.cur[1] = s.rm + e + 3; r.last = s.rm + e; r.done = s.items.empty(); X[size_t(i)].placed = 0; X[size_t(i)].ink.clear(); R.push_back(r); }
        for (;;) {
            if (sum > limit) return false; Run* r = nullptr; for (auto& q : R) if (!q.done && (!r || q.last < r->last)) r = &q; if (!r) break;
            int i = r->i; auto& s = P.stems[size_t(i)]; Item& t = s.items[size_t(r->nx)]; double SM = smax(i); int cnt = int(s.items.size()); auto fail = [&] { double f = (cnt - r->nx) * FAIL; r->cost += f; sum += f; r->done = true; }; auto placed = [&](double c) { r->cost += c; sum += c; item(i, t); X[size_t(i)].placed = ++r->nx; if (r->nx == cnt) r->done = true; };
            bool afterp = r->nx > 0 && s.items[size_t(r->nx - 1)].plaque;
            if (t.plaque) {
                double w = t.a, h = t.b, s0 = r->last + bare; bool ok = false;
                for (double u = std::ceil((s0 + std::min(w, h) * .8) / DS) * DS; u < SM; u += DS) {
                    int k = int(u / DS + .01); double p = s.ph[k], e = std::min(w / std::max(.02, std::fabs(std::cos(p))), h / std::max(.02, std::fabs(std::sin(p)))); if (u - e < s0) continue; double x = s.x[k], y = s.y[k]; if (x - w < BX0 + 2 || x + w > BX1 - 2 || y - h < BY0 || y + h > BY1) continue;
                    bool bad = false; int na = std::max(3, int(2 * w / 3) + 1), nb = 6; for (int a = 0; a < nb && !bad; a++) for (int v = 0; v < na; v++) if (hit(x - w - 1.6 + (2 * w + 3.2) * v / (na - 1), y - h - 1.6 + (2 * h + 3.2) * a / (nb - 1), i + 1)) { bad = true; break; }
                    if (bad) continue; ok = true; t.s = u; t.th = 0; t.sd = 0; t.dl = 0; double g = u - e - s0; r->last = u + e; r->cur[0] = r->cur[1] = u + e + after; r->pdl[0] = r->pdl[1] = -1; placed(g * g * .01); break;
                }
                if (!ok) fail(); continue;
            }
            double L = t.a, W = t.b, best = 1e9, bdl = 0, bth = 0; int bsd = -1; bool first = r->nx == 0 || afterp; double smin = first ? std::max(r->cur[0], 0.) : r->last + step;
            for (int sd = 0; sd < 2; sd++) {
                int sg = sd == 0 ? 1 : -1; double st = std::max(r->cur[sd], smin);
                for (double u = std::ceil(st / DS - 1e-6) * DS; u < SM && u < best - 1e-6; u += DS) {
                    int k = int(u / DS + .01); double p = s.ph[k], bx = s.x[k], by = s.y[k], pref = 54 - 18 * std::min(1., std::max(0., (u - 100) / 220)); if (r->pdl[sd] > 0) pref = .35 * pref + .65 * r->pdl[sd]; bool ok = false;
                    for (int q = 0; q < 13 && !ok; q++) {
                        double dl = pref + ((q & 1) ? 1 : -1) * ((q + 1) / 2) * 5.; if (dl < 24 || dl > 80) continue; double a = p + sg * dl / R2D, tilt = std::fmod(a * R2D + 90 + 3600, 180) - 90; if (std::fabs(tilt) > 62) continue; double ux = std::cos(a), uy = -std::sin(a), fx = -sg * uy, fy = sg * ux, nx = -uy, ny = ux; bool bad = false;
                        for (int e = NT - 1; e >= 0; e--) { double B = -1.8 * 4 * UT[e] * (1 - UT[e]), c = RT[e] * W / 2, x = bx + ux * (1 + UT[e] * L) + fx * B, y = by + uy * (1 + UT[e] * L) + fy * B; if (x - c < BX0 || x + c > BX1 || y - c < BY0 || y + c > BY1 || hit(x + nx * c, y + ny * c, i + 1) || hit(x - nx * c, y - ny * c, i + 1) || hit(x, y, i + 1) || hit(x + nx * c * .5, y + ny * c * .5, i + 1) || hit(x - nx * c * .5, y - ny * c * .5, i + 1)) { bad = true; break; } }
                        if (bad) continue; ok = true; best = u; bsd = sd; bdl = dl; bth = a;
                    }
                    if (ok) break;
                }
            }
            if (bsd < 0) { fail(); continue; }
            double g = best - (first ? smin : r->last), ex = std::max(0., g - 10), c = ex * ex * .05; t.s = best; t.sd = bsd == 0 ? 1 : -1; t.dl = bdl; t.th = bth; if (!first && r->pdl[bsd] > 0) c += std::fabs(bdl - r->pdl[bsd]) * .05; r->cur[bsd] = best + 3; r->last = best; r->pdl[bsd] = bdl; placed(c);
        }
        for (auto& r : R) { double c = P.stems[size_t(r.i)].items.empty() ? 0 : std::max(0., r.last - 298) * 1.2 + r.last * .10; X[size_t(r.i)].grow = r.cost + c; sum += c; } return sum <= limit;
    }
    // ---- whole sheet
    void start_over() {
        std::fill(GP.begin(), GP.end(), uint8_t(0)); GL = GO = GS = GP; std::fill(GI.begin(), GI.end(), uint16_t(0)); for (auto& x : X) x.ink.clear(), x.placed = 0; for (auto& o : obs) disk(o[0], o[1], o[2], [&](int c) { GP[size_t(c)]++; }); P.curves(); std::vector<int> A; total = 0;
        for (int g = 1; g < G; g++) hub(g, 1); for (int i = 0; i < N; i++) { head(i, 1); stem(i, 1); X[size_t(i)].U = unary(i); A.push_back(i); } for (int i = 0; i < N; i++) for (int j = i + 1; j < N; j++) PC[size_t(i * N + j)] = pair(i, j); grow(A, 0, 1e300); hubs2 = hubcost(); total = sum();
    }
    double sum() const { double c = hubs2; for (int i = 0; i < N; i++) { c += X[size_t(i)].U + X[size_t(i)].grow; for (int j = i + 1; j < N; j++) c += PC[size_t(i * N + j)]; } return c; }
    int fails() const { int f = 0; for (int i = 0; i < N; i++) f += int(P.stems[size_t(i)].items.size()) - X[size_t(i)].placed; return f; }

    struct Param { int i; double th, D, rm; }; struct HubP { int g; double m, rad; };
    /// Tries new angles for some fronds (and hubs) and hangs their names again, with those of `extra`; keeps the result if the cost stays under `limit`.
    bool attempt(const std::vector<Param>& par, const std::vector<HubP>& hp, const std::vector<int>& extra, double limit) {
        rep.moves++; std::vector<char> in(size_t(N), 0), mv(size_t(N), 0); std::vector<int> A, V; std::function<void(int)> add = [&](int i) { if (!mv[size_t(i)]) { mv[size_t(i)] = 1; V.push_back(i); for (int j : below[size_t(i)]) add(j); } };
        for (auto& p : par) add(p.i); for (auto& h : hp) for (int i = 0; i < N; i++) if (P.stems[size_t(i)].hub == h.g) add(i); std::sort(V.begin(), V.end()); for (int i : V) in[size_t(i)] = 1, A.push_back(i); for (int i : extra) if (!in[size_t(i)]) in[size_t(i)] = 1, A.push_back(i);
        // 1. the bare skeleton: most bad moves end here, before the raster is touched
        std::vector<Stem> os; std::vector<Hub> oh; double oldh = hubs2; std::vector<double> op, oU; if (!V.empty()) oh = P.hubs; for (int i : V) os.push_back(P.stems[size_t(i)]);
        for (auto& p : par) { auto& s = P.stems[size_t(p.i)]; s.th = p.th; s.D = p.D; s.rm = p.rm; } for (auto& h : hp) { P.hubs[size_t(h.g)].m = h.m; P.hubs[size_t(h.g)].rad = h.rad; hub_place(P, P.hubs[size_t(h.g)]); }
        for (int i : V) { auto& s = P.stems[size_t(i)]; Hub& h = P.hubs[size_t(s.hub)]; if (h.stem >= 0) { auto& f = P.stems[size_t(h.stem)]; int k = int(f.rm / DS); h.x = f.x[k]; h.y = f.y[k]; } stem_curve(P, s); }
        double base = total; for (int i : A) base -= X[size_t(i)].grow; bool ok = true; std::vector<int> all; if (hp.empty()) all = V; else for (int i = 0; i < N; i++) all.push_back(i);
        for (int i : all) { double u = unary(i); oU.push_back(X[size_t(i)].U); base += u - X[size_t(i)].U; X[size_t(i)].U = u; } if (!V.empty()) { hubs2 = hubcost(); base += hubs2 - oldh; } size_t done = 0;
        for (size_t a = 0; a < V.size() && ok; a++) { int i = V[a]; for (int j = 0; j < N; j++) { if (j == i || (mv[size_t(j)] && j < i)) continue; size_t q = size_t(std::min(i, j) * N + std::max(i, j)); double c = pair(std::min(i, j), std::max(i, j)); op.push_back(PC[q]); base += c - PC[q]; PC[q] = c; } done = a + 1; if (base > limit) ok = false; }
        auto back = [&] { size_t k = 0; for (size_t a = 0; a < done; a++) { int i = V[a]; for (int j = 0; j < N; j++) { if (j == i || (mv[size_t(j)] && j < i)) continue; PC[size_t(std::min(i, j) * N + std::max(i, j))] = op[k++]; } } for (size_t a = 0; a < all.size(); a++) X[size_t(all[a])].U = oU[a]; hubs2 = oldh; };
        if (!ok) { back(); for (size_t a = 0; a < V.size(); a++) { P.stems[size_t(V[a])] = std::move(os[a]); unarybox(V[a]); } if (!V.empty()) P.hubs = std::move(oh); return false; }
        // 2. the names; those of other fronds that would now lie on a moved stem or under a moved plaque are taken off too
        struct Old { int i; std::vector<Item> t; Extra x; }; std::vector<Old> old; std::vector<Stem> ns; for (int i : V) ns.push_back(P.stems[size_t(i)]); auto swapV = [&](std::vector<Stem>& v) { for (size_t a = 0; a < V.size(); a++) std::swap(P.stems[size_t(V[a])], v[a]); };
        auto take = [&](int i) { items(i, -1); old.push_back({i, P.stems[size_t(i)].items, X[size_t(i)]}); X[size_t(i)].placed = 0; X[size_t(i)].ink.clear(); }; for (int i : A) take(i);
        if (!V.empty()) { swapV(os); std::swap(P.hubs, oh); for (int i : V) stem(i, -1), head(i, -1); for (auto& h : hp) hub(h.g, -1); swapV(os); std::swap(P.hubs, oh); for (auto& h : hp) hub(h.g, 1); for (int i : V) head(i, 1), stem(i, 1); }
        for (int round = 0; ok && !V.empty(); round++) {
            std::vector<int> more; auto look = [&](int c) { if (GL[size_t(c)]) { int o = GO[size_t(c)] - 1; if (o >= 0 && !in[size_t(o)]) in[size_t(o)] = 1, more.push_back(o); } };
            for (int i : V) { for (int c : X[size_t(i)].cells) look(c); auto& s = P.stems[size_t(i)]; if (s.head) rect(s.x[int(s.rm / DS)], s.y[int(s.rm / DS)], s.gw + 1.1, s.gh + 1.1, look); } for (auto& h : hp) { auto& q = P.hubs[size_t(h.g)]; rect(q.x, q.y, q.w + 1.1, q.h + 1.1, look); }
            if (more.empty()) { for (int i : V) for (int c : X[size_t(i)].cells) if (GL[size_t(c)]) ok = false; break; } if (round > 3 || A.size() + more.size() > V.size() + 7) { ok = false; break; } for (int i : more) { base -= X[size_t(i)].grow; take(i); A.push_back(i); }
        }
        if (ok && grow(A, base, limit)) { total = base; for (int i : A) total += X[size_t(i)].grow; return true; }
        for (int i : A) items(i, -1); if (!V.empty()) { for (int i : V) stem(i, -1), head(i, -1); for (auto& h : hp) hub(h.g, -1); for (size_t a = 0; a < V.size(); a++) P.stems[size_t(V[a])] = std::move(os[a]); P.hubs = std::move(oh); for (auto& h : hp) hub(h.g, 1); }
        for (auto& o : old) { P.stems[size_t(o.i)].items = std::move(o.t); X[size_t(o.i)] = std::move(o.x); items(o.i, 1); } back(); for (int i : V) { unarybox(i); head(i, 1); for (int q : X[size_t(i)].cells) GS[size_t(q)]++, GI[size_t(q)] = uint16_t(GI[size_t(q)] + i + 1); }
        return false;
    }
};
}  // namespace

static void place_first(Plan& P, NpRandom& r) {       // fronds spread like an opened fan, busy ones get more room
    int N = int(P.stems.size()); double sm = P.small(); std::vector<int> c; std::vector<double> w(size_t(N), 0); for (int i = N; i-- > 0;) { auto& s = P.stems[size_t(i)]; w[size_t(i)] += double(s.items.size()); if (int f = P.hubs[size_t(s.hub)].stem; f >= 0) w[size_t(f)] += w[size_t(i)] * .8 + 3; } for (int i = 0; i < N; i++) if (P.hubs[size_t(P.stems[size_t(i)].hub)].stem < 0) c.push_back(i);
    std::vector<double> g(size_t(N), 0); double cap = 60; for (auto& v : w) v = std::min(v, cap) * .62 * (1 - .8 * sm) + 7; for (size_t a = 1; a < c.size(); a++) { bool nw = P.stems[size_t(c[a])].hub != P.stems[size_t(c[a - 1])].hub || P.stems[size_t(c[a])].hub == 0; g[size_t(c[a])] = g[size_t(c[a - 1])] + (w[size_t(c[a])] + w[size_t(c[a - 1])]) / 2 + (nw ? 9 : 0); }
    double t0 = c.size() < 16 ? -42 : -46, t1 = c.size() < 16 ? 264 : 272, end = c.empty() ? 1 : std::max(1e-9, g[size_t(c.back())]); int run = 0;
    for (size_t a = 0; a < c.size(); a++) { auto& s = P.stems[size_t(c[a])]; double t = t0 + t1 * g[size_t(c[a])] / end; run = a && P.stems[size_t(c[a - 1])].hub == s.hub ? run + 1 : 0; s.D = 26 + 40 * std::fabs(std::cos(rad(t))); s.th = t + r.normal(0, 1.5); s.rm = P.SCG * (run % 2 ? 92 : 52); }
    for (size_t g2 = 1; g2 < P.hubs.size(); g2++) { auto& h = P.hubs[g2]; if (h.stem >= 0 || !h.p) continue; double a = 1e9, b = -1e9; for (auto& s : P.stems) if (s.hub == int(g2)) a = std::min(a, s.th), b = std::max(b, s.th); h.m = (a + b) / 2; h.rad = 1; }
    P.curves();
    for (size_t g2 = 1; g2 < P.hubs.size(); g2++) { auto& h = P.hubs[g2]; if (h.stem < 0) continue; std::vector<int> k; double W = 0; for (int i = 0; i < N; i++) if (P.stems[size_t(i)].hub == int(g2)) k.push_back(i), W += w[size_t(i)]; P.curves(); auto& f = P.stems[size_t(h.stem)]; double d = f.ph[int(f.rm / DS)] * 57.29577951, sp = std::min(140., 34. * double(k.size() - 1)), at = 0; int q = 0;
        for (int i : k) { auto& s = P.stems[size_t(i)]; double m = (at + w[size_t(i)] / 2) / W - .5; at += w[size_t(i)]; s.th = d + sp * m + r.normal(0, 2); s.D = 24 + 16 * std::fabs(std::cos(rad(s.th))); s.rm = P.SCG * (q++ % 2 ? 66 : 48); } }
    P.curves();
}

static void anneal(Packer& K, NpRandom& r, long moves, double T0, double T1, const std::function<void(double)>& tell, bool stop_at_first) {
    Plan& P = K.P; int N = K.N, G = K.G; struct Snap { std::vector<Stem> s; std::vector<Hub> h; std::vector<int> placed; }; auto snap = [&] { Snap z{P.stems, P.hubs, {}}; for (auto& x : K.X) z.placed.push_back(x.placed); return z; }; Snap best = snap(); double bc = K.total; std::vector<int> hot; bool dirty = true;
    auto lo = [&](int i) { return K.crown(i) ? K.rmlo : K.rmlo * .92; }; auto hi = [&](int i) { return P.stems[size_t(i)].hub == 0 ? 200. : K.rmhi; };
    for (long q = 0; q < moves; q++) {
        double u0 = double(q) / double(moves), T = T0 * std::pow(1 - u0, 2.) + T1; if ((q & 63) == 0) tell(u0); if (dirty) { hot.clear(); for (int i = 0; i < N; i++) if (K.X[size_t(i)].placed < int(P.stems[size_t(i)].items.size())) for (int d : {0, 0, 1, -1}) if (i + d >= 0 && i + d < N) hot.push_back(i + d); dirty = false; }
        std::vector<Packer::Param> par; std::vector<Packer::HubP> hp; std::vector<int> ex; auto pick = [&] { return !hot.empty() && r.random() < .45 ? hot[size_t(r.integers(int64_t(hot.size())))] : int(r.integers(N)); }; double u = r.random();
        auto now = [&](int i) { auto& s = P.stems[size_t(i)]; return Packer::Param{i, s.th, s.D, s.rm}; }; auto wrap = [&](Packer::Param& p) { if (K.crown(p.i)) p.th = clip(p.th, -56, 236); };
        auto shake = [&](int i, double k) { auto p = now(i); double sc = (r.random() < .3 ? 2.2 : .8) * k, v = r.random(); if (v < .45) p.th += r.normal() * 2 * sc; else if (v < .75) p.D = clip(p.D + r.normal() * 6 * sc, 18, 115); else p.rm = clip(p.rm + r.normal() * 8 * sc, lo(i), hi(i)); if (r.random() < .3) p.th += r.normal() * 1.2 * sc; wrap(p); par.push_back(p); };
        if (u < .70) { int i = pick(); shake(i, 1); if (r.random() < .35) { int j = i + (r.random() < .5 ? 1 : -1); if (j >= 0 && j < N) shake(j, .8); } else if (r.random() < .4) { int j = i + (r.random() < .5 ? 1 : -1); if (j >= 0 && j < N) ex.push_back(j); } }
        else if (u < .78) { int i = pick(), j = int(r.integers(N)); for (int z = 0; z < 6 && (j == i || P.stems[size_t(i)].hub != P.stems[size_t(j)].hub); z++) j = int(r.integers(N)); if (i == j || P.stems[size_t(i)].hub != P.stems[size_t(j)].hub || P.stems[size_t(i)].hub == 0 || K.anch > 0) continue; auto a = now(i), b = now(j); std::swap(a.i, b.i); a.rm = clip(a.rm, lo(a.i), hi(a.i)); b.rm = clip(b.rm, lo(b.i), hi(b.i)); par = {a, b}; }
        else if (u < .86 && G > 1) { int g = 1 + int(r.integers(G - 1)); if (!P.hubs[size_t(g)].p) continue; double d = r.normal() * 2, f = r.random() < .5 ? 1 + r.normal() * .07 : 1, a = 0; int n = 0; for (auto& s : P.stems) if (s.hub == g) a += s.th, n++; if (!n) continue; a /= n; for (int i = 0; i < N; i++) if (P.stems[size_t(i)].hub == g) { auto p = now(i); p.th = a + (p.th - a) * f + d; wrap(p); par.push_back(p); } if (P.hubs[size_t(g)].stem < 0) hp.push_back({g, P.hubs[size_t(g)].m + d, P.hubs[size_t(g)].rad}); }
        else if (u < .92 && P.crown > 0) { int g = 1 + int(r.integers(P.crown)); auto& h = P.hubs[size_t(g)]; if (!h.p || h.stem >= 0) continue; double a = 1e9, b = -1e9; for (auto& s : P.stems) if (s.hub == g) a = std::min(a, s.th), b = std::max(b, s.th); hp.push_back({g, r.random() < .5 ? (a + b) / 2 : h.m + r.normal() * 3, K.nsec > 6 && r.random() < .6 ? clip(h.rad + r.normal() * .15, 1, 2.2) : h.rad}); }
        else { ex.push_back(pick()); if (r.random() < .7) { int j = ex[0] + (r.random() < .5 ? 1 : -1); if (j >= 0 && j < N) ex.push_back(j); } }
        if (K.attempt(par, hp, ex, K.total - T * std::log(r.random() + 1e-12))) { dirty = true; if (K.total < bc - 1e-9) { bc = K.total; best = snap(); if (stop_at_first && K.fails() == 0) break; } }
    }
    P.stems = best.s; P.hubs = best.h; K.start_over();
}

Report settle(Plan& P, int seed, const Progress& cb, double effort) {
    double sc = std::min(1.92, std::sqrt(165000. / std::max(1., P.load()))); if (!P.total) sc = 1.92; sc = clip(sc, .45, 1.92); NpRandom r(uint64_t(seed + 1)); P.size(sc);
    auto E=[](const char*n,double d){auto*v=getenv(n);return v?atof(v):d;}; if (getenv("SC")) P.size(sc = E("SC",1));
    double at = 0; auto tell = [&](double b) { double a = at; at = b; return [&cb, a, b](double u) { if (cb && !cb(a + (b - a) * u)) throw Cancelled(); }; };
    const double n = (12000 + 200. * P.total) * effort; const int starts = 3; Report rep; auto dbg = [&](const char* w, const Packer& K) { if (getenv("DBG")) printf("  %s SC %.3f cost %.1f fail %d\n", w, P.SC, K.total, K.fails()); };
    std::vector<Stem> bs; std::vector<Hub> bh; std::vector<double> a0[3]; double bc = 1e300; if (P.stems.empty()) return rep;
    auto anchor = [&](Packer& K) { K.TH0 = a0[0]; K.D0 = a0[1]; K.RM0 = a0[2]; };
    for (int k = 0; k < starts; k++) { place_first(P, r); if (!k) for (auto& s : P.stems) a0[0].push_back(s.th), a0[1].push_back(s.D), a0[2].push_back(s.rm); Packer K(P); anchor(K); K.start_over(); anneal(K, r, long(n * .12), E("T0",100), 2, tell(.06 * (k + 1)), false); dbg("start", K); rep.moves += K.rep.moves; if (K.total < bc) bc = K.total, bs = P.stems, bh = P.hubs; }
    P.stems = bs; P.hubs = bh; Packer K(P); anchor(K); K.start_over(); anneal(K, r, long(n * .5), E("T1",60), .25, tell(.6), false); dbg("long", K);
    for (int k = 0; K.fails() > 0; k++) {        // still somebody without a place: a little smaller lettering
        int f = K.fails(); sc *= f <= 2 ? .975 : f <= 8 ? .95 : .91; if (sc < .40 || k > 24) throw std::runtime_error("this family does not fit on the palm sheet"); P.size(sc); K.sizes(); K.start_over(); anneal(K, r, long(n * .14), 35, .25, tell(at + (.97 - at) * .3), false); dbg("smaller", K);
    }
    tell(1)(0); rep.moves += K.rep.moves; rep.cost = K.total; rep.fail = K.fails(); return rep;
}
}  // namespace ar::nakhla
