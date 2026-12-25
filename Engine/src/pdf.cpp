#include "jpeg.h"
#include <cmath>
#include <ctime>
#include <stdexcept>
namespace ar {
namespace {
std::string num(double v) { char b[40]; std::snprintf(b, sizeof b, "%.4f", v); std::string s = b; for (char& c : s) if (c == ',') c = '.'; while (s.back() == '0') s.pop_back(); if (s.back() == '.') s.pop_back(); return s == "-0" ? "0" : s; }
std::string utf16(const std::string& t) {                                 // text string of a PDF: UTF-16 with byte order mark, as hex
    std::string o = "<FEFF"; char b[8]; auto unit = [&](unsigned u) { std::snprintf(b, sizeof b, "%04X", u & 0xffff); o += b; };
    for (size_t i = 0; i < t.size();) {
        unsigned char c = static_cast<unsigned char>(t[i]); int n = c < 0x80 ? 1 : c >> 5 == 6 ? 2 : c >> 4 == 14 ? 3 : c >> 3 == 30 ? 4 : 0; unsigned u = n == 1 ? c : n ? c & (0xffu >> (n + 1)) : 0xfffd; if (!n || i + size_t(n) > t.size()) { unit(0xfffd); i++; continue; }
        for (int k = 1; k < n; k++) u = u << 6 | (static_cast<unsigned char>(t[i + size_t(k)]) & 63); i += size_t(n); if (u >= 0x10000) { u -= 0x10000; unit(0xd800 + (u >> 10)); unit(0xdc00 + (u & 1023)); } else unit(u);
    }
    return o + ">";
}
}  // namespace
bool write_pdf(const Sink& sink, const PdfPage& p, const std::function<bool(JpegWriter&)>& paint) {
    size_t pos = 0, at[9] = {}; uint64_t id[2] = {0xcbf29ce484222325ull, 0x9ae16a3b2f90404full}; const double U = 72 / 25.4;
    Sink out = [&](const uint8_t* d, size_t n) { pos += n; for (size_t i = 0; i < n; i += 61) { id[0] = (id[0] ^ d[i]) * 0x100000001b3ull; id[1] = (id[1] ^ (d[i] + i)) * 0x100000001b3ull; } sink(d, n); };
    auto say = [&](const std::string& s) { out(reinterpret_cast<const uint8_t*>(s.data()), s.size()); }; auto obj = [&](int n, const std::string& s) { at[n] = pos; say(std::to_string(n) + " 0 obj\n" + s + "\nendobj\n"); };
    const double b = p.bleed, W = (p.W + 2 * b) * U, H = (p.H + 2 * b) * U; const std::string box = "[0 0 " + num(W) + " " + num(H) + "]", trim = "[" + num(b * U) + " " + num(b * U) + " " + num(W - b * U) + " " + num(H - b * U) + "]";
    say("%PDF-1.6\n%\xE2\xE3\xCF\xD3\n"); obj(1, "<< /Type /Catalog /Pages 2 0 R /ViewerPreferences << /DisplayDocTitle true >> >>"); obj(2, "<< /Type /Pages /Kids [3 0 R] /Count 1 >>");
    obj(3, "<< /Type /Page /Parent 2 0 R /MediaBox " + box + " /CropBox " + box + " /BleedBox " + box + " /TrimBox " + trim + " /ArtBox " + trim + " /Resources << /XObject << /P 5 0 R >> /ColorSpace << /C 7 0 R >> >> /Contents 4 0 R >>");
    std::string c = "q " + num(p.w * U) + " 0 0 " + num(p.h * U) + " " + num((p.x + b) * U) + " " + num(H - (p.y + p.h + b) * U) + " cm /P Do Q"; obj(4, "<< /Length " + std::to_string(c.size()) + " >>\nstream\n" + c + "\nendstream");
    at[5] = pos; say("5 0 obj\n<< /Type /XObject /Subtype /Image /Width " + std::to_string(p.px_w) + " /Height " + std::to_string(p.px_h) + " /ColorSpace 7 0 R /BitsPerComponent 8 /Interpolate true /Filter /DCTDecode /Length 6 0 R >>\nstream\n");
    size_t s = pos; { JpegWriter j(out, p.px_w, p.px_h, p.quality); if (!paint(j)) return false; j.finish(); } size_t n = pos - s; say("\nendstream\nendobj\n"); obj(6, std::to_string(n));
    obj(7, "[/ICCBased 8 0 R]"); auto icc = srgb_profile(); at[8] = pos; say("8 0 obj\n<< /N 3 /Alternate /DeviceRGB /Length " + std::to_string(icc.size()) + " >>\nstream\n"); out(icc.data(), icc.size()); say("\nendstream\nendobj\n");
    char date[40] = ""; std::time_t t = std::time(nullptr); std::tm g{}; if (gmtime_r(&t, &g)) std::strftime(date, sizeof date, "D:%Y%m%d%H%M%SZ", &g);
    size_t info = pos; say("9 0 obj\n<< /Title " + utf16(p.title) + " /Creator (Arouma) /Producer (Arouma) /CreationDate (" + date + ") /Trapped /False >>\nendobj\n");
    size_t x = pos; std::string r = "xref\n0 10\n0000000000 65535 f \n"; char e[32]; for (int i = 1; i < 10; i++) { std::snprintf(e, sizeof e, "%010llu 00000 n \n", static_cast<unsigned long long>(i == 9 ? info : at[i])); r += e; }
    char h[40]; std::snprintf(h, sizeof h, "%016llX%016llX", static_cast<unsigned long long>(id[0]), static_cast<unsigned long long>(id[1])); say(r + "trailer\n<< /Size 10 /Root 1 0 R /Info 9 0 R /ID [<" + h + "> <" + h + ">] >>\nstartxref\n" + std::to_string(x) + "\n%%EOF\n"); return true;
}
}  // namespace ar
