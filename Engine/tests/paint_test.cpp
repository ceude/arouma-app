// The finish, the files and the C interface, tried on a small drawing of its own.
//   paint_test <fonts> <out folder>                       tile independence, PDF, JPEG, stop, errors
//   paint_test cmp <passes.json> <out.ppm> [n]            paints stored passes of the reference (scratch only), whole sheet n times smaller
//   paint_test bench <fonts> <out folder> <px per mm>     time of the whole sheet as PDF
#include "arouma.h"
#include "artwork.h"
#include "image.h"
#include "jpeg.h"
#include "paint.h"
#include "rng.h"
#include "shapes.h"
#include "include/core/SkData.h"
#include "include/core/SkImage.h"
#include "nlohmann/json.hpp"
#include <chrono>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <iostream>
using namespace ar; using json = nlohmann::json;
static int bad = 0;
#define CHECK(x) do { if (!(x)) { bad++; std::printf("FAILED line %d: %s\n", __LINE__, #x); } } while (0)
static double now() { return std::chrono::duration<double>(std::chrono::steady_clock::now().time_since_epoch()).count(); }

// ---- a wreath of leaves round a gold plate
class Demo : public Artwork {
public:
    Demo(Family&& f, const Wishes& w) : F(std::move(f)), w(w) {}
    void solve(const Progress& p) override { for (int i = 0; i <= 10; i++) if (p && !p(i / 10.)) throw Cancelled(); load(); }
    json layout_json() const override { return {{"n", F.size()}}; }
    void load_layout(const json& j) override { if (j.at("n").get<size_t>() != F.size()) throw std::runtime_error("another family"); load(); }
    std::vector<NameBox> names() const override { std::vector<NameBox> v; for (auto& p : F.all) v.push_back({p->id, p->x, p->y, 40, 16, p->ang}); return v; }
    std::map<std::string, int> faults() const override { return {{"misread", 0}, {"overlap", 0}}; }
    bool own_finish() const override { return w.art == "woven"; }
    void weave(double k, int x, int y, int W, int H, uint8_t* o, size_t st) override { for (int j = 0; j < H; j++) for (int i = 0; i < W; i++) { uint8_t* p = o + size_t(j) * st + i * 4; bool a = (int(std::floor((x + i) / k)) + int(std::floor((y + j) / k))) & 1; p[0] = a ? 140 : 20; p[1] = 30; p[2] = 40; p[3] = 255; } }
    Sheet sheet() override {
        const bool big = w.art == "big"; Sheet s; s.W = big ? 700 : 200; s.H = big ? 1000 : 300; s.paper = paper(w.art == "night" ? "night" : "ivory"); enum { C, G, D, T, R };
        auto pass = [this, big](int m) { return [this, m, big](Canvas& c) {
            auto put = [&](const Path& p, const std::string& col, double a, double id, bool gold = false) { if (m == C) c.drawPath(p, fill(gold ? "#b98a3a" : col)); else if (m == G) c.drawPath(p, fill(gold ? "#ffffff" : "#000000")); else if (m == D) { char b[8]; std::snprintf(b, 8, "#%02x%02x%02x", int(127.5 + 127 * std::cos(2 * a)), int(127.5 + 127 * std::sin(2 * a)), int(20 + 215 * id)); c.drawPath(p, fill(b)); } else if (m == R) c.drawPath(p, fill("#c0c0c0")); };
            if (big) { PyRandom r(int64_t(4)); for (int i = 0; i < 40000; i++) { double x = r.uniform(20, 680), y = r.uniform(20, 980), a = r.uniform(0, 6.28); Leaf3 l = leaf_shape(r.uniform(3, 9), r.uniform(.4, 3)); put(xform(l.whole, Mat::RotateDeg(float(deg(a))).postTranslate(float(x), float(y))), i % 3 ? "#5f4024" : "#8a653e", a, r.random(), i % 11 == 0); } c.translate(250, 350); }
            PB q; q.addRect(SkRect::MakeLTRB(8, 8, 192, 292)); q.addRect(SkRect::MakeLTRB(12, 12, 188, 288)); q.setFillType(SkPathFillType::kEvenOdd); put(q.detach(), "", 0, .2, true);
            for (auto& p : F.all) { PyRandom r(p->id); Leaf3 l = leaf_shape(40, 17); Mat M = Mat::RotateDeg(float(deg(p->ang))).postTranslate(float(p->x), float(p->y)); put(xform(l.whole, M), "#23563f", p->ang, r.random()); put(xform(l.lower, M), "#163a2a", p->ang, r.random()); if (m == T) { TextOpt o; o.size = 9; o.cx = p->x; o.cy = p->y; o.angle = deg(p->ang); c.drawPath(text_path(p->name, fonts(w.latin()).name, o), fill("#f6ecd2")); } }
            put(moved(toranj(60, 22), 100, 150), "", 0, .4, true); put(moved(toranj(55, 18), 100, 150), "#7f2a1d", 0, .7); TextOpt o; o.width = 70; o.cx = 100; o.cy = 150; if (m == C || m == G) c.drawPath(text_path(w.title, fonts(w.latin()).name, o), fill(m == C ? "#b98a3a" : "#ff0000"));
        }; };
        s.color = pass(C); s.foil = pass(G); s.flow = pass(D); s.text = pass(T); s.relief = pass(R); return s;
    }
private:
    Family F; Wishes w; void load() { size_t n = F.size(); for (size_t i = 0; i < n; i++) { double a = 2 * M_PI * double(i) / double(n); F.all[i]->x = 100 + 62 * std::cos(a); F.all[i]->y = 150 + 105 * std::sin(a); F.all[i]->ang = a + .4; } }
};
namespace ar { std::unique_ptr<Artwork> make_artwork(Family&& f, const Wishes& w) { return std::make_unique<Demo>(std::move(f), w); } }

