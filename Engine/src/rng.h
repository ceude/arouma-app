// Random numbers that follow Python's `random` and NumPy's `default_rng` bit for bit,
// so that a drawing made here is the same drawing the reference engine makes.
#pragma once
#include <cstdint>
#include <string>
#include <vector>
#include <cmath>
#include <numeric>
#include <algorithm>
namespace ar {

/// Python's random.Random (Mersenne Twister), seeded with an integer or a string.
class PyRandom {
public:
    PyRandom() { seed(int64_t(0)); }
    explicit PyRandom(int64_t s) { seed(s); }
    explicit PyRandom(const std::string& s) { seed(s); }
    void seed(int64_t s);
    void seed(const std::string& s);
    double random() { uint32_t a = next() >> 5, b = next() >> 6; return (a * 67108864.0 + b) * (1.0 / 9007199254740992.0); }
    double uniform(double a, double b) { return a + (b - a) * random(); }
    double gauss(double mu = 0, double sigma = 1);
    uint32_t below(uint32_t n);                       // _randbelow
    int randrange(int n) { return int(below(uint32_t(n))); }
    int randrange(int a, int b) { return a + int(below(uint32_t(b - a))); }
    template <class T> const T& choice(const std::vector<T>& v) { return v[below(uint32_t(v.size()))]; }
    int choices(const std::vector<double>& weights);  // index of random.choices(pop, weights)[0]
    template <class T> void shuffle(std::vector<T>& v) { for (size_t i = v.size(); i-- > 1;) std::swap(v[i], v[below(uint32_t(i + 1))]); }
private:
    uint32_t mt[624]; int idx = 625; double gnext = 0; bool has = false;
    uint32_t next(); void init(uint32_t s); void initArray(const std::vector<uint32_t>& k);
};

/// numpy.random.default_rng(seed) (PCG64): uniform, random, integers, normal, gamma, gumbel, choice.
class NpRandom {
public:
    explicit NpRandom(uint64_t s = 0) { seed(s); }
    void seed(uint64_t s);
    double random() { return double(next64() >> 11) * (1.0 / 9007199254740992.0); }
    double uniform(double a, double b) { return a + (b - a) * random(); }
    std::vector<double> uniform(double a, double b, int n) { std::vector<double> v(n); for (auto& x : v) x = uniform(a, b); return v; }
    double normal(double mu = 0, double sigma = 1) { return mu + sigma * stdnormal(); }
    std::vector<double> normal(double mu, double sigma, int n) { std::vector<double> v(n); for (auto& x : v) x = normal(mu, sigma); return v; }
    double gamma(double shape, double scale = 1);
    double exponential();
    double gumbel(double loc, double scale);
    int64_t integers(int64_t lo, int64_t hi);         // [lo, hi)
    int64_t integers(int64_t hi) { return integers(0, hi); }
    template <class T> const T& choice(const std::vector<T>& v) { return v[size_t(integers(0, int64_t(v.size())))]; }
    double stdnormal();
private:
    unsigned __int128 st = 0, inc = 0; bool has32 = false; uint32_t buf = 0;
    uint64_t next64(); uint32_t next32();
};
}  // namespace ar
