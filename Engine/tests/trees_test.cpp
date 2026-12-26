// trees_test <request.json> <layout.json> <out prefix> <px per mm> [mode] [x0,y0,x1,y1] : passes of a painted tree as pictures (unpainted).
//   mode: raw = colour + lettering | all = raw, foil, flow, relief | time = only numbers | names = raw with the tap boxes | paint = finished sheet (built with -DAR_WITH_PAINT and paint.cpp)
//   trees_test rules : checks without files
//   layout "-" places the family first and writes <out prefix>.layout.json
#include "artwork.h"
#include "treeplan.h"
#include "nlohmann/json.hpp"
#include "include/core/SkSurface.h"
#include <chrono>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <thread>
#ifdef AR_WITH_PAINT
#include "paint.h"
#endif
using namespace ar; using json = nlohmann::json;
#ifdef AR_NO_SOLVER
namespace ar { __attribute__((weak)) TreePlan place_tree(Family&, const TreeSpec&, const Fonts&, int, const Progress&) { throw std::runtime_error("no solver in this test"); } __attribute__((weak)) std::map<std::string, int> tree_faults(Family&, const TreePlan&, const Fonts&) { return {}; } }
#endif
static json rd(const std::string& f) { std::ifstream i(f); if (!i) throw std::runtime_error("cannot read " + f); return json::parse(i); }
static double now() { return std::chrono::duration<double>(std::chrono::steady_clock::now().time_since_epoch()).count(); }
/// trees_test rules : small families have real boughs, the small line below a name changes the sheet and can be read, a long title and a poem are drawn.
static int rules() {
    int bad = 0; auto ok = [&](bool v, const std::string& what) { printf("%-70s %s\n", what.c_str(), v ? "ok" : "BAD"); bad += !v; }; const char* N[] = {"سعد", "علي", "محمد", "نورة", "عبدالرحمن", "فهد", "خالد"};
    auto family = [&](int n, bool line, bool note) { std::vector<std::vector<int>> K(static_cast<size_t>(n)); for (int i = 1; i < n; i++) K[size_t(line ? (i == 1 ? 0 : 1) : (i - 1) / 3)].push_back(i); std::function<json(int)> j = [&](int i) { json k = json::array(); for (int q : K[size_t(i)]) k.push_back(j(q)); json r{{"id", i}, {"name", N[i % 7]}, {"kids", k}}; if (note && i % 2 == 0) r["note"] = "وله ابنتان"; return r; }; return j(0); };
    auto sheet = [&](const char* art, const json& fam, const json& more = {}) { json w{{"art", art}, {"script", "arab"}, {"title", "السالم"}, {"founder", "سعد"}, {"founder_note", "رحمه الله"}, {"dua", "رحم الله أمواتنا"}, {"count", "شجرة سعد وذريته"}, {"seed", 1}}; for (auto& [k, v] : more.items()) w[k] = v; auto A = make_tree(Family::from_json(fam), Wishes::from_json(w)); A->solve([](double) { return true; }); return A; };
    auto ink = [](Artwork& A) { Sheet s = A.sheet(); auto S = SkSurfaces::Raster(SkImageInfo::MakeN32Premul(int(s.W), int(s.H))); S->getCanvas()->clear(SK_ColorWHITE); s.text(*S->getCanvas()); SkPixmap pm; S->peekPixels(&pm); uint64_t h = 1469598103934665603ull; for (int y = 0; y < pm.height(); y++) for (int x = 0; x < pm.width(); x++) h = (h ^ pm.getColor(x, y)) * 1099511628211ull; return h; };
    for (const char* art : {"mahtut", "najd", "layl"}) {
        for (int n : {2, 3, 6, 9, 12}) for (bool line : {true, false}) { auto A = sheet(art, family(n, line, false)); auto f = A->faults(); ok(!f["boughs"] && !f["founder"], std::string(art) + ", " + std::to_string(n) + " names" + (line ? " in one line" : "") + ": boughs, founder"); }
        auto a = sheet(art, family(9, false, false)), b = sheet(art, family(9, false, true)), c = sheet(art, family(9, false, true)); ok(ink(*a) != ink(*b), std::string(art) + ": the small line below a name is drawn"); ok(ink(*b) == ink(*c), std::string(art) + ": the same family twice"); ok(!b->faults()["note"], std::string(art) + ": it can be read");
        auto d = sheet(art, family(5, false, false), {{"title", "آل عبدالرحمن بن محمد بن عبدالعزيز الشهري"}, {"dua", "إذا المرء لم يدنس من اللؤم عرضه * فكل رداء يرتديه جميل (السموأل)"}}); ink(*d); ok(true, std::string(art) + ": long title and poem");
    }
    puts(bad ? "FAIL" : "OK"); return bad;
}
int main(int n, char** a) try {
    if (n > 1 && !strcmp(a[1], "rules")) { set_font_dir(getenv("AR_FONTS") ? getenv("AR_FONTS") : "fonts"); return rules(); }
    if (n < 5) return puts("trees_test request layout out px_per_mm [raw|all|time|names] [box]"), 2;
    set_font_dir(getenv("AR_FONTS") ? getenv("AR_FONTS") : "fonts"); auto rq = rd(a[1]); Wishes w = Wishes::from_json(rq["wishes"]); double t0 = now(); auto A = make_tree(Family::from_json(rq["family"]), w); if (strcmp(a[2], "-")) A->load_layout(rd(a[2])); else { A->solve([](double) { return true; }); printf("solve %.1f s\n", now() - t0); std::ofstream(std::string(a[3]) + ".layout.json") << A->layout_json(); }
    double t1 = now(); Sheet s = A->sheet(); double t2 = now(); printf("load %.3f s, drawing %.3f s\n", t1 - t0, t2 - t1); for (auto& [k, v] : A->faults()) printf("%s %d  ", k.c_str(), v); puts("");
    double k = atof(a[4]), x0 = 0, y0 = 0, x1 = s.W, y1 = s.H; std::string mode = n > 5 ? a[5] : "raw"; if (n > 6) sscanf(a[6], "%lf,%lf,%lf,%lf", &x0, &y0, &x1, &y1);
    auto shot = [&](std::vector<Draw> d, SkColor bg, const char* suffix, bool boxes = false) {
        int pw = int(std::lround((x1 - x0) * k)), ph = int(std::lround((y1 - y0) * k)); auto S = SkSurfaces::Raster(SkImageInfo::MakeN32Premul(pw, ph)); auto* c = S->getCanvas(); double t = now(); c->clear(bg); c->scale(float(k), float(k)); c->translate(float(-x0), float(-y0)); for (auto& f : d) if (f) f(*c);
        if (boxes) for (auto& b : A->names()) { c->save(); c->translate(float(b.x), float(b.y)); c->rotate(float(deg(b.ang))); c->drawRect(SkRect::MakeXYWH(float(-b.w / 2), float(-b.h / 2), float(b.w), float(b.h)), stroke("#ff0000", .4)); c->restore(); }
        printf("%s %.2f s\n", suffix, now() - t); if (mode == "time") return; SkPixmap pm; S->peekPixels(&pm); std::ofstream o(std::string(a[3]) + suffix + ".ppm", std::ios::binary); o << "P6\n" << pw << " " << ph << "\n255\n"; std::string row(size_t(pw) * 3, 0); for (int y = 0; y < ph; y++) { for (int x = 0; x < pw; x++) { SkColor q = pm.getColor(x, y); row[size_t(x) * 3] = char(SkColorGetR(q)); row[size_t(x) * 3 + 1] = char(SkColorGetG(q)); row[size_t(x) * 3 + 2] = char(SkColorGetB(q)); } o << row; }
    };
#ifdef AR_WITH_PAINT
    if (mode == "paint") {
        int pw = int(std::lround((x1 - x0) * k)), ph = int(std::lround((y1 - y0) * k)), X = int(std::lround(x0 * k)), Y = int(std::lround(y0 * k)); std::vector<uint8_t> b(size_t(pw) * size_t(ph) * 4); double t = now(); Painter P(s); const int st = Painter::strip(k);
        std::vector<int> cut{Y}; while (cut.back() < Y + ph) cut.push_back(std::min(Y + ph, (cut.back() / st + 1) * st)); for (size_t i = 0; i + 1 < cut.size(); i++) P.render(k, X, cut[i], pw, cut[i + 1] - cut[i], b.data() + size_t(cut[i] - Y) * size_t(pw) * 4, size_t(pw) * 4);
        printf("painted in %.1f s\n", now() - t); std::ofstream o(std::string(a[3]) + "_paint.ppm", std::ios::binary); o << "P6\n" << pw << " " << ph << "\n255\n"; std::string q(size_t(pw) * size_t(ph) * 3, 0); for (size_t i = 0; i < size_t(pw) * size_t(ph); i++) for (size_t c = 0; c < 3; c++) q[i * 3 + c] = char(b[i * 4 + c]); o << q; return 0;
    }
#endif
    shot({s.color, s.text}, rgb(s.paper.base), "_raw", mode == "names"); if (mode == "all") { shot({s.foil}, SK_ColorBLACK, "_foil"); shot({s.flow}, SK_ColorBLACK, "_flow"); if (s.relief) shot({s.relief}, SK_ColorBLACK, "_relief"); }
    if (mode == "time") { std::vector<std::thread> T; t0 = now(); for (int i = 0; i < 4; i++) T.emplace_back([&, i] { auto S = SkSurfaces::Raster(SkImageInfo::MakeN32Premul(900, 900)); for (int j = 0; j < 4; j++) { S->getCanvas()->save(); S->getCanvas()->scale(8, 8); S->getCanvas()->translate(float(-100 - 100 * i), float(-300 - 100 * j)); s.color(*S->getCanvas()); s.flow(*S->getCanvas()); S->getCanvas()->restore(); } }); for (auto& t : T) t.join(); printf("16 tiles of 900 px at 8 px/mm, 4 threads: %.2f s\n", now() - t0); }
    return 0;
} catch (const std::exception& e) { printf("error: %s\n", e.what()); return 1; }
