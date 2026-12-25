#include "person.h"
#include "nlohmann/json.hpp"
#include <deque>
namespace ar {
using json = nlohmann::json;
Family Family::from_json(const json& j) {
    Family f; struct Q { const json* j; Person* p; int g; }; std::deque<Q> q{{&j, nullptr, 1}}; bool ids = true; std::set<int> seen;
    while (!q.empty()) {
        auto [n, par, g] = q.front(); q.pop_front(); auto u = std::make_unique<Person>(); Person* p = u.get(); p->name = n->at("name").get<std::string>(); std::string s = n->value("sex", "m"); p->sex = s == "f" ? 'f' : 'm'; p->late = n->value("late", false); p->note = n->value("note", ""); p->gen = g; p->parent = par;
        if (n->contains("id") && seen.insert(n->at("id").get<int>()).second) p->id = n->at("id").get<int>(); else ids = false;
        if (par) par->kids.push_back(p); f.all.push_back(std::move(u)); if (n->contains("kids")) for (auto& k : n->at("kids")) q.push_back({&k, p, g + 1});
    }
    if (!ids) for (size_t i = 0; i < f.all.size(); i++) f.all[i]->id = int(i);
    return f;
}
static void wk(Person* p, std::vector<Person*>& o) { o.push_back(p); for (auto* k : p->kids) wk(k, o); }
std::vector<Person*> walk(Person* p) { std::vector<Person*> o; if (p) wk(p, o); return o; }
std::map<Person*, int> branches_of(Person* r) { std::map<Person*, int> m; for (size_t i = 0; i < r->kids.size(); i++) for (auto* q : walk(r->kids[i])) m[q] = int(i); return m; }
Wishes Wishes::from_json(const json& j) {
    Wishes w; w.art = j.at("art").get<std::string>(); w.script = j.value("script", "arab"); w.title = j.value("title", ""); w.founder = j.value("founder", ""); w.founder_note = j.value("founder_note", ""); w.dua = j.value("dua", ""); w.verse = j.value("verse", ""); w.verse_source = j.value("verse_source", ""); w.count = j.value("count", ""); w.late_line = j.value("late_line", ""); w.guide_line = j.value("guide_line", ""); w.turkish = j.value("turkish", false); w.seed = j.value("seed", 0);
    if (j.contains("off")) for (auto& o : j.at("off")) w.off.insert(o.get<std::string>()); return w;
}
}  // namespace ar
