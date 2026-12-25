// One artwork = a placement of the family + drawing code that is replayed in several passes; the painter turns the passes into a hand-made sheet.
#pragma once
#include "person.h"
#include <functional>
#include "nlohmann/json_fwd.hpp"
namespace ar {
using Progress = std::function<bool(double)>;     // 0…1; return false to stop
struct Cancelled : std::runtime_error { Cancelled() : std::runtime_error("cancelled") {} };

struct Paper { std::string base = "#f3e8d0", warm = "#e3cfa6"; double fibre = .030, tooth = .030, mottle = .055, edge = .16; };
Paper paper(const std::string& name);             // ivory | pearl | clay | night

using Draw = std::function<void(Canvas&)>;        // draws in millimetres
/// Everything the painter needs (arguments of paint.paint_sheet).
struct Sheet {
    double W = 700, H = 1000; Paper paper;
    Draw color, foil, flow, text, relief;         // relief may be empty
    double wob = 1, rough = 1, streak = 1, text_gloss = 0; int seed = 0; std::vector<std::string> gold_ramp;   // empty: standard gold
};
struct NameBox { int id; double x, y, w, h, ang; };                 // where a name can be tapped on the sheet (centre, full size, radians)

class Artwork {
public:
    virtual ~Artwork() = default;
    /// Places the whole family. Slow (seconds): run in the background, keep the result with layout_json().
    virtual void solve(const Progress& p) = 0;
    virtual nlohmann::json layout_json() const = 0;
    virtual void load_layout(const nlohmann::json& j) = 0;          // throws if it does not belong to this family
    virtual Sheet sheet() = 0;                                       // safe to replay from several threads at once: no global state while drawing
    /// Woven sheets are not painted: they make their own pixels. If true the painter calls weave() instead of replaying sheet().
    virtual bool own_finish() const { return false; }
    /// Any rectangle of the sheet at k pixels per mm; origin = top left of the trimmed sheet, negative coordinates are bleed. RGBA, opaque.
    virtual void weave(double k, int x, int y, int w, int h, uint8_t* rgba, size_t stride) {}
    virtual std::vector<NameBox> names() const = 0;
    /// Counts of anything that would make the sheet wrong (names on a foreign plate, touching names, …). All zero = clean.
    virtual std::map<std::string, int> faults() const = 0;
};
std::unique_ptr<Artwork> make_artwork(Family&& f, const Wishes& w);  // artwork.cpp picks by Wishes::art
// one maker per file
std::unique_ptr<Artwork> make_tree(Family&& f, const Wishes& w);     // mahtut, layl, najd, mural
std::unique_ptr<Artwork> make_nakhla(Family&& f, const Wishes& w);
std::unique_ptr<Artwork> make_shamsa(Family&& f, const Wishes& w);
std::unique_ptr<Artwork> make_sadu(Family&& f, const Wishes& w);
}  // namespace ar
