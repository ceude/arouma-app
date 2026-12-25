// Picks the artwork by its name.
#include "artwork.h"
namespace ar {
std::unique_ptr<Artwork> make_artwork(Family&& f, const Wishes& w) {
    if (f.size() == 0) throw std::runtime_error("the family is empty");
    const std::string& a = w.art; if (a == "mahtut" || a == "layl" || a == "najd" || a == "mural") return make_tree(std::move(f), w);
    if (a == "nakhla") return make_nakhla(std::move(f), w);
    if (a == "shamsa") return make_shamsa(std::move(f), w);
    if (a == "sadu") return make_sadu(std::move(f), w);
    throw std::runtime_error("unknown artwork: " + a);
}
}  // namespace ar
