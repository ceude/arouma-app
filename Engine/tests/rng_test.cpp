#include "rng.h"
#include <cstdio>
using namespace ar;
int main() {
    PyRandom p(7919 * 5 + 13); printf("%.17g %.17g %.17g %d %d\n", p.random(), p.uniform(-1, 3), p.gauss(1, 2), p.randrange(17), p.choices({3, 1, 4})); p.seed(std::string("Halit")); printf("%.17g %.17g\n", p.random(), p.gauss());
    p.seed(std::string("عبدالله")); std::vector<int> v{1, 2, 3, 4, 5, 6, 7}; p.shuffle(v); for (int x : v) printf("%d ", x); printf("\n");
    NpRandom n(7); double s = 0; printf("%.17g %.17g %lld %lld %.17g %.17g\n", n.random(), n.uniform(-2, 5), (long long)n.integers(0, 10), (long long)n.integers(3, 900), n.normal(), n.gamma(2.2)); for (int i = 0; i < 100000; i++) s += n.normal(); printf("%.12g %.17g\n", s, n.gumbel(0, 1.5));
}
