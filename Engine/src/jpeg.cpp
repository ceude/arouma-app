#include "jpeg.h"
#include "image.h"
#include <cstring>
#include <stdexcept>
namespace ar {
namespace {
const uint8_t ZZ[64] = {0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5, 12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28, 35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51, 58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63};
const uint8_t QL[64] = {16, 11, 10, 16, 24, 40, 51, 61, 12, 12, 14, 19, 26, 58, 60, 55, 14, 13, 16, 24, 40, 57, 69, 56, 14, 17, 22, 29, 51, 87, 80, 62, 18, 22, 37, 56, 68, 109, 103, 77, 24, 35, 55, 64, 81, 104, 113, 92, 49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98, 112, 100, 103, 99};
const uint8_t QC[64] = {17, 18, 24, 47, 99, 99, 99, 99, 18, 21, 26, 66, 99, 99, 99, 99, 24, 26, 56, 99, 99, 99, 99, 99, 47, 66, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99};
// Huffman tables of the standard (annex K): number of codes per length, then the symbols
const uint8_t DCL[] = {0, 1, 5, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11}, DCC[] = {0, 3, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11};
const uint8_t ACL[] = {0, 2, 1, 3, 3, 2, 4, 3, 5, 5, 4, 4, 0, 0, 1, 0x7d, 0x01, 0x02, 0x03, 0x00, 0x04, 0x11, 0x05, 0x12, 0x21, 0x31, 0x41, 0x06, 0x13, 0x51, 0x61, 0x07, 0x22, 0x71, 0x14, 0x32, 0x81, 0x91, 0xa1, 0x08, 0x23, 0x42, 0xb1, 0xc1, 0x15, 0x52, 0xd1, 0xf0, 0x24, 0x33, 0x62, 0x72, 0x82, 0x09, 0x0a, 0x16, 0x17, 0x18, 0x19, 0x1a, 0x25, 0x26, 0x27, 0x28, 0x29, 0x2a, 0x34, 0x35, 0x36, 0x37, 0x38, 0x39, 0x3a, 0x43, 0x44, 0x45, 0x46, 0x47, 0x48, 0x49, 0x4a, 0x53, 0x54, 0x55, 0x56, 0x57, 0x58, 0x59, 0x5a, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6a, 0x73, 0x74, 0x75, 0x76, 0x77, 0x78, 0x79, 0x7a, 0x83, 0x84, 0x85, 0x86, 0x87, 0x88, 0x89, 0x8a, 0x92, 0x93, 0x94, 0x95, 0x96, 0x97, 0x98, 0x99, 0x9a, 0xa2, 0xa3, 0xa4, 0xa5, 0xa6, 0xa7, 0xa8, 0xa9, 0xaa, 0xb2, 0xb3, 0xb4, 0xb5, 0xb6, 0xb7, 0xb8, 0xb9, 0xba, 0xc2, 0xc3, 0xc4, 0xc5, 0xc6, 0xc7, 0xc8, 0xc9, 0xca, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8, 0xd9, 0xda, 0xe1, 0xe2, 0xe3, 0xe4, 0xe5, 0xe6, 0xe7, 0xe8, 0xe9, 0xea, 0xf1, 0xf2, 0xf3, 0xf4, 0xf5, 0xf6, 0xf7, 0xf8, 0xf9, 0xfa};
const uint8_t ACC[] = {0, 2, 1, 2, 4, 4, 3, 4, 7, 5, 4, 4, 0, 1, 2, 0x77, 0x00, 0x01, 0x02, 0x03, 0x11, 0x04, 0x05, 0x21, 0x31, 0x06, 0x12, 0x41, 0x51, 0x07, 0x61, 0x71, 0x13, 0x22, 0x32, 0x81, 0x08, 0x14, 0x42, 0x91, 0xa1, 0xb1, 0xc1, 0x09, 0x23, 0x33, 0x52, 0xf0, 0x15, 0x62, 0x72, 0xd1, 0x0a, 0x16, 0x24, 0x34, 0xe1, 0x25, 0xf1, 0x17, 0x18, 0x19, 0x1a, 0x26, 0x27, 0x28, 0x29, 0x2a, 0x35, 0x36, 0x37, 0x38, 0x39, 0x3a, 0x43, 0x44, 0x45, 0x46, 0x47, 0x48, 0x49, 0x4a, 0x53, 0x54, 0x55, 0x56, 0x57, 0x58, 0x59, 0x5a, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6a, 0x73, 0x74, 0x75, 0x76, 0x77, 0x78, 0x79, 0x7a, 0x82, 0x83, 0x84, 0x85, 0x86, 0x87, 0x88, 0x89, 0x8a, 0x92, 0x93, 0x94, 0x95, 0x96, 0x97, 0x98, 0x99, 0x9a, 0xa2, 0xa3, 0xa4, 0xa5, 0xa6, 0xa7, 0xa8, 0xa9, 0xaa, 0xb2, 0xb3, 0xb4, 0xb5, 0xb6, 0xb7, 0xb8, 0xb9, 0xba, 0xc2, 0xc3, 0xc4, 0xc5, 0xc6, 0xc7, 0xc8, 0xc9, 0xca, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8, 0xd9, 0xda, 0xe2, 0xe3, 0xe4, 0xe5, 0xe6, 0xe7, 0xe8, 0xe9, 0xea, 0xf2, 0xf3, 0xf4, 0xf5, 0xf6, 0xf7, 0xf8, 0xf9, 0xfa};
struct Code { uint16_t bits[256] = {}; uint8_t len[256] = {}; explicit Code(const uint8_t* t) { int k = 16; uint32_t c = 0; for (int l = 1; l <= 16; l++, c <<= 1) for (int i = 0; i < t[l - 1]; i++, k++, c++) { bits[t[k]] = uint16_t(c); len[t[k]] = uint8_t(l); } } };
struct Codes { Code dc[2]{Code(DCL), Code(DCC)}, ac[2]{Code(ACL), Code(ACC)}; };
const Codes& codes() { static const Codes c; return c; }
struct Bits {
    std::vector<uint8_t>& o; uint64_t acc = 0; int n = 0;
    void put(uint32_t v, int l) { acc = acc << l | v; n += l; while (n >= 8) { uint8_t b = uint8_t(acc >> (n - 8)); o.push_back(b); if (b == 0xff) o.push_back(0); n -= 8; } }
    void flush() { if (n) put((1u << (8 - n)) - 1, 8 - n); }
};
// forward cosine transform of Arai, Agui and Nakajima; the scale factors are part of the divisors
void dct(float* d) {
    for (int pass = 0; pass < 2; pass++) {
        const int s = pass ? 8 : 1;                                       // rows, then columns
        for (int i = 0; i < 8; i++) {
            float* p = d + (pass ? i : i * 8); float a0 = p[0] + p[7 * s], a7 = p[0] - p[7 * s], a1 = p[s] + p[6 * s], a6 = p[s] - p[6 * s], a2 = p[2 * s] + p[5 * s], a5 = p[2 * s] - p[5 * s], a3 = p[3 * s] + p[4 * s], a4 = p[3 * s] - p[4 * s];
            float b0 = a0 + a3, b3 = a0 - a3, b1 = a1 + a2, b2 = a1 - a2; p[0] = b0 + b1; p[4 * s] = b0 - b1; float z1 = (b2 + b3) * .707106781f; p[2 * s] = b3 + z1; p[6 * s] = b3 - z1;
            b0 = a4 + a5; b1 = a5 + a6; b2 = a6 + a7; float z5 = (b0 - b2) * .382683433f, z2 = .541196100f * b0 + z5, z4 = 1.306562965f * b2 + z5, z3 = b1 * .707106781f, z11 = a7 + z3, z13 = a7 - z3; p[5 * s] = z13 + z2; p[3 * s] = z13 - z2; p[s] = z11 + z4; p[7 * s] = z11 - z4;
        }
    }
}
int size_of(int v) { v = v < 0 ? -v : v; int n = 0; while (v) { n++; v >>= 1; } return n; }
void be(std::vector<uint8_t>& o, uint32_t v, int n) { while (n--) o.push_back(uint8_t(v >> (8 * n))); }
}  // namespace

JpegWriter::JpegWriter(Sink o, int w_, int h_, int quality, double k, bool prof) : out(std::move(o)), w(w_), h(h_) {
    if (w < 1 || h < 1 || w > 65500 || h > 65500) throw std::runtime_error("picture size out of range");
    quality = std::clamp(quality, 1, 100); int sc = quality < 50 ? 5000 / quality : 200 - 2 * quality; uint8_t Q[2][64]; const double A[8] = {1, 1.387039845, 1.306562965, 1.175875602, 1, .785694958, .541196100, .275899379};
    for (int t = 0; t < 2; t++) for (int i = 0; i < 64; i++) { int q = std::clamp(((t ? QC : QL)[i] * sc + 50) / 100, 1, 255); Q[t][i] = uint8_t(q); div[t][i] = float(1 / (q * A[i / 8] * A[i % 8] * 8)); }
    std::vector<uint8_t> b{0xff, 0xd8, 0xff, 0xe0}; be(b, 16, 2); for (char c : {'J', 'F', 'I', 'F', '\0'}) b.push_back(uint8_t(c)); be(b, 0x0101, 2); int d = int(std::lround(k * 10)); if (d > 0) { b.push_back(2); be(b, uint32_t(std::min(d, 65535)), 2); be(b, uint32_t(std::min(d, 65535)), 2); } else { b.push_back(0); be(b, 1, 2); be(b, 1, 2); } be(b, 0, 2);
    if (prof) { auto P = srgb_profile(); be(b, 0xffe2, 2); be(b, uint32_t(P.size() + 16), 2); for (char c : "ICC_PROFILE") b.push_back(uint8_t(c)); b.push_back(1); b.push_back(1); b.insert(b.end(), P.begin(), P.end()); }
    for (int t = 0; t < 2; t++) { be(b, 0xffdb, 2); be(b, 67, 2); b.push_back(uint8_t(t)); for (int i = 0; i < 64; i++) b.push_back(Q[t][ZZ[i]]); }
    be(b, 0xffc0, 2); be(b, 17, 2); b.push_back(8); be(b, uint32_t(h), 2); be(b, uint32_t(w), 2); b.push_back(3); for (int c = 0; c < 3; c++) { b.push_back(uint8_t(c + 1)); b.push_back(0x11); b.push_back(c ? 1 : 0); }
    auto dht = [&](int id, const uint8_t* t) { int n = 0; for (int i = 0; i < 16; i++) n += t[i]; be(b, 0xffc4, 2); be(b, uint32_t(19 + n), 2); b.push_back(uint8_t(id)); b.insert(b.end(), t, t + 16 + n); }; dht(0x00, DCL); dht(0x10, ACL); dht(0x01, DCC); dht(0x11, ACC);
    be(b, 0xffdd, 2); be(b, 4, 2); be(b, uint32_t((w + 7) / 8), 2); be(b, 0xffda, 2); be(b, 12, 2); b.push_back(3); for (int c = 0; c < 3; c++) { b.push_back(uint8_t(c + 1)); b.push_back(c ? 0x11 : 0); } b.push_back(0); b.push_back(63); b.push_back(0);
    out(b.data(), b.size()); rest.resize(size_t(w) * 4 * 8);
}
void JpegWriter::encode(const uint8_t* px, size_t stride, int real, std::vector<uint8_t>& o) const {
    const Codes& T = codes(); Bits bw{o}; int dc[3] = {}; alignas(16) float B[3][64]; o.reserve(size_t(w) * 6);
    for (int x0 = 0; x0 < w; x0 += 8) {
        for (int y = 0; y < 8; y++) {
            const uint8_t* s = px + size_t(std::min(y, real - 1)) * stride;
            for (int x = 0; x < 8; x++) { const uint8_t* p = s + size_t(std::min(x0 + x, w - 1)) * 4; float r = p[0], g = p[1], b = p[2]; int i = y * 8 + x; B[0][i] = .299f * r + .587f * g + .114f * b - 128; B[1][i] = -.168735892f * r - .331264108f * g + .5f * b; B[2][i] = .5f * r - .418687589f * g - .081312411f * b; }
        }
        for (int c = 0; c < 3; c++) {
            float* d = B[c]; dct(d); const float* q = div[c ? 1 : 0]; int v[64]; for (int i = 0; i < 64; i++) v[i] = int(d[i] * q[i] + 16384.5f) - 16384;
            const Code &D = T.dc[c ? 1 : 0], &A = T.ac[c ? 1 : 0]; auto val = [&](int x, int n) { bw.put(uint32_t(x < 0 ? x + (1 << n) - 1 : x), n); };
            int e = v[0] - dc[c], n = size_of(e); dc[c] = v[0]; bw.put(D.bits[n], D.len[n]); if (n) val(e, n);
            int run = 0; for (int i = 1; i < 64; i++) { int a = v[ZZ[i]]; if (!a) { run++; continue; } a = std::clamp(a, -1023, 1023); while (run > 15) { bw.put(A.bits[0xf0], A.len[0xf0]); run -= 16; } n = size_of(a); int s = run << 4 | n; bw.put(A.bits[s], A.len[s]); val(a, n); run = 0; }
            if (run) bw.put(A.bits[0], A.len[0]);
        }
    }
    bw.flush();
}
void JpegWriter::put(std::vector<std::vector<uint8_t>>& bands) { for (auto& b : bands) { if (band) { const uint8_t m[2] = {0xff, uint8_t(0xd0 + ((band - 1) & 7))}; out(m, 2); } out(b.data(), b.size()); band++; } }
void JpegWriter::rows(const uint8_t* px, size_t stride, int n) {
    if (have + n > h) throw std::runtime_error("too many rows");
    have += n; const size_t line = size_t(w) * 4;
    while (n > 0 && nrest > 0) { std::memcpy(rest.data() + line * size_t(nrest), px, line); px += stride; n--; if (++nrest == 8) { std::vector<std::vector<uint8_t>> b(1); encode(rest.data(), line, 8, b[0]); put(b); nrest = 0; } }
    const int m = n / 8; for (int a = 0; a < m; a += 64) { std::vector<std::vector<uint8_t>> b(size_t(std::min(64, m - a))); run_parallel(int(b.size()), default_threads(), [&](int i, int) { encode(px + size_t(a + i) * 8 * stride, stride, 8, b[size_t(i)]); }); put(b); }
    px += size_t(m) * 8 * stride; n -= m * 8; for (; n > 0; n--, px += stride) std::memcpy(rest.data() + line * size_t(nrest++), px, line);
}
void JpegWriter::finish() {
    if (have != h) throw std::runtime_error("rows are missing");
    if (nrest) { std::vector<std::vector<uint8_t>> b(1); encode(rest.data(), size_t(w) * 4, nrest, b[0]); put(b); nrest = 0; }
    const uint8_t e[2] = {0xff, 0xd9}; out(e, 2);
}

std::vector<uint8_t> srgb_profile() {
    std::vector<uint8_t> tags[7]; const char* name[9] = {"desc", "cprt", "wtpt", "rXYZ", "gXYZ", "bXYZ", "rTRC", "gTRC", "bTRC"}; auto str = [](std::vector<uint8_t>& o, const char* s, size_t n) { for (size_t i = 0; i < n; i++) o.push_back(uint8_t(*s ? *s++ : 0)); }; auto fx = [](std::vector<uint8_t>& o, double v) { be(o, uint32_t(int32_t(std::lround(v * 65536))), 4); };
    str(tags[0], "desc", 8); be(tags[0], 5, 4); str(tags[0], "sRGB", 5); tags[0].resize(tags[0].size() + 78); str(tags[1], "text", 8); str(tags[1], "No copyright, use freely", 25);
    const double X[4][3] = {{.9642, 1, .8249}, {.4360747, .2225045, .0139322}, {.3850649, .7168786, .0971045}, {.1430804, .0606169, .7141733}}; for (int i = 0; i < 4; i++) { str(tags[2 + i], "XYZ ", 8); for (double v : X[i]) fx(tags[2 + i], v); }
    str(tags[6], "curv", 8); be(tags[6], 1024, 4); for (int i = 0; i < 1024; i++) { double v = i / 1023.; v = v <= .04045 ? v / 12.92 : std::pow((v + .055) / 1.055, 2.4); be(tags[6], uint32_t(std::lround(v * 65535)), 2); }
    std::vector<uint8_t> body, table; uint32_t at[7]; const uint32_t start = 128 + 4 + 9 * 12; for (int i = 0; i < 7; i++) { while (body.size() % 4) body.push_back(0); at[i] = start + uint32_t(body.size()); body.insert(body.end(), tags[i].begin(), tags[i].end()); } while (body.size() % 4) body.push_back(0);
    be(table, 9, 4); for (int i = 0; i < 9; i++) { int t = std::min(i, 6); str(table, name[i], 4); be(table, at[t], 4); be(table, uint32_t(tags[t].size()), 4); }
    std::vector<uint8_t> o; be(o, start + uint32_t(body.size()), 4); be(o, 0, 4); be(o, 0x02100000, 4); str(o, "mntrRGB XYZ ", 12); for (int v : {2026, 1, 1, 0, 0, 0}) be(o, uint32_t(v), 2); str(o, "acsp", 4); o.resize(68); fx(o, .9642); fx(o, 1); fx(o, .8249); o.resize(128); o.insert(o.end(), table.begin(), table.end()); o.insert(o.end(), body.begin(), body.end()); return o;
}
}  // namespace ar
