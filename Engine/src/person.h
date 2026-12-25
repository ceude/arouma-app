// The family as the engine sees it, and the wishes of the customer for one artwork.
#pragma once
#include "gfx.h"
#include <map>
#include <memory>
#include <set>
#include "nlohmann/json_fwd.hpp"
namespace ar {
struct Person {
    std::string name; char sex = 'm'; bool late = false; int id = 0; int gen = 1; std::string note;   // note: small line under the name, e.g. «وله ابنتان»
    Person* parent = nullptr; std::vector<Person*> kids;
    // placement (millimetres on the sheet)
    double x = 0, y = 0, r = 0, ang = 0; enum Kind { None, Med, Leaf } kind = None;
    double w = 0;                 // plate: half width (r = half height)
    double mem = 0;               // plate: letter size
    double L = 0, W = 0, em = 0;  // leaf: length, width, letter size
    double w8 = 0;                // number of names it carries (thickness of the limb)
    bool med() const { return kind == Med; } bool leaf() const { return kind == Leaf; } V2 pos() const { return {x, y}; }
};
struct Family {
    std::vector<std::unique_ptr<Person>> all;   // creation order = reference order (breadth first); all[0] is the root
    Person* root() const { return all.empty() ? nullptr : all[0].get(); }
    size_t size() const { return all.size(); }
    /// {"id":0,"name":"حمد","sex":"m","late":true,"note":"","kids":[…]}: breadth-first order, ids kept if given
    static Family from_json(const nlohmann::json& j);
    std::vector<Person*> list() const { std::vector<Person*> v; for (auto& p : all) v.push_back(p.get()); return v; }
};
std::vector<Person*> walk(Person* p);                       // depth first, p included (layout.walk)
std::map<Person*, int> branches_of(Person* root);           // which son of the root everybody belongs to

/// What the customer chose. All texts arrive ready to print; the engine never invents a word.
/// A verse of the Quran that stands in the place of the prayer: between ornate brackets, with its source behind them.
inline bool is_verse(const std::string& line) { return line.rfind("\uFD3F", 0) == 0; }
struct Wishes {
    std::string art;                  // mahtut | layl | najd | nakhla | shamsa | sadu | mural
    std::string script = "arab";      // letters of the names: arab | latn
    std::string title;                // family name on the board: «آل وارف», "Çınar Ailesi"
    std::string founder;              // full name on the founder's plate: «حمد بن راشد»
    std::string founder_note;         // «رحمه الله» or empty
    std::string dua;                  // always Arabic; empty: none
    std::string verse, verse_source;  // Quran (Uthmani script) or hadith at the top; empty: none
    std::string count;                // «شجرة حمد بن راشد وذريته، فيها ٣٠٠ اسم، حُرِّرت في رجب ١٤٤٨هـ»
    std::string late_line;            // «الأسماء على خلفية ذهبية لمن انتقل إلى رحمة الله»
    std::string guide_line;           // how to read the sheet (palm)
    std::set<std::string> off;        // switched-off ornaments: frame, halo, twigs, roots, late, dua, count, …
    bool turkish = false;            // capitals of a Turkish family: İ and I are two letters
    int seed = 0;                     // 0: the solver tries several and keeps the cleanest
    bool on(const std::string& k) const { return !off.count(k); }
    bool latin() const { return script == "latn"; }
    static Wishes from_json(const nlohmann::json& j);
};
}  // namespace ar
