// Letters of the woven sheet: Latin capitals on the stitch grid (10 high, strokes 2 thick, y up) and thread lines in Arabic. The angular family name is in sadu_kufic.cpp.
#include "sadu.h"
#include "rng.h"
#include "include/core/SkColorSpace.h"
#include <algorithm>
#include <mutex>
namespace ar::sadu {
namespace {
using U32 = std::u32string;
U32 decode(const std::string& s) { U32 o; for (size_t i = 0; i < s.size();) { uint8_t c = uint8_t(s[i]); size_t n = c < 0x80 ? 1 : c < 0xE0 ? 2 : c < 0xF0 ? 3 : 4; char32_t u = n == 1 ? c : c & (0xFF >> (n + 1)); for (size_t k = 1; k < n && i + k < s.size(); k++) u = (u << 6) | (uint8_t(s[i + k]) & 0x3F); o.push_back(u); i += n; } return o; }
Pts parse(const char*& c) { Pts p; for (;;) { char* e; double x = strtod(c, &e); c = e + 1; double y = strtod(c, &e); c = e; p.push_back({x, y}); if (*c == ' ') { c++; continue; } return p; } }
std::vector<Pts> glyph_of(const char* c) { std::vector<Pts> g; while (*c) { g.push_back(parse(c)); if (*c == ';') c++; } return g; }
#define RING15 "2.5,1 1,2.5 1,7.5 2.5,9 3.5,9 5,7.5 5,2.5 3.5,1 2.5,1"
#define RING8 "2.5,1 1,2.5 1,6.5 2.5,8 3.5,8 5,6.5 5,2.5 3.5,1 2.5,1"
#define CEE "5,7 5,7.5 3.5,9 2.5,9 1,7.5 1,2.5 2.5,1 3.5,1 5,2.5 5,3"
#define ESS "5,7 5,7.5 3.5,9 2.5,9 1,7.5 1,6.5 2.5,5 3.5,5 5,3.5 5,2.5 3.5,1 2.5,1 1,2.5 1,3"
#define GEE "5,7 5,7.5 3.5,9 2.5,9 1,7.5 1,2.5 2.5,1 5,1 5,5 3,5"
#define CED ";3,0 3,-1 2.1,-2.6"
struct Def { char32_t c; const char* s; double w; };
const Def TAB[] = {
    {U'A', "1,0 1,7.5 2.5,9 3.5,9 5,7.5 5,0;1,4 5,4", 6}, {U'B', "1,1 1,9 3.5,9 5,7.5 5,6.8 3.8,5 1,5;3.5,5 5,3.5 5,2.5 3.5,1 0,1;0,9 2,9", 6}, {U'C', CEE, 6}, {U'D', "0,1 3.5,1 5,2.5 5,7.5 3.5,9 0,9;1,1 1,9", 6}, {U'E', "5,9 1,9 1,1 5,1;1,5 4,5", 5}, {U'F', "5,9 1,9 1,0;1,5 4,5", 5}, {U'G', GEE, 6},
    {U'H', "1,0 1,10;5,0 5,10;1,5 5,5", 6}, {U'I', "1,0 1,10", 2}, {U'J', "4,10 4,2.5 2.5,1 0,1", 5}, {U'K', "1,0 1,10;5,10 5,8.5 1.8,5.3;1.8,4.7 5,1.5 5,0", 6}, {U'L', "1,10 1,1 5,1", 5}, {U'M', "1,0 1,10;7,0 7,10;1,8.6 4,5.4 7,8.6", 8}, {U'N', "1,0 1,10;6,0 6,10;1,7.8 6,2.2", 7}, {U'O', RING15, 6}, {U'P', "1,0 1,9 3.5,9 5,7.5 5,5.5 3.5,4 1,4", 6},
    {U'R', "1,0 1,9 3.5,9 5,7.5 5,6.5 3.5,5 1,5;2.6,5 5,2.6 5,0", 6}, {U'S', ESS, 6}, {U'T', "0,9 6,9;3,9 3,0", 6}, {U'U', "1,10 1,2.5 2.5,1 3.5,1 5,2.5 5,10", 6}, {U'V', "1,10 1,6 2.55,2.4 2.7,0;5,10 5,6 3.45,2.4 3.3,0", 6}, {U'Y', "1,10 1,6.8 3,4.8 5,6.8 5,10;3,5 3,0", 6}, {U'Z', "0,9 5,9 5,7 1,3 1,1 6,1", 6},
    {U'Q', RING15 ";3.2,3.4 5.8,0.2", 6}, {U'W', "1,0 1,10;7,0 7,10;1,1.4 4,4.6 7,1.4", 8}, {U'X', "1,10 1,8.2 5,1.8 5,0;5,10 5,8.2 1,1.8 1,0", 6}, {U'\u018F', "1,7 1,7.5 2.5,9 3.5,9 5,7.5 5,2.5 3.5,1 2.5,1 1,2.5 1,5 5,5", 6}, {U'\u00C6', "1,0 1,7.5 2.5,9 8,9;1,4 5,4;5,9 5,1 8,1;5,5 7.5,5", 8}, {U'\u0152', "8,9 2.5,9 1,7.5 1,2.5 2.5,1 8,1;5,9 5,1;5,5 7.5,5", 8},
    {U'0', RING15, 6}, {U'1', "1,7.4 2.6,9 2.6,0", 3.6}, {U'2', "1,7.5 2.5,9 3.5,9 5,7.5 5,6 1,2 1,1 6,1", 6}, {U'3', "0,9 3.5,9 5,7.5 5,6.5 3.5,5 2,5;3.5,5 5,3.5 5,2.5 3.5,1 0,1", 6}, {U'4', "1,10 1,4 6,4;4.4,6 4.4,0", 6}, {U'5', "5,9 1,9 1,5.5 3.5,5.5 5,4 5,2.5 3.5,1 0,1", 6}, {U'6', "5,9 2.5,9 1,7.5 1,2.5 2.5,1 3.5,1 5,2.5 5,4 3.5,5.5 1,5.5", 6}, {U'7', "0,9 5,9 5,7 2.6,4.6 2.6,0", 6},
    {U'8', "2.5,1 1,2.5 1,3.5 2.5,5 3.5,5 5,3.5 5,2.5 3.5,1 2.5,1;2.5,5 1,6.5 1,7.5 2.5,9 3.5,9 5,7.5 5,6.5 3.5,5 2.5,5", 6}, {U'9', "1,1 3.5,1 5,2.5 5,7.5 3.5,9 2.5,9 1,7.5 1,6 2.5,4.5 5,4.5", 6}, {U',', "1,2 1,0 0,-1.4", 2}, {U'.', "1,0 1,2", 2},
    {U':', "1,1 1,3;1,6 1,8", 2}, {U';', "1,2 1,0 0,-1.4;1,6 1,8", 2}, {U'\'', "1,10 1,7.4", 2}, {U'-', "0,5 4,5", 4}, {U'/', "0.6,0 4.4,10", 5}, {U'(', "3,10.4 1.2,8.4 1.2,1.6 3,-0.4", 3.6}, {U')', "0.6,10.4 2.4,8.4 2.4,1.6 0.6,-0.4", 3.6}, {U'+', "0,5 6,5;3,2 3,8", 6}, {U'*', "3,2.6 3,7.4;.9,3.8 5.1,6.2;.9,6.2 5.1,3.8", 6}, {U'&', "6,0 1.4,6.4 1.4,8 2.4,9 3.4,9 4.4,8 4.4,6.8 1,3.6 1,2.2 2.2,1 3.4,1 6,4", 6}, {U'!', "1,10 1,3.6;1,0 1,2", 2}, {U'?', "1,7.5 2.5,9 3.5,9 5,7.5 5,6.6 3,4.8 3,3.4;3,0 3,2", 6},
    {U'\u0130', "1,0 1,9;1,11 1,13", 2}, {U'\u00D6', RING8 ";1,11 1,13;5,11 5,13", 6}, {U'\u00DC', "1,9 1,2.5 2.5,1 3.5,1 5,2.5 5,9;1,11 1,13;5,11 5,13", 6}, {U'\u015E', ESS CED, 6}, {U'\u00C7', CEE CED, 6}, {U'\u011E', GEE ";1,13.4 1,12.6 1.8,11.8 4.2,11.8 5,12.6 5,13.4", 6}, {U'\u00DF', ESS, 6}};
// other accented capitals = plain letter + mark; marks are drawn for a letter 6 stitches wide
struct Acc { const char* set; char base; char mark; };
const Acc ACC[] = {{"À", 'A', 'g'}, {"Á", 'A', 'a'}, {"Â", 'A', 'c'}, {"Ã", 'A', 't'}, {"Ä", 'A', 'd'}, {"Å", 'A', 'o'}, {"Ā", 'A', 'm'}, {"Ă", 'A', 'b'}, {"Ą", 'A', 'k'}, {"Ć", 'C', 'a'}, {"Č", 'C', 'v'}, {"Ċ", 'C', 'p'}, {"Ď", 'D', 'v'}, {"È", 'E', 'g'}, {"É", 'E', 'a'}, {"Ê", 'E', 'c'}, {"Ë", 'E', 'd'}, {"Ē", 'E', 'm'}, {"Ė", 'E', 'p'}, {"Ę", 'E', 'k'}, {"Ě", 'E', 'v'}, {"Ģ", 'G', 'k'}, {"Ġ", 'G', 'p'}, {"Ĝ", 'G', 'c'},
    {"Ì", 'I', 'g'}, {"Í", 'I', 'a'}, {"Î", 'I', 'c'}, {"Ï", 'I', 'd'}, {"Ī", 'I', 'm'}, {"Į", 'I', 'k'}, {"Ķ", 'K', 'k'}, {"Ĺ", 'L', 'a'}, {"Ļ", 'L', 'k'}, {"Ñ", 'N', 't'}, {"Ń", 'N', 'a'}, {"Ň", 'N', 'v'}, {"Ņ", 'N', 'k'}, {"Ò", 'O', 'g'}, {"Ó", 'O', 'a'}, {"Ô", 'O', 'c'}, {"Õ", 'O', 't'}, {"Ō", 'O', 'm'}, {"Ő", 'O', 'd'}, {"Ŕ", 'R', 'a'}, {"Ř", 'R', 'v'}, {"Ś", 'S', 'a'}, {"Š", 'S', 'v'}, {"Ș", 'S', 'k'}, {"Ţ", 'T', 'k'}, {"Ț", 'T', 'k'}, {"Ť", 'T', 'v'},
    {"Ù", 'U', 'g'}, {"Ú", 'U', 'a'}, {"Û", 'U', 'c'}, {"Ū", 'U', 'm'}, {"Ů", 'U', 'o'}, {"Ű", 'U', 'd'}, {"Ų", 'U', 'k'}, {"Ý", 'Y', 'a'}, {"Ÿ", 'Y', 'd'}, {"Ź", 'Z', 'a'}, {"Ż", 'Z', 'p'}, {"Ž", 'Z', 'v'}, {"Đ", 'D', '-'}, {"Ð", 'D', '-'}, {"Ł", 'L', '-'}, {"Ø", 'O', '/'}};
const char* mark_of(char m) { switch (m) { case 'g': return "1.6,13.4 3.6,11.4"; case 'a': return "4.4,13.4 2.4,11.4"; case 'c': return "1,11.4 3,13.2 5,11.4"; case 'v': return "1,13.4 3,11.6 5,13.4"; case 't': return "0.8,11.6 2.2,12.8 3.8,11.8 5.2,13"; case 'd': return "1,11 1,13;5,11 5,13"; case 'p': return "3,11 3,13"; case 'o': return "3,11.2 3,13.4"; case 'm': return "0.6,12.2 5.4,12.2"; case 'b': return "1,13.4 1,12.6 1.8,11.8 4.2,11.8 5,12.6 5,13.4"; case 'k': return "3,0 3,-1 2.1,-2.6"; case '-': return "0,5 3,5"; default: return "0.6,0.6 5.4,9.4"; } }
struct Letter { std::vector<Pts> s; double w = 6; };
const std::map<char32_t, Letter>& letters() {
    static const std::map<char32_t, Letter> M = [] { std::map<char32_t, Letter> m; for (auto& d : TAB) m[d.c] = {glyph_of(d.s), d.w}; for (auto& a : ACC) { Letter l = m[char32_t(a.base)]; double sh = l.w / 2 - 3; for (auto& q : glyph_of(mark_of(a.mark))) { Pts p; for (V2 v : q) p.push_back({l.w < 4 ? 1 + (v.x - 3) * .45 : v.x + sh, v.y}); l.s.push_back(p); } m[decode(a.set)[0]] = l; } return m; }(); return M;
}
char32_t upper(char32_t c, bool tr) {
    if (c == 'i') return tr ? 0x130 : 'I'; if (c == 0x131) return 'I'; if (c >= 'a' && c <= 'z') return c - 32; if (c >= 0xE0 && c <= 0xFE && c != 0xF7) return c - 32; if (c == 0xFF) return 0x178; if (c == 0x259) return 0x18F; if (c == 0x219 || c == 0x21B) return c - 1;
    if ((c >= 0x100 && c <= 0x137) || (c >= 0x14A && c <= 0x177)) return c == 0x130 ? c : c & ~1u; if ((c >= 0x139 && c <= 0x148) || (c >= 0x179 && c <= 0x17E)) return (c & 1) ? c : c - 1; if (c == 0x2019 || c == 0x2018 || c == 0x2BC || c == 0x2BB || c == 0x60 || c == 0xB4) return '\''; if (c == 0x2013 || c == 0x2014 || c == 0x2010 || c == 0x2011) return '-'; if (c == 0xA0 || c == '\t') return ' '; return c;
}
U32 upper(const std::string& t, bool tr) { U32 o; for (char32_t c : decode(t)) { if (c == 0x307) { if (!o.empty() && o.back() == 'I') o.back() = 0x130; continue; } if (c == 0x2026) { o.insert(o.end(), 3, U'.'); continue; } const char32_t u = upper(c, tr); if (u == ' ' || letters().count(u)) o.push_back(u); } if (o.empty() && !t.empty()) o.assign(3, U'.'); return o; }   // what cannot be woven is left out
const Letter& letter(char32_t c) { return letters().at(c); }
/// Stroke with mitred corners and butt ends; a closed stroke comes back as two rings.
Path bar(const Pts& P, double w) {
    size_t n = P.size(); Pts N; for (size_t i = 0; i + 1 < n; i++) N.push_back((P[i + 1] - P[i]).unit().perp()); bool closed = (P[0] - P[n - 1]).len() < 1e-6; Pts l, r;
    for (size_t i = 0; i < n; i++) { V2 a = closed && (i == 0 || i == n - 1) ? N.back() : N[i ? i - 1 : 0], b = closed && (i == 0 || i == n - 1) ? N[0] : N[std::min(n - 2, i)], m = (a + b).unit(); double k = std::min(1.6, 1 / m.dot(b)); l.push_back(P[i] + m * (k * w / 2)); r.push_back(P[i] - m * (k * w / 2)); }
    if (closed) return op(poly(l), poly(r), kXOR_SkPathOp).value_or(poly(l)); std::reverse(r.begin(), r.end()); l.insert(l.end(), r.begin(), r.end()); return poly(l);
}
Path glyph(char32_t c, double sx = 1, double w = 2) { std::vector<Path> v; for (auto& s : letter(c).s) { Pts p; for (V2 q : s) p.push_back({(q.x - 1) * sx + 1, q.y}); v.push_back(bar(p, w)); } return unite(v); }
struct Bits { int w; std::vector<std::pair<int, int>> on; };            // cells: (column, row above the line)
const Bits& bitmap(char32_t c) {
    static std::mutex mx; static std::map<char32_t, Bits> C; std::lock_guard<std::mutex> L(mx); if (auto i = C.find(c); i != C.end()) return i->second; const int q = 8; int w = int(std::ceil(letter(c).w));
    auto s = SkSurfaces::Raster(SkImageInfo::MakeA8(w * q, 18 * q)); auto* cv = s->getCanvas(); cv->clear(SK_ColorTRANSPARENT); cv->scale(q, -q); cv->translate(0, -14); cv->drawPath(glyph(c), fill("#ffffff")); SkPixmap pm; s->peekPixels(&pm);
    Bits b; b.w = w; for (int r = 0; r < 18; r++) for (int x = 0; x < w; x++) { double m = 0; for (int j = 0; j < q; j++) for (int i = 0; i < q; i++) m += *pm.addr8(x * q + i, r * q + j); if (m / (q * q * 255.) > .45) b.on.push_back({x, 13 - r}); } return C[c] = b;
}
constexpr double S0 = .62;
double kern(char32_t a, char32_t b) { static const struct { char a, b; double k; } K[] = {{'L', 'T', -2.2}, {'L', 'V', -1.5}, {'L', 'Y', -1.6}, {'F', 'A', -1}, {'T', 'A', -1}, {'Y', 'A', -1}, {'V', 'A', -.6}, {'A', 'V', -.6}, {'A', 'T', -1}, {'A', 'Y', -1}}; for (auto& q : K) if (char32_t(q.a) == a && char32_t(q.b) == b) return q.k; return 0; }
bool joins(char32_t c) { return U32(U"بتثنيیپجحخچسشصضطظعغفقكکگلمهئـ").find(c) != U32::npos; }      // to the letter after it
/// Places where this font lets a dot leave its letter. In front of ج ح خ چ it lifts a tooth over their stroke; the dots of ي have no place there and are set upright beside the tooth, where يحيى reads تحيى. A short stretch of the line keeps the tooth down and its dots clear of the leg of ج. The same for the dot of ب before a last ج ح خ (مصبح), and before چ. After ر and ز the dot of ب would hang on their tail (ربيع, زبير): a hair of air.
U32 clear_dots(U32 u) {
    auto hah = [](char32_t c) { return c == U'ج' || c == U'ح' || c == U'خ' || c == U'چ'; };
    for (size_t i = u.size(); i-- > 0;) {
        const char32_t c = u[i], n = i + 1 < u.size() ? u[i + 1] : 0, p = i ? u[i - 1] : 0; const bool first = !joins(p), last = i + 2 >= u.size() || u[i + 2] == U' ';
        if (hah(n) && ((first && (c == U'ي' || c == U'ی' || c == U'پ')) || (n == U'چ' && (c == U'ب' || c == U'پ')) || (!first && last && c == U'ب'))) u.insert(u.begin() + long(i) + 1, U'\u0640');
        if (c == U'ب' && (p == U'ر' || p == U'ز' || p == U'ژ')) u.insert(u.begin() + long(i), U'\u200A');
    }
    return u;
}
}  // namespace
Cells cells(const std::string& t, bool tr) { Cells o; int x = 0; for (char32_t c : upper(t, tr)) { if (c == ' ') { x += 4; continue; } auto& b = bitmap(c); for (auto [i, j] : b.on) o.at.push_back({x + i, j}); x += b.w + 1; } o.w = x - 1; return o; }
Path cell_path(const Cells& C, double k, double cx, double cy) {
    double s = S0 * k, w2 = C.w / 2.; std::map<int, std::vector<int>> R; for (auto [x, y] : C.at) R[y].push_back(x); PB o;
    for (auto& [y, X] : R) { std::sort(X.begin(), X.end()); int a = X[0], b = X[0]; for (size_t i = 1; i <= X.size(); i++) { if (i < X.size() && X[i] == b + 1) { b = X[i]; continue; } o.addRect(SkRect::MakeLTRB(float(cx + (a - w2) * s), float(cy + (5 - y - 1) * s - .004), float(cx + (b + 1 - w2) * s), float(cy + (5 - y) * s + .004))); if (i < X.size()) a = b = X[i]; } }
    return o.detach();
}
Path stitches(const Cells& C, double k, double cx, double cy, uint64_t seed) {
    double s = S0 * k, h = s * .60, e = s * .235; NpRandom r(seed); PB o; o.setFillType(SkPathFillType::kWinding);
    for (auto [x, y] : C.at) { V2 c; c.x = cx + (x + .5 - C.w / 2.) * s + r.normal(0, s * .028); c.y = cy + (4.5 - y) * s + r.normal(0, s * .028);
        for (int g : {-1, 1}) { V2 d{.7071, g * .7071}, n{-d.y, d.x}; double L = h * 1.18; o.addPath(poly({c + d * L + n * (e * .7), c + n * (e * 1.25), c - d * L + n * (e * .7), c - d * L - n * (e * .7), c - n * (e * 1.25), c + d * L - n * (e * .7)})); } }
    return o.detach();
}
Path latin_strokes(const std::string& t, bool tr, double sx, double w, double gap) {
    std::vector<Path> v; double x = 0; char32_t pv = 0; for (char32_t c : upper(t, tr)) { x += kern(pv, c) * sx; pv = c; if (c == ' ') { x += 5 * sx; continue; } double W = (letter(c).w - 2) * sx + 2; v.push_back(moved(xform(glyph(c, sx, w), Mat::Scale(1, -1)), x, 0)); x += W + gap; } return unite(v);
}
Path latin_line(const std::string& t, bool tr, double cx, double cy, double z) { Path p = latin_strokes(t, tr, 1.05, 2.0, 1.6); double k = z * .56 / 10; Path q = xform(p, Mat::Scale(float(k), float(k))); auto b = tight(q); return moved(q, cx - (b.left() + b.right()) / 2, cy + 5 * k); }
Path thread_text(const std::string& t, double size, double cx, double cy, double wght) {
    const U32 u = clear_dots(decode(t)); Feats fs; for (size_t i = 0; i < u.size(); i++) { if (u[i] == 0x647 || u[i] == 0x629) fs.push_back({"cv01", {int(i), int(i) + 1}, 1}); if ((u[i] == U'ت' || u[i] == U'ث' || u[i] == U'ن') && i + 1 < u.size() && u[i + 1] == U'خ') fs.push_back({"rclt", {int(i), int(i) + 1}, 0}); }   // plain heh and teh marbuta; dots of ت before خ side by side, not one over the other
    TextOpt o; o.size = size; o.cx = cx; o.cy = cy; if (font_covers(t, "ReemKufi.ttf")) { o.feats = fs; o.var = {{"wght", wght}}; return text_path(to_utf8({u.begin(), u.end()}), "ReemKufi.ttf", o); } o.size = size * 1.05; return text_path(t, "Amiri-Bold.ttf", o);
}
Path fit_box(const Path& p, double cx, double cy, double w, double h) { auto b = tight(p); if (b.isEmpty()) return p; double k = std::min(w > 0 ? w / b.width() : 1e9, h > 0 ? h / b.height() : 1e9); Path q = xform(p, Mat::Scale(float(k), float(k))); b = tight(q); return moved(q, cx - (b.left() + b.right()) / 2, cy - (b.top() + b.bottom()) / 2); }
}  // namespace ar::sadu
