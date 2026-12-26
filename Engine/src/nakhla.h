// The date palm: who hangs where (Plan), the placement (settle) and the drawing (make_nakhla). Units: millimetres, y down.
//
// Reading order. The founder stands on the trunk, an only son above him, and so on. His sons are double-rimmed plaques in the crown.
// A frond starts at the plaque of a father and carries his children: a plaque, then that child's own children as leaflets, bare stem, the
// next brother's plaque, his leaflets. Framed names on one frond are therefore always brothers. A man whose children are framed themselves
// stands alone on his frond, double-rimmed: their fronds start at his plaque and leave to the sides, his own frond goes on between them.
#pragma once
#include "artwork.h"
#include "geom.h"
namespace ar::nakhla {
constexpr double DS = 2.0; constexpr int M = 186;        // a stem is sampled every DS mm
constexpr double HX = 350, HY = 530;                     // heart of the crown
extern const Vec XS, RS;                                 // outline of a leaflet: half width along its length

struct Item { Person* p = nullptr; bool plaque = false; double a = 0, b = 0, em = 0;     // leaflet: length, width; plaque: half width, half height; letter size
    double a0 = 0, b0 = 0, em0 = 0;                                                        // the same for a leaflet at scale 1
    double s = -1, dl = 0, th = 0; int sd = 0, word = 0; };                                // place: distance along the stem, angle to the stem, angle on the sheet, side; its lettering in Plan::words
struct Stem { Person* head = nullptr; int hub = -1; int son = 0; bool fork = false; double gw = 2, gh = 2, gem = 1; std::vector<Item> items;
    double th = 0, D = 26, rm = 60; double x[M] = {}, y[M] = {}, ph[M] = {}; };          // first angle, bend, distance of the head plaque; the curve
struct Hub { Person* p = nullptr; int stem = -1; double w = 0, h = 0, x = HX, y = HY, m = 90, rad = 1; };   // stem -1: in the crown (p empty: the heart itself), else the head plaque of that stem

struct Plan {
    bool latin = false; std::string FN, FA; std::vector<Person*> trunk; std::vector<Hub> hubs; std::vector<Stem> stems; std::vector<Path> words; std::vector<double> line; std::vector<int> kids; int crown = 0, total = 0;   // words: lettering of the leaflets at size 1; line: height of their small lines; kids: fronds that start at the head of each stem; crown: number of sons in the crown; total: leaflets and inner plaques
    double SC = 1, SCG = 1, son_w = 17.8, son_h = 10.9, g_h = 8.2, k_h = 7.1; bool full = true;   // sizes; full: every frond may use its whole length
    double most = 1.92, fw = 48;                           // the largest scale: a few names may be larger than many; half the width of the founder's plaque
    bool goes_on(int i) const { auto& s = stems[size_t(i)]; return s.fork && (!s.items.empty() || kids[size_t(i)] == 1); }      // the stem is seen beyond the plaque where others start: they must leave to the side
    double aside(int i) const;                             // angle of a frond to the stem of the father it starts at, degrees
    bool disorder(int i, int j) const;                     // two fronds of one father that do not stand in the order of the brothers
    double small() const { return std::max(0., std::min(1., (90. - total) / 40.)); }
    void build(const Family& f, bool latin_);              // who hangs where
    double load() const;                                   // room the names ask for at SC 1, mm2
    void size(double sc);                                  // lettering, leaflets and plaques at this scale
    void curves();                                         // stems and hubs from th, D, rm
    std::vector<std::array<double, 3>> obstacles() const;  // trunk, founder's plaque, dates: x, y, r
};
struct Report { double cost = 0; int fail = 0, homeless = 0; long moves = 0; };      // homeless: names without a place
/// The only failure that trying again does not cure. The app knows it by the first word of the text.
struct TooLarge : std::runtime_error { TooLarge() : std::runtime_error("too_large: this family does not fit on the palm sheet") {} };
/// Finds the largest lettering that hangs everybody on his own father. judge: faults of the finished drawing, 0 = clean. The number of steps is fixed, so the same seed gives the same sheet.
Report settle(Plan& p, int seed, const Progress& cb, const std::function<int(const Plan&)>& judge = {}, double effort = 1);

/// The name, a very long one in two rows if `two`, and below it the small line («وله ابنتان»), centred, letters of the name at size 1. em: size of the name on the sheet, the small line stays readable beside it.
Path lettering(const std::string& name, const std::string& note, const std::string& font, double em, bool two = false);
double small_line(const std::string& note, const std::string& font, double em);                // height of the small line in lettering of size 1
Path toranj(double w, double h);                                              // plaque outline, half sizes
struct Fit { double L, W, em; }; Fit fit_leaf(const Path& words, bool latin, bool tall);
Pts skyline(const Pts& p);
struct Seat { double em, w, h; }; Seat fit_plaque(const Path& words, double em, double emin, double h, double wmin, double wmax, double need, double tall = 0);
void hub_place(const Plan& p, Hub& h); void stem_curve(const Plan& p, Stem& s);
}  // namespace ar::nakhla
