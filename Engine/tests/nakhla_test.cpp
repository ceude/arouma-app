// The date palm on the command line. Fonts: environment AR_FONTS, else fonts/
//   nakhla_test solve <request.json> <layout.json> [seed]                       places the family, prints time, scale and faults
//   nakhla_test draw <request.json> <layout.json> <out.ppm> <px per mm> [paint|raw|foil|flow] [x y w h]
//   nakhla_test check <request.json> <layout.json>                              faults of a stored placement
//   nakhla_test all <folder with *.json requests>                               short run of every request; exit code 1 if anything is wrong
#include "artwork.h"
#include "nakhla.h"
#include "paint.h"
#include "nlohmann/json.hpp"
#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
using namespace ar; using json = nlohmann::json;
static double now() { return std::chrono::duration<double>(std::chrono::steady_clock::now().time_since_epoch()).count(); }
static int report(Artwork& a) { int n = 0; for (auto& [k, v] : a.faults()) { if (v) printf("  %s=%d", k.c_str(), v); n += v; } printf("  faults %d\n", n); return n; }
static int run(int argc, char** argv) {
    if (argc < 3) return 2; const char* e = getenv("AR_FONTS"); set_font_dir(e ? e : "fonts"); std::string mode = argv[1]; auto load = [](const std::string& f) { json q = json::parse(std::ifstream(f)); return make_nakhla(Family::from_json(q.at("family")), Wishes::from_json(q.at("wishes"))); };
    if (mode == "all") {
        int bad = 0; std::vector<std::string> L; for (auto& d : std::filesystem::directory_iterator(argv[2])) if (d.path().extension() == ".json") L.push_back(d.path().string()); std::sort(L.begin(), L.end());
        for (auto& f : L) { double t = now(); auto a = load(f); a->solve(nullptr); json j = a->layout_json(); auto b = load(f); b->load_layout(j); printf("%-40s %.1fs scale %.3f", f.c_str(), now() - t, j["scale"].get<double>()); bad += report(*a); bool same = b->layout_json() == j && b->faults() == a->faults() && b->names().size() == a->names().size(); if (!same) printf("  the stored placement differs\n"), bad++; fflush(stdout); }
        if (!L.empty()) { auto a = load(L.back()); int calls = 0; bool stopped = false; double t = now(); try { a->solve([&](double) { return ++calls < 5; }); } catch (const Cancelled&) { stopped = true; } printf("stop on request: %s after %.2fs\n", stopped ? "yes" : "NO", now() - t); bad += !stopped; }
        return bad ? 1 : 0;
    }
    double t0 = now(); auto a = load(argv[2]);
    if (mode == "solve") { double lastp = -1; bool mono = true; json q; if (argc > 4) { q = json::parse(std::ifstream(argv[2])); q["wishes"]["seed"] = atoi(argv[4]); a = make_nakhla(Family::from_json(q.at("family")), Wishes::from_json(q.at("wishes"))); } a->solve([&](double p) { if (p < lastp - 1e-9) mono = false; lastp = p; return true; }); json j = a->layout_json(); std::ofstream(argv[3]) << j; printf("%.1fs scale %.3f stems %zu progress %.2f%s", now() - t0, j["scale"].get<double>(), j["stems"].size(), lastp, mono ? "" : " (went back)"); return report(*a) ? 1 : 0; }
    a->load_layout(json::parse(std::ifstream(argv[3]))); double t1 = now(); if (mode == "check") { printf("load %.2fs", t1 - t0); return report(*a) ? 1 : 0; }
    double k = atof(argv[5]); std::string pass = argc > 6 ? argv[6] : "paint"; double x = 0, y = 0, w = 700, h = 1000; if (argc > 10) x = atof(argv[7]), y = atof(argv[8]), w = atof(argv[9]), h = atof(argv[10]); int W = int(w * k), H = int(h * k); std::vector<uint8_t> px(size_t(W) * size_t(H) * 4); Sheet s = a->sheet(); double t2 = now();
    auto info = SkImageInfo::Make(W, H, kRGBA_8888_SkColorType, kPremul_SkAlphaType); size_t row = size_t(W) * 4;
    if (pass == "paint") { Painter p(s); p.render(k, int(x * k), int(y * k), W, H, px.data(), row); }
    else { auto sf = SkSurfaces::WrapPixels(info, px.data(), row); Canvas& c = *sf->getCanvas(); c.clear(pass == "raw" ? rgb("#efe7d6") : pass == "foil" ? SK_ColorBLACK : rgb("#808080")); c.scale(float(k), float(k)); c.translate(float(-x), float(-y)); if (pass == "raw") s.color(c), s.text(c); else (pass == "foil" ? s.foil : s.flow)(c); }
    std::ofstream o(argv[4], std::ios::binary); o << "P6\n" << W << " " << H << "\n255\n"; for (size_t i = 0; i < px.size(); i += 4) o.write(reinterpret_cast<const char*>(&px[i]), 3); bool ok = bool(o); printf("load %.2fs record %.2fs paint %.2fs %s\n", t1 - t0, t2 - t1, now() - t2, ok ? "ok" : "not written"); return ok ? 0 : 1;
}
int main(int argc, char** argv) { try { return run(argc, argv); } catch (const std::exception& e) { printf("stopped: %s\n", e.what()); return 3; } }