static std::string slurp(const std::string& p) { std::ifstream f(p, std::ios::binary); return {std::istreambuf_iterator<char>(f), {}}; }
static void ppm(const std::string& p, const std::vector<uint8_t>& a, int w, int h) { std::ofstream f(p, std::ios::binary); f << "P6\n" << w << " " << h << "\n255\n"; std::vector<char> l(size_t(w) * 3); for (int y = 0; y < h; y++) { for (int x = 0; x < w; x++) for (int c = 0; c < 3; c++) l[size_t(x) * 3 + size_t(c)] = char(a[(size_t(y) * size_t(w) + size_t(x)) * 4 + size_t(c)]); f.write(l.data(), std::streamsize(l.size())); } }

static int compare(const char* meta, const char* out, int small) {
    json j = json::parse(slurp(meta)); std::string base = meta; base.resize(base.size() - 5); const double k = j["k"]; const int X = j["x"], Y = j["y"], w = j["w"], h = j["h"]; Sheet s; s.W = j["W"]; s.H = j["H"]; auto P = j["paper"]; s.paper = {P["base"], P["warm"], P["fibre"], P["tooth"], P["mottle"], P["edge"]}; s.wob = j["wob"];
    std::map<std::string, Draw*> D{{"color", &s.color}, {"foil", &s.foil}, {"flow", &s.flow}, {"text", &s.text}, {"relief", &s.relief}};
    for (auto& [m, d] : D) { std::ifstream f(base + "_" + m + ".raw", std::ios::binary | std::ios::ate); if (!f) continue; auto data = SkData::MakeUninitialized(size_t(f.tellg())); f.seekg(0); f.read(static_cast<char*>(data->writable_data()), std::streamsize(data->size())); auto im = SkImages::RasterFromData(SkImageInfo::Make(w, h, kRGBA_8888_SkColorType, kPremul_SkAlphaType), data, size_t(w) * 4); *d = [=](Canvas& c) { c.save(); c.scale(float(1 / k), float(1 / k)); c.translate(float(X), float(Y)); c.drawImage(im, 0, 0, SkSamplingOptions()); c.restore(); }; }
    Painter p(s); int rx = j["rx"], ry = j["ry"], rw = j["rw"], rh = j["rh"]; if (small > 1) { rw = int(std::lround(s.W * k / small)); rh = int(std::lround(s.H * k / small)); } std::vector<uint8_t> a(size_t(rw) * size_t(rh) * 4); double t = now(); p.render(k / small, rx, ry, rw, rh, a.data(), size_t(rw) * 4); std::printf("%s painted in %.2f s", out, now() - t); t = now(); p.render(k / small, rx, ry, rw, rh, a.data(), size_t(rw) * 4); std::printf(", again %.2f s\n", now() - t); ppm(out, a, rw, rh); return 0;
}
static ar_sheet* open(const char* art, int n, const char* layout = nullptr) { json f = {{"name", "حمد"}, {"kids", json::array()}}; const char* N[] = {"راشد", "عبدالعزيز", "سعد", "عبدالرحمن", "ناصر"}; for (int i = 1; i < n; i++) f["kids"].push_back({{"name", N[i % 5]}}); json q = {{"family", f}, {"wishes", {{"art", art}, {"title", "آل وارف"}}}}; char* e = nullptr; ar_sheet* s = ar_open(q.dump().c_str(), layout, nullptr, nullptr, &e); if (e) { std::printf("error: %s\n", e); ar_free(e); } return s; }

