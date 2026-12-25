#include "rng.h"
#include "numpy/ziggurat_constants.h"
#include <cstring>
namespace ar {
// ---- Python ---------------------------------------------------------------
void PyRandom::init(uint32_t s) { mt[0] = s; for (int i = 1; i < 624; i++) mt[i] = 1812433253U * (mt[i - 1] ^ (mt[i - 1] >> 30)) + uint32_t(i); idx = 624; }
void PyRandom::initArray(const std::vector<uint32_t>& k) {
    init(19650218U); int i = 1, j = 0, n = int(k.size());
    for (int c = std::max(624, n); c; c--) { mt[i] = (mt[i] ^ ((mt[i - 1] ^ (mt[i - 1] >> 30)) * 1664525U)) + k[size_t(j)] + uint32_t(j); if (++i >= 624) { mt[0] = mt[623]; i = 1; } if (++j >= n) j = 0; }
    for (int c = 623; c; c--) { mt[i] = (mt[i] ^ ((mt[i - 1] ^ (mt[i - 1] >> 30)) * 1566083941U)) - uint32_t(i); if (++i >= 624) { mt[0] = mt[623]; i = 1; } }
    mt[0] = 0x80000000U;
}
uint32_t PyRandom::next() {
    if (idx >= 624) {
        auto mix = [](uint32_t u, uint32_t v) { uint32_t y = (u & 0x80000000U) | (v & 0x7fffffffU); return (y >> 1) ^ ((v & 1) ? 0x9908b0dfU : 0U); };
        int k = 0; for (; k < 227; k++) mt[k] = mt[k + 397] ^ mix(mt[k], mt[k + 1]); for (; k < 623; k++) mt[k] = mt[k - 227] ^ mix(mt[k], mt[k + 1]); mt[623] = mt[396] ^ mix(mt[623], mt[0]); idx = 0;
    }
    uint32_t y = mt[idx++]; y ^= y >> 11; y ^= (y << 7) & 0x9d2c5680U; y ^= (y << 15) & 0xefc60000U; return y ^ (y >> 18);
}
void PyRandom::seed(int64_t s) {
    has = false; uint64_t a = s < 0 ? uint64_t(-(s + 1)) + 1 : uint64_t(s); std::vector<uint32_t> k{uint32_t(a)}; if (a >> 32) k.push_back(uint32_t(a >> 32)); initArray(k);
}
static void sha512(const std::string& in, uint8_t out[64]) {
    static const uint64_t K[80] = {0x428a2f98d728ae22,0x7137449123ef65cd,0xb5c0fbcfec4d3b2f,0xe9b5dba58189dbbc,0x3956c25bf348b538,0x59f111f1b605d019,0x923f82a4af194f9b,0xab1c5ed5da6d8118,0xd807aa98a3030242,0x12835b0145706fbe,0x243185be4ee4b28c,0x550c7dc3d5ffb4e2,0x72be5d74f27b896f,0x80deb1fe3b1696b1,0x9bdc06a725c71235,0xc19bf174cf692694,0xe49b69c19ef14ad2,0xefbe4786384f25e3,0x0fc19dc68b8cd5b5,0x240ca1cc77ac9c65,0x2de92c6f592b0275,0x4a7484aa6ea6e483,0x5cb0a9dcbd41fbd4,0x76f988da831153b5,0x983e5152ee66dfab,0xa831c66d2db43210,0xb00327c898fb213f,0xbf597fc7beef0ee4,0xc6e00bf33da88fc2,0xd5a79147930aa725,0x06ca6351e003826f,0x142929670a0e6e70,0x27b70a8546d22ffc,0x2e1b21385c26c926,0x4d2c6dfc5ac42aed,0x53380d139d95b3df,0x650a73548baf63de,0x766a0abb3c77b2a8,0x81c2c92e47edaee6,0x92722c851482353b,0xa2bfe8a14cf10364,0xa81a664bbc423001,0xc24b8b70d0f89791,0xc76c51a30654be30,0xd192e819d6ef5218,0xd69906245565a910,0xf40e35855771202a,0x106aa07032bbd1b8,0x19a4c116b8d2d0c8,0x1e376c085141ab53,0x2748774cdf8eeb99,0x34b0bcb5e19b48a8,0x391c0cb3c5c95a63,0x4ed8aa4ae3418acb,0x5b9cca4f7763e373,0x682e6ff3d6b2b8a3,0x748f82ee5defb2fc,0x78a5636f43172f60,0x84c87814a1f0ab72,0x8cc702081a6439ec,0x90befffa23631e28,0xa4506cebde82bde9,0xbef9a3f7b2c67915,0xc67178f2e372532b,0xca273eceea26619c,0xd186b8c721c0c207,0xeada7dd6cde0eb1e,0xf57d4f7fee6ed178,0x06f067aa72176fba,0x0a637dc5a2c898a6,0x113f9804bef90dae,0x1b710b35131c471b,0x28db77f523047d84,0x32caab7b40c72493,0x3c9ebe0a15c9bebc,0x431d67c49c100d4c,0x4cc5d4becb3e42b6,0x597f299cfc657e2a,0x5fcb6fab3ad6faec,0x6c44198c4a475817};
    uint64_t h[8] = {0x6a09e667f3bcc908,0xbb67ae8584caa73b,0x3c6ef372fe94f82b,0xa54ff53a5f1d36f1,0x510e527fade682d1,0x9b05688c2b3e6c1f,0x1f83d9abfb41bd6b,0x5be0cd19137e2179};
    std::string m = in; m.push_back(char(0x80)); while (m.size() % 128 != 112) m.push_back(0); uint64_t bits = uint64_t(in.size()) * 8; for (int i = 0; i < 8; i++) m.push_back(0); for (int i = 7; i >= 0; i--) m.push_back(char(bits >> (8 * i)));
    auto rr = [](uint64_t x, int n) { return (x >> n) | (x << (64 - n)); };
    for (size_t o = 0; o < m.size(); o += 128) {
        uint64_t w[80]; for (int i = 0; i < 16; i++) { w[i] = 0; for (int b = 0; b < 8; b++) w[i] = (w[i] << 8) | uint8_t(m[o + size_t(i * 8 + b)]); }
        for (int i = 16; i < 80; i++) { uint64_t a = w[i - 15], b = w[i - 2]; w[i] = w[i - 16] + (rr(a, 1) ^ rr(a, 8) ^ (a >> 7)) + w[i - 7] + (rr(b, 19) ^ rr(b, 61) ^ (b >> 6)); }
        uint64_t v[8]; memcpy(v, h, 64);
        for (int i = 0; i < 80; i++) { uint64_t t1 = v[7] + (rr(v[4], 14) ^ rr(v[4], 18) ^ rr(v[4], 41)) + ((v[4] & v[5]) ^ (~v[4] & v[6])) + K[i] + w[i], t2 = (rr(v[0], 28) ^ rr(v[0], 34) ^ rr(v[0], 39)) + ((v[0] & v[1]) ^ (v[0] & v[2]) ^ (v[1] & v[2])); v[7] = v[6]; v[6] = v[5]; v[5] = v[4]; v[4] = v[3] + t1; v[3] = v[2]; v[2] = v[1]; v[1] = v[0]; v[0] = t1 + t2; }
        for (int i = 0; i < 8; i++) h[i] += v[i];
    }
    for (int i = 0; i < 8; i++) for (int b = 0; b < 8; b++) out[i * 8 + b] = uint8_t(h[i] >> (56 - 8 * b));
}
void PyRandom::seed(const std::string& s) {
    has = false; uint8_t d[64]; sha512(s, d); std::string b = s; b.append(reinterpret_cast<char*>(d), 64);   // big-endian integer of text + digest
    std::vector<uint32_t> k; for (size_t e = b.size(); e > 0;) { uint32_t w = 0; for (int i = 0; i < 4 && e > 0; i++) w |= uint32_t(uint8_t(b[--e])) << (8 * i); k.push_back(w); }
    while (k.size() > 1 && k.back() == 0) k.pop_back(); initArray(k);
}
double PyRandom::gauss(double mu, double sigma) {
    double z; if (has) { z = gnext; has = false; } else { double x = random() * 2 * M_PI, g = std::sqrt(-2.0 * std::log(1.0 - random())); z = std::cos(x) * g; gnext = std::sin(x) * g; has = true; } return mu + z * sigma;
}
uint32_t PyRandom::below(uint32_t n) { if (!n) return 0; int k = 32 - __builtin_clz(n); uint32_t r = next() >> (32 - k); while (r >= n) r = next() >> (32 - k); return r; }
int PyRandom::choices(const std::vector<double>& w) {
    std::vector<double> c(w.size()); std::partial_sum(w.begin(), w.end(), c.begin()); double x = random() * c.back(); return int(std::upper_bound(c.begin(), c.end() - 1, x) - c.begin());
}
// ---- NumPy ----------------------------------------------------------------
void NpRandom::seed(uint64_t s) {
    has32 = false; std::vector<uint32_t> e{uint32_t(s)}; if (s >> 32) e.push_back(uint32_t(s >> 32)); uint32_t pool[4], hc = 0x43b0d7e5U;
    auto hash = [&](uint32_t v) { v ^= hc; hc *= 0x931e8875U; v *= hc; v ^= v >> 16; return v; };
    auto mix = [](uint32_t x, uint32_t y) { uint32_t r = 0xca01f9ddU * x - 0x4973f715U * y; r ^= r >> 16; return r; };
    for (size_t i = 0; i < 4; i++) pool[i] = hash(i < e.size() ? e[i] : 0);
    for (int a = 0; a < 4; a++) for (int b = 0; b < 4; b++) if (a != b) pool[b] = mix(pool[b], hash(pool[a]));
    uint32_t h = 0x8b51f9ddU, o[8]; for (int i = 0; i < 8; i++) { uint32_t v = pool[i % 4]; v ^= h; h *= 0x58f38dedU; v *= h; v ^= v >> 16; o[i] = v; }
    uint64_t q[4]; for (int i = 0; i < 4; i++) q[i] = uint64_t(o[2 * i]) | (uint64_t(o[2 * i + 1]) << 32);
    unsigned __int128 is = ((unsigned __int128)q[0] << 64) | q[1], ic = ((unsigned __int128)q[2] << 64) | q[3];
    const unsigned __int128 M = ((unsigned __int128)2549297995355413924ULL << 64) | 4865540595714422341ULL;
    st = 0; inc = (ic << 1) | 1; st = st * M + inc; st += is; st = st * M + inc;
}
uint64_t NpRandom::next64() {
    const unsigned __int128 M = ((unsigned __int128)2549297995355413924ULL << 64) | 4865540595714422341ULL; st = st * M + inc;
    uint64_t hi = uint64_t(st >> 64), lo = uint64_t(st), x = hi ^ lo; unsigned r = unsigned(hi >> 58); return (x >> r) | (x << ((-r) & 63));
}
uint32_t NpRandom::next32() { if (has32) { has32 = false; return buf; } uint64_t n = next64(); has32 = true; buf = uint32_t(n >> 32); return uint32_t(n); }
int64_t NpRandom::integers(int64_t lo, int64_t hi) {
    uint64_t rng = uint64_t(hi - lo - 1); if (rng == 0) return lo;
    if (rng < 0xFFFFFFFFULL) { uint32_t ex = uint32_t(rng) + 1; uint64_t m = uint64_t(next32()) * ex; uint32_t left = uint32_t(m); if (left < ex) { uint32_t th = (0xFFFFFFFFU - uint32_t(rng)) % ex; while (left < th) { m = uint64_t(next32()) * ex; left = uint32_t(m); } } return lo + int64_t(m >> 32); }
    return lo + int64_t(next64() % (rng + 1));
}
double NpRandom::stdnormal() {
    for (;;) {
        uint64_t r = next64(); int i = int(r & 0xff); r >>= 8; int sg = int(r & 1); uint64_t a = (r >> 1) & 0x000fffffffffffffULL; double x = double(a) * wi_double[i]; if (sg) x = -x; if (a < ki_double[i]) return x;
        if (i == 0) { for (;;) { double xx = -ziggurat_nor_inv_r * std::log1p(-random()), yy = -std::log1p(-random()); if (yy + yy > xx * xx) return ((a >> 8) & 1) ? -(ziggurat_nor_r + xx) : ziggurat_nor_r + xx; } }
        else if ((fi_double[i - 1] - fi_double[i]) * random() + fi_double[i] < std::exp(-0.5 * x * x)) return x;
    }
}
double NpRandom::exponential() {
    for (;;) { uint64_t r = next64() >> 3; int i = int(r & 0xff); r >>= 8; double x = double(r) * we_double[i]; if (r < ke_double[i]) return x; if (i == 0) return ziggurat_exp_r - std::log1p(-random()); if ((fe_double[i - 1] - fe_double[i]) * random() + fe_double[i] < std::exp(-x)) return x; }
}
double NpRandom::gamma(double k, double sc) {
    if (k == 1) return sc * exponential(); if (k <= 0) return 0;
    if (k < 1) for (;;) { double U = random(), V = exponential(); if (U <= 1 - k) { double X = std::pow(U, 1 / k); if (X <= V) return sc * X; } else { double Y = -std::log((1 - U) / k), X = std::pow(1 - k + k * Y, 1 / k); if (X <= V + Y) return sc * X; } }
    double b = k - 1. / 3., c = 1 / std::sqrt(9 * b); for (;;) { double X, V; do { X = stdnormal(); V = 1 + c * X; } while (V <= 0); V = V * V * V; double U = random(); if (U < 1 - 0.0331 * (X * X) * (X * X)) return sc * b * V; if (std::log(U) < 0.5 * X * X + b * (1 - V + std::log(V))) return sc * b * V; }
}
double NpRandom::gumbel(double loc, double scale) { for (;;) { double U = 1.0 - random(); if (U < 1.0) return loc - scale * std::log(-std::log(U)); } }
}  // namespace ar
