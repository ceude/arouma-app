// Whatever a user types, only characters that our fonts can draw reach the drawing.
#include "gfx.h"
#include <hb.h>
namespace ar {
namespace {
/// Letters of the presentation blocks (old PDF and spreadsheet files hold them) back to plain letters.
void plain_arabic(uint32_t c, std::vector<uint32_t>& o) {
    static const std::vector<uint32_t> T = [] { std::vector<uint32_t> t; auto add = [&](std::initializer_list<uint32_t> l, int n) { for (auto u : l) t.insert(t.end(), size_t(n), u); };
        add({0x621}, 1); add({0x622, 0x623, 0x624, 0x625}, 2); add({0x626}, 4); add({0x627}, 2); add({0x628}, 4); add({0x629}, 2); add({0x62A, 0x62B, 0x62C, 0x62D, 0x62E}, 4); add({0x62F, 0x630, 0x631, 0x632}, 2); add({0x633, 0x634, 0x635, 0x636, 0x637, 0x638, 0x639, 0x63A, 0x641, 0x642, 0x643, 0x644, 0x645, 0x646, 0x647}, 4); add({0x648, 0x649}, 2); add({0x64A}, 4); return t; }();
    if (c >= 0xFE80 && c < 0xFE80 + T.size()) { o.push_back(T[c - 0xFE80]); return; }
    if (c >= 0xFEF5 && c <= 0xFEFC) { static const uint32_t A[] = {0x622, 0x623, 0x625, 0x627}; o.push_back(0x644); o.push_back(A[(c - 0xFEF5) / 2]); return; }
    static const struct { uint32_t a, b, to; } P[] = {{0xFB50, 0xFB51, 0x671}, {0xFB56, 0xFB59, 0x67E}, {0xFB66, 0xFB69, 0x679}, {0xFB7A, 0xFB7D, 0x686}, {0xFB88, 0xFB89, 0x688}, {0xFB8A, 0xFB8B, 0x698}, {0xFB8C, 0xFB8D, 0x691}, {0xFB8E, 0xFB91, 0x6A9}, {0xFB92, 0xFB95, 0x6AF}, {0xFB9E, 0xFB9F, 0x6BA}, {0xFBA6, 0xFBA9, 0x6C1}, {0xFBAA, 0xFBAD, 0x6BE}, {0xFBAE, 0xFBAF, 0x6D2}, {0xFBFC, 0xFBFF, 0x6CC}};
    for (auto& p : P) if (c >= p.a && c <= p.b) { o.push_back(p.to); return; }
    if (c == 0xFDF2) { for (uint32_t u : {0x627, 0x644, 0x644, 0x647}) o.push_back(u); return; }
    o.push_back(c);
}
/// Cyrillic names in Latin letters as they are written in Turkey.
const char* cyrillic(uint32_t c) {
    static const char* A[] = {"a", "b", "v", "g", "d", "e", "j", "z", "i", "y", "k", "l", "m", "n", "o", "p", "r", "s", "t", "u", "f", "h", "ts", "ç", "ş", "şç", "", "ı", "", "e", "yu", "ya"};
    if (c >= 0x430 && c <= 0x44F) return A[c - 0x430];
    switch (c) { case 0x451: return "yo"; case 0x454: return "ye"; case 0x456: return "i"; case 0x457: return "yi"; case 0x45E: return "u"; case 0x491: case 0x493: return "ğ"; case 0x497: return "c"; case 0x49B: return "k"; case 0x4A3: return "n"; case 0x4AF: return "ü"; case 0x4B1: return "u"; case 0x4B3: case 0x4BB: return "h"; case 0x4B7: return "c"; case 0x4D9: return "e"; case 0x4E3: return "i"; case 0x4E9: return "ö"; case 0x4EF: return "u"; default: return nullptr; }
}
uint32_t lower_cyrillic(uint32_t c) { return c >= 0x410 && c <= 0x42F ? c + 0x20 : c >= 0x400 && c <= 0x40F ? c + 0x50 : c >= 0x48A && c <= 0x52F && !(c & 1) ? c + 1 : c; }
bool latin_mark(uint32_t c) { return c >= 0x300 && c <= 0x36F; }
bool drawable(uint32_t c) { const std::string s = to_utf8({c}); return font_covers(s, "Amiri-Bold.ttf") || font_covers(s, "AmiriQuran-Regular.ttf"); }
}  // namespace
std::string printable(const std::string& text) {
    std::vector<uint32_t> in, o; const bool west = has_latin(text) && !has_arabic_letter(text);
    for (uint32_t c : code_points(text)) {
        if (c >= 0xFF01 && c <= 0xFF5E) c -= 0xFEE0;                                                             // wide letters
        if (c >= 0x1D400 && c <= 0x1D6A3) { c = (c - 0x1D400) % 52; c = c < 26 ? 'A' + c : 'a' + c - 26; }       // "fancy" letters of messengers
        if (c >= 0x1D7CE && c <= 0x1D7FF) c = '0' + (c - 0x1D7CE) % 10;
        if (west && c >= 0x660 && c <= 0x669) c = '0' + c - 0x660; if (west && c >= 0x6F0 && c <= 0x6F9) c = '0' + c - 0x6F0;
        if (c == 0x60 || c == 0xB4 || c == 0x2018 || c == 0x2BC || c == 0x2BB) c = 0x2019; if (c == 0x259) c = 'e'; if (c == 0x18F) c = 'E';
        if (c == 0xA0 || c == '\t' || (c >= 0x2000 && c <= 0x200A) || c == 0x202F) c = ' ';
        if ((c < 0x20 && c != '\n') || c == 0x7F || (c >= 0x200B && c <= 0x200F && c != 0x200C && c != 0x200D) || (c >= 0x202A && c <= 0x202E) || (c >= 0x2060 && c <= 0x2069) || c == 0xFEFF || c == 0xAD) continue;
        const uint32_t l = lower_cyrillic(c); if (const char* t = cyrillic(l)) { auto u = code_points(t); if (l != c && !u.empty()) { static const std::pair<uint32_t, uint32_t> S[] = {{0xE7, 0xC7}, {0x15F, 0x15E}, {0x131, 'I'}, {0x11F, 0x11E}, {0xFC, 0xDC}, {0xF6, 0xD6}, {'i', 0x130}}; bool done = false; for (auto [a, b] : S) if (u[0] == a) { u[0] = b; done = true; break; } if (!done) u[0] -= 32; } in.insert(in.end(), u.begin(), u.end()); continue; }
        plain_arabic(c, in);
    }
    auto* U = hb_unicode_funcs_get_default(); std::vector<uint32_t> q;
    for (uint32_t c : in) { hb_codepoint_t m; if (!latin_mark(c)) { q.push_back(c); continue; } if (!q.empty() && hb_unicode_compose(U, q.back(), c, &m)) q.back() = m; }     // Arabic signs stay as they were written
    for (uint32_t c : q) {
        if (c != '\n' && c != 0x200C && c != 0x200D) { hb_codepoint_t a, b; while (!drawable(c)) { if (!hb_unicode_decompose(U, c, &a, &b) || a == c) { c = 0; break; } c = a; } if (!c) continue; }     // the plain letter when its accent is unknown
        if (c == ' ' && (o.empty() || o.back() == ' ' || o.back() == '\n')) continue; o.push_back(c);
    }
    while (!o.empty() && (o.back() == ' ' || o.back() == '\n' || o.back() == 0x200C || o.back() == 0x200D)) o.pop_back();
    return to_utf8(o);
}
}  // namespace ar
