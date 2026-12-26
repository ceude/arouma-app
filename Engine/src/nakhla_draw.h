// The date palm, drawing side: the plan turned into final shapes (Grove), a recorder for the painter's passes (Pen) and the parts of the picture.
#pragma once
#include "nakhla.h"
#include "rng.h"
#include <algorithm>
namespace ar::nakhla {
using Str = std::string;

/// Everything is drawn once into this list and replayed as colour, foil, flow or text pass. Read-only after the recording.
class Pen {
public:
    enum Pass { Color, Foil, Flow, Text };
    void dir(double angle, double id) { a = angle; i = id; }                                  // brush direction and colour lot of the next shapes
    void fill(const Path& p, const Str& col, bool gold = false, double alpha = 1) { add(p, col, 0, alpha, gold, false); }
    void line(const Path& p, const Str& col, double w, bool gold = false, double alpha = 1) { add(p, col, w, alpha, gold, false); }
    void text(const Path& p, const Str& col) { add(p, col, 0, 1, false, true); }
    void play(Canvas& c, Pass m) const;
    size_t size() const { return ops.size(); }
private:
    struct Op { Path p; SkRect box; SkColor col, flow; float w, alpha; bool gold, text; }; std::vector<Op> ops; double a = 0, i = .5;
    void add(const Path& p, const Str& col, double w, double alpha, bool gold, bool text);
};

/// From the straight leaflet (x along the blade, y across) to the sheet: the blade bends towards the tip of its frond.
struct Bend { V2 b, u; double sag = 0, L = 1; int side = 1; V2 operator()(V2 q) const; };
Bend bend(V2 base, V2 u, int sd, double sag, double L);

struct Blade { Person* p = nullptr; int item = 0, stem = 0, sd = 1, word = 0; double s = 0, th = 0, L = 0, L0 = 0, W = 0, em = 0, seed = 0, margin = 0; V2 b, u; Bend map; Pts up, dn, poly; Path path, text; std::vector<Pts> ink; };
enum Rank { Father, Head, Son, Founder };                                                      // inner plaque, first plaque of a frond, double-rimmed plaque, the founder on the trunk
struct Plaque { Person* p = nullptr; Rank rank = Father; int stem = -1; double s = 0, x = 0, y = 0, w = 0, h = 0, em = 0, clear = 0, small = 0; Path text, sub; Pts poly; };

/// The plan with every shape in its final form.
struct Grove {
    const Plan& P; int people = 0; double rich = 0;                                            // rich: 1 for a family with few fronds, its nameless ones are then green
    std::vector<Blade> blades; std::vector<Plaque> plaques; std::vector<double> ends, last; std::vector<std::vector<std::pair<double, double>>> bare;
    struct Filler { Pts c; int from; }; std::vector<Filler> fillers; std::vector<int> crown;   // nameless fronds; numbers of the fronds that start in the crown
    double q = 1;                                                                              // rims and clearances shrink with lettering below the standard size
    Grove(const Plan& p, int people, const Str& founder, const Str& note);
    V2 at(int stem, double s) const; double rim(Rank r) const, band(Rank r) const; Str font(const Str& name) const;
    /// Is there a frond that carries a father and his children? Only then the sheet needs the line that tells how to read it.
    bool guided() const { return std::any_of(P.stems.begin(), P.stems.end(), [](auto& s) { return s.fork || (s.head && !s.items.empty()); }); }
    std::map<Str, int> faults(const Family& f, bool late) const;
private:
    void hang(); void stretch(); void write_names(); void plates(const Str& founder, const Str& note); void run_stems(); void fill_gaps(); Path label(Plaque& m, double clear) const;
};
double line_gap(const Pts& line, const Pts& poly);                                             // distance of a polyline to a closed outline, 0 if they touch
double founder_plaque(const Person& p, const Str& founder, const Str& note, size_t people, const Str& names);   // half the width of the plaque in which the founder's name is not smaller than those of his sons
Path plate(const Plaque& m, double grow);                                                      // outline of a plaque, grown by some millimetres

// ---- parts of the picture that do not depend on the family
constexpr double SHEET_W = 700, SHEET_H = 1000;
void thin_blade(Pen& P, V2 b, V2 u, int sg, double L, double w, const Str& col, PyRandom& r, double sag = 2.2);
void dates(Pen& P); void trunk(Pen& P); void boots(Pen& P); void dunes(Pen& P, bool frame); void foot(Pen& P, bool desert, bool frame); void border(Pen& P);
Path mushajjara(double size, double cx, double cy);                                            // «مشجّرة»
inline SkRect ltrb(double a, double b, double c, double d) { return SkRect::MakeLTRB(SkScalar(a), SkScalar(b), SkScalar(c), SkScalar(d)); }
}  // namespace ar::nakhla
