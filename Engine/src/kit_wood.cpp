// Bark, roots and the unnamed foliage of the painted trees.
#include "kit.h"
#include <algorithm>
#include <array>
#include <map>
namespace ar::kit {
static const double LN = std::sqrt(.55 * .55 + .62 * .62 + .56 * .56), LX = -.55 / LN, LY = -.62 / LN, LZ = .56 / LN;
static double maxv(const Vec& v) { double m = -1e300; for (double x : v) m = std::max(m, x); return m; }
static double mean(const Vec& v) { return sum(v) / double(v.size()); }
static Pts normals(const Pts& C, double sg) { Pts N; for (V2 d : gradient(C)) { d = d / (d.len() + 1e-9); N.push_back({-d.y * sg, d.x * sg}); } return N; }
static Pts bezier(V2 a, V2 b, V2 c, V2 d, int n) { Pts o; for (double t : linspace(0, 1, n)) { double u = 1 - t; o.push_back(a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t)); } return o; }
Wood wood_of(const Limb& b) { return {b.C, b.N, b.r, b.trunk, b.across, int(b.p->w8), b.p->id}; }
std::vector<Wood> buttress(V2 base, double tr, double flare, double spread, double drop, int W, int64_t seed) {   // roots start as slivers up on the trunk, swell, then run out and dive
    NpRandom rnd{uint64_t(seed)}; std::vector<Wood> out; double half = tr * (1 + flare); auto add = [&](const Pts& C, const Vec& r, int w) { Wood b; b.C = C; b.N = normals(C, -1); b.r = r; b.trunk.assign(C.size(), 0); b.across.assign(C.size(), 0); b.w8 = w; b.key = int(out.size()) * 5 + 2; out.push_back(std::move(b)); };
    Vec U = linspace(-.96, .96, W); std::stable_sort(U.begin(), U.end(), [](double a, double b) { return -std::abs(a) < -std::abs(b); });
    for (double u : U) {
        u += rnd.normal(0, .03); double sd = u > 0 ? 1 : -1, au = std::abs(u), far = std::pow(au, .75) * spread * rnd.uniform(.82, 1.1) + 18, dp = drop * (1.1 - au * .75) * rnd.uniform(.8, 1.2), up = rnd.uniform(48, 88) * (1.15 - au * .4);
        V2 A{base.x + u * tr * .93, base.y - up}, M{base.x + u * half * 1.02, base.y - 2}, E{base.x + u * half + sd * far * .92, base.y + dp}, k{u * .75, 1.0}; double L = (E - M).len(); Pts a = bezier(A, A + V2{0, up * .45}, M - k * up * .28, M, 20), b = bezier(M, M + k * L * .22, E - V2{sd, .10 + .3 * (1 - au)} * L * .42, E, 20); a.pop_back(); a.insert(a.end(), b.begin(), b.end());
        Pts C = resample(a, 44).first; Vec s = linspace(0, 1, 44), r; double ph = rnd.uniform(0, 6); const double pk = .34; for (size_t i = 0; i < 44; i++) { if (s[i] > .35) C[i].y += std::sin((s[i] - .35) * 14 + ph) * 1.8; r.push_back((half * 2 / W * .72) * (s[i] < pk ? std::pow(std::sin(s[i] / pk * M_PI / 2), 1.2) : std::pow(clip(1 - (s[i] - pk) / (1 - pk), 0, 1), .85)) + .12); } add(C, r, 12);
        for (int q = 0; q < 2; q++) { size_t i = size_t(rnd.integers(22, 34)); int s2 = rnd.choice(std::vector<int>{-1, 1}); double lt = rnd.uniform(22, 56); V2 D = C[i + 1] - C[i]; D = D / D.len(); V2 Nn{D.y, -D.x}; Pts P; Vec w; for (double t : linspace(0, 1, 14)) { P.push_back(C[i] + (D * .85 + Nn * s2 * .45) * lt * t + V2{0, t * t * lt * .2}); w.push_back(r[i] * .5 * std::pow(1 - t, .9) + .1); } add(P, w, 4); }
    }
    return out;
}
static Path strip(const Pts& C, const Pts& N, const Vec& o, const Vec& w, int a, int b) { Pts p; p.reserve(size_t(2 * (b - a))); for (int i = a; i < b; i++) p.push_back(C[size_t(i)] + N[size_t(i)] * (o[size_t(i)] - w[size_t(i)] / 2)); for (int i = b; i-- > a;) p.push_back(C[size_t(i)] + N[size_t(i)] * (o[size_t(i)] + w[size_t(i)] / 2)); return poly(p); }
static std::vector<int> cuts(int n, int seg) { std::vector<int> o; for (double v : linspace(0, n - 1, seg + 1)) o.push_back(int(pyround(v))); return o; }
void hwood(Rec& c, const std::vector<Wood>& br, const WoodLook& K) {   // brush-drawn bark: bundles of uneven width, ink contour, broken strokes
    constexpr uint8_t Bark = InColor | InFoil | InRelief; NpRandom rnd{uint64_t(K.seed)}; std::vector<const Wood*> ord; for (auto& b : br) ord.push_back(&b); std::vector<std::pair<bool, double>> key; std::map<const Wood*, std::pair<bool, double>> ky; for (auto* b : ord) ky[b] = {maxv(b->trunk) > 0, maxv(b->r)};
    std::stable_sort(ord.begin(), ord.end(), [&](auto* a, auto* b) { return ky[a] < ky[b]; });
    for (auto* bp : ord) {
        const Wood& b = *bp; const Pts &C = b.C, &N = b.N; const Vec& r = b.r; const int n = int(C.size()); const size_t nn = size_t(n); Vec t = linspace(0, 1, n), env(nn), zero(nn, 0.0), w(nn), o(nn); double rmax = maxv(r); bool big = rmax > 2.2; for (size_t i = 0; i < nn; i++) env[i] = std::pow(std::max(0.0, std::sin(M_PI * t[i])), .7);
        int seg = big ? std::max(1, std::min(14, n / 5)) : 2; auto cut = cuts(n, seg); double ph[4]; for (auto& v : ph) v = rnd.uniform(0, 6.28);
        for (size_t i = 0; i < nn; i++) w[i] = 2 * (r[i] + clip(.22 + .16 * std::sin(9 * t[i] + ph[2]) + .10 * std::sin(23 * t[i] + ph[3]), .08, 1) * (big ? 1 : .7)); c.setdir(0, .3); c.fill(ribbon(C, N, zero, w), K.outline); for (size_t i = 0; i < nn; i++) w[i] = 2 * r[i];
        for (size_t q = 0; q + 1 < cut.size(); q++) { int a = cut[q], e = cut[q + 1], b2 = std::min(n, e + 2), i = (a + e) / 2; V2 d = C[size_t(std::min(n - 1, i + 1))] - C[size_t(std::max(0, i - 1))]; c.setdir(d.ang(), pymod(b.w8 * .137 + .1 * (b.key % 7), 1)); c.fill(strip(C, N, zero, w, a, b2), K.cols[1]); }
        int m = int(clip(2 * median(r) / K.strand, 3, 110)); Vec wd(static_cast<size_t>(m)), ed{0}; for (auto& v : wd) v = rnd.gamma(2.2, 1); for (auto& v : wd) v += .25; double tot = sum(wd), acc = 0; for (double v : wd) ed.push_back(acc += v); for (auto& v : ed) v = v / tot * 2 - 1;
        Vec uu(nn), tw(nn);
        for (int k = 0; k < m; k++) {
            double u = (ed[size_t(k)] + ed[size_t(k) + 1]) / 2; for (size_t i = 0; i < nn; i++) uu[i] = clip(u + env[i] * (.06 * std::sin(5 * t[i] + 3 * u + ph[0]) + .03 * std::sin(11 * t[i] - 5 * u + ph[1])), -.985, .985);
            double dn = rnd.normal(0, K.rough); if (rnd.random() < .15) dn -= .26; double f = (ed[size_t(k) + 1] - ed[size_t(k)]) * rnd.uniform(.85, 1.25), p6 = rnd.uniform(0, 6); for (size_t i = 0; i < nn; i++) { tw[i] = f * r[i] * (1 + .18 * std::sin(13 * t[i] + p6)); o[i] = uu[i] * r[i]; }
            std::vector<int> cu; Vec nz;
            if (big) { int s2 = std::min(n - 1, std::max(2, int(seg * 1.7))); Vec p = linspace(0, n - 1, s2 + 1); for (int i = 1; i < s2; i++) p[size_t(i)] += rnd.uniform(-.42, .42) * (n - 1) / s2; for (double v : p) cu.push_back(int(pyround(clip(v, 0, n - 1)))); std::sort(cu.begin(), cu.end()); cu.erase(std::unique(cu.begin(), cu.end()), cu.end()); Vec g = rnd.normal(0, .035, 5); nz = interp(linspace(0, 1, int(cu.size())), linspace(0, 1, 5), g); }
            else { cu = cut; nz = rnd.normal(0, .03, int(cut.size())); }
            for (size_t z_ = 0; z_ + 1 < cu.size(); z_++) {
                if (big && rnd.random() < .03) continue; int a = cu[z_], e = cu[z_ + 1], b2 = std::min(n, e + 2); size_t i = size_t((a + e) / 2); V2 q = N[i] * uu[i]; double z = std::sqrt(std::max(0.0, 1 - uu[i] * uu[i])), lam = std::max(0.0, q.x * LX + q.y * LY + z * LZ);
                if (b.trunk[i] > 0) { double ug = clip(b.across[i] + uu[i] * r[i] / 40, -1, 1), lg = std::max(0.0, ug * LX + std::sqrt(1 - ug * ug) * LZ * 1.5); lam = lam * (1 - b.trunk[i] * .62) + lg * b.trunk[i] * .62; }
                c.fill(strip(C, N, o, tw, a, b2), ramp(K.cols, .03 + .88 * std::pow(lam, 1.3) * K.bright + dn + nz[z_]), 1, Bark);
            }
        }
        if (K.cracks > 0 && rmax > 2.4) {
            double L = line_len(C); Vec cx, cy, nx, ny; for (size_t i = 0; i < nn; i++) { cx.push_back(C[i].x); cy.push_back(C[i].y); nx.push_back(N[i].x); ny.push_back(N[i].y); }
            for (int q = 0, Q = int(K.cracks * L * mean(r) / 26); q < Q; q++) {
                double u = rnd.uniform(-.93, .93), a = rnd.uniform(0, .88), e = std::min(1.0, a + rnd.uniform(10, 55) / L); Pts CC, NN; Vec s = linspace(a, e, 12), R = interp(s, t, r), E = interp(s, t, env), oo, ww; for (double v : s) { CC.push_back({interp(v, t, cx), interp(v, t, cy)}); NN.push_back({interp(v, t, nx), interp(v, t, ny)}); }
                double f = rnd.uniform(.2, 1.2) * std::min(1.0, mean(R) / 14 + .3); Vec l = linspace(0, 1, 12); for (size_t i = 0; i < 12; i++) { oo.push_back((u + E[i] * .06 * std::sin(5 * s[i] + 3 * u + ph[0]) + .014 * std::sin(40 * s[i] + ph[2])) * R[i]); ww.push_back(std::max(0.0, std::sin(M_PI * std::pow(l[i], .8))) * f); }
                bool dk = rnd.random() < .72; c.fill(ribbon(CC, NN, oo, ww), dk ? K.cols.front() : K.cols.back(), dk ? .92 : .6, Bark);
            }
        }
        if (b.w8 && !K.gold.empty()) for (int q = 0, M = std::max(1, b.w8 / 2); q < M; q++) { for (size_t i = 0; i < nn; i++) o[i] = ((q + .5) / M * 2 - 1) * .86 * r[i] + env[i] * .25 * std::sin(8 * t[i] + q); c.fill(ribbon(C, N, o, Vec(nn, big ? .10 : .16)), K.gold, K.gold_a, Bark); }   // one hairline per two names it carries
    }
}
// ---- foliage
static Region shape_of(const Person& p, double g) {
    if (p.leaf()) return Region::from(along(leaf_shape(round_n(p.L, 2), round_n(p.W, 2)).whole, 40)).buffer(g).rotated(p.ang).moved(p.x, p.y);
    return Region::ellipse(p.pos(), p.w + g, p.r + g, 16);
}
struct Grown { Pts pos; std::vector<int> par; std::vector<std::vector<int>> kids; Vec tips; int root = 0; Region names; };
struct GrowOpt { double pt = 8.6, step = 3.6, kill = 6.2, infl = 70, gap = 2.6, round = 105; int iters = 260; uint64_t seed = 7; bool buds = true; };
static Grown grow(const std::vector<Person*>& A, const std::vector<Limb>& br, const Pts& crown, const GrowOpt& O) {   // thin branches grow out of the real limbs into every empty part of the crown
    NpRandom rnd(O.seed); Grown G; std::vector<Region> v; for (auto* p : A) if (p->gen > 1) v.push_back(shape_of(*p, O.gap)); G.names = Region::unite(v); Inside PN(G.names); Region dome = Region::from(crown); Inside PD(dome.buffer(-3)); v.clear(); for (auto& b : br) if (maxv(b.r) > 5) v.push_back(Region::line(b.C, median(b.r) + 1.5, true, 16)); Inside PB_(Region::unite(v)); Box q = dome.bounds();
    Vec xs = arange(q.x0, q.x1, O.pt), ys = arange(q.y0, q.y1, O.pt * .87); Pts att; for (size_t j = 0; j < ys.size(); j++) for (double x : xs) { V2 p{x + (j % 2 ? O.pt / 2 : 0), ys[j]}; p.x += rnd.uniform(-.38, .38) * O.pt; p.y += rnd.uniform(-.38, .38) * O.pt; if (PD(p) && !PN(p) && !PB_(p)) att.push_back(p); }
    Pts lead; NpRandom bud(O.seed + 90); struct Tip { int at; V2 dir; }; std::vector<Tip> tips;
    for (auto& b : br) {
        if (!b.p->med()) continue; auto [C, L] = resample(b.C, std::max(5, int(line_len(b.C) / 3.2))); Vec u = linspace(0, 1, int(C.size())); const bool bare = b.p->name.empty();
        if (!O.buds) { for (size_t i = 0; i < C.size(); i++) { if (b.p->gen == 2 && u[i] < .55) continue; G.pos.push_back(C[i]); G.par.push_back(-1); } continue; }
        const Pts D = gradient(C), N = normals(C, 1); const Vec U = linspace(0, 1, int(b.r.size())); int side = bud.random() < .5 ? 1 : -1; double run = 0, next = bud.uniform(1, 7);   // buds stand unevenly and change sides; a twig leaves its bough forwards, never as the tooth of a comb
        for (size_t i = 1; i + 1 < C.size(); i++) { run += (C[i] - C[i - 1]).len(); if (run < next || (b.p->gen == 2 && u[i] < .55)) continue; const double r = interp(u[i], U, b.r); next = run + bud.uniform(4, 12) * (r > 7 ? 2.2 : 1); side = bud.random() < .8 ? -side : side; V2 t = D[i] / (D[i].len() + 1e-9), n = N[i] * side; G.pos.push_back(C[i] + n * (r * .7)); G.par.push_back(-1); V2 q = t * .74 + n * .67 + V2{0, -.18}; lead.push_back(q / (q.len() + 1e-9)); }
        if (bare) { V2 t = C.back() - C[C.size() - 3]; t = t / (t.len() + 1e-9); G.pos.push_back(C.back()); G.par.push_back(-1); lead.push_back(t); tips.push_back({int(G.pos.size()) - 1, t}); }
    }
    G.root = int(G.pos.size()); std::vector<char> alive(att.size(), 1); Vec run(G.pos.size(), 0.0); const V2 mid = q.mid(); Inside deep(O.round < 1e8 ? dome.buffer(-18) : Region());
    auto went = [&](int j, V2 p) { if (O.round > 1e8 || deep(p)) return run[size_t(j)]; const V2 d = p - G.pos[size_t(j)], o = p - mid; return run[size_t(j)] + std::abs(d.x * o.y - d.y * o.x) / (o.len() + 1e-9); };   // how far a twig has run round the crown along its edge: none may follow it like a wire
    for (auto& t : tips) { int j = t.at; for (int k = 0; k < 4; k++) { V2 d = t.dir + V2{bud.normal(0, .10), bud.normal(0, .10)}, p = G.pos[size_t(j)] + d * O.step; if (PN(p) || !PD(p)) break; run.push_back(went(j, p)); G.pos.push_back(p); G.par.push_back(j); j = int(G.pos.size()) - 1; } }   // a bough goes on in its own direction until it is a twig
    if (G.root) for (int it = 0; it < O.iters; it++) {
        Pts open; std::vector<int> id; for (size_t j = 0; j < G.pos.size(); j++) if (run[j] < O.round) open.push_back(G.pos[j]), id.push_back(int(j)); if (open.empty()) break;
        KDTree T(open); std::vector<std::pair<int, V2>> nw; std::map<int, size_t> at; bool any = false;
        for (size_t a = 0; a < att.size(); a++) if (alive[a]) { any = true; auto [j0, d] = T.nearest(att[a]); if (d >= O.infl) continue; const int j = id[size_t(j0)]; V2 w = (att[a] - G.pos[size_t(j)]) / std::max(d, 1e-9); auto f = at.find(j); if (f == at.end()) { at[j] = nw.size(); nw.push_back({j, w}); } else nw[f->second].second += w; } if (!any) break; bool add = false;
        for (auto& [j, s] : nw) {
            V2 w = s; w.x += rnd.normal(0, O.buds ? .26 : .12); w.y += rnd.normal(0, O.buds ? .26 : .12); V2 P = G.pos[size_t(j)]; if (G.par[size_t(j)] >= 0) { V2 u = P - G.pos[size_t(G.par[size_t(j)])]; w = w / (w.len() + 1e-6) + u * (O.buds ? .75 : .55) / (u.len() + 1e-6); } else if (O.buds) w = w / (w.len() + 1e-6) + lead[size_t(j)] * 1.6; if (O.buds) { if (w.y > 0) w.x += (P.x < q.mid().x ? -.4 : .4) * w.y; w.y -= .14; }  /* toward the light; what must hang spreads outwards */ w = w / (w.len() + 1e-6); V2 p = P + w * O.step;
            if (PN(p)) { bool ok = false; for (double a : {.7, -.7, 1.3, -1.3}) { double ca = std::cos(a), sa = std::sin(a); p = P + V2{ca * w.x - sa * w.y, sa * w.x + ca * w.y} * O.step; if (!PN(p)) { ok = true; break; } } if (!ok) continue; }
            if (T.nearest(p).second < O.step * .45) continue; run.push_back(went(j, p)); G.pos.push_back(p); G.par.push_back(j); add = true;
        }
        if (int(G.pos.size()) > G.root) { KDTree K(Pts(G.pos.begin() + G.root, G.pos.end())); for (size_t a = 0; a < att.size(); a++) if (alive[a] && K.nearest(att[a]).second <= O.kill) alive[a] = 0; } if (!add) break;
    }
    int n = int(G.pos.size()); G.kids.resize(size_t(n)); for (int i = G.root; i < n; i++) G.kids[size_t(G.par[size_t(i)])].push_back(i); G.tips.assign(size_t(n), 0); for (int i = n; i-- > 0;) { double s = 0; for (int k : G.kids[size_t(i)]) s += G.tips[size_t(k)]; G.tips[size_t(i)] = i >= G.root ? std::max(1.0, s) : s; } return G;
}
int foliage(Rec& c, const std::vector<Person*>& A, const std::vector<Limb>& br, const Pts& crown, const Str& c0, const Str& c1, const Str& stem, const LeafFn& leaf) {
    const bool big = A.size() > 150; const double size = big ? .86 : A.size() > 70 ? 1.0 : 1.15, rmax = big ? .7 : 1.5; GrowOpt O; if (big) O.pt = 7.4, O.step = 3, O.kill = 5.4, O.gap = 1.5, O.infl = 24, O.round = 1e9, O.buds = false;   // many names: small sprigs in the gaps; few: whole boughs, so the crown is as full
    Grown G = grow(A, br, crown, O); auto& pos = G.pos; NpRandom rnd(O.seed); Inside PN(G.names.buffer(-1.2)); auto W = [&](int i) { return std::min(rmax, .42 * std::pow(G.tips[size_t(i)], .42)); };
    std::vector<Region> v; for (auto& b : br) if (b.p->med()) for (size_t j = 0; j + 2 < b.C.size(); j += 2) v.push_back(Region::line(Pts(b.C.begin() + long(j), b.C.begin() + long(j) + 3), std::max(.1, std::min({b.r[j], b.r[j + 1], b.r[j + 2]}) - .5), false, 16)); Region LB = Region::unite(v); Inside pb(LB.buffer(.9));
    const double L0 = 11.5 * size; const int n = int(pos.size()), root = G.root; struct T_ { double x, y, b, L; }; std::vector<T_> T; std::map<int, int> sd; std::vector<char> live(size_t(n), 0);
    for (int i = root; i < n; i++) {
        if (G.tips[size_t(i)] > 5) continue; int pi = G.par[size_t(i)]; V2 P = pos[size_t(i)], d = P - pos[size_t(pi)]; double a = d.ang(); bool tip = G.kids[size_t(i)].empty(); int def = rnd.random() < .5 ? 1 : -1; auto f = sd.find(pi); sd[i] = -(f == sd.end() ? def : f->second); if (pb(P)) continue;
        for (int s : tip ? std::vector<int>{0, -1, 1} : std::vector<int>{sd[i]}) {
            double b = a + s * rnd.uniform(.55, .95), L = L0 * rnd.uniform(.82, 1.12) * (s == 0 ? 1.05 : 1); V2 u = polar(b), q = P + u * L * .52; bool bad = false; for (double k : {.10, .5, .98}) if (PN(P + u * L * k)) { bad = true; break; } if (bad) continue;
            for (size_t k = T.size() > 400 ? T.size() - 400 : 0; k < T.size(); k++) if ((q - V2{T[k].x, T[k].y}).dot(q - V2{T[k].x, T[k].y}) < L * .36 * L * .36) { bad = true; break; } if (bad) continue;
            T.push_back({q.x, q.y, b, L}); for (int j = i; j >= root && !live[size_t(j)]; j = G.par[size_t(j)]) live[size_t(j)] = 1;
        }
    }
    c.save(); { PB lp; for (auto& g : LB.parts()) lp.addPath(poly(g.r[0])); c.clip(lp.detach(), true); }   // twigs come out from behind the limb: nothing of them is drawn on it
    std::vector<std::vector<int>> K(static_cast<size_t>(n)); for (int i = 0; i < n; i++) for (int q : G.kids[size_t(i)]) if (live[size_t(q)]) K[size_t(i)].push_back(q);
    for (int i = root; i < n; i++) {   // one stroke per run, thinning to its tip
        int j = G.par[size_t(i)]; if (!live[size_t(i)] || (j >= root && K[size_t(j)].size() == 1)) continue; Pts run{pos[size_t(j)], pos[size_t(i)]}; int q = i; Vec rr{W(i), W(i)}; while (K[size_t(q)].size() == 1) { q = K[size_t(q)][0]; run.push_back(pos[size_t(q)]); rr.push_back(W(q)); } if (K[size_t(q)].empty()) rr.back() *= .45;
        Pts C = run; for (size_t k = 1; k + 1 < run.size(); k++) C[k] = (run[k - 1] + run[k] * 2 + run[k + 1]) / 4; Pts N = normals(C, -1); Vec z(C.size(), 0.0), w; for (double r : rr) w.push_back(2 * r + .34); c.setdir(0, .4); c.fill(ribbon(C, N, z, w), mix(stem, "#120a05", .6)); for (size_t k = 0; k < w.size(); k++) w[k] = 2 * rr[k]; c.fill(ribbon(C, N, z, w), stem);
    }
    c.restore(); for (auto& t : T) leaf(t.x, t.y, t.b, t.L, t.L * .36, mix(c0, c1, rnd.random())); return int(T.size());
}
}  // namespace ar::kit
