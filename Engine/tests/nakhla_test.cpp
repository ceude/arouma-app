// nakhla_test solve <request.json> <out prefix> [seed] [effort]
#include "nakhla.h"
#include "nlohmann/json.hpp"
#include <chrono>
#include <cstdio>
#include <fstream>
using namespace ar; using namespace ar::nakhla; using json = nlohmann::json;
int main(int argc, char** argv) {
    set_font_dir(getenv("AR_FONTS") ? getenv("AR_FONTS") : "fonts"); std::string mode = argv[1]; json q = json::parse(std::ifstream(argv[2])); Family f = Family::from_json(q.at("family")); Wishes w = Wishes::from_json(q.at("wishes")); auto t0 = std::chrono::steady_clock::now(); auto sec = [&] { return std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count(); };
    if (mode == "solve") { Plan P; P.build(f, w.latin()); printf("build %.2fs stems %zu hubs %zu items %d load %.0f\n", sec(), P.stems.size(), P.hubs.size(), P.total, P.load()); auto r = settle(P, argc > 4 ? atoi(argv[4]) : 0, nullptr, argc > 5 ? atof(argv[5]) : 1); printf("%.2fs SC %.3f cost %.1f fail %d moves %ld\n", sec(), P.SC, r.cost, r.fail, r.moves); }
}
