// The tree placement solver: what its parts share. Used by solver*.cpp only.
#pragma once
// The placement must come out the same on every machine: no fused multiply-add, own sine and arc tangent, rounded input from other files.
#if defined(__clang__)
#pragma clang fp contract(off)
#endif
#include "treeplan.h"
#include "rng.h"
#include <algorithm>
#include <array>
#include <cstdint>
namespace ar::solver {
void sincos(double a, double& s, double& c);
double atan2_(double y, double x);
inline double len(double x, double y) { return std::sqrt(x * x + y * y); }
inline double len(V2 v) { return std::sqrt(v.x * v.x + v.y * v.y); }
inline double snap(double v) { return std::floor(v * 65536 + .5) / 65536; }
double fold(double a);                                    // into -pi … pi
double lean(double a, double am = 1.0471975511965976);    // a leaf never stands steeper than 60 degrees, so that its name stays readable

/// Convex outline around its own centre.
struct Hull { Pts v, n; Vec o; double rad = 0; void close(); };   // corners, outward normals, distance of each side from the centre
struct Body {
    Person* p = nullptr; bool leaf = false; int par = -1, fam = 0, gen = 2, kids = 0, below = 0; double share = 1; double w = 0, r = 0, L = 0, W = 0; Hull h;
    std::vector<int> child;                                // indices of the kids
    // below: how many generations of plates follow; share: part of the father's names that this limb carries
};
/// Points in square cells.
struct Cells { double x0 = 0, y0 = 0, c = 8; int nx = 1, ny = 1; std::vector<int> st, id; void build(const double* x, const double* y, int n, double cell); template <class F> void around(double x, double y, double r, F&& f) const { int a = std::max(0, int(std::floor((x - r - x0) / c))), b = std::min(nx - 1, int(std::floor((x + r - x0) / c))), u = std::max(0, int(std::floor((y - r - y0) / c))), v = std::min(ny - 1, int(std::floor((y + r - y0) / c))); for (int j = u; j <= v; j++) for (int k = a <= b ? st[size_t(j * nx + a)] : 0, e = a <= b ? st[size_t(j * nx + b + 1)] : 0; k < e; k++) f(id[size_t(k)]); } };
/// The family as arrays; bodies[i] = everybody except the founder, in the order of Family::all.
struct Model {
    Family* f = nullptr; const TreeSpec* s = nullptr; Canopy can; Trunk trunk; double sc = 1; V2 hub, base; std::vector<Body> b; Pts pos; Vec ang; int nfam = 0; bool planks = false; double fan0 = 160, fan1 = 205, fan2 = 15;
    std::vector<Limb> br; std::vector<int> bk, bone, heads; Vec w8, w7, rr; double WT = 1;   // br: limbs that end at a plate, bk[i]: whose limb br[i] is, bone: the other way round; heads: the sons of the founder, from right to left; weights and widths as in ar::limbs
    // clear air in mm: between plates, between the plates of father and son (so that a piece of the bough between them shows), between a leaf and a foreign plate; wide while the crown is half empty, small when it is full
    double air = 1.5, bough = 5, leaf_air = 1.8; Canopy room;   // room: the clear paper
    double apart(int i, int j) const { const Body &a = b[size_t(i)], &c = b[size_t(j)]; if (!a.leaf && !c.leaf) return a.par == j || c.par == i ? bough : air; if (a.leaf && c.leaf) return a.par == c.par ? .8 : 1.2; return a.par == j || c.par == i ? .8 : leaf_air; }
    const std::vector<int>& kids(int p) const { return p < 0 ? heads : b[size_t(p)].child; }   // the brothers from right to left, as the letters run; the only place where the direction of the sheet is decided is init()
    void turn(int p, Vec& th) const;                       // where the kids of p (-1: the founder) stand round his plate: angles against the clock from the bough that comes in
    double over(int i, V2& back) const;                    // how far a body stands outside the room
    void rank(Pts& push, double k, bool mixed) const;      // pushes brothers back into their order, at most k mm; mixed: also a leaf and the plate of a brother, else leaves among leaves and plates among plates
    void init(Family& f, const TreeSpec& s, const class Sizer& z, bool latin); void store() const; void load(); void prepare(); void relimb();   // store: arrays -> people; prepare: after init or a change of the trunk; relimb: limbs from the arrays
    V2 stalk(int i) const { double s_, c; sincos(ang[size_t(i)], s_, c); double q = b[size_t(i)].L * .47; return {pos[size_t(i)].x - c * q, pos[size_t(i)].y - s_ * q}; }
    V2 tip(int i) const { double s_, c; sincos(ang[size_t(i)], s_, c); double q = b[size_t(i)].L * .5; return {pos[size_t(i)].x + c * q, pos[size_t(i)].y + s_ * q}; }
    double plate(int m, V2 q) const;                       // distance from a point to the plate of m, 0 inside
};
/// Sizes of all plates and leaves at one scale (soy.prep, tree_common.medw, soy.fit_leaf). room: length of the row in which the sons of the founder stand; if they are too many for it, only their plates get smaller (head).
double note_size(double em);                                                    // letters of the small line below a name written with em
class Sizer { public: Sizer(Family& f, const Fonts& fn); void apply(double sc); double head = 1, room = 1e9; double content(const Person* p, double pad = 1.5) const; V2 box(Person* p) const { auto& t = T.at(p); return V2{t.w, t.h} * (p->leaf() ? p->em : p->mem); } private: Family& F; struct Txt { double w, h; Pts ctl; double note = 0; }; std::map<Person*, Txt> T; };

void sow(Model& m, uint64_t seed);                                            // first guess: pie slices of the crown
void grow(Model& m, uint64_t seed, int iters, const std::function<void(double)>& tick);   // the energy model
struct Settle { int iters = 200; double gap = .8, clear = 1.8; double hook = 1; bool mixed = true; };
int settle(Model& m, const Settle& s);                                        // true shapes pushed apart, limbs kept clear; returns what still touches
int untie(Model& m, double reach);                                          // crossings taken out by moving whole households, without settling
int uncross(Model& m, int rounds);
int regroup(Model& m, NpRandom* rnd, double amp);
void line_up(Model& m, bool seat);                                           // leaves change places until brothers stand in the order of the list; seat: a leaf that has got past a brother's bough goes back to its side
struct Faults { int misread = 0, cross = 0, under = 0, overlap = 0, touched = 0, stray = 0, near = 0, hidden = 0, outside = 0, order = 0; double far = 0, tight = 0; int five() const { return misread + cross + under + overlap + touched + near + hidden + outside; } int sum() const { return five() + stray; } double cost() const { return 3 * misread + 4 * cross + 3 * under + 2 * overlap + 2 * touched + 1.2 * stray + 2.5 * near + 2.5 * hidden + 3 * outside + .7 * order + tight; } struct Item { char kind; int a, b; }; std::vector<Item> list; };   // near (n, p): a leaf closer to a foreign plate than to its father's or almost touching one, two plates that touch; hidden (h): the bough between the plates of father and son does not show; outside (f): over the ring or the frame; order: brothers who do not stand in the order of the list; tight: how much of the wanted air is missing
    // list: m o t u x s n p h f and the ids of the people; stray (s): a leaf that does not stand at its father's plate, stricter than the five counts of the reference; far: the longest stalk
Faults faults(const Family& f, const std::vector<Limb>& br, const Fonts& fn, const Pts& room, double air = 1, double leaf_air = 1);
void mend(Model& m, const Faults& f, NpRandom& rnd, double amp);                // moves the last wrong ones to free places at their own father
double beauty(const Model& m);                                                // smaller is calmer and fuller
}  // namespace ar::solver
