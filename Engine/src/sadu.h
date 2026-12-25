// السدو: a hand-woven cloth that carries the family tree. Everything is counted in yarns (columns, 0.80 mm) and picks (rows, 1.28 mm).
#pragma once
#include "artwork.h"
#include <array>
#include <bitset>
#include <cstdint>
#include <map>
#include <memory>
#include <string>
#include <tuple>
#include <vector>
namespace ar::sadu {
inline constexpr double PW = .80, PH = 1.28, W_ = 700, H_ = 1000;
inline constexpr int NC = 875, NR = 782, BX = 20, BY = 16, CX = 437;   // sheet in yarns and picks, what is woven outside it, middle column
inline constexpr int OFFR = 1400;                                      // rows kept above the sheet while limbs are tried
enum Kind { Leaf, G4, G3, G2, Root };                                  // plates: childless | father on a band | grandson | son | founder

// ---------------------------------------------------------------- letters (sadu_letters.cpp)
/// Latin capitals counted out in cross-stitch.
struct Cells { std::vector<std::pair<int, int>> at; int w = 0; };       // (column, row above the line), width in stitches
Cells cells(const std::string& t, bool turkish);
Path cell_path(const Cells& c, double k, double cx, double cy);         // solid shape, for measuring
Path stitches(const Cells& c, double k, double cx, double cy, uint64_t seed);   // crosses of thread
Path latin_strokes(const std::string& t, bool turkish, double sx, double w, double gap);
Path latin_line(const std::string& t, bool turkish, double cx, double cy, double z);
/// Family name in chamfered angular letters, y down, base line 0, right edge 0 (Arabic) or left edge 0 (Latin).
Path kufic_title(const std::string& t);
bool kufic_covers(const std::string& t);
Path thread_text(const std::string& t, double size, double cx, double cy, double wght = 560);   // Arabic line or name, centred on its ink
Path fit_box(const Path& p, double cx, double cy, double w, double h);  // w or h 0: free

// ---------------------------------------------------------------- the plan (sadu_plan.cpp)
struct Prof { std::vector<double> y, l, r; };                          // left and right extent of a drawing for every 0.1 mm of height
Prof profile(const Path& p);
struct Fit { int L = 0, H = 0; double dx = 0, dy = 0, k = 1; };         // plate in yarns and picks, seat and scale of the name
struct Words { Path name, note; double up = 0; Path all() const; };                    // name and the small line below it, together centred on their ink; up: middle of the name above that centre (negative = higher)
/// All sizes that follow from one number z (1 = the sheet of 300 names).
struct Size {
    double z = 1; int H[5], tooth[5][2], tip[5], ring[5]; double vm[5], K[5]; int SW, TG, STEM, GAPR, CH, CV, DEP, TH[3], ARM; bool latin = false, turkish = true, hoist = false, wide = false; int rootL = 140;
    void set(double z, int strands, int root_rows, bool latin);
    int inset(int kind, int H, int i) const;
    double alif() const; Path name(const std::string& t, int kind, double k, double cx, double cy) const; Words words(const Person* p, int kind, double k, double cx, double cy) const;
    const Fit& fit(const Person* p, int kind) const; int chain_rows(const Person* p) const; struct Units; std::shared_ptr<Units> units;
private: mutable std::map<std::tuple<std::string, std::string, int>, Fit> F;
};
struct Pat { const Person* p; int kind, x, r, L, H; };                  // plate, in outward columns and rows relative to its limb
struct Bar { const Person* p; int x, r, w, h; bool arm; bool solid; };  // warp stem or cross arm of a household; solid: counts when room is measured
struct Lev { int a, T, t, b; };
struct Twig { int u, a, b; };
/// How one grandson's limb was tried: extra gaps, rises, tall twigs; tower: his household stands on the end of the band; w: width class of inner households (see unit()).
struct Try { std::vector<int> ex, st, ho; int tower = 0, w = 0; };
struct Limb { const Person* g = nullptr; int son = 0, sg = 1; std::vector<Pat> pat; std::vector<Lev> lev; std::vector<Twig> twig; std::vector<Bar> bar; int far = 0, end = 0, yb = 0, inner = 0; };
struct Plate { const Person* p; int kind, son, c0, r0, L, H; double dx = 0, dy = 0, k = 1; double cx() const { return (c0 + L / 2.0) * PW; } double cy() const { return (r0 + H / 2.0) * PH; } };
struct Span { int a = 0, b = 0; };
struct Plan {
    double z = 0; bool hoist = false; double air[3] = {0, 0, 0}; std::map<int, Try> ex; std::vector<int> order; int right = 0; bool crown = false; std::vector<int> west;   // west: sons of the crown son whose bands leave to the left
    std::vector<Limb> limbs; std::vector<Plate> sons, chain; std::vector<Span> S; std::map<const Person*, Span> G; int top = 0, tR = 0, tL = 0, mid = -1, ends[2] = {0, 0}, yroot = 0, rank = 0;     // rank: 0 = the way of sharing the sons that was tried first
};
struct Frame { int level = 0, sbw = 0, hbh = 0, root_rows = 33, rootL = 140, topL = 0, t_top = 0, t_h = 62, top = 0, yroot = 0, reach = 0; };
Frame frame_for(int names);                                           // topL: length of the founder's plate, longer for a long name (set by the planner)
/// Name on the founder's plate, 0,0 = its middle; and how high it may be there for a plate of 33 rows.
Path founder_text(const Person* root, const Wishes& w, bool turkish); double founder_height(const Person* root, const Wishes& w);
/// The founder, or the first descendant with more than one son: from him on the trunk divides.
std::vector<const Person*> chain_of(const Person* root);
class Planner {
public:
    Planner(const Family& f, const Wishes& w); Frame fr; Size sz; const Person *root, *base; std::vector<const Person*> chain; int N = 0, strands = 1; bool turkish = true;
    Plan search(const Progress& p); bool rebuild(Plan& q);              // rebuild: limbs from z, hoist, air, ex, order
    std::vector<Plate> plates(const Plan& q) const;
    /// The plan as it lies on the cloth. Everything is planned from right to left, the way Arabic is read; a family in Latin letters gets the mirror image, so that the eldest stands at the left.
    Plan face(const Plan& q) const;
    bool solve(Plan& q, uint64_t seed, int K, const Size& s, const std::map<int, Try>* fixed) const;
    void pick_order(Plan& q, double area = 0, const std::vector<double>* rows = nullptr) const;   // area: 0 = by expected rows, 1 = by number of names; rows: measured rows of every son
private:
    std::map<int, int> deep; const Family& fam; int base_row(const Size& s) const;
};
std::vector<std::pair<int, std::pair<int, int>>> band_cells(const Limb& m);   // outward column -> first row, thickness
bool turkish_text(const Family& f, const Wishes& w);

// ---------------------------------------------------------------- the woven grid (sadu_grid.cpp)
enum Col : uint8_t { IVORY, RED, BLACK, ORANGE, GREEN, MADDER, RED2, ORANGE2, BLACK2, GREEN2, MADDER2, BOR, BRE, ORANGE3, CAMEL, RED3, BLACK3, GREEN3, MADDER3, IVORY2, NCOL };
extern const char* const PALH[NCOL];
struct Own { enum T { None, Frame, Trunk, Gap, LimbT, Stem, Patch, Motif } t = None; const Person* p = nullptr; int i = 0; };
struct BoxC { int c0, r0, c1, r1; };
struct Grid {
    static constexpr int w = NC + 2 * BX, h = NR + 2 * BY; std::vector<uint8_t> A; std::vector<int32_t> O; std::vector<Own> own; std::vector<Plate> P; std::vector<std::array<uint8_t, 4>> dress; int motifs = 0; std::vector<uint8_t> flat;   // flat: side bars that are not staggered
};
Grid weave_grid(const Planner& pl, const Plan& q, const Wishes& w, const std::vector<BoxC>& boxes);
std::map<std::string, int> check_grid(const Planner& pl, const Plan& q, const Grid& g, const Family& f, std::vector<std::string>* notes = nullptr);

/// For tests: the woven grid of a placed cloth.
struct SaduView { virtual ~SaduView() = default; virtual const Grid& woven() const = 0; virtual const Plan& plan() const = 0; virtual std::vector<std::string> notes() const = 0; };

// ---------------------------------------------------------------- the finished cloth (sadu_cloth.cpp)
struct Thread { Path path; uint32_t rgb; };                             // sewn on top, mm
struct Braid { V2 a, b; int col; int id; double w; };
struct ClothSpec { const Grid* grid = nullptr; Path head; std::vector<Thread> thread; std::vector<Braid> braid; };
class Cloth {
public:
    explicit Cloth(ClothSpec s); ~Cloth();
    void paint(double k, int x, int y, int w, int h, uint8_t* rgba, size_t stride, int threads) const;
    static V2 seat(double x, double y, const Grid& g);                  // where the loom really put this point of the plan
private: struct Imp; std::unique_ptr<Imp> d;
};
}  // namespace ar::sadu
