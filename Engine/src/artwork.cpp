// Picks the artwork by its name.
#include "artwork.h"
namespace ar {
/// The texts as they will be drawn. A name of which no letter can be written stands as three dots, so that it is never lost silently.
static void tidy(Family& f, Wishes& w) {
    for (auto& p : f.all) { p->name = printable(p->name); if (p->name.empty()) p->name = "…"; p->note = printable(p->note); }
    for (auto* t : {&w.title, &w.founder, &w.founder_note, &w.dua, &w.verse_source, &w.count, &w.late_line, &w.guide_line}) *t = printable(*t);     // the verse is a checked text and is never touched
    // only the palm has a place of its own for a verse; on the others it stands where the prayer would stand
    if (w.art != "nakhla" && !w.verse.empty() && w.dua.empty()) {
        std::string source; for (char c : w.verse_source) { if (c == ' ') source += "\u00A0"; else source += c; }      // the source is never torn apart
        w.dua = "\uFD3F" + w.verse + "\uFD3E" + (source.empty() ? "" : "\u00A0" + source);
    }
}
std::unique_ptr<Artwork> make_artwork(Family&& f, const Wishes& wishes) {
    Wishes w = wishes; tidy(f, w);
    if (f.size() == 0) throw std::runtime_error("the family is empty");
    const std::string& a = w.art; if (a == "mahtut" || a == "layl" || a == "najd" || a == "mural") return make_tree(std::move(f), w);
    if (a == "nakhla") return make_nakhla(std::move(f), w);
    if (a == "shamsa") return make_shamsa(std::move(f), w);
    if (a == "sadu") return make_sadu(std::move(f), w);
    throw std::runtime_error("unknown artwork: " + a);
}
}  // namespace ar
