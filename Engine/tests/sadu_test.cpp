// sadu_test <font dir> <command> <request.json> …
//   plan [layout.json out]          places the family, prints size, time and faults
//   grid layout.json out.raw        the woven grid (rows x columns bytes)
//   crop layout.json x y w h k out.ppm      any rectangle in mm
//   full layout.json k out.ppm      whole sheet
//   title "name|name" out.ppm (no request)
//   names "name|name" out.ppm       names in thread, below each the same name in another font, six per row (no request)
//   dots -                          every pair of dotted letters before ج ح خ چ: the right number of dots above and below the line (no request)
//   self layout.json                save and read, stop, same plan twice, damaged plans, and that the check finds faults put in on purpose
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
    if (argc < 4) return 2; set_font_dir(argv[1]); std::string cmd = argv[2];
    if (cmd == "title") {                                              // title "name|name|…" out.ppm: family names in outline, two per row
        std::vector<std::string> T(1); for (const char* c = argv[3]; *c; c++) if (*c == '|') T.push_back({}); else T.back() += *c; int W = 1400, H = 190 * int(T.size() + 1) / 2 + 20; auto s = SkSurfaces::Raster(SkImageInfo::Make(W, H, kRGBA_8888_SkColorType, kPremul_SkAlphaType)); auto* cv = s->getCanvas(); cv->clear(SK_ColorWHITE);
        for (size_t i = 0; i < T.size(); i++) cv->drawPath(sadu::fit_box(sadu::kufic_title(T[i]), i % 2 ? 1050 : 350, 105 + 190. * double(i / 2), 640, 165), fill("#222222")); SkPixmap pm; s->peekPixels(&pm); std::vector<uint8_t> p(size_t(W * H) * 4); s->readPixels(SkImageInfo::Make(W, H, kRGBA_8888_SkColorType, kUnpremul_SkAlphaType), p.data(), size_t(W) * 4, 0, 0); ppm(argv[4], p, W, H); return 0;
    }
    if (cmd == "names") {
        std::vector<std::string> T(1); for (const char* c = argv[3]; *c; c++) if (*c == '|') T.push_back({}); else T.back() += *c; const int W = 1200, H = 130 * int((T.size() + 5) / 6) + 10; auto s = SkSurfaces::Raster(SkImageInfo::Make(W, H, kRGBA_8888_SkColorType, kPremul_SkAlphaType)); auto* cv = s->getCanvas(); cv->clear(SK_ColorWHITE);
        for (size_t i = 0; i < T.size(); i++) { const double x = 1100 - 200. * double(i % 6), y = 40 + 130. * double(i / 6); const bool l = !has_arabic(T[i]); TextOpt o; o.size = 40; o.cx = x; o.cy = y + 58; cv->drawPath(l ? sadu::cell_path(sadu::cells(T[i], true), 4.2, x, y) : sadu::thread_text(T[i], 50, x, y), fill("#7a1015")); cv->drawPath(text_path(T[i], l ? "Fondamento-Regular.ttf" : "Amiri-Bold.ttf", o), fill("#222222")); }
        std::vector<uint8_t> p(size_t(W * H) * 4); s->readPixels(SkImageInfo::Make(W, H, kRGBA_8888_SkColorType, kUnpremul_SkAlphaType), p.data(), size_t(W) * 4, 0, 0); ppm(argv[4], p, W, H); return 0;
    }
    if (cmd == "dots") {                                               // a dot is a small ring of its own, not a hole; y down, the line is found from an alif
        const struct { const char* c; int up, down; } L[] = {{"ب", 0, 1}, {"ت", 2, 0}, {"ث", 3, 0}, {"ن", 1, 0}, {"ي", 0, 2}, {"پ", 0, 3}, {"ج", 0, 1}, {"ح", 0, 0}, {"خ", 1, 0}, {"چ", 0, 3}, {"ش", 3, 0}, {"ف", 1, 0}, {"ق", 2, 0}, {"غ", 1, 0}, {"ض", 1, 0}, {"س", 0, 0}, {"ل", 0, 0}, {"د", 0, 0}, {"ذ", 1, 0}, {"ز", 1, 0}, {"ر", 0, 0}, {"و", 0, 0}, {"ا", 0, 0}}; int bad = 0, n = 0;
        auto count = [&](const std::string& t, int& up, int& down) { up = down = 0; Path q = sadu::thread_text("ا " + t, 100, 0, 0); double line = -1e9, x = -1e9; auto R = rings(q, 4, 6); for (auto& r : R) { SkRect b = tight(poly(r)); if (b.right() > x) x = b.right(), line = b.bottom() - .8; } for (auto& r : R) { SkRect b = tight(poly(r)); if (b.width() < 20 && b.height() < 20 && q.contains(b.centerX(), b.centerY())) (b.centerY() > line ? down : up)++; } };
        for (auto& a : L) for (auto& b : L) for (const char* pre : {"", "د", "س"}) for (const char* post : {"", "ا", "ر"}) { int u, d, eu = a.up + b.up, ed = a.down + b.down; std::string t = std::string(pre) + a.c + b.c + post; count(t, u, d); n++; if (u != eu || d != ed) { bad++; printf("  %s: %d above and %d below, must be %d and %d\n", t.c_str(), u, d, eu, ed); } }
        printf("%d pairs, %d wrong\n", n, bad); return bad ? 1 : 0;
    }
    json req; std::ifstream(argv[3]) >> req; Wishes w = Wishes::from_json(req.at("wishes")); if (cmd == "seeds") { Family f = Family::from_json(req.at("family")); sadu::Planner pl(f, w); sadu::Plan q; double z = atof(argv[4]); int h = atoi(argv[5]), n = atoi(argv[6]); pl.pick_order(q, argc > 7 ? atof(argv[7]) : 0); sadu::Size s = pl.sz; s.hoist = h; s.wide = h > 1; s.set(z, pl.strands, pl.fr.root_rows, w.latin()); std::vector<std::array<int, 3>> v; for (int i = 0; i < n; i++) if (pl.solve(q, uint64_t(i), 40, s, nullptr)) { v.push_back({q.top, -std::abs(q.ends[0] - q.ends[1]), i}); } std::sort(v.rbegin(), v.rend()); printf("z %.2f hoist %d: %zu of %d solved, need %d:", z, h, v.size(), n, pl.fr.top); for (size_t i = 0; i < v.size() && i < 8; i++) printf(" %d/%d#%d", v[i][0], v[i][1], v[i][2]); printf("\n"); return 0; }
    auto art = make_sadu(Family::from_json(req.at("family")), w); double t = now(); int a = 4;
    if (cmd == "plan") { int calls = 0; art->solve([&](double) { calls++; return true; }); json l = art->layout_json(); if (argc > a) std::ofstream(argv[a]) << l.dump(); printf("names %zu z %.2f hoist %d air %s order %s right %d crown %d  %.1f s, %d progress calls\n", art->names().size(), l["z"].get<double>(), int(l["hoist"].get<bool>()), l["air"].dump().c_str(), l["order"].dump().c_str(), l["right"].get<int>(), int(l["crown"].get<bool>()), now() - t, calls); }
    else { json l; std::ifstream(argv[a++]) >> l; art->load_layout(l); }
    if (cmd == "plan" || cmd == "check") { for (auto& [k, v] : art->faults()) printf("%s %d  ", k.c_str(), v); printf("\n"); for (auto& t : dynamic_cast<SaduView&>(*art).notes()) printf(" - %s\n", t.c_str()); return 0; }
    if (cmd == "self") {
        int bad = 0; auto ok = [&](bool v, const std::string& n) { printf("%s  %s\n", v ? "ok  " : "FAIL", n.c_str()); bad += !v; }; auto fresh = [&] { return make_sadu(Family::from_json(req.at("family")), w); }; auto& g = dynamic_cast<SaduView&>(*art).woven(); json l = art->layout_json();
        { auto b = fresh(); b->load_layout(json::parse(l.dump())); ok(b->layout_json() == l && dynamic_cast<SaduView&>(*b).woven().A == g.A, "layout written, read again: the same cloth"); }
        { auto b = fresh(); double t0 = now(); bool c = false; int n = 0; try { b->solve([&](double) { return ++n < 4; }); } catch (const Cancelled&) { c = true; } ok(c, "stops when asked (" + std::to_string(now() - t0).substr(0, 5) + " s)"); }
        { auto b = fresh(); b->solve([](double) { return true; }); auto c = fresh(); c->solve([](double) { return true; }); ok(b->layout_json() == c->layout_json(), "placed twice: the same plan"); }
        auto refuses = [&](json j, const char* n) { auto b = fresh(); bool c = false; try { b->load_layout(j); } catch (const std::runtime_error&) { c = true; } ok(c, n); };
        { json j = l; j["family"] = "1"; refuses(j, "refuses the plan of another family"); j = l; j.erase("limbs"); refuses(j, "refuses a plan without limbs"); if (!l["limbs"].empty()) { j = l; j["limbs"].erase(j["limbs"].begin()); refuses(j, "refuses a plan with a limb missing"); } j = l; j["order"][0] = 99; refuses(j, "refuses a wrong order"); refuses(json(), "refuses an empty plan"); j = l; if (!l["limbs"].empty()) { for (auto& e : j["limbs"]) e["ex"] = std::vector<int>(99, 3); refuses(j, "refuses too many gaps"); } }
        Family f = Family::from_json(req.at("family")); sadu::Planner pl(f, w); sadu::Plan q = dynamic_cast<SaduView&>(*art).plan(); ok(pl.rebuild(q), "plan can be built again"); art = fresh(); art->load_layout(l); auto& G = dynamic_cast<SaduView&>(*art).woven(); std::map<const Person*, const Person*> me; std::map<int, const Person*> id; for (auto& p : f.all) id[p->id] = p.get();
        sadu::Grid base = G; for (auto& z : base.P) z.p = id[z.p->id]; for (auto& o : base.own) if (o.p) o.p = id[o.p->id]; auto count = [&](const sadu::Grid& x, const char* k = nullptr) { int n = 0; for (auto& [a_, v] : sadu::check_grid(pl, pl.face(q), x, f)) if (!k || a_ == k) n += v; return n; }; ok(count(base) == 0, "the cloth itself is clean");
        auto own = [&](sadu::Own::T T, const Person* p) { for (size_t i = 0; i < base.own.size(); i++) if (base.own[i].t == T && base.own[i].p == p) return int(i); return 0; }; std::vector<const sadu::Plate*> leaf; for (auto& z : base.P) if (z.kind == sadu::Leaf) leaf.push_back(&z);
        if (!q.limbs.empty()) { auto stump = q; stump.limbs[0].end += 60; stump.limbs[0].lev.back().b += 60; ok(sadu::check_grid(pl, pl.face(stump), base, f)["stump"] > 0, "finds a band that ends in the open"); }
        if (q.right > 1) { auto swapped = q; std::swap(swapped.order[0], swapped.order[1]); ok(sadu::check_grid(pl, pl.face(swapped), base, f)["order"] > 0, "finds two brothers who changed places"); }
        if (leaf.size() > 3) {
            auto cells_of = [&](int o) { std::vector<size_t> v; for (size_t i = 0; i < base.O.size(); i++) if (base.O[i] == o) v.push_back(i); return v; }; const auto *a1 = leaf.front(), *b1 = leaf.back(); for (auto* z : leaf) if (z->p->parent != a1->p->parent) b1 = z; int oa = own(sadu::Own::Patch, a1->p), ob = own(sadu::Own::Patch, b1->p);
            { auto x = base; for (size_t i : cells_of(oa)) x.O[i] = ob; for (size_t i : cells_of(ob)) x.O[i] = oa; ok(count(x, "foreign") > 0, "finds two names on each other's place"); }
            { auto x = base; auto c = cells_of(oa); x.O[c[0]] = ob; ok(count(x, "touching") + count(x, "foreign") > 0 && count(x, "covered") > 0, "finds a covered corner"); }
            { auto x = base; for (size_t i : cells_of(oa)) x.O[i] = 0; ok(count(x, "covered") > 0 && count(x, "missing") > 0, "finds a plate that was not woven"); }
            { auto x = base; for (size_t i = 0; i < x.P.size(); i++) if (x.P[i].p == a1->p) { x.P.erase(x.P.begin() + long(i)); break; } ok(count(x, "missing") > 0, "finds a name without a plate"); }
            { auto x = base; for (auto& z : x.P) if (z.p == a1->p) z.k *= 2.2; ok(count(x, "outside") > 0, "finds letters that leave their plate"); }
            int o = 0; for (auto& p : f.all) if (!o && p->kids.size() > 1) o = own(sadu::Own::LimbT, p.get()); if (o) { auto x = base; auto c = cells_of(o); std::map<size_t, int> col; for (size_t i : c) col[i % sadu::Grid::w]++; auto m = std::next(col.begin(), long(col.size() / 2)); for (size_t i : c) if (i % sadu::Grid::w == m->first) x.O[i] = 0; ok(count(x) > 0, "finds a cut band"); }
        }
        printf(bad ? "%d FAILED\n" : "all passed\n", bad); return bad ? 1 : 0;
    }
    printf("loaded in %.2f s\n", now() - t); t = now();
    if (cmd == "grid") { auto& g = dynamic_cast<SaduView&>(*art).woven(); std::ofstream(argv[a], std::ios::binary).write(reinterpret_cast<const char*>(g.A.data()), std::streamsize(g.A.size())); for (auto& z : g.P) printf("P %d %d %d %d %d %d %.2f %.2f\n", z.p->id, z.kind, z.c0, z.r0, z.L, z.H, z.dx, z.dy); printf("motifs %d\n", g.motifs); }
    if (cmd == "crop") { double x = atof(argv[a]), y = atof(argv[a + 1]), cw = atof(argv[a + 2]), ch = atof(argv[a + 3]), k = atof(argv[a + 4]); int W = int(cw * k), H = int(ch * k); std::vector<uint8_t> p(size_t(W) * size_t(H) * 4); art->weave(k, int(std::lround(x * k)), int(std::lround(y * k)), W, H, p.data(), size_t(W) * 4); ppm(argv[a + 5], p, W, H); }
    if (cmd == "full") { double k = atof(argv[a]); int W = int(std::lround(700 * k)), H = int(std::lround(1000 * k)); std::vector<uint8_t> p(size_t(W) * size_t(H) * 4); art->weave(k, 0, 0, W, H, p.data(), size_t(W) * 4); ppm(argv[a + 1], p, W, H); }
    if (cmd == "split") {
        double k = atof(argv[a]); int W = int(200 * k), H = int(150 * k), bad = 0; for (auto [ox, oy] : {std::pair{-8., -8.}, {250., 30.}, {260., 780.}, {100., 400.}}) { int X = int(ox * k), Y = int(oy * k); std::vector<uint8_t> p(size_t(W) * size_t(H) * 4), q(p.size()); art->weave(k, X, Y, W, H, p.data(), size_t(W) * 4); int xs[4] = {0, W / 3 + 1, W / 2 + 7, W}, ys[4] = {0, H / 5, H / 2 + 3, H}; for (int j = 0; j < 3; j++) for (int i = 0; i < 3; i++) if (xs[i + 1] > xs[i] && ys[j + 1] > ys[j]) art->weave(k, X + xs[i], Y + ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j], &q[(size_t(ys[j]) * size_t(W) + size_t(xs[i])) * 4], size_t(W) * 4); for (size_t i = 0; i < p.size(); i++) if (p[i] != q[i]) { if (bad++ < 12) printf("  at %.2f %.2f mm (pixel %d,%d of the area): %d %d\n", (X + double(i / 4 % size_t(W))) / k, (Y + double(i / 4 / size_t(W))) / k, int(i / 4 % size_t(W)), int(i / 4 / size_t(W)), p[i], q[i]); } }
        printf("different bytes: %d\n", bad);
    }
    printf("painted in %.2f s\n", now() - t); return 0;
} catch (const std::exception& e) { fprintf(stderr, "error: %s\n", e.what()); return 1; }
