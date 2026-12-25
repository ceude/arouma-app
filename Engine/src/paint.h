// The hand-made finish: replays the passes of a Sheet and paints them as gouache, ink and gold leaf on cotton paper.
#pragma once
#include "artwork.h"
namespace ar {
/// Paints any rectangle of one sheet. Every grain, hair and crack belongs to a fixed place of the sheet, so any split into
/// rectangles gives the same bytes. render() may be called from several threads at once.
class Painter {
public:
    explicit Painter(Sheet s);
    ~Painter();
    const Sheet& sheet() const;
    /// k pixels per mm; origin = top left of the trimmed sheet, pixels outside of it are bleed. RGBA, opaque. false: stopped by p.
    bool render(double k, int x, int y, int w, int h, uint8_t* rgba, size_t stride, const Progress& p = {});
    /// Height of the rows of tiles at this scale: writers that work in strips of this height (starting at a multiple of it) waste nothing.
    static int strip(double k);
private:
    struct Impl; std::unique_ptr<Impl> d;
};
}  // namespace ar
