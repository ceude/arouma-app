// Titles of the tree sheets. The family name is set by hand: every word on one baseline, long last stroke if the last letter has one.
#pragma once
#include "kit.h"
#include "treeplan.h"
#include <memory>
namespace ar::tree {
using kit::Rec;
struct TitleBox { double em, w, h, grow = 1.18; };                  // letter size of the sample, widest and highest ink allowed; a short name may be set larger by `grow`
Path brush_title(const std::string& text, double x, double y, const TitleBox& b, double weight, double latin_em);   // Naskh, or reed-pen Latin; centred on (x, y)
Path slab_title(const std::string& text, double x, double y, const TitleBox& b, double latin_em);                  // heavy Kufi, as cut in plaster

double row_drop(const Path& a, const Path& b, double near);                // how far line b must move down so that its ink just clears that of line a (near: sideways reach, mm)

// ---- Najdi vocabulary: triangles, painted doors, crenellations (heights for the relief pass included)
void najd_parapet(Rec& c, double W);
void najd_jambs(Rec& c, double y0, double y1);
void najd_frieze(Rec& c, double W, double y0, double y1);
void najd_ground(Rec& c, double y);
void najd_bands(Rec& c, double cy, double from);                     // triangle bands on both sides of the title
void najd_board(Rec& c, const Person& p, const std::string& font, bool late);   // name board of athl wood
kit::Two board_lines(const Person& p, const std::string& font);        // name and small line on such a board
void najd_founder_board(Rec& c, double x, double y, double w, double h);
}  // namespace ar::tree
namespace ar {
/// Boughs without names for the empty parts of the crown of a small family. `air` keeps the nameless people they end at.
std::vector<Limb> spare_boughs(const std::vector<Person*>& A, const std::vector<Limb>& br, const Canopy& can, std::vector<std::unique_ptr<Person>>& air);
}  // namespace ar
