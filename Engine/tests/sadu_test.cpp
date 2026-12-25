// sadu_test <font dir> <command> <request.json> …
//   plan [layout.json out]          places the family, prints size, time and faults
//   grid layout.json out.raw        the woven grid (rows x columns bytes)
//   crop layout.json x y w h k out.ppm      any rectangle in mm
//   full layout.json k out.ppm      whole sheet
//   split layout.json k             the same area in different rectangles must be identical
#include "artwork.h"
#include "sadu.h"
#include "nlohmann/json.hpp"
#include <chrono>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <iostream>
using namespace ar; using sadu::SaduView; using json = nlohmann::json;
static double now() { return std::chrono::duration<double>(std::chrono::steady_clock::now().time_since_epoch()).count(); }
static void ppm(const std::string& f, const std::vector<uint8_t>& p, int w, int h) { std::ofstream o(f, std::ios::binary); o << "P6\n" << w << " " << h << "\n255\n"; std::string r; for (size_t i = 0; i < size_t(w) * size_t(h); i++) r.append(reinterpret_cast<const char*>(&p[i * 4]), 3); o << r; }
int main(int argc, char** argv) try {
    if (argc < 4) return 2; set_font_dir(argv[1]); std::string cmd = argv[2]; json req; std::ifstream(argv[3]) >> req; Wishes w = Wishes::from_json(req.at("wishes")); if (cmd == "seeds") { Family f = Family::from_json(req.at("family")); sadu::Planner pl(f, w); sadu::Plan q; double z = atof(argv[4]); int h = atoi(argv[5]), n = atoi(argv[6]); { sadu::Plan b = pl.search({}); q.order = b.order; q.right = b.right; q.crown = b.crown; } sadu::Size s = pl.sz; s.hoist = h; s.set(z, pl.strands, pl.fr.root_rows, w.latin()); std::vector<std::array<int, 3>> v; for (int i = 0; i < n; i++) if (pl.solve(q, uint64_t(i), 40, s, nullptr)) { v.push_back({q.top, -std::abs(q.ends[0] - q.ends[1]), i}); if (argc > 7) { json l; std::ifstream(argv[7]) >> l; bool same = true; int eq = 0; for (auto& [k, e] : l["limbs"].items()) { bool m = q.ex.count(std::stoi(k)) && q.ex[std::stoi(k)].ex == e["ex"].get<std::vector<int>>() && q.ex[std::stoi(k)].st == e["st"].get<std::vector<int>>(); same = same && m; eq += m; } if (same || eq > 15) printf("seed %d equals the file in %d limbs\n", i, eq); } } std::sort(v.rbegin(), v.rend()); printf("z %.2f hoist %d: %zu of %d solved, need %d:", z, h, v.size(), n, pl.fr.top); for (size_t i = 0; i < v.size() && i < 8; i++) printf(" %d/%d#%d", v[i][0], v[i][1], v[i][2]); printf("\n"); return 0; }
    auto art = make_sadu(Family::from_json(req.at("family")), w); double t = now(); int a = 4;
    if (cmd == "plan") { int calls = 0; art->solve([&](double) { calls++; return true; }); json l = art->layout_json(); if (argc > a) std::ofstream(argv[a]) << l.dump(); printf("names %zu z %.2f hoist %d air %s order %s right %d crown %d  %.1f s, %d progress calls\n", art->names().size(), l["z"].get<double>(), int(l["hoist"].get<bool>()), l["air"].dump().c_str(), l["order"].dump().c_str(), l["right"].get<int>(), int(l["crown"].get<bool>()), now() - t, calls); }
    else { json l; std::ifstream(argv[a++]) >> l; art->load_layout(l); }
    if (cmd == "plan" || cmd == "check") { for (auto& [k, v] : art->faults()) printf("%s %d  ", k.c_str(), v); printf("\n"); return 0; }
    printf("loaded in %.2f s\n", now() - t); t = now();
    if (cmd == "grid") { auto& g = dynamic_cast<SaduView&>(*art).woven(); std::ofstream(argv[a], std::ios::binary).write(reinterpret_cast<const char*>(g.A.data()), std::streamsize(g.A.size())); for (auto& z : g.P) printf("P %d %d %d %d %d %d %.2f %.2f\n", z.p->id, z.kind, z.c0, z.r0, z.L, z.H, z.dx, z.dy); printf("motifs %d\n", g.motifs); }
    if (cmd == "crop") { double x = atof(argv[a]), y = atof(argv[a + 1]), cw = atof(argv[a + 2]), ch = atof(argv[a + 3]), k = atof(argv[a + 4]); int W = int(cw * k), H = int(ch * k); std::vector<uint8_t> p(size_t(W) * size_t(H) * 4); art->weave(k, int(std::lround(x * k)), int(std::lround(y * k)), W, H, p.data(), size_t(W) * 4); ppm(argv[a + 5], p, W, H); }
    if (cmd == "full") { double k = atof(argv[a]); int W = int(std::lround(700 * k)), H = int(std::lround(1000 * k)); std::vector<uint8_t> p(size_t(W) * size_t(H) * 4); art->weave(k, 0, 0, W, H, p.data(), size_t(W) * 4); ppm(argv[a + 1], p, W, H); }
    if (cmd == "split") {
        double k = atof(argv[a]); int W = int(200 * k), H = int(150 * k), bad = 0; for (auto [ox, oy] : {std::pair{-8., -8.}, {250., 30.}, {260., 780.}, {100., 400.}}) { int X = int(ox * k), Y = int(oy * k); std::vector<uint8_t> p(size_t(W) * size_t(H) * 4), q(p.size()); art->weave(k, X, Y, W, H, p.data(), size_t(W) * 4); int xs[4] = {0, W / 3 + 1, W / 2 + 7, W}, ys[4] = {0, H / 5, H / 2 + 3, H}; for (int j = 0; j < 3; j++) for (int i = 0; i < 3; i++) if (xs[i + 1] > xs[i] && ys[j + 1] > ys[j]) art->weave(k, X + xs[i], Y + ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j], &q[(size_t(ys[j]) * size_t(W) + size_t(xs[i])) * 4], size_t(W) * 4); for (size_t i = 0; i < p.size(); i++) bad += p[i] != q[i]; }
        printf("different bytes: %d\n", bad);
    }
    printf("painted in %.2f s\n", now() - t); return 0;
} catch (const std::exception& e) { fprintf(stderr, "error: %s\n", e.what()); return 1; }
