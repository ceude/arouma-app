// The C interface. No exception leaves this file.
#include "arouma.h"
#include "artwork.h"
#include "image.h"
#include "jpeg.h"
#include "paint.h"
#include "nlohmann/json.hpp"
#include <cstring>
#include <mutex>
using namespace ar; using json = nlohmann::json;
struct ar_sheet { std::unique_ptr<Artwork> art; std::unique_ptr<Painter> paint; double W = 0, H = 0; mutable std::mutex mx; };
namespace {
char* text(const std::string& s) { char* p = static_cast<char*>(std::malloc(s.size() + 1)); if (p) std::memcpy(p, s.c_str(), s.size() + 1); return p; }
Progress progress(ar_progress cb, void* user) { return cb ? Progress([cb, user](double f) { return cb(user, clip(f, 0, 1)); }) : Progress(); }
/// Pixels of any artwork: painted, or woven by the artwork itself.
bool pixels(ar_sheet* s, double k, int x, int y, int w, int h, uint8_t* rgba, size_t stride, const Progress& p) {
    if (!s->art->own_finish()) return s->paint->render(k, x, y, w, h, rgba, stride, p);
    if (p && !p(0)) return false;
    const int B = 256, n = (h + B - 1) / B; for (int i = 0; i < n; i++) { int a = i * B, m = std::min(B, h - a); s->art->weave(k, x, y + a, w, m, rgba + size_t(a) * stride, stride); if (p && !p(double(i + 1) / n)) return false; }
    return true;
}
/// Hands the rectangle to `take` in strips that follow the painter's own tiles.
bool strips(ar_sheet* s, double k, int x, int y, int w, int h, const Progress& p, const std::function<void(uint8_t*, size_t, int, int)>& take) {
    const int c = Painter::strip(k); const size_t stride = size_t(w) * 4; std::vector<uint8_t> buf;
    for (int a = y, end = y + h; a < end;) {
        int m = (a % c + c) % c, n = std::min(c - m, end - a); buf.resize(std::max(buf.size(), stride * size_t(n))); const double f0 = double(a - y) / h, f1 = double(n) / h;
        if (!pixels(s, k, x, a, w, n, buf.data(), stride, p ? Progress([&](double f) { return p((f0 + f * f1) * .995); }) : Progress())) return false;
        take(buf.data(), stride, a, n); a += n;
    }
    return true;
}
/// Writes to a side file first: the real name only ever holds a complete file.
struct File {
    std::string path, part; std::FILE* f; explicit File(const char* p) : path(p), part(path + ".part"), f(std::fopen(part.c_str(), "wb")) { if (!f) throw std::runtime_error("cannot write " + path); }
    ~File() { if (f) { std::fclose(f); std::remove(part.c_str()); } }
    Sink sink() { return [this](const uint8_t* d, size_t n) { if (std::fwrite(d, 1, n, f) != n) throw std::runtime_error("cannot write " + path); }; }
    void keep() { bool ok = std::fflush(f) == 0; ok = std::fclose(f) == 0 && ok; f = nullptr; if (ok) { std::remove(path.c_str()); ok = std::rename(part.c_str(), path.c_str()) == 0; } if (!ok) { std::remove(part.c_str()); throw std::runtime_error("cannot write " + path); } }
};
/// Repeated slanting text: pale letters with a thin dark rim, so it can be read on ivory and on night green. It is anchored in the middle of the
/// sheet, so pieces of the sheet that are marked one by one fit together.
struct Watermark {
    Path one; SkRect box = SkRect::MakeEmpty(); double em = 0;
    /// size: of the letters in pixels; widest: the longest a line of text may become.
    Watermark(const std::string& t, double size, double widest) {
        std::string font = has_arabic(t) ? "Amiri-Bold.ttf" : "Fondamento-Regular.ttf"; if (!font_covers(t, font)) font = "Amiri-Bold.ttf";
        TextOpt o; em = o.size = size; one = text_path(t, font, o); box = tight(one); if (box.width() > widest) { em = o.size = o.size * widest / box.width(); one = text_path(t, font, o); box = tight(one); } if (box.isEmpty()) throw std::runtime_error("empty watermark");
    }
    /// The one for a whole picture of w × h pixels.
    static Watermark whole(const std::string& t, int w, int h) { const double m = std::min(w, h); return Watermark(t, m * (has_arabic(t) ? .092 : .076), m * .55); }
    /// cx, cy: the middle of the sheet in pixels, seen from the corner of this piece.
    void draw(uint8_t* rgba, size_t stride, int w, int h, double cx, double cy, double strength) const {
        auto s = SkSurfaces::WrapPixels(SkImageInfo::Make(w, h, kRGBA_8888_SkColorType, kPremul_SkAlphaType), rgba, stride); if (!s) throw std::bad_alloc(); auto* c = s->getCanvas(); c->translate(float(cx), float(cy)); c->rotate(-32);
        SkMatrix back; if (!c->getTotalMatrix().invert(&back)) return; const SkRect seen = back.mapRect(SkRect::MakeWH(float(w), float(h)));
        const double dx = box.width() + em * 2.2, dy = em * 3.0; const float line = float(std::max(.8, em * .034)); const int j0 = int(std::floor((seen.top() - em * 2) / dy)), j1 = int(std::ceil((seen.bottom() + em * 2) / dy)), i0 = int(std::floor(seen.left() / dx)) - 2, i1 = int(std::ceil(seen.right() / dx)) + 1;
        SkPaint dark = stroke("#1a120a", line * 2, .36 * strength), pale = fill("#ffffff", .50 * strength);
        for (int j = j0; j <= j1; j++) for (int i = i0; i <= i1; i++) { double x = (i + (j & 1 ? .5 : 0)) * dx, y = j * dy; SkRect b = box.makeOffset(float(x - box.centerX()), float(y - box.centerY())); if (c->quickReject(b.makeOutset(line * 2, line * 2))) continue; c->save(); c->translate(float(x - box.centerX()), float(y - box.centerY())); c->drawPath(one, dark); c->drawPath(one, pale); c->restore(); }
    }
};
}  // namespace
extern "C" {
void ar_set_fonts(const char* folder) { try { set_font_dir(folder ? folder : ""); } catch (...) {} }
ar_sheet* ar_open(const char* request, const char* layout, ar_progress cb, void* user, char** error) {
    if (error) *error = nullptr;
    auto fail = [&](const std::string& t) { if (error) *error = text(t); return static_cast<ar_sheet*>(nullptr); };
    try {
        if (!request) return fail("no request");
        json j = json::parse(request); auto s = std::make_unique<ar_sheet>(); Wishes w = Wishes::from_json(j.at("wishes")); s->art = make_artwork(Family::from_json(j.at("family")), w); std::atomic<bool> stop{false};
        if (layout) { s->art->load_layout(json::parse(layout)); if (cb) cb(user, 1); } else { Progress p = progress(cb, user); s->art->solve([&](double f) { if (stop) return false; if (p && !p(f)) { stop = true; return false; } return true; }); if (stop) return nullptr; }
        Sheet sh = s->art->sheet(); s->W = sh.W; s->H = sh.H; if (!s->art->own_finish()) s->paint = std::make_unique<Painter>(std::move(sh)); return s.release();
    } catch (const Cancelled&) { return nullptr; } catch (const std::exception& e) { return fail(e.what()); } catch (...) { return fail("unknown error"); }
}
void ar_close(ar_sheet* s) { try { delete s; } catch (...) {} }
char* ar_layout_json(const ar_sheet* s) { if (!s) return nullptr; try { std::lock_guard<std::mutex> l(s->mx); return text(s->art->layout_json().dump()); } catch (...) { return nullptr; } }
char* ar_faults_json(const ar_sheet* s) { if (!s) return nullptr; try { std::lock_guard<std::mutex> l(s->mx); json j = json::object(); for (auto& [k, v] : s->art->faults()) j[k] = v; return text(j.dump()); } catch (...) { return nullptr; } }
char* ar_names_json(const ar_sheet* s) {
    if (!s) return nullptr; try { std::lock_guard<std::mutex> l(s->mx); json a = json::array(); for (auto& b : s->art->names()) a.push_back({{"id", b.id}, {"x", b.x}, {"y", b.y}, {"w", b.w}, {"h", b.h}, {"ang", b.ang}}); return text(a.dump()); } catch (...) { return nullptr; }
}
void ar_size(const ar_sheet* s, double* w, double* h) { if (w) *w = s ? s->W : 0; if (h) *h = s ? s->H : 0; }
bool ar_render(ar_sheet* s, double k, int x, int y, int w, int h, uint8_t* rgba, size_t stride, ar_progress cb, void* user) {
    try { return s && rgba && w > 0 && h > 0 && stride >= size_t(w) * 4 && pixels(s, k, x, y, w, h, rgba, stride, progress(cb, user)); } catch (...) { return false; }
}
bool ar_mark(const ar_sheet* s, double k, int x, int y, int w, int h, uint8_t* rgba, size_t stride, const char* mark, double size, double strength) {
    try {
        if (!s || !rgba || w < 1 || h < 1 || stride < size_t(w) * 4 || !mark || !*mark || !(k > 0) || !(size > 1) || !(strength > 0 && strength <= 1)) return false;
        Watermark(mark, size, size * 40).draw(rgba, stride, w, h, s->W * k * .5 - x, s->H * k * .5 - y, strength); return true;
    } catch (...) { return false; }
}
bool ar_write_pdf(ar_sheet* s, double k, double bleed, const char* path, const char* title, ar_progress cb, void* user) {
    try {
        if (!s || !path || !(k > 0) || !(bleed >= 0)) return false;
        File f(path); const Progress p = progress(cb, user); const int b = int(std::ceil(bleed * k - 1e-6)), w = int(std::lround(s->W * k)) + 2 * b, h = int(std::lround(s->H * k)) + 2 * b;
        PdfPage g; g.W = s->W; g.H = s->H; g.bleed = bleed; g.x = g.y = -b / k; g.w = w / k; g.h = h / k; g.px_w = w; g.px_h = h; g.title = title ? title : "";
        if (!write_pdf(f.sink(), g, [&](JpegWriter& j) { return strips(s, k, -b, -b, w, h, p, [&](uint8_t* px, size_t st, int, int n) { j.rows(px, st, n); }); })) return false;
        f.keep(); if (p) p(1); return true;
    } catch (...) { return false; }
}
bool ar_write_jpeg(ar_sheet* s, int longest, int quality, const char* mark, double strength, const char* path, ar_progress cb, void* user) {
    try {
        if (!s || !path || longest < 1 || (mark && *mark && !(strength > 0 && strength <= 1))) return false;
        File f(path); const Progress p = progress(cb, user); const double k = longest / std::max(s->W, s->H); const int w = std::max(1, int(std::lround(s->W * k))), h = std::max(1, int(std::lround(s->H * k))); std::optional<Watermark> m; if (mark && *mark) m.emplace(Watermark::whole(mark, w, h));
        JpegWriter j(f.sink(), w, h, quality, k, true); if (!strips(s, k, 0, 0, w, h, p, [&](uint8_t* px, size_t st, int y, int n) { if (m) m->draw(px, st, w, n, w * .5, h * .5 - y, strength); j.rows(px, st, n); })) return false;
        j.finish(); f.keep(); if (p) p(1); return true;
    } catch (...) { return false; }
}
void ar_free(char* t) { std::free(t); }
const char* ar_version(void) { return "1.0"; }
}
