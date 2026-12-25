#include "image.h"
#include "rng.h"
#include <cstring>
#include <exception>
#include <mutex>
#include <thread>
namespace ar {
// ---- threads
int default_threads() { int n = int(std::thread::hardware_concurrency()); return std::clamp(n, 1, 3); }
void run_parallel(int n, int threads, const std::function<void(int, int)>& job, const std::atomic<bool>* stop) {
    if (n <= 0) return;
    std::atomic<int> next{0}; std::atomic<bool> bad{false}; std::exception_ptr err; std::mutex mx;
    auto work = [&](int t) {
        for (;;) {
            if (bad.load() || (stop && stop->load())) return;
            int i = next.fetch_add(1); if (i >= n) return;
            try { job(i, t); } catch (...) { std::lock_guard<std::mutex> l(mx); if (!err) err = std::current_exception(); bad = true; }
        }
    };
    int m = std::min(n, std::max(1, threads)); std::vector<std::thread> T;
    for (int t = 1; t < m; t++) { try { T.emplace_back(work, t); } catch (...) { break; } }   // no more threads to be had: go on with fewer
    work(0); for (auto& t : T) t.join();
    if (err) std::rethrow_exception(err);
}

// ---- blur
static std::vector<float> kernel(double sigma) {
    int r = gauss_reach(sigma); std::vector<double> k(size_t(2 * r + 1)); double s = 0;
    for (int i = -r; i <= r; i++) s += k[size_t(i + r)] = std::exp(-.5 * i * i / (sigma * sigma));
    std::vector<float> f; for (double x : k) f.push_back(float(x / s)); return f;
}
int gauss_reach(double sigma) { return (int(std::nearbyint(sigma * 8 + 1)) | 1) / 2; }
static int mirror(int i, int n) { if (n == 1) return 0; while (i < 0 || i >= n) i = i < 0 ? -i : 2 * n - 2 - i; return i; }
void gauss_blur(const Plane& src, Plane& dst, double sigma, Plane& tmp) {
    auto K = kernel(sigma); int r = int(K.size() / 2), w = src.w, h = src.h; tmp.resize(w, h); const float* k = K.data() + r;
    for (int y = 0; y < h; y++) {                                        // up and down first, whole rows at a time
        float* o = tmp.row(y); const float* c = src.row(y); for (int x = 0; x < w; x++) o[x] = c[x] * k[0];
        for (int i = 1; i <= r; i++) { const float *a = src.row(mirror(y - i, h)), *b = src.row(mirror(y + i, h)); float q = k[i]; for (int x = 0; x < w; x++) o[x] += (a[x] + b[x]) * q; }
    }
    dst.resize(w, h); std::vector<float> line(size_t(w + 2 * r));
    for (int y = 0; y < h; y++) {
        const float* s = tmp.row(y); float* L = line.data(); std::memcpy(L + r, s, size_t(w) * sizeof(float));
        for (int i = 1; i <= r; i++) { L[r - i] = s[mirror(-i, w)]; L[r + w - 1 + i] = s[mirror(w - 1 + i, w)]; }
        float* o = dst.row(y); const float* c = L + r; for (int x = 0; x < w; x++) o[x] = c[x] * k[0];
        for (int i = 1; i <= r; i++) { float q = k[i]; const float *a = c - i, *b = c + i; for (int x = 0; x < w; x++) o[x] += (a[x] + b[x]) * q; }
    }
}
void box_blur(const Plane& src, Plane& dst, int r) {
    int w = src.w, h = src.h; if (r <= 0) { if (&dst != &src) dst = src; return; }
    Plane t(w, h); double q = 1.0 / (2 * r + 1);
    for (int y = 0; y < h; y++) {
        const float* s = src.row(y); float* o = t.row(y); double a = 0; for (int i = -r; i <= r; i++) a += s[std::clamp(i, 0, w - 1)];
        for (int x = 0; x < w; x++) { o[x] = float(a * q); a += s[std::min(w - 1, x + r + 1)] - s[std::max(0, x - r)]; }
    }
    dst.resize(w, h); std::vector<double> a(size_t(w), 0.0);
    for (int i = -r; i <= r; i++) { const float* s = t.row(std::clamp(i, 0, h - 1)); for (int x = 0; x < w; x++) a[size_t(x)] += s[x]; }
    for (int y = 0; y < h; y++) {
        float* o = dst.row(y); const float *in = t.row(std::min(h - 1, y + r + 1)), *out = t.row(std::max(0, y - r));
        for (int x = 0; x < w; x++) { o[x] = float(a[size_t(x)] * q); a[size_t(x)] += double(in[x]) - out[x]; }
    }
}

// ---- masks and distances
void edge_mask(const Bytes& src, int limit, Bytes& dst, bool add) {
    int w = src.w, h = src.h; if (!add) { dst.resize(w, h); dst.set(0); }
    std::vector<uint8_t> lo(size_t(w) + 2), hi(size_t(w) + 2); uint8_t *a = lo.data() + 1, *b = hi.data() + 1;
    for (int y = 0; y < h; y++) {
        const uint8_t *p = src.row(std::max(0, y - 1)), *q = src.row(y), *r = src.row(std::min(h - 1, y + 1)); uint8_t* o = dst.row(y);
        for (int x = 0; x < w; x++) { a[x] = std::min(p[x], std::min(q[x], r[x])); b[x] = std::max(p[x], std::max(q[x], r[x])); }
        a[-1] = a[0]; b[-1] = b[0]; a[w] = a[w - 1]; b[w] = b[w - 1];
        for (int x = 0; x < w; x++) { int m = std::max(b[x - 1], std::max(b[x], b[x + 1])), n = std::min(a[x - 1], std::min(a[x], a[x + 1])); o[x] = uint8_t(o[x] | (m - n > limit ? 1 : 0)); }
    }
}
void distance_to_zero(const Bytes& mask, Plane& dst, float cap) {
    // whole numbers (16 bits after the point), so the result does not depend on where the tile begins
    const int A = 62587, B = 89738, C = int(cap * 65536.f); int w = mask.w, h = mask.h; Grid<int32_t> d(w + 2, h + 2, C);
    for (int y = 0; y < h; y++) {
        int32_t *p = d.row(y + 1) + 1, *u = d.row(y) + 1; const uint8_t* m = mask.row(y);
        for (int x = 0; x < w; x++) p[x] = m[x] ? std::min({C, p[x - 1] + A, u[x] + A, u[x - 1] + B, u[x + 1] + B}) : 0;
    }
    dst.resize(w, h);
    for (int y = h; y-- > 0;) {
        int32_t *p = d.row(y + 1) + 1, *u = d.row(y + 2) + 1; float* o = dst.row(y);
        for (int x = w; x-- > 0;) { p[x] = std::min({p[x], p[x + 1] + A, u[x] + A, u[x - 1] + B, u[x + 1] + B}); o[x] = float(p[x]) * (1.f / 65536); }
    }
}
void dilate(const Bytes& src, Bytes& dst, int r) {
    int w = src.w, h = src.h; Bytes t(w, h); const int far = 1 << 28;
    for (int y = 0; y < h; y++) {
        const uint8_t* s = src.row(y); uint8_t* o = t.row(y); int last = -far;
        for (int x = 0; x < w; x++) { if (s[x]) last = x; o[x] = x - last <= r; }
        last = far; for (int x = w; x-- > 0;) { if (s[x]) last = x; o[x] = uint8_t(o[x] | (last - x <= r)); }
    }
    dst.resize(w, h); std::vector<int> last(size_t(w), -far);
    for (int y = 0; y < h; y++) { const uint8_t* s = t.row(y); uint8_t* o = dst.row(y); int* l = last.data(); for (int x = 0; x < w; x++) { l[x] = s[x] ? y : l[x]; o[x] = y - l[x] <= r; } }
    std::fill(last.begin(), last.end(), far);
    for (int y = h; y-- > 0;) { const uint8_t* s = t.row(y); uint8_t* o = dst.row(y); int* l = last.data(); for (int x = 0; x < w; x++) { l[x] = s[x] ? y : l[x]; o[x] = uint8_t(o[x] | (l[x] - y <= r)); } }
}
float sample(const Plane& p, double x, double y) {
    double fx = std::floor(x), fy = std::floor(y); int i = int(fx), j = int(fy); float a = float(x - fx), b = float(y - fy); auto g = [&](int u, int v) { return p.at(std::clamp(u, 0, p.w - 1), std::clamp(v, 0, p.h - 1)); };
    return (g(i, j) * (1 - a) + g(i + 1, j) * a) * (1 - b) + (g(i, j + 1) * (1 - a) + g(i + 1, j + 1) * a) * b;
}
void shift(const Plane& src, Plane& dst, double dx, double dy) {
    int w = src.w, h = src.h; dst.resize(w, h); double ax = std::floor(-dx), ay = std::floor(-dy); int ox = int(ax), oy = int(ay); float fx = float(-dx - ax), fy = float(-dy - ay);
    auto cx = [&](int x) { return std::clamp(x, 0, w - 1); };
    for (int y = 0; y < h; y++) {
        const float *a = src.row(std::clamp(y + oy, 0, h - 1)), *b = src.row(std::clamp(y + oy + 1, 0, h - 1)); float* o = dst.row(y);
        for (int x = 0; x < w; x++) { int i = cx(x + ox), j = cx(x + ox + 1); o[x] = (a[i] * (1 - fx) + a[j] * fx) * (1 - fy) + (b[i] * (1 - fx) + b[j] * fx) * fy; }
    }
}

// ---- Fourier transform of 1024 x 1024 values, 16 columns at a time
namespace {
constexpr int N = NOISE, LANES = 16;
struct Twiddles { float c[3][N], s[3][N]; Twiddles() { for (int m = 0; m < 3; m++) for (int i = 0; i < N; i++) { double a = -2 * M_PI * i * (m + 1) / N; c[m][i] = float(std::cos(a)); s[m][i] = float(std::sin(a)); } } };
const Twiddles& twiddles() { static const Twiddles t; return t; }
struct Field { std::vector<float> re = std::vector<float>(size_t(N) * N), im = std::vector<float>(size_t(N) * N); };
// 1024 points, radix 4, LANES transforms side by side; the result is in a after five rounds and one copy
void fft_lanes(float* ar, float* ai, float* br, float* bi) {
    const Twiddles& T = twiddles(); float *xr = ar, *xi = ai, *yr = br, *yi = bi;
    for (int n = N, s = 1; n > 1; n /= 4, s *= 4) {
        int q = n / 4;
        for (int p = 0; p < q; p++) {
            const float c1 = T.c[0][p * s], s1 = T.s[0][p * s], c2 = T.c[1][p * s], s2 = T.s[1][p * s], c3 = T.c[2][p * s], s3 = T.s[2][p * s];
            const size_t in = size_t(s) * LANES;
            const float *R0 = xr + in * size_t(p), *R1 = R0 + in * size_t(q), *R2 = R1 + in * size_t(q), *R3 = R2 + in * size_t(q), *I0 = xi + in * size_t(p), *I1 = I0 + in * size_t(q), *I2 = I1 + in * size_t(q), *I3 = I2 + in * size_t(q);
            float *r0 = yr + in * size_t(4 * p), *r1 = r0 + in, *r2 = r1 + in, *r3 = r2 + in, *i0 = yi + in * size_t(4 * p), *i1 = i0 + in, *i2 = i1 + in, *i3 = i2 + in;
#if defined(__clang__)
#pragma clang loop vectorize(assume_safety)
#endif
            for (size_t j = 0; j < in; j++) {
                float a = R0[j] + R2[j], b = I0[j] + I2[j], c = R0[j] - R2[j], d = I0[j] - I2[j], e = R1[j] + R3[j], f = I1[j] + I3[j], g = R1[j] - R3[j], h = I1[j] - I3[j];
                float u1 = c + h, v1 = d - g, u2 = a - e, v2 = b - f, u3 = c - h, v3 = d + g;
                r0[j] = a + e; i0[j] = b + f; r1[j] = u1 * c1 - v1 * s1; i1[j] = u1 * s1 + v1 * c1; r2[j] = u2 * c2 - v2 * s2; i2[j] = u2 * s2 + v2 * c2; r3[j] = u3 * c3 - v3 * s3; i3[j] = u3 * s3 + v3 * c3;
            }
        }
        std::swap(xr, yr); std::swap(xi, yi);
    }
    if (xr != ar) { std::memcpy(ar, xr, sizeof(float) * N * LANES); std::memcpy(ai, xi, sizeof(float) * N * LANES); }
}
void fft_columns(float* re, float* im) {
    std::vector<float> buf(size_t(4 * N * LANES)); float *a = buf.data(), *b = a + N * LANES, *c = b + N * LANES, *d = c + N * LANES;
    for (int x = 0; x < N; x += LANES) {
        for (int y = 0; y < N; y++) { std::memcpy(a + y * LANES, re + size_t(y) * N + x, sizeof(float) * LANES); std::memcpy(b + y * LANES, im + size_t(y) * N + x, sizeof(float) * LANES); }
        fft_lanes(a, b, c, d);
        for (int y = 0; y < N; y++) { std::memcpy(re + size_t(y) * N + x, a + y * LANES, sizeof(float) * LANES); std::memcpy(im + size_t(y) * N + x, b + y * LANES, sizeof(float) * LANES); }
    }
}
void transpose(std::vector<float>& m) { const int B = 32; float* p = m.data(); for (int y = 0; y < N; y += B) for (int x = y; x < N; x += B) for (int j = y; j < y + B; j++) for (int i = std::max(x, j + 1); i < x + B; i++) std::swap(p[size_t(j) * N + i], p[size_t(i) * N + j]); }
void normalise(const float* v, Plane& out) {
    size_t n = size_t(N) * N; double m = 0, q = 0; for (size_t i = 0; i < n; i++) m += v[i]; m /= double(n); for (size_t i = 0; i < n; i++) q += (v[i] - m) * (v[i] - m);
    double s = 1 / std::sqrt(q / double(n)); out.resize(N, N); for (size_t i = 0; i < n; i++) out.v[i] = float((v[i] - m) * s);
}
// Two real noises travel as real and imaginary part of one transform.
void noise_pair(const NoiseJob& A, const NoiseJob* B, Field& F) {
    size_t n = size_t(N) * N; { NpRandom r(A.seed); for (size_t i = 0; i < n; i++) F.re[i] = float(r.normal()); }
    if (B) { NpRandom r(B->seed); for (size_t i = 0; i < n; i++) F.im[i] = float(r.normal()); } else std::fill(F.im.begin(), F.im.end(), 0.f);
    fft_columns(F.re.data(), F.im.data()); transpose(F.re); transpose(F.im); fft_columns(F.re.data(), F.im.data());   // now [fx][fy]
    auto fq = [](int i) { return double(i < N / 2 ? i : i - N) / N; };
    auto H = [&](const Spectrum& f, int i, int j) { double fx = double(i) / N; return i == 0 || i == N / 2 ? .5 * (f(fx, fq(j)) + f(fx, fq((N - j) % N))) : f(fx, fq(j)); };
    for (int i = 0; i <= N / 2; i++) {
        bool self = i == 0 || i == N / 2; int k = (N - i) % N;
        for (int j = 0; j < N; j++) {
            int l = (N - j) % N; if (self && l < j) continue;
            float &pr = F.re[size_t(i) * N + size_t(j)], &pi = F.im[size_t(i) * N + size_t(j)], &qr = F.re[size_t(k) * N + size_t(l)], &qi = F.im[size_t(k) * N + size_t(l)];
            float a = float(H(A.filter, i, j)), b = B ? float(H(B->filter, i, j)) : 0.f;
            float ar = (pr + qr) * .5f * a, ai = (pi - qi) * .5f * a, br = (pi + qi) * .5f * b, bi = (qr - pr) * .5f * b;   // spectra of the two noises
            pr = ar - bi; pi = ai + br; qr = ar + bi; qi = br - ai;
        }
    }
    fft_columns(F.im.data(), F.re.data()); transpose(F.re); transpose(F.im); fft_columns(F.im.data(), F.re.data());   // swapped parts: backwards
    normalise(F.re.data(), *A.out); if (B) normalise(F.im.data(), *B->out);
}
}  // namespace
void make_noise(const std::vector<NoiseJob>& J, int threads) {
    int n = int(J.size() + 1) / 2; std::vector<Field> F(size_t(std::max(1, std::min(n, threads))));
    run_parallel(n, threads, [&](int i, int t) { size_t a = size_t(i) * 2; noise_pair(J[a], a + 1 < J.size() ? &J[a + 1] : nullptr, F[size_t(t)]); });
}
Plane noise_tile(uint64_t seed, const Spectrum& f) { Plane p; make_noise({{seed, f, &p}}, 1); return p; }
Spectrum iso(double lo, double hi) { double a = lo * lo * 8, b = hi * hi * 8; return [=](double x, double y) { double r = x * x + y * y; return std::exp(-r * a) * (1 - std::exp(-r * b)); }; }
Spectrum fbm(double wl) { return [=](double x, double y) { double r = std::sqrt(x * x + y * y) + 1e-6; return r < 1 / wl / 3 ? 0. : std::pow(r, -1.55) * std::exp(-(r * 1.6) * (r * 1.6)); }; }
Spectrum streaks(double w, double l, double t) { double c = std::cos(t), s = std::sin(t), a = l * l * 8, b = w * w * 8, d = w * w * 49 * 8; return [=](double x, double y) { double u = x * c + y * s, v = -x * s + y * c; return std::exp(-u * u * a - v * v * b) * (1 - std::exp(-v * v * d)); }; }
void hex_rgb(const std::string& s, float o[3]) { size_t i = !s.empty() && s[0] == '#'; for (int k = 0; k < 3; k++) { int v = 0; for (int d = 0; d < 2; d++) { char c = i < s.size() ? s[i++] : '0'; v = v * 16 + (c >= '0' && c <= '9' ? c - '0' : c >= 'a' && c <= 'f' ? c - 'a' + 10 : c >= 'A' && c <= 'F' ? c - 'A' + 10 : 0); } o[k] = float(v) / 255.f; } }
}  // namespace ar
