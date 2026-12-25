// Picture arithmetic for the painter: float planes, blur, distance, periodic noise. No global state: safe on several threads.
#pragma once
#include <algorithm>
#include <atomic>
#include <bit>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <functional>
#include <string>
#include <vector>
namespace ar {
/// A w x h grid of values in one block, row after row. resize() keeps the memory, so a plane can be reused for the next tile.
template <class T> struct Grid {
    int w = 0, h = 0; std::vector<T> v;
    Grid() = default; Grid(int w_, int h_, T fill = T()) : w(w_), h(h_), v(size_t(w_) * size_t(h_), fill) {}
    void resize(int w_, int h_) { w = w_; h = h_; if (v.size() < size_t(w) * size_t(h)) v.resize(size_t(w) * size_t(h)); }
    void set(T x) { std::fill(v.begin(), v.begin() + ptrdiff_t(size_t(w) * size_t(h)), x); }
    T* row(int y) { return v.data() + size_t(y) * size_t(w); } const T* row(int y) const { return v.data() + size_t(y) * size_t(w); }
    T& at(int x, int y) { return row(y)[x]; } const T& at(int x, int y) const { return row(y)[x]; }
};
using Plane = Grid<float>;
using Bytes = Grid<uint8_t>;

// ---- fast functions made of plain arithmetic: the same result in every loop, and the compiler can run four at a time
inline float clampf(float x, float a, float b) { x = x < a ? a : x; return x > b ? b : x; }
inline float clamp01(float x) { return clampf(x, 0.f, 1.f); }
inline float fexp(float x) {                                              // relative error below 3e-7
    x = clampf(x, -87.f, 88.f); float t = x * 1.44269504088896f; int32_t i = int32_t(t + (t < 0 ? -.5f : .5f)); float f = (t - float(i)) * .693147180559945f;
    float p = 1.f + f * (1.f + f * (.5f + f * (1.f / 6 + f * (1.f / 24 + f * (1.f / 120 + f * (1.f / 720)))))); return p * std::bit_cast<float>((i + 127) << 23);
}
inline float ftanh(float x) { return 1.f - 2.f / (fexp(2.f * x) + 1.f); }

/// Gaussian blur as OpenCV does it (kernel of 4 sigma each side, mirrored borders). dst may be src. tmp is scratch memory.
void gauss_blur(const Plane& src, Plane& dst, double sigma, Plane& tmp);
int gauss_reach(double sigma);                                            // how many pixels away the blur still looks
/// Running mean over (2r+1) x (2r+1) pixels, borders repeated.
void box_blur(const Plane& src, Plane& dst, int r);
/// Largest minus smallest value of the 3 x 3 neighbourhood > limit -> 1, else 0; or-ed into dst if `add`.
void edge_mask(const Bytes& src, int limit, Bytes& dst, bool add);
/// Distance in pixels to the nearest pixel with mask == 0 (3 x 3 chamfer, .955 / 1.3693), never more than cap. Local: pixels farther than cap have no influence.
void distance_to_zero(const Bytes& mask, Plane& dst, float cap);
/// Grows the ones of a mask by a square of (2r+1) pixels.
void dilate(const Bytes& src, Bytes& dst, int r);
/// Bilinear sample with repeated borders.
float sample(const Plane& p, double x, double y);
/// Moves the picture by (dx, dy) pixels with bilinear weights, borders repeated.
void shift(const Plane& src, Plane& dst, double dx, double dy);

// ---- periodic noise, equal to the reference: white numpy noise of the seed, shaped by filter(fx, fy) (cycles per pixel, even in both signs together), mean 0, deviation 1
constexpr int NOISE = 1024;                                                // side of a noise tile in pixels
using Spectrum = std::function<double(double fx, double fy)>;
struct NoiseJob { uint64_t seed; Spectrum filter; Plane* out; };
void make_noise(const std::vector<NoiseJob>& jobs, int threads);
Plane noise_tile(uint64_t seed, const Spectrum& filter);
Spectrum iso(double lo, double hi);                                        // band between two feature sizes in pixels
Spectrum fbm(double wavelength);                                           // clouds
Spectrum streaks(double width, double length, double angle);               // brush hairs
void hex_rgb(const std::string& hex, float out[3]);                        // '#rrggbb' -> 0…1

/// Runs job(0) … job(n-1) on up to `threads` threads; the first exception is thrown again in the caller. `stop` ends the work early.
void run_parallel(int n, int threads, const std::function<void(int job, int thread)>& job, const std::atomic<bool>* stop = nullptr);
int default_threads();                                                     // 1…3
}  // namespace ar
