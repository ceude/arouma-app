// Drawing kit of the painted trees: a drawing is recorded once and replayed as colour, foil, flow, text or relief pass.
// Colours are flat; the painter adds brush, paper and gold. Units: millimetres.
#pragma once
#include "geom.h"
#include "rng.h"
#include "treeplan.h"
namespace ar::kit {
using Str = std::string; using Cols = std::vector<std::string>;
enum class Pass : uint8_t { Color, Foil, Flow, Text, Relief };
enum : uint8_t { InColor = 1, InFoil = 2, InFlow = 4, InText = 8, InRelief = 16, Everywhere = 31 };

/// The recorded drawing. Compact (points in one array), read-only after recording, so any number of threads may replay it at once.
class Scene {
public:
    void play(Canvas& c, Pass p) const;
    size_t size() const { return ops.size(); } size_t bytes() const;
private:
    friend class Rec;
    enum Kind : uint8_t { Paint, Letter, GoldLetter };
    struct Op { SkRect box; uint32_t pt, verb, conic; uint32_t npt, nverb, nconic; SkColor col; float alpha, width; uint32_t flow; int32_t mtx; int32_t clip; uint8_t h, mask, gold, kind, ft, butt; };
    struct Clip { int parent; Path path; bool minus; };
    std::vector<Op> ops; std::vector<SkPoint> pts; std::vector<SkPathVerb> verbs; std::vector<float> conics; std::vector<Mat> mtx; std::vector<Clip> clips;
    Path path(const Op& o) const;
};

/// Canvas-like recorder with the state of the hand: brush direction, colour lot, plaster height, and the running random numbers.
class Rec {
public:
    explicit Rec(Scene& s) : S(s) {}
    PyRandom rnd{int64_t(5)};                                       // the drawing's own `random`
    void save(); void restore(); void translate(double x, double y); void rotate(double degrees); void scale(double x, double y);
    void clip(const Path& p, bool minus = false);
    void fill(const Path& p, const Str& col, double a = 1, uint8_t mask = Everywhere);
    void stroke(const Path& p, const Str& col, double w, double a = 1, uint8_t mask = Everywhere, bool round_cap = true);
    void circle(double x, double y, double r, const Str& col); void circle_line(double x, double y, double r, const Str& col, double w, double a = 1);
    void rect(double x0, double y0, double x1, double y1, const Str& col);
    void letter(const Path& p, const Str& col, bool gold = false);   // lettering: ink, or gold leaf without wear
    void setdir(double a) { setdir(a, rnd.random()); } void setdir(double a, double r) { ang = a; rid = r; }
    void seth(double h) { hh = h; }                                  // height of the carved plaster, 0…1
private:
    Scene& S; struct St { Mat m; int clip; }; std::vector<St> st; Mat m = Mat::I(); int cl = -1; double ang = 0, rid = .5, hh = 0;
    void add(const Path& p, const Str& col, double a, double w, uint8_t mask, uint8_t kind, bool butt);
};

// ---- colours
Str ramp(const Cols& c, double t);
inline double u01(PyRandom& r, double a, double b) { return r.uniform(a, b); }

// ---- gold and rules
Path ring_shape(double x, double y, double w, double h, double t);
void ring(Rec& c, double x, double y, double w, double h, double t, const Str& col);
void hrule(Rec& c, double x, double y, double w, double h, double t, const Str& line = "#3a2408", double lw = .22);   // gold band between two ink lines
Path bold(const Path& p, double w);

// ---- lettering
Str face(const Str& text, const Str& preferred);                     // the preferred font if it has every letter, else one that does
Path naskh_word(const Str& word, const Str& font, bool sweep);       // one word of a title at size 1 in a Madina face, with the two points of a last yeh, which these faces leave out; sweep: long last stroke
/// One or two lines of text, shrunk or broken so that they stay inside a width.
struct Line { Str text; double em, w, h; };
Str phrase_face(const Str& text);                                 // of the prayer or poem at the foot
std::vector<Line> fit_lines(const Str& text, const Str& font, double em, double maxw, int max_lines = 2, double min_shrink = .82);
/// Draws the lines centred on (x, y); returns the widest ink width. step: distance of the lines in letter sizes.
double lines(Rec& c, const std::vector<Line>& L, const Str& font, double x, double y, const Str& col, double step = 1.5);
double em_for_width(const Str& text, const Str& font, double w);     // letter size that makes the ink this wide
Path seat(const Path& t, double L, double W, double lim = .92);      // smallest shrink and nudge that keeps a name inside its leaf
double plate_scale(const Str& name, const Str& font, double em, double w, double h, double inset);
/// A name with the small line that belongs to it (Person::note) one above the other: letter sizes and centres, so that every stroke stays in the free room. half(x): half height of that room at x.
struct Two { double em, x, y, em2, x2, y2; Str font2; double body() const; };   // body: height of its letters without stem, mm
Two two_lines(const Str& name, const Str& font, double em, const Str& note, const std::function<double(double)>& half, double slide = 0);
Two cart_lines(const Person& p, const Str& font, double inset);      // in a plate whose free room is the plate made smaller by inset * its half height
Two leaf_lines(const Person& p, const Str& font);

// ---- leaves and plates
struct LeafLook { Str ink = "#f6ecd2", dark, light, line; int veins = 7; bool strokes = true; int64_t seed = 0; };
void hleaf(Rec& c, double x, double y, double ang, double L, double W, const Str& col, const LeafLook& k, const Str& name = "", const Str& font = "", double em = 0, const Str& note = "");
void hcart(Rec& c, const Person& p, const Str& font, const Str& col, double rim = .15, const Str& ink = "#f8edcf", const Str& line = "#2a1608");
void latecart(Rec& c, const Person& p, const Str& font, const Str& body, const Str& ink, const Str& band = "", const Str& line = "#2a1608", double rim = .15);

// ---- scroll ornament
Path rumi(double L, double W, int flip); Path rumi_vein(double L, double W, int flip); Path petal(double L, double W);
class Orn {
public:
    Orn(Rec& c, int64_t seed, double lw, const Str& line) : c(c), r(seed), lw(lw), line(line) {}
    Rec& c; PyRandom r; double lw; Str line; Str motif;               // motif: one flat colour with soft stems instead of gold
    void paint(const Path& p, const Str& col = "");
    void leaf(double x, double y, double a, double L, double W, int flip = 1, const Str& col = "");
    void palmette(double x, double y, double a, double R, const Cols& cols = {}, int n = 3);    // "" = gold
    void rosette(double x, double y, double r, int n, const Str& col, const Str& core);
    void stem(const Pts& p, double w0, double w1 = -1);
    Str body() const { return motif.empty() ? "#c79a45" : motif; }
};
void rinceau(Orn& o, double L, double H, int n, const std::vector<Cols>& bloom, const Str& accent, double w = .036);
void corner_star(Orn& o, double s);
struct Curl { double x, y, R; int from; };
std::vector<Curl> pack_circles(const Region& area, double Rmax, double Rmin, int n, V2 start, double inset, double step = .8);
void vine(Orn& o, const Region& area, const std::vector<Curl>& C, double inset, const std::vector<Cols>& blooms, const Str& accent, int64_t seed = 1);

// ---- wood
struct Wood { Pts C, N; Vec r, trunk, across; int w8 = 0; int key = 0; };
Wood wood_of(const Limb& b);
std::vector<Wood> buttress(V2 base, double trunk_r, double flare, double spread, double drop, int W = 9, int64_t seed = 4);
struct WoodLook { Cols cols; Str gold; Str outline = "#120a05"; double bright = 1, gold_a = .9, rough = .13, strand = .6, cracks = 1; int64_t seed = 2; };
void hwood(Rec& c, const std::vector<Wood>& br, const WoodLook& k);

// ---- unnamed foliage: boughs grow into every empty part of the crown, never over a name
using LeafFn = std::function<void(double x, double y, double a, double L, double W, const Str& col)>;
int foliage(Rec& c, const std::vector<Person*>& A, const std::vector<Limb>& br, const Pts& crown, const Str& c0, const Str& c1, const Str& stem, const LeafFn& leaf);

/// Point-in-area test for many points (edges sorted into bands).
class Inside { public: explicit Inside(const Region& r); bool operator()(V2 p) const; private: double y0 = 0, q = 1; int n = 0; std::vector<std::vector<std::pair<V2, V2>>> B; };
}  // namespace ar::kit
