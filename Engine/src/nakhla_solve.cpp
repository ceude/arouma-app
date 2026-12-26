// The date palm, part 2: angles and bends of the fronds, every plaque and every leaflet. A few fronds at a time are taken off the sheet, bent
// differently and filled again from the crown outwards; better or slightly worse sheets are kept while the search cools down.
#include "nakhla.h"
#include "rng.h"
#include <array>
#include <atomic>
#include <chrono>
#include <cstring>
#include <exception>
#include <thread>
namespace ar::nakhla {
namespace {
constexpr int GW = 720, GH = 860, NU = 9, NT = 25;                                                        // raster of the sheet, 1 mm cells
constexpr double UK[NU] = {.07, .17, .28, .40, .52, .64, .76, .87, .955}, RK[NU] = {.40, .76, .96, 1., 1., .96, .80, .52, .24};
// probe points of a leaflet from the stem to its tip; a long leaflet is probed at every one, a short one at every second
constexpr double UT[NT] = {.05, .085, .12, .16, .20, .24, .28, .32, .36, .40, .44, .48, .52, .56, .60, .64, .68, .72, .76, .80, .84, .875, .91, .94, .97}, RT[NT] = {.31, .45, .55, .69, .81, .90, .95, .975, .99, 1., 1., 1., 1., .995, .98, .96, .92, .86, .79, .71, .62, .51, .40, .28, .15};
constexpr double R2D = 57.29577951, BX0 = 41, BX1 = 659, BY0 = 178, BY1 = 806, FAIL = 260, ASIDE = 34;      // ASIDE: a frond leaves the stem of the father at least by this angle, or his sons would read as his brothers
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
        nsec = s + 1; for (int z = 0; z < 166; z++) taper[size_t(z)] = std::pow(std::max(0., 1 - z / 165.), 1.25); sizes();
    }
    int last = 0, nsec = 0; std::array<double, 166> taper;
    bool crown(int i) const { return P.hubs[size_t(P.stems[size_t(i)].hub)].stem < 0; }
    void sizes() {
        double S = P.SC, g = P.SCG, sm = P.small(), k = std::min(1., S); gap = .9 + .9 * (S - 1); if (S < 1) gap = std::max(.55, .9 * S); bare = 12.2 * std::max(.72, k); sibgap = 12.5 * std::max(.6, k); after = 2.4 * k; ggap = std::min(14., 264. / std::max(1, nsec) * .62); step = sm * 8 * S + 1; anch = .10 * sm; sk = std::max(.55, k); rmlo = 42 * g; rmhi = 140 * std::min(1.1, g); 
        tight = std::min(1., 26. / std::max(1, N));
        for (int i = 0; i < N; i++) {
            auto& s = P.stems[size_t(i)]; int K = 160; if (!P.full) { double L = 0; int lf = 0; for (auto& t : s.items) if (t.plaque) L += bare + 1.9 * t.a + after + 6 * k * ((lf + 1) / 2) * 2, lf = 0; else lf++; L += 6 * k * ((lf + 1) / 2) * 2; reach.resize(size_t(N)); reach[size_t(i)] = s.items.empty() ? (P.goes_on(i) ? s.gw + 45 * k : s.fork ? 12 : s.head ? 40 : 60) : L * 1.25 + 26; K = 0; } X[size_t(i)].K = K;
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
        auto& s = P.stems[size_t(i)]; auto& c = X[size_t(i)].cells; if (d > 0) { c.clear(); tick++; int K = P.full ? 164 : used(i); for (int z = crown(i) ? 8 : 3; z < K; z += 2) disk(s.x[z], s.y[z], 1.55 + sk * 2.6 * taper[size_t(z)], [&](int q) { if (stamp[size_t(q)] != tick) { stamp[size_t(q)] = tick; c.push_back(q); } }); }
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
        auto& h = P.hubs[size_t(s.hub)]; if (h.stem >= 0) { auto& f = P.stems[size_t(h.stem)]; double a = std::remainder(s.th - f.ph[int(f.rm / DS)] * R2D, 360.), d = rr(qx, qy, s.gw, s.gh, h.x, h.y, h.w, h.h); if (std::fabs(a) > 78) c += (std::fabs(a) - 78) * (std::fabs(a) - 78) * .5; if (P.goes_on(h.stem) && std::fabs(a) < ASIDE) c += (ASIDE - std::fabs(a)) * (ASIDE - std::fabs(a)) * 1.2; if (s.head && d < 13 * sk) c += (13 * sk - d) * 22; }
        return c;
    }
    /// Do two stems cross near these samples?
    static bool crossing(const Stem& u, const Stem& v, int k, int z, int Ku, int Kv, bool near) {
        const int lo = near ? 12 : 0; for (int a = std::max(lo, k - 6); a < std::min(Ku - 3, k + 6); a += 3) for (int b = std::max(lo, z - 6); b < std::min(Kv - 3, z + 6); b += 3) { double ax = u.x[a], ay = u.y[a], bx = u.x[a + 3] - ax, by = u.y[a + 3] - ay, cx = v.x[b], cy = v.y[b], dx = v.x[b + 3] - cx, dy = v.y[b + 3] - cy, q = bx * dy - by * dx; if (std::fabs(q) < 1e-9) continue; double s = ((cx - ax) * dy - (cy - ay) * dx) / q, t = ((cx - ax) * by - (cy - ay) * bx) / q; if (s >= 0 && s <= 1 && t >= 0 && t <= 1) return true; } return false;
    }
    double pair(int i, int j) {                                 // i < j
        auto& a = P.stems[size_t(i)]; auto& b = P.stems[size_t(j)]; auto& A = X[size_t(i)]; auto& B = X[size_t(j)]; bool same = a.hub == b.hub && a.hub != 0, kin = P.hubs[size_t(b.hub)].stem == i || P.hubs[size_t(a.hub)].stem == j; double c = 0; int ka = int(a.rm / DS), kb = int(b.rm / DS), Ka = used(i), Kb = used(j);
        if (a.head && b.head && !kin) { double d = rr(a.x[ka], a.y[ka], a.gw, a.gh, b.x[kb], b.y[kb], b.gw, b.gh), need = same ? sibgap : 9 * sk; if (d < need) c += (need - d) * 22; }
        if (b.head && P.hubs[size_t(a.hub)].stem != j && A.box.grown(4).hits({b.x[kb] - b.gw, b.y[kb] - b.gh, b.x[kb] + b.gw, b.y[kb] + b.gh})) c += under(plate_gap(a, std::min(150, Ka), b.x[kb], b.y[kb], b.gw, b.gh));
        if (a.head && P.hubs[size_t(b.hub)].stem != i && B.box.grown(4).hits({a.x[ka] - a.gw, a.y[ka] - a.gh, a.x[ka] + a.gw, a.y[ka] + a.gh})) c += under(plate_gap(b, std::min(150, Kb), a.x[ka], a.y[ka], a.gw, a.gh));
        bool near = same || kin || (a.hub == 0 && b.hub == 0); if (A.box.grown(15).hits(B.box)) {
            auto run = [&](const Stem& u, const Stem& v, int Ku, int Kv) { double w = 0; bool cut = false; for (int k = near ? 20 : 6; k < std::min(152, Ku); k += 6) { double s = k * DS, need = (near ? std::min(11., s * .13) : std::min(15., 6 + s * .12)) * tight, m = 1e9; int zm = 0; for (int z = near && !kin ? 16 : 0; z < Kv; z += 4) { double dx = u.x[k] - v.x[z], dy = u.y[k] - v.y[z], d = dx * dx + dy * dy; if (d < m) m = d, zm = z; else if (d > m + 40000) break; } m = std::sqrt(m); if (m < 7 && !cut && crossing(u, v, k, zm, std::min(Ku, 135), std::min(Kv, 135), near)) cut = true, w += 340; if (m < need) w += (need - m) * (need - m) * .7; } return w; };
            c += kin && P.hubs[size_t(a.hub)].stem == j ? run(a, b, Ka, Kb) : kin || !P.full ? run(b, a, Kb, Ka) : run(a, b, Ka, Kb); }
        if (sec[size_t(i)] >= 0 && sec[size_t(j)] >= 0) { int gd = sec[size_t(j)] - sec[size_t(i)]; if (gd <= 1) { double d = b.th - a.th, need = gd ? ggap : 6.5 * tight; if (d < need) c += (need - d) * (need - d) * 3; } }
        else if (same) { double d = P.aside(j) - P.aside(i); if (d < 16) c += (16 - d) * (16 - d) * 1.5; }      // brothers keep their order
        return c;
    }
    double hubpair(int g, int h) const { auto &a = P.hubs[size_t(g)], &b = P.hubs[size_t(h)]; if (!a.p || !b.p || a.stem >= 0 || b.stem >= 0) return 0; double d = rr(a.x, a.y, a.w, a.h, b.x, b.y, b.w, b.h), n = 7 * sk; return d < n ? (n - d) * 25 : 0; }
    double hubself(int g) const {       // a son's plaque stays in the middle of his fronds
        auto& h = P.hubs[size_t(g)]; if (!h.p || h.stem >= 0) return 0; double a = 1e9, b = -1e9; for (auto& s : P.stems) if (s.hub == g) a = std::min(a, s.th), b = std::max(b, s.th); double d = h.m - (a + b) / 2, c = d * d * .4 + (h.rad - 1) * 30;
        if (double on = 32 + .3 * h.w - std::fabs(h.x - HX); on > 0 && h.y > HY + 12) c += on * 40;      // beside the trunk, not on it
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
            const int fine = t.a > 40 ? 1 : 2; double L = t.a, W = t.b, best = 1e9, bdl = 0, bth = 0; int bsd = -1; bool first = r->nx == 0 || afterp; double smin = first ? std::max(r->cur[0], 0.) : r->last + step;
            for (int sd = 0; sd < 2; sd++) {
                int sg = sd == 0 ? 1 : -1; double st = std::max(r->cur[sd], smin);
                for (double u = std::ceil(st / DS - 1e-6) * DS; u < SM && u < best - 1e-6; u += DS) {
                    int k = int(u / DS + .01); double p = s.ph[k], bx = s.x[k], by = s.y[k], pref = 54 - 18 * std::min(1., std::max(0., (u - 100) / 220)); if (r->pdl[sd] > 0) pref = .35 * pref + .65 * r->pdl[sd]; bool ok = false;
                    for (int q = 0; q < 13 && !ok; q++) {
                        double dl = pref + ((q & 1) ? 1 : -1) * ((q + 1) / 2) * 5.; if (dl < 24 || dl > 80) continue; double a = p + sg * dl / R2D, tilt = std::fmod(a * R2D + 90 + 3600, 180) - 90; if (std::fabs(tilt) > 62) continue; double ux = std::cos(a), uy = -std::sin(a), fx = -sg * uy, fy = sg * ux, nx = -uy, ny = ux; bool bad = false; if (L > 55) for (double v : {.012, .03}) if (double x = bx + ux * (1 + v * L), y = by + uy * (1 + v * L), c = v * 80; hit(x, y, i + 1) || hit(x + nx * c, y + ny * c, i + 1) || hit(x - nx * c, y - ny * c, i + 1)) { bad = true; break; }      // the foot of a long leaflet
                        if (bad) continue;
                        for (int e = NT - 1; e >= 0; e -= fine) { double B = -1.8 * 4 * UT[e] * (1 - UT[e]), c = RT[e] * W / 2, x = bx + ux * (1 + UT[e] * L) + fx * B, y = by + uy * (1 + UT[e] * L) + fy * B; if (x - c < BX0 || x + c > BX1 || y - c < BY0 || y + c > BY1 || hit(x + nx * c, y + ny * c, i + 1) || hit(x - nx * c, y - ny * c, i + 1) || hit(x, y, i + 1) || hit(x + nx * c * .5, y + ny * c * .5, i + 1) || hit(x - nx * c * .5, y - ny * c * .5, i + 1)) { bad = true; break; } }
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
    struct Snap { std::vector<Stem> s; std::vector<Hub> h; std::vector<int> placed; Vec grow; double SC = 0; };
    Snap snap() const { Snap z{P.stems, P.hubs, {}, {}, P.SC}; for (auto& x : X) z.placed.push_back(x.placed), z.grow.push_back(x.grow); return z; }
    /// Exactly the sheet of the snapshot: the names keep their places, nothing is hung again.
    void put_back(const Snap& z) {
        P.size(z.SC); sizes(); P.stems = z.s; P.hubs = z.h; start_over(false); for (int i = 0; i < N; i++) { auto& x = X[size_t(i)]; x.grow = z.grow[size_t(i)]; for (int k = 0; k < z.placed[size_t(i)]; k++) item(i, P.stems[size_t(i)].items[size_t(k)]); x.placed = z.placed[size_t(i)]; } total = sum();
    }
    void start_over(bool hang = true) {
        std::fill(GP.begin(), GP.end(), uint8_t(0)); GL = GO = GS = GP; std::fill(GI.begin(), GI.end(), uint16_t(0)); for (auto& x : X) x.ink.clear(), x.placed = 0; for (auto& o : obs) disk(o[0], o[1], o[2], [&](int c) { GP[size_t(c)]++; }); P.curves(); std::vector<int> A; total = 0;
        for (int g = 1; g < G; g++) hub(g, 1); for (int i = 0; i < N; i++) { head(i, 1); stem(i, 1); X[size_t(i)].U = unary(i); A.push_back(i); } for (int i = 0; i < N; i++) for (int j = i + 1; j < N; j++) PC[size_t(i * N + j)] = pair(i, j); if (hang) grow(A, 0, 1e300); hubs2 = hubcost(); total = sum();
    }
    double sum() const { double c = hubs2; for (int i = 0; i < N; i++) { c += X[size_t(i)].U + X[size_t(i)].grow; for (int j = i + 1; j < N; j++) c += PC[size_t(i * N + j)]; } return c; }
    /// Stems that would be seen to cross or to run behind a foreign plaque, brothers out of order, a father and his son in one line: each counts like a name without a place. `who` collects the fronds.
    int clashes(std::vector<int>* who = nullptr) const {
        int n = 0; std::vector<Pts> L; std::vector<Box> B; for (int i = 0; i < N; i++) {
            auto& s = P.stems[size_t(i)]; double l = s.head ? s.rm + s.gw : 60; for (auto& t : s.items) if (t.s > 0) l = std::max(l, t.plaque ? t.s + t.a : t.s); if (s.fork && s.items.empty() && !P.goes_on(i)) l = s.rm - 8; int f = P.hubs[size_t(s.hub)].stem; if (f >= 0 && P.goes_on(f) && std::fabs(P.aside(i)) < ASIDE - 10) { n++; if (who) who->push_back(i), who->push_back(i); } int K = std::min(M, int((l + 10) / DS)); Box b; for (int k = 0; k < K; k += 3) b.add(V2{s.x[k], s.y[k]}); b = b.grown(5);
            auto test = [&](double x, double y, double w, double h) { if (b.hits({x - w, y - h, x + w, y + h}) && plate_gap(s, K, x, y, w, h) < .9) { n++; if (who) who->push_back(i), who->push_back(i); } };
            for (int g = 1; g < G; g++) if (P.hubs[size_t(g)].p && P.hubs[size_t(g)].stem < 0 && g != s.hub) { auto& h = P.hubs[size_t(g)]; test(h.x, h.y, h.w, h.h); } for (int j = 0; j < N; j++) { auto& o = P.stems[size_t(j)]; if (j == i || !o.head || P.hubs[size_t(s.hub)].stem == j) continue; int k = int(o.rm / DS); test(o.x[k], o.y[k], o.gw, o.gh); }
            Pts c; for (int k = 0; k < K; k += 2) c.push_back({s.x[k], s.y[k]}); L.push_back(std::move(c)); B.push_back(b);
        }
        for (int i = 0; i < N; i++) for (int j = i + 1; j < N; j++) {      // two stems that cross; close to a common beginning they lie under the plaque
            if (P.disorder(i, j)) { n++; if (who) who->push_back(i), who->push_back(j); continue; }
            if (!B[size_t(i)].hits(B[size_t(j)])) continue; auto &a = P.stems[size_t(i)], &b = P.stems[size_t(j)]; bool same = a.hub == b.hub, up = P.hubs[size_t(a.hub)].stem == j, dn = P.hubs[size_t(b.hub)].stem == i; size_t f = same || up ? 6 : 0, g = same || dn ? 6 : 0; auto &u = L[size_t(i)], &v = L[size_t(j)]; if (f + 1 >= u.size() || g + 1 >= v.size()) continue;
            if (lines_cross(Pts(u.begin() + long(f), u.end()), Pts(v.begin() + long(g), v.end()))) { n++; if (who) who->push_back(i), who->push_back(j); }
        }
        return n;
    }
    int wrong() const { return fails() + clashes(); }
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
    std::vector<double> g(size_t(N), 0); double cap = P.full ? 60 : 110; const std::vector<double> w0 = w; for (auto& v : w) v = std::min(v, cap) * .62 * (1 - .8 * sm) + 7; Vec deg_(size_t(N), 0); for (size_t a = 1; a < c.size(); a++) { bool nw = P.stems[size_t(c[a])].hub != P.stems[size_t(c[a - 1])].hub || P.stems[size_t(c[a])].hub == 0; g[size_t(c[a])] = g[size_t(c[a - 1])] + (w[size_t(c[a])] + w[size_t(c[a - 1])]) / 2 + (nw ? 9 : 0); }
    double t0 = c.size() < 16 ? -42 : -46, t1 = c.size() < 16 ? 264 : 272, end = c.empty() ? 1 : std::max(1e-9, g[size_t(c.back())]); int run = 0;
    for (size_t a = 0; a < c.size(); a++) { auto& s = P.stems[size_t(c[a])]; double t = t0 + t1 * g[size_t(c[a])] / end; deg_[size_t(c[a])] = t1 * w[size_t(c[a])] / end; run = a && P.stems[size_t(c[a - 1])].hub == s.hub ? run + 1 : 0; s.D = 26 + 40 * std::fabs(std::cos(rad(t))); s.th = t + r.normal(0, 1.5); s.rm = P.SCG * (run % 2 ? 92 : 52); if (s.fork) s.rm = 105 + r.normal(0, 14); }
    for (size_t g2 = 1; g2 < P.hubs.size(); g2++) { auto& h = P.hubs[g2]; if (h.stem >= 0 || !h.p) continue; double a = 1e9, b = -1e9; for (auto& s : P.stems) if (s.hub == int(g2)) a = std::min(a, s.th), b = std::max(b, s.th); h.m = (a + b) / 2; h.rad = 1; }
    P.curves();
    for (size_t g2 = 1; g2 < P.hubs.size(); g2++) { auto& h = P.hubs[g2]; if (h.stem < 0) continue; std::vector<int> k; double W = 0; for (int i = 0; i < N; i++) if (P.stems[size_t(i)].hub == int(g2)) k.push_back(i), W += w[size_t(i)]; P.curves(); auto& f = P.stems[size_t(h.stem)]; double d = f.ph[int(f.rm / DS)] * 57.29577951, most = double(k.size() - 1), mine = deg_[size_t(h.stem)], sp = clip(mine * 1.5, most * 8, std::min(140., most * 34)), at = 0; int q = 0;      // the fan of a fork stays in its own sector of the crown
        const bool on = P.goes_on(h.stem); int n = int(k.size()), left = n / 2; if (on && n % 2) { double turn = P.hubs[size_t(f.hub)].stem >= 0 ? std::remainder(f.th - P.stems[size_t(P.hubs[size_t(f.hub)].stem)].ph[int(P.stems[size_t(P.hubs[size_t(f.hub)].stem)].rm / DS)] * 57.29577951, 360.) : std::cos(rad(d)); if ((turn > 0) != (r.random() < .25)) left++; }      // where the father's own stem goes on, his sons leave to both sides; an only one turns the other way than his father did
        for (int i : k) { auto& s = P.stems[size_t(i)]; double m = (at + w[size_t(i)] / 2) / W - .5; at += w[size_t(i)]; s.th = on ? d + (q < left ? -44 - 30 * (left - 1 - q) : 44 + 30 * (q - left)) + r.normal(0, 3) : d + sp * m + r.normal(0, 2); deg_[size_t(i)] = std::max(sp, on ? 24. : 0.) * w[size_t(i)] / W; s.D = 24 + 16 * std::fabs(std::cos(rad(s.th))); s.rm = P.SCG * (q++ % 2 ? 66 : 48); } }
    P.curves();
}

static void anneal(Packer& K, NpRandom& r, long moves, double T0, double T1, const std::function<void(double)>& tell) {
    Plan& P = K.P; int N = K.N, G = K.G; Packer::Snap best = K.snap(); double bc = K.total; std::vector<int> hot, bad; bool dirty = true;
    auto lo = [&](int i) { return K.crown(i) ? K.rmlo : K.rmlo * .92; }; auto hi = [&](int i) { return P.stems[size_t(i)].hub == 0 ? 200. : P.stems[size_t(i)].fork ? std::max(170., K.rmhi) : K.rmhi; };
    for (long q = 0; q < moves; q++) {
        double u0 = double(q) / double(moves), T = T0 * std::pow(1 - u0, 2.) + T1; if ((q & 63) == 0) { tell(u0); bad.clear(); K.clashes(&bad); } if (dirty) { hot.clear(); for (int i = 0; i < N; i++) if (K.X[size_t(i)].placed < int(P.stems[size_t(i)].items.size())) for (int d : {0, 0, 1, -1}) if (i + d >= 0 && i + d < N) hot.push_back(i + d); hot.insert(hot.end(), bad.begin(), bad.end()); dirty = false; }
        std::vector<Packer::Param> par; std::vector<Packer::HubP> hp; std::vector<int> ex; auto pick = [&] { return !hot.empty() && r.random() < .45 ? hot[size_t(r.integers(int64_t(hot.size())))] : int(r.integers(N)); }; double u = r.random();
        auto now = [&](int i) { auto& s = P.stems[size_t(i)]; return Packer::Param{i, s.th, s.D, s.rm}; }; auto wrap = [&](Packer::Param& p) { if (K.crown(p.i)) p.th = clip(p.th, -56, 236); };
        auto shake = [&](int i, double k) { auto p = now(i); double sc = (r.random() < .3 ? 2.2 : .8) * k, v = r.random(); if (v < .45) p.th += r.normal() * 2 * sc; else if (v < .75) p.D = clip(p.D + r.normal() * 6 * sc, 18, 115); else p.rm = clip(p.rm + r.normal() * 8 * sc, lo(i), hi(i)); if (r.random() < .3) p.th += r.normal() * 1.2 * sc; wrap(p); par.push_back(p); };
        if (!bad.empty() && r.random() < .22) {      // two stems that cross need a leap, not a nudge
            size_t b = size_t(r.integers(int64_t(bad.size()))); int i = bad[b], j = bad[b ^ 1 && (b ^ 1) < bad.size() ? b ^ 1 : b]; if (i != j && P.disorder(i, j) && r.random() < .6) { auto a = now(i), c = now(j); std::swap(a.th, c.th); std::swap(a.D, c.D); par = {a, c}; }
            else { auto p = now(i); p.th += r.normal() * 16; p.D = clip(p.D + r.normal() * 14, 18, 115); p.rm = clip(p.rm + r.normal() * 14, lo(i), hi(i)); wrap(p); par.push_back(p); }
        }
        else if (u < .70) { int i = pick(); shake(i, 1); if (r.random() < .35) { int j = i + (r.random() < .5 ? 1 : -1); if (j >= 0 && j < N) shake(j, .8); } else if (r.random() < .4) { int j = i + (r.random() < .5 ? 1 : -1); if (j >= 0 && j < N) ex.push_back(j); } }
        else if (u < .76) { int i = pick(); for (int z = 0; z < 6 && K.crown(i); z++) i = int(r.integers(N)); if (K.crown(i)) continue; auto p = now(i); p.th -= 2 * P.aside(i); double y = p.th - P.stems[size_t(i)].th; bool ok = true; for (int j = 0; j < N; j++) if (j != i && P.stems[size_t(j)].hub == P.stems[size_t(i)].hub && (P.aside(j) - P.aside(i)) * (P.aside(j) - P.aside(i) - y) < 0) ok = false; if (!ok) continue; par.push_back(p); }      // over to the other side of the father's stem, but past no brother
        else if (u < .86 && G > 1) { int g = 1 + int(r.integers(G - 1)); if (!P.hubs[size_t(g)].p) continue; double d = r.normal() * 2, f = r.random() < .5 ? 1 + r.normal() * .07 : 1, a = 0; int n = 0; for (auto& s : P.stems) if (s.hub == g) a += s.th, n++; if (!n) continue; a /= n; for (int i = 0; i < N; i++) if (P.stems[size_t(i)].hub == g) { auto p = now(i); p.th = a + (p.th - a) * f + d; wrap(p); par.push_back(p); } if (P.hubs[size_t(g)].stem < 0) hp.push_back({g, P.hubs[size_t(g)].m + d, P.hubs[size_t(g)].rad}); }
        else if (u < .92 && P.crown > 0) { int g = 1 + int(r.integers(P.crown)); auto& h = P.hubs[size_t(g)]; if (!h.p || h.stem >= 0) continue; double a = 1e9, b = -1e9; for (auto& s : P.stems) if (s.hub == g) a = std::min(a, s.th), b = std::max(b, s.th); hp.push_back({g, r.random() < .5 ? (a + b) / 2 : h.m + r.normal() * 3, K.nsec > 6 && r.random() < .6 ? clip(h.rad + r.normal() * .15, 1, 2.2) : h.rad}); }
        else { ex.push_back(pick()); if (r.random() < .7) { int j = ex[0] + (r.random() < .5 ? 1 : -1); if (j >= 0 && j < N) ex.push_back(j); } }
        if (K.attempt(par, hp, ex, K.total - T * std::log(r.random() + 1e-12))) { dirty = true; if (K.total < bc - 1e-9) { bc = K.total; best = K.snap(); } }
    }
    K.put_back(best);
}

/// One complete search with its own random numbers: some starts, a long cooling run, smaller lettering until everybody hangs, then larger step by step as long as that works.
static void search(Plan& P, uint64_t seed, double sc, double effort, const std::function<void(double)>& tell, Report& rep) {
    NpRandom r(seed); P.size(sc); const double n = std::max(9000., (12000 + 200. * P.total) * .30) * effort * clip(1 - .015 * (double(P.stems.size()) - 26), .8, 1) * clip(1.15 - P.total / 450., .62, 1),      // a step costs more in a large family
         all = n * 2.6; double done = 0;
    auto run = [&](Packer& K, double share, double T0, double T1) { double a = done, m = n * share; done += m; anneal(K, r, long(m), T0, T1, [&, a, m](double u) { tell(std::min(.98, (a + m * u) / all)); }); };
    std::vector<Stem> bs; std::vector<Hub> bh; Vec a0[3]; double bc = 1e300; auto anchor = [&](Packer& K) { K.TH0 = a0[0]; K.D0 = a0[1]; K.RM0 = a0[2]; };
    for (int k = 0; k < 3; k++) { place_first(P, r); if (!k) for (auto& s : P.stems) a0[0].push_back(s.th), a0[1].push_back(s.D), a0[2].push_back(s.rm); Packer K(P); anchor(K); K.start_over(); run(K, .12, 100, 2); rep.moves += K.rep.moves; if (K.total < bc) bc = K.total, bs = P.stems, bh = P.hubs; }
    P.stems = bs; P.hubs = bh; Packer K(P); anchor(K); K.start_over(); run(K, P.full ? .5 : .3, 60, .25); auto resize = [&](double q) { P.size(q); K.sizes(); K.start_over(); };
    for (int k = 0; K.wrong() > 0; k++) { int f = K.wrong(), out = K.fails(); sc *= !out && k < 3 ? 1 : f <= 2 ? .975 : f <= 8 ? .95 : .90; if (sc < .36 || k > 24 || done > all * 1.5) { rep.fail = f; rep.homeless = out; rep.cost = K.total; return; } if (k % 7 == 6) { place_first(P, r); resize(sc); run(K, .20, 100, .25); } else { resize(sc); run(K, .14, 35, .25); } }
    const double until = std::max(all * .92, done + all * .5);      // growing has its own share, however long the way down was
    for (double up = 1.05; done < until;) {
        if (up < 1.009) {      // stuck: another arrangement at the same size, then on
            auto z = K.snap(); run(K, .24, 55, .25); if (K.wrong()) K.put_back(z); up = 1.03; if (done > until) break;
        }
        double q = std::min(P.most, sc * up); if (q <= sc) break; auto z = K.snap(); resize(q); run(K, .13, 30, .25);
        if (K.wrong() == 0) { sc = q; up = std::min(1.14, 1 + (up - 1) * 1.4); continue; } K.put_back(z); up = 1 + (up - 1) * .6;
    }
    { auto z = K.snap(); run(K, .13, 10, .2); if (K.wrong()) K.put_back(z); } rep.moves += K.rep.moves; rep.cost = K.total; rep.fail = K.wrong();
}

Report settle(Plan& P, int seed, const Progress& cb, const std::function<int(const Plan&)>& judge, double effort) {
    if (P.stems.empty()) return {}; double sc = std::min(P.most, std::sqrt(165000. / std::max(1., P.load()))); if (!P.total) sc = P.most; sc = clip(sc * (P.full ? .85 : .64), .42, P.most);
    // several searches side by side; only this thread talks to the caller, and the choice does not depend on who is ready first
    const int W = 3; Plan best, near; Report out, nr; int bf = 1 << 30, nf = 1 << 30; long moves = 0; double from = 0;
    for (int round = 0; round < 3 && bf > 0; round++) {
        double to = from + (1 - from) * .85; std::vector<Plan> q(W, P); std::vector<Report> rep(W); std::vector<std::exception_ptr> err(W); std::atomic<bool> stop{false}; std::atomic<int> left{W - 1};
        auto job = [&](int w) { try { search(q[size_t(w)], uint64_t(seed) * 64 + uint64_t(round * W + w) + 1, sc, effort, [&, w](double u) { if (w == 0 && cb && !cb(from + (to - from) * u)) stop = true; if (stop) throw Cancelled(); }, rep[size_t(w)]); } catch (...) { err[size_t(w)] = std::current_exception(); stop = true; } if (w) left--; };
        std::vector<std::thread> T; for (int w = 1; w < W; w++) T.emplace_back(job, w); job(0); while (left > 0) { std::this_thread::sleep_for(std::chrono::milliseconds(15)); if (cb && !stop && !cb(to)) stop = true; } for (auto& t : T) t.join();
        if (stop) { for (auto& e : err) if (e) { try { std::rethrow_exception(e); } catch (Cancelled&) {} } throw Cancelled(); }
        std::vector<int> O(W); for (int w = 0; w < W; w++) O[size_t(w)] = w, moves += rep[size_t(w)].moves; std::stable_sort(O.begin(), O.end(), [&](int a, int b) { auto &x = rep[size_t(a)], &y = rep[size_t(b)]; if ((x.fail > 0) != (y.fail > 0)) return y.fail > 0; double d = q[size_t(a)].SC - q[size_t(b)].SC; return std::fabs(d) > 1e-9 ? d > 0 : x.cost < y.cost; });
        for (int w : O) if (rep[size_t(w)].fail && !rep[size_t(w)].homeless && bf == 1 << 30) { int f = judge ? judge(q[size_t(w)]) : rep[size_t(w)].fail; if (f < nf) nf = f, near = q[size_t(w)], nr = rep[size_t(w)]; }      // everybody has a place, but two stems meet somewhere: better than no sheet
        for (int w : O) { if (rep[size_t(w)].fail) continue; int f = judge ? judge(q[size_t(w)]) : 0; if (f < bf) bf = f, best = q[size_t(w)], out = rep[size_t(w)]; if (!f) break; }      // the largest lettering whose finished drawing has no fault
        from = to; sc = clip((bf < 1 << 30 ? best.SC : sc) * .95, .42, P.most);
    }
    if (bf == 1 << 30) { if (nf == 1 << 30) throw TooLarge(); best = near; out = nr; } P = std::move(best); out.moves = moves; if (cb && !cb(1)) throw Cancelled(); return out;
}
}  // namespace ar::nakhla