int main(int argc, char** argv) {
    if (argc > 3 && !std::strcmp(argv[1], "cmp")) return compare(argv[2], argv[3], argc > 4 ? std::atoi(argv[4]) : 1);
    if (argc > 4 && !std::strcmp(argv[1], "bench")) { ar_set_fonts(argv[2]); ar_sheet* s = open("big", 14); double t = now(); bool ok = ar_write_pdf(s, std::atof(argv[4]), 3, (std::string(argv[3]) + "/bench.pdf").c_str(), "bench", nullptr, nullptr); std::printf("PDF %d %.1f s\n", ok, now() - t); std::string v = argv[3]; t = now(); ok = ar_write_jpeg(s, 1000, 88, "أرومة", 1, (v + "/bench.jpg").c_str(), nullptr, nullptr) && ok; std::printf("1000 px picture %.1f s\n", now() - t); ar_close(s); s = open("big", 14); t = now(); ok = ar_write_jpeg(s, 1000, 88, nullptr, 0, (v + "/bench2.jpg").c_str(), nullptr, nullptr) && ok; std::printf("first 1000 px picture of a new sheet %.1f s\n", now() - t); ar_close(s); std::ifstream st("/proc/self/status"); for (std::string l; std::getline(st, l);) if (l.rfind("VmHWM", 0) == 0) std::printf("%s\n", l.c_str()); return !ok; }
    if (argc < 3) return 2;
    ar_set_fonts(argv[1]); const std::string out = argv[2]; char* e = nullptr;
    CHECK(!ar_layout_json(nullptr) && !ar_faults_json(nullptr) && !ar_names_json(nullptr) && !ar_render(nullptr, 1, 0, 0, 1, 1, nullptr, 4, nullptr, nullptr)); ar_close(nullptr); ar_free(nullptr); { double w = 5, h = 5; ar_size(nullptr, &w, &h); CHECK(w == 0 && h == 0); }
    CHECK(!ar_open("{", nullptr, nullptr, nullptr, &e) && e); ar_free(e); CHECK(!ar_open("{\"family\":{\"name\":\"a\"},\"wishes\":{\"art\":\"ivory\"}}", "{\"n\":7}", nullptr, nullptr, &e) && e && std::strstr(e, "another")); ar_free(e);
    CHECK(!ar_open("{\"family\":{\"name\":\"a\"},\"wishes\":{\"art\":\"ivory\"}}", nullptr, [](void*, double f) { return f < .5; }, nullptr, &e) && !e);
    for (const char* art : {"ivory", "night", "woven"}) {
        ar_sheet* s = open(art, 14); CHECK(s); if (!s) continue; char* l = ar_layout_json(s); ar_sheet* u = open(art, 14, l); CHECK(u); char *n = ar_names_json(s), *f = ar_faults_json(s); CHECK(json::parse(n).size() == 14 && json::parse(f)["overlap"] == 0); ar_free(n); ar_free(f); ar_free(l);
        for (double k : {8., 5.3, 2.4, 1., .37}) {                        // one piece against many crooked pieces, from two sheets
            int x = int(-3 * k) - 1, y = int(40 * k) - 5, w = int(110 * k), h = int(130 * k); size_t st = size_t(w) * 4; std::vector<uint8_t> a(st * size_t(h)), b(a.size()); double t = now(); CHECK(ar_render(s, k, x, y, w, h, a.data(), st, nullptr, nullptr)); t = now() - t;
            PyRandom r(int64_t(k * 10)); for (int j = 0; j < h;) { int m = std::min(h - j, 1 + r.randrange(std::max(2, h / 3))); for (int i = 0; i < w;) { int v = std::min(w - i, 1 + r.randrange(std::max(2, w / 2))); CHECK(ar_render(u, k, x + i, y + j, v, m, b.data() + size_t(j) * st + size_t(i) * 4, st, nullptr, nullptr)); i += v; } j += m; }
            size_t d = 0; for (size_t i = 0; i < a.size(); i++) d += a[i] != b[i]; std::printf("%s k=%.2f %dx%d: %zu bytes differ, %.2f s\n", art, k, w, h, d, t); CHECK(d == 0); if (k > 7) ppm(out + "/demo_" + art + ".ppm", a, w, h);
        }
        std::string pdf = out + "/demo_" + art + ".pdf", jpg = out + "/demo_" + art + ".jpg"; double last = 0; auto up = [](void* p, double f) { double& v = *static_cast<double*>(p); bool ok = f >= v; v = f; return ok; };
        CHECK(ar_write_pdf(s, 5, 3, pdf.c_str(), "شجرة آل وارف 𝄞", up, &last)); CHECK(last == 1); last = 0; CHECK(ar_write_jpeg(s, 1501, 88, art[0] == 'n' ? "Arouma önizleme" : "أرومة معاينة", .8, jpg.c_str(), up, &last));
        std::remove((out + "/stop.pdf").c_str()); CHECK(!ar_write_pdf(s, 5, 3, (out + "/stop.pdf").c_str(), "", [](void*, double f) { return f < .4; }, nullptr)); CHECK(slurp(out + "/stop.pdf").empty()); CHECK(slurp(out + "/stop.pdf.part").empty()); CHECK(!ar_write_pdf(s, 5, 3, "/no/such/folder/a.pdf", "", nullptr, nullptr));
        {                                                                   // the mark: everywhere, stronger where asked for, and pieces fit together
            const int w = 400, h = 600; const size_t st = size_t(w) * 4; std::vector<uint8_t> clean(st * size_t(h)), one, soft, two; CHECK(ar_render(s, 2, 0, 0, w, h, clean.data(), st, nullptr, nullptr)); one = soft = two = clean; const char* t = "أرومة · معاينة";
            CHECK(ar_mark(s, 2, 0, 0, w, h, one.data(), st, t, 40, .8)); CHECK(ar_mark(s, 2, 0, 0, w, h, soft.data(), st, t, 40, .4));
            for (int y = 0; y < h; y += 150) for (int x = 0; x < w; x += 130) CHECK(ar_mark(s, 2, x, y, std::min(130, w - x), std::min(150, h - y), two.data() + size_t(y) * st + size_t(x) * 4, st, t, 40, .8));
            size_t apart = 0; double strong = 0, weak = 0; int empty = 0; for (size_t i = 0; i < one.size(); i++) { apart += std::abs(one[i] - two[i]) > 12; strong += std::abs(one[i] - clean[i]); weak += std::abs(soft[i] - clean[i]); }
            for (int y = 0; y < h; y += 200) for (int x = 0; x < w; x += 200) { size_t n = 0; for (int j = 0; j < 200; j++) for (int i = 0; i < 200; i++) { const size_t at = size_t(y + j) * st + size_t(x + i) * 4; n += std::abs(one[at] - clean[at]) + std::abs(one[at + 1] - clean[at + 1]) > 12; } empty += n < 800; }
            std::printf("%s mark: %zu bytes apart, strength %.2f and %.2f, empty squares %d\n", art, apart, strong / double(one.size()), weak / double(one.size()), empty); CHECK(apart < 60 && strong > 1.4 * weak && weak > 0 && empty == 0);
            CHECK(!ar_mark(s, 2, 0, 0, w, h, two.data(), st, "", 40, .8) && !ar_mark(s, 2, 0, 0, w, h, two.data(), st, t, 40, 0) && !ar_mark(nullptr, 2, 0, 0, w, h, two.data(), st, t, 40, .8) && !ar_write_jpeg(s, 300, 80, t, 0, (out + "/stop.jpg").c_str(), nullptr, nullptr));
        }
        ar_close(s); ar_close(u);
    }
    std::printf(bad ? "%d checks failed\n" : "all good\n", bad); return bad != 0;
}
