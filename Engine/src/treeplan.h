// The four organic trees share one plan: crown outline, hub, trunk, and the limbs that follow from where the people stand.
#pragma once
#include "artwork.h"
#include "geom.h"
#include "shapes.h"
namespace ar {
/// Signed distance to the crown outline (oak.PolyCanopy), mm; negative inside.
struct Canopy {
    Pts P; double x0 = 0, y0 = 0, res = 2, cx = 0, cy = 0, rx = 0, ry = 0; int w = 0, h = 0; std::vector<float> sdf;
    Canopy() = default; explicit Canopy(const Pts& outline, double res = 2.0, double pad = 60);
    double d(double x, double y) const; double f(double x, double y) const { return 1 + d(x, y) / 100; }
};
struct Trunk { double r = 30, exp = .585, flare = .7, lead = .6, sway = 2; double step = 1; };   // step < 1: a limb gets thinner by at least this factor with every generation, for families that go on in a single line
/// One limb per person: centre line, normals, half width; for the sons of the root also how much of it is trunk and its place across the trunk (-1…1).
struct Limb { Person* p; Pts C, N; Vec r, trunk, across; };
std::vector<Limb> limbs(Person* root, V2 base, const Trunk& t, double per = 2, double min_r = .5, int samples = 22);   // oak.limbs; also sets Person::w8

struct TreeSpec {                                  // solve.CFG; room: the clear paper inside the ring, arch or frame of this artwork; no plate or leaf leaves it
    std::string art; Pts crown, room; V2 hub, base; Trunk trunk; double sc = 1, pmax = 1.6; double arc0 = 8, arc1 = 172; double fan0 = 160, fan1 = 205, fan2 = 15;
};
const TreeSpec& tree_spec(const std::string& art);  // mahtut | layl | najd | mural
Pts dome(double cx, double cy, double rx, double rt, double rb, double p = .84, double notch = 78, double depth = .55);   // tree_common/oak dome

/// A finished placement: people carry x,y,r,ang,w,mem,L,W,em; everything else follows from them.
struct TreePlan {
    double sc = 1; Trunk trunk; Canopy can; std::vector<Limb> br; Pts room;
    nlohmann::json to_json(const Family& f) const;                              // same keys as S/refjson/*.layout.json
    static TreePlan from_json(Family& f, const nlohmann::json& j, const TreeSpec& s);   // fills the people, rebuilds the limbs
};
/// solver.cpp: solve.py + soy + soyfix + kin (several seeds, keeps the cleanest). All fault counts zero is the goal.
TreePlan place_tree(Family& f, const TreeSpec& s, const Fonts& fonts, int seed, const Progress& p);
std::map<std::string, int> tree_faults(Family& f, const TreePlan& t, const Fonts& fonts);     // misread, cross, under, overlap, touched (kin.score); near, hidden, outside, order: see solver::Faults
}  // namespace ar
