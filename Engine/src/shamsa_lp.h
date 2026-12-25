// Small linear programs for the ring placement: minimise c·x with A·x <= b. Interior point method with a sparse Cholesky factor.
#pragma once
#include <functional>
#include <utility>
#include <vector>
namespace ar::shamsa {
/// v·x + c
struct Lin { std::vector<std::pair<int, double>> v; double c = 0; };
Lin operator+(Lin a, const Lin& b); Lin operator-(Lin a, const Lin& b); Lin operator*(Lin a, double k); Lin operator+(Lin a, double k);
inline Lin operator-(Lin a, double k) { return std::move(a) + -k; }

class Program {
public:
    int var(double cost = 0) { c.push_back(cost); return int(c.size()) - 1; }
    static Lin of(int i, double k = 1) { return {{{i, k}}, 0}; }
    void le0(const Lin& e);                                              // e <= 0
    void before(const Lin& a, const Lin& b, double gap);                 // a + gap <= b. a and b hold at most one variable each
    void near(const Lin& e, double weight, int big = -1);                // pays weight·|e|; big: a variable that is at least |e|
    /// Can all before() lines hold at once? Exact and quick (negative cycle search), without solving the program.
    bool feasible() const;
    /// Best x. False if the method does not settle. The result lies in the middle of all equally good answers.
    bool solve(std::vector<double>& x, double& cost, const std::function<void()>& tick = {}) const;
    std::vector<double> c;
private:
    struct Row { std::vector<std::pair<int, double>> v; double b; }; std::vector<Row> A; struct Edge { int a, b; double len; }; std::vector<Edge> E;
};
}  // namespace ar::shamsa
