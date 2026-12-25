// Files for the customer: baseline JPEG and a one-page PDF. Both are written while the sheet is painted, so memory stays small.
#pragma once
#include <array>
#include <cstdint>
#include <cstdio>
#include <functional>
#include <string>
#include <vector>
namespace ar {
using Sink = std::function<void(const uint8_t*, size_t)>;                  // takes bytes in order; throws when they cannot be stored
/// Full colour resolution (4:4:4), standard Huffman tables, one restart interval per row of blocks (rows are coded on several threads).
class JpegWriter {
public:
    JpegWriter(Sink out, int w, int h, int quality, double px_per_mm = 0, bool with_profile = false);
    void rows(const uint8_t* rgba, size_t stride, int n);                  // the next n rows of pixels, any number at a time
    void finish();                                                         // throws if rows are missing
private:
    Sink out; int w, h, have = 0, band = 0; float div[2][64]; std::vector<uint8_t> rest; int nrest = 0;
    void encode(const uint8_t* rgba, size_t stride, int real, std::vector<uint8_t>& o) const; void put(std::vector<std::vector<uint8_t>>& bands);
};
std::vector<uint8_t> srgb_profile();                                       // small ICC profile (version 2)

/// One page at true size. The picture is a single JPEG that is streamed into the file: no joints, so no seams in any viewer or printer.
struct PdfPage {
    double W = 0, H = 0, bleed = 0;                                        // trimmed sheet and bleed in millimetres
    double x = 0, y = 0, w = 0, h = 0; int px_w = 0, px_h = 0;             // place of the picture in millimetres from the top left of the trimmed sheet; its pixels
    int quality = 93; std::string title;                                   // UTF-8
};
/// paint() hands all rows to the writer; if it returns false the file is worthless and write_pdf returns false.
bool write_pdf(const Sink& out, const PdfPage& p, const std::function<bool(JpegWriter&)>& paint);
}  // namespace ar
