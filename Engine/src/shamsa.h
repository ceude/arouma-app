// Shamsa: the family laid out like a round palm-leaf tray. Shared by the placement (shamsa_plan.cpp) and the drawing (shamsa.cpp).
#pragma once
#include "artwork.h"
#include "geom.h"
#include "rng.h"
#include "shapes.h"
#include <array>
#include <unordered_map>
namespace ar::shamsa {
constexpr double CX = 350, CY = 533, RIM = 314;           // centre of the disc and the inner edge of its last line
struct Row { double r0 = 0, r1 = 0, r2 = 0, r3 = 0; };    // tag: pointed foot, shoulders, tip of the gable. Medallion: r0 = radius of its centre, r1 = its own radius
enum class Ground { Lapis, Green, Sand };
/// One generation from the grandsons outwards.
struct Ring {
    int gen = 3; bool tag = false; std::vector<Row> rows; double link = 0;    // link: radius of the arcs that lead to this ring
    int levels = 1; double step = 0;                                          // arcs may lie on several radii when branches have to be shifted past each other
    double out = 0; Ground ground = Ground::Lapis;                            // out: where its ground ends (0: the next ring stands on the same ground)
    double pitch = 0, em = 0, len = 0, cap = 0;                               // degrees between neighbours; letter size and room for the longest name the ring was planned for; largest half width of a tag (mm)
    double line = 1, bead = 1, under = 0;                                     // width of the links, size of the beads, how far a link runs under the cell
    std::vector<double> emax; double emin = 0, margin = 1; double emcap = 0;  // letters: largest and smallest size per row, free edge; largest size in a medallion
    bool two() const { return rows.size() == 2; }
    double contour() const { return tag && line < .8 ? .9 - 1.5 * (.8 - line) : .9; }   // width of the dark line round a cell: thinner where the ring is very dense
};
struct Spot { double ang = 0, pos = 0, hw = 0; int row = 0, level = 0; double em = 0, dx = 0, dy = 0, sx = 1, note = 0; };   // degrees; em, dx, dy, sx: how the name sits in its cell; note: letters of the small line in letter sizes of the name
struct Plan {
    double r_c = 38, s_R = 21.6, r_s = 70, r_b0 = 96, r_b1 = 106;             // founder, sons, plaited ring
    std::vector<Ring> rings; double r_rim0 = 302; bool dense = false; std::vector<double> broad;         // broad: how much wider than the others a tag with a small line is; rings[i].gen = 3 + i; dense: narrow tags in two rows outside
    std::vector<double> div; std::vector<Spot> at; double cost = 0; std::string mode;   // at: same order as Family::all
    bool column() const { return mode == "column"; }                          // one line of sons: no rings of names, all stand below each other in the middle of the tray
};
struct Kin {                                                                  // the family as the rings need it
    Family& f; bool latin; int G = 1, NS = 0; std::vector<std::vector<Person*>> lv; std::unordered_map<const Person*, int> ix; std::vector<int> house;
    std::vector<double> h, w; std::vector<Pts> hull; std::vector<double> reach;   // name at size 1: ink height and width, hull, farthest point when set upright in a circle
    std::vector<double> reach2, rise2;                                         // the same for the name written narrower (NARROW)
    std::vector<double> note, h0;                                              // letter size of the small line under the name (name = 1; 0: none), height of the name without it
    std::vector<double> rise; std::vector<std::string> font_of;                // vertical nudge that gives `reach`; font that has all letters of the name
    Kin(Family& fam, bool latin_); int at(const Person* p) const { return ix.at(p); }
    void write(int i, double note_size);                                       // sets the name, and under it the small line, and measures both as one shape
    bool fit_notes(const std::vector<Spot>& at);                                // makes the small lines readable for the letters that came out; false: they were already
    const Path& name(int i, bool upright) const { return (upright ? round : flat)[size_t(i)]; }   // size 1, centred. upright: in a medallion a double name may stand on two lines
private:
    std::vector<Path> flat, round;
};
/// How one attempt spreads the family: pitch between brothers in the outer ring, gap between two fathers' groups, gap between houses (degrees);
/// free: sons may leave their even step; lanes: arcs of neighbouring fathers never lie over each other; k4: letters of the fourth ring; minw: narrowest tag (mm);
/// yard: free room between the brackets of two fathers in half cells, so that nobody stands under the gate of the house next door.
struct Try { double U = 0, gmin = 0, Dv = 0; bool free = false, lanes = true; double k4 = 1, minw = 10.4, yard = 1.2; };
double need(const Kin& k, const Ring& g, const Person* p, const Try& t);       // degrees one man needs in his ring
bool solve(const Kin& k, Plan& p, const Try& t, bool only_test, const std::function<void()>& tick);   // false: there is no room this way
void widths(const Kin& k, Plan& p, const Try& t);                              // sheet angles, rows, half widths
std::vector<int> stack_arcs(const Kin& k, Plan& p);                            // which arcs must lie above which; arcs needed at every ring, 0 = impossible
Plan make_plan(Kin& k, const Progress& p, bool plain = false);                  // plain: only rings whose arcs all lie on one radius
void seat_names(const Kin& k, Plan& p);                                        // fills em, dx, dy, sx
void seat_round(const Kin& k, int i, double room, double top, Spot& s, double want = 5.4);         // name inside a circle of radius `room`; one that stays under `want` is written narrower
double son_room(const Plan& p, double& top);                                    // free radius in a son's medallion and the largest letters there
double smallest_letter(const Kin& k, const Plan& p);
V2 in_column(const Plan& p, int gen);                                          // middle of the medallion of this generation when all stand in one column
int uneven(const Kin& k, const Plan& p);                                       // rings whose largest letters are too large for the smallest
int gates(const Kin& k, const Plan& p);                                         // people who stand under the gate of a man who is not their father
constexpr double NARROW = .86, EVEN = 1.4, NOTE = 6.3;                          // EVEN: largest letters of a ring against its smallest; NOTE: letter size of the small line (2.6 mm for a letter without stroke)
constexpr double LEGIBLE = 4.6, SMALLEST = 3.2, GOOD = 9.5;                                // letter size (em, mm): reads well on the printed sheet; below the second no sheet is made; above the third there is no need to look for a better plan

// ---- shapes in cell coordinates
Pts tag_points(const Row& r, double hw, double d = 0);                          // hexagon along +x
Path scallop(double x, double y, double r, int n, double depth, double rot);
inline bool upside(double ang) { return std::cos(rad(ang)) < -1e-6; }
double medal_room(double R);                                                   // free radius for a name inside a medallion of radius R
}  // namespace ar::shamsa
