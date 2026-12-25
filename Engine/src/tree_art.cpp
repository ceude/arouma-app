// The four painted trees: mahtut (gilded manuscript), layl (gold on an emerald board), najd (carved plaster and painted door), mural (3 x 2 m wall piece).
#include "treeplan.h"
#include "tree_art.h"
#include "nlohmann/json.hpp"
#include <algorithm>
#include <mutex>
namespace ar {
using namespace kit; using namespace tree;
namespace {
struct TreeArt final : Artwork {
    Family f; Wishes w; const TreeSpec& s; Fonts F; TreePlan t; bool placed = false; std::vector<Person*> A; std::map<Person*, int> fam; std::mutex mx; std::shared_ptr<const Scene> scene;
    const bool mahtut, layl, najd, mural, la; const double W, H, up; V2 plate; double plate_w, plate_h;
    TreeArt(Family&& ff, const Wishes& ww) : f(std::move(ff)), w(ww), s(tree_spec(ww.art)), F(fonts(ww.latin())), mahtut(s.art == "mahtut"), layl(s.art == "layl"), najd(s.art == "najd"), mural(s.art == "mural"), la(ww.latin()), W(mural ? 1050 : 700), H(mural ? 700 : 1000), up(layl ? -14 : najd ? -16 : mural ? 2 : 0) {
        if (!f.root()) throw std::runtime_error("empty family"); A = f.list(); fam = branches_of(f.root()); if (w.founder.empty()) w.founder = f.root()->name;
        plate = layl ? V2{350, 728} : najd ? V2{350, 760} : mural ? V2{525, 583} : V2{350, 756}; plate_h = najd ? 20 : mural ? 22.5 : 20.5; plate_w = 54;
    }
    // ---- interface
    void solve(const Progress& p) override { t = place_tree(f, s, F, w.seed, p); placed = true; fit_founder(); more_boughs(); std::lock_guard<std::mutex> g(mx); scene.reset(); }
    nlohmann::json layout_json() const override { if (!placed) throw std::runtime_error("the family has not been placed yet"); auto j = t.to_json(f); j["art"] = s.art; return j; }
    void load_layout(const nlohmann::json& j) override { if (j.contains("art") && j["art"] != s.art) throw std::runtime_error("layout belongs to another artwork"); t = TreePlan::from_json(f, j, s); placed = true; fit_founder(); more_boughs(); std::lock_guard<std::mutex> g(mx); scene.reset(); }
    std::map<std::string, int> faults() const override { if (f.size() == 1) return {{"misread", 0}, {"cross", 0}, {"under", 0}, {"overlap", 0}, {"touched", 0}}; auto q = tree_faults(const_cast<Family&>(f), t, F);
        for (auto* p : A) if (p != f.root() && !p->note.empty()) { const Str fn = face(p->name, F.name); const Two z = p->leaf() ? leaf_lines(*p, fn) : najd ? board_lines(*p, fn) : cart_lines(*p, fn, .31); q["note"] += z.body() < std::min(2.5, .72 * z.em * .42); }   // the small line cannot be read
        double son = 0; for (auto* k : f.root()->kids) if (k->med()) son = std::max(son, drawn_em(*k)); if (!rows.empty() && son > 0) q["founder"] = rows[0].em < son * .5;      // the founder looks less than his sons
        if (f.size() <= 12) q["boughs"] = spare.size() < 4; return q; }
    std::vector<NameBox> names() const override {
        std::vector<NameBox> o; for (auto* p : A) if (p == f.root()) o.push_back({p->id, plate.x, plate.y + up, 2 * plate_w, 2 * plate_h, 0}); else if (p->leaf()) o.push_back({p->id, p->x, p->y + up, p->L, p->W, p->ang}); else o.push_back({p->id, p->x, p->y + up, 2 * p->w, 2 * p->r, 0}); return o;
    }
    Sheet sheet() override {
        std::shared_ptr<const Scene> S; { std::lock_guard<std::mutex> g(mx); if (!scene) { if (!placed) throw std::runtime_error("the family has not been placed yet"); auto n = std::make_shared<Scene>(); Rec c(*n); draw(c); scene = n; } S = scene; }
        Sheet q; q.W = W; q.H = H; auto P = [&](Pass p) { return [S, p](Canvas& c) { S->play(c, p); }; }; q.color = P(Pass::Color); q.foil = P(Pass::Foil); q.flow = P(Pass::Flow); q.text = P(Pass::Text); if (najd) { q.relief = P(Pass::Relief); q.wob = .8; }
        q.paper = layl ? Paper{"#1b4133", "#11312a", .055, .060, .20, .24} : najd ? Paper{"#c9a27a", "#a8794f", .05, .085, .12, .12} : mural ? Paper{"#efe9dd", "#d9cbb2", .026, .030, .040, .10} : Paper{"#f3e8d0", "#e3cfa6", .030, .030, .055, .16}; return q;
    }
    /// The founder stands alone: his tree still has a crown, on boughs that carry no names yet.
    std::vector<std::unique_ptr<Person>> air; std::vector<Limb> spare;
    void more_boughs() { air.clear(); spare.clear(); if (f.size() == 1) bare_boughs(); else if (f.size() <= 60) spare = spare_boughs(A, t.br, t.can, air); }
    void bare_boughs() {
        Person* R = f.root(); R->x = s.hub.x; R->y = s.hub.y; const Canopy& c = t.can; PyRandom r(int64_t(11));
        auto add = [&](Person* up, double a, double q, int gen) { auto u = std::make_unique<Person>(); Person* p = u.get(); p->id = 1000 + int(air.size()); p->gen = gen; p->parent = up; p->kind = Person::Med; p->x = c.cx + c.rx * q * std::sin(rad(a)); p->y = c.cy + c.ry * (.22 - q * 1.1 * std::cos(rad(a))); up->kids.push_back(p); air.push_back(std::move(u)); return p; };
        for (double a : {-78, -40, -3, 38, 76}) { Person* p = add(R, a + r.uniform(-4, 4), .40 + r.uniform(-.03, .05), 2); for (double b : {-17, 15}) add(p, a + b + r.uniform(-4, 4), .74 + r.uniform(-.06, .06), 3); }
        t.br = limbs(R, s.base, s.trunk); R->kids.clear(); for (auto& b : t.br) if (b.p->gen == 3) for (size_t i = 0, n = b.r.size(); i < n; i++) b.r[i] *= 1 - .85 * std::pow(double(i) / double(n - 1), 1.3);
    }
    void draw(Rec& c) { for (auto* p : A) if (p != f.root() && !p->leaf() && !p->med()) throw std::runtime_error("no place for " + p->name + " in this layout"); if (mahtut) draw_mahtut(c); else if (layl) draw_layl(c); else if (najd) draw_najd(c); else draw_mural(c); }
    // ---- texts
    bool any_late() const { for (auto* p : A) if (p->late && p != f.root()) return true; return false; }
    Str founder_face() const { return face(w.founder, has_latin(w.founder) && !has_arabic(w.founder) ? "Fondamento-Italic.ttf" : F.name); }
    /// The founder's plate: his name at least as large as the largest name of his sons. What does not fit in one line at that size («… بن …») goes on a smaller second line; below it the small line: prayer for the departed, number of daughters, mother.
    struct Row { Str text, font; double em, y; }; std::vector<Row> rows; Str kin;                                                   // kin: Person::note, beside the prayer on the last row
    static SkRect box(const Str& t, const Str& fn) { TextOpt o; o.size = 1; return tight(text_path(t, fn, o)); }
    double drawn_em(const Person& p) const { const Str fn = face(p.name, F.name); return !p.note.empty() ? (najd ? board_lines(p, fn) : cart_lines(p, fn, .31)).em : p.mem * (najd ? plate_scale(p.name, fn, p.mem, p.w - p.r * .42, p.r * .94, .2) : plate_scale(p.name, fn, p.mem, p.w, p.r, .25)); }
    void fit_founder() {
        rows.clear(); const Person& R = *f.root(); kin = R.note; double son = 0; for (auto* k : R.kids) if (k->med()) son = std::max(son, drawn_em(*k));
        const double k = mural ? 1.12 : 1, H0 = najd ? 20 : mural ? 19.5 : 20.5, widest = (najd ? 160 : 176) * k; const bool note = !w.founder_note.empty() || !kin.empty(); const Str name = w.founder.empty() ? R.name : w.founder, fn = founder_face(); const double base = (has_latin(name) && !has_arabic(name) ? 13.485 : 19.112) * (najd ? .975 : mural ? 1.22 : 1), top = std::max(1.30 * son, base * 1.2);
        Str rest; if (name.size() > R.name.size() + 1 && name.compare(0, R.name.size() + 1, R.name + " ") == 0) rest = name.substr(R.name.size() + 1);
        const Str nt = w.founder_note.empty() ? kin : w.founder_note, nf = face(nt, has_arabic(nt) ? "Amiri-Bold.ttf" : F.title); const bool na = has_arabic(nt); const V2 at = najd ? V2{350, 760} : layl ? V2{350, 728} : mural ? V2{525, 583} : V2{350, 756};
        auto at_size = [](const Str& t, const Str& font, double em) { TextOpt o; o.size = em; return text_path(t, font, o); };
        auto try_ = [&](double grow, const std::vector<Str>& L, bool even) {   // the largest letters with which all rows stand clear of each other in a plate `grow` times as high; even: two rows of one size
            const double H = H0 * grow, room = 2 * (H - (najd ? 4.6 : 6.2)), g = std::max(1.4, room * .035), w0 = box(L[0], fn).width(), w1 = L.size() > 1 ? box(L[1], fn).width() : 0, low = has_arabic(name) ? 10 : 8.5; plate_h = H; plate = at - V2{0, std::max(0., grow - 1.17) * H0 * .35};
            for (double em = top; ; em *= .97) {
                const double e = std::min({em, widest / w0, even ? widest / w1 : 1e9}), e1 = even ? e : std::min(clip(.46 * e, std::min(low, .60 * e), .60 * e), widest / std::max(1e-6, w1)); rows = {{L[0], fn, e, 0}}; if (L.size() > 1) rows.push_back({L[1], fn, e1, 0}); if (note) rows.push_back({nt, nf, std::min(clip(.30 * e, na ? 6.5 : 5.4, na ? 9.05 : 6.8) * k, widest * .6 / box(nt, nf).width()), 0});
                Path last = at_size(L[0], fn, e); double hi = tight(last).top(), lo = tight(last).bottom(); for (size_t i = 1; i < rows.size(); i++) { const Path q = at_size(rows[i].text, rows[i].font, rows[i].em); const bool small_ = note && i + 1 == rows.size(); rows[i].y = small_ ? std::max(row_drop(last, q, 6) + 1.6, row_drop(last, q, 1.2) + g) : row_drop(last, q, 1.2) + g; last = moved(q, 0, rows[i].y); lo = std::max(lo, double(tight(last).bottom())); }
                if (lo - hi <= room || em < 5) { for (auto& r : rows) r.y -= (hi + lo) / 2; return rows[0].em; }
            }
        };
        const std::vector<double> H1 = note ? std::vector<double>{1.17, 1.25, 1.34, 1.43, 1.52} : std::vector<double>{1, 1.12, 1.24}, H2 = note ? std::vector<double>{1.25, 1.34, 1.43, 1.52, 1.62} : std::vector<double>{1.1, 1.2, 1.32};
        const double want = std::max(son * .97, base * .84); auto best_of = [&](const std::vector<double>& hs, const std::vector<Str>& L, bool even) { double last = 0, h0 = hs[0]; for (double h : hs) { const double q = try_(h, L, even); if (q >= want) return q; if (q < last * 1.02) return try_(h0, L, even); last = q; h0 = h; } return last; };   // a higher plate only while the letters gain by it
        const double one = best_of(H1, {name}, false); if (one < want && name.find(' ') != Str::npos) {   // too long for one line: his own name large and the names of the fathers below it; a name of many words alone is broken in the middle
            Str a, b; double best = 1e300; for (size_t i = name.find(' '); i != Str::npos; i = name.find(' ', i + 1)) { const Str u = name.substr(0, i), v = name.substr(i + 1); const double m = std::max(box(u, fn).width(), box(v, fn).width()); if (m < best) best = m, a = u, b = v; }
            const double own = rest.empty() ? 0 : best_of(H2, {R.name, rest}, false); if (own < want * .9 && best_of(H2, {a, b}, true) < std::max(own * 1.12, one * 1.05)) { if (own > one * 1.05) best_of(H2, {R.name, rest}, false); else best_of(H1, {name}, false); }
        }
        plate_w = plate_h * (najd ? 2.4 : 1.95); auto free_ = [&](double m) { if (najd) return true; Pts u; for (V2 q : along(toranj(m - 5.4, plate_h - 5.4), 400)) if (q.y <= 0) u.push_back(q); std::stable_sort(u.begin(), u.end(), [](V2 a, V2 b) { return a.x < b.x; }); Vec X, Y; for (V2 q : u) X.push_back(q.x), Y.push_back(-q.y); for (auto& r : rows) { const double hw = row_width(r) / 2, y = std::abs(r.y) + box(r.text, r.font).height() * r.em * .32; if (hw > X.back() || interp(hw, X, Y) < y) return false; } return true; };
        for (auto& r : rows) plate_w = std::max(plate_w, row_width(r) / 2 + (najd ? 25 : 12)); while (plate_w < 118 * k && !free_(plate_w)) plate_w += 1;
    }
    bool pair_row(const Row& r) const { return &r == &rows.back() && !kin.empty() && r.text != kin; }
    Str kin_face() const { return face(kin, has_arabic(kin) ? "Amiri-Bold.ttf" : F.title); }
    double row_width(const Row& r) const { return box(r.text, r.font).width() * r.em + (pair_row(r) ? (box(kin, kin_face()).width() + 1.1) * kin_em(r) : 0); }
    double kin_em(const Row& r) const { return r.em * (has_arabic(kin) == has_arabic(r.text) ? 1 : has_arabic(kin) ? 1.3 : .77); }
    void founder(Rec& c, V2 p, const Str& col) const {
        for (auto& r : rows) {
            TextOpt o; o.size = r.em; o.cx = p.x; o.cy = p.y + r.y; if (!pair_row(r)) { c.letter(text_path(r.text, r.font, o), col); continue; }
            const double a = box(r.text, r.font).width() * r.em, e = kin_em(r), b = box(kin, kin_face()).width() * e, gap = 1.1 * e, sg = la ? -1 : 1; o.cx = p.x + sg * (b + gap) / 2; c.letter(text_path(r.text, r.font, o), col); o.size = e; o.cx = p.x - sg * (a + gap) / 2; c.letter(text_path(kin, kin_face(), o), col); c.circle(p.x + sg * (b - a) / 2, o.cy, .13 * e, col);   // two small texts in one row with a dot between them
        }
    }
    double small(Rec& c, const Str& tx, double x, double y, double h, const Str& col, double mw, double* extra = nullptr, int max_lines = 2) const {   // small line of the wall piece, set by letter height; extra: room a second line takes
        if (tx.empty()) return 0; bool ar = has_arabic(tx); Str fn = small_face(tx); auto L = fit_lines(tx, fn, ar ? h / .62 : h / .70, mw, max_lines); double st = 1.55, add = (double(L.size()) - 1) * L[0].em * st; if (extra) *extra += add; return lines(c, L, fn, x, y + add / 2, col, st);
    }
    Str small_face(const Str& tx) const { return face(tx, has_arabic(tx) ? "Amiri-Bold.ttf" : F.small == "Amiri-Bold.ttf" ? "Fondamento-Regular.ttf" : F.small); }
    double legend(Rec& c, double x, double y, const Str& col, double h, const Str& body, const LeafLook& k, double mw, int max_lines = 2) const {
        if (w.late_line.empty() || !any_late()) return 0; double e = 0, tw = small(c, w.late_line, x, y, h, col, mw, &e, max_lines); LeafLook q = k; q.seed = 3; for (int sg : {-1, 1}) hleaf(c, x + sg * (tw / 2 + 13), y + e / 2, sg > 0 ? 0 : M_PI, 16, 7.2, body, q); return e;
    }
    /// An own poem arrives as «first half * second half (poet)».
    struct Poem { Str a, b, poet; };
    static std::optional<Poem> poem(const Str& t) {
        const size_t i = t.find(" * "); if (is_verse(t) || i == Str::npos) return {}; Poem p{t.substr(0, i), t.substr(i + 3), ""}; const size_t q = p.b.rfind(" ("); if (!p.b.empty() && p.b.back() == ')' && q != Str::npos && q > 0) p.poet = p.b.substr(q + 2, p.b.size() - q - 3), p.b.resize(q); return p;
    }
    /// The lines at the foot: prayer, verse or poem, then the count and the legend, one under the other. The usual three lines stand at their places; a longer text begins higher and the rows move together, so that nothing touches the tree or the frame.
    struct Foot { double y, top, bottom, em, mw; Str col, small; Str leaf; LeafLook look; };   // y: middle of the first line; top, bottom: limits of the ink; em: letters of the prayer
    void foot(Rec& c, const Foot& f, const std::function<void(double y, double width)>& beside = nullptr) const {
        struct Row { double em, h, gap, least; int kind; std::function<double(double)> draw; }; std::vector<Row> R; const double SMALL = 3.15;   // body of the small lines, mm
        auto text = [&](const Line& l, const Str& fn, const Str& col) { return [this, &c, l, fn, col](double y) { return lines(c, {l}, fn, 350, y, col); }; };
        if (w.on("dua") && !w.dua.empty()) {
            if (auto p = poem(w.dua)) {   // both halves in one size: side by side while they stay large, else one below the other; the poet on a line of his own
                const Str fn = phrase_face(p->a + p->b); const double wa = 1 / em_for_width(p->a, fn, 1), wb = 1 / em_for_width(p->b, fn, 1); double e = std::min(f.em, f.mw / (wa + wb + 2.4));
                if (e >= f.em * .74) R.push_back({e, e, 0, 0, 0, [=, this, &c, &f](double y) { const double sg = has_arabic(p->a) ? 1 : -1, W_ = (wa + wb + 2.4) * e; lines(c, {{p->a, e, 0, 0}}, fn, 350 + sg * (W_ - wa * e) / 2, y, f.col); lines(c, {{p->b, e, 0, 0}}, fn, 350 - sg * (W_ - wb * e) / 2, y, f.col); const V2 m{350 + sg * (W_ / 2 - (wa + 1.2) * e), y}; c.fill(poly({{m.x - .26 * e, m.y}, {m.x, m.y - .26 * e}, {m.x + .26 * e, m.y}, {m.x, m.y + .26 * e}}), f.col); return W_; }});
                else { e = std::min(f.em * .78, f.mw / std::max(wa, wb)); for (const Str& t : {p->a, p->b}) R.push_back({e, e, e * .42, e * .20, 0, text({t, e, std::max(wa, wb) * e, 0}, fn, f.col)}); }
                if (!p->poet.empty()) { const Str pf = phrase_face(p->poet); const double pe = std::min(std::max(e * .60, SMALL / (has_arabic(p->poet) ? .42 : .50)), f.mw / em_width(p->poet, pf)); R.push_back({pe, pe, 3.2, 1.2, 1, text({p->poet, pe, 0, 0}, pf, f.col)}); }
            } else {
                const bool q = is_verse(w.dua); const double mw = q ? std::max(510., f.mw) : f.mw, st = q ? 1.95 : 1.5; const Str fn = q ? face(w.dua, "AmiriQuran-Regular.ttf") : phrase_face(w.dua); auto L = fit_lines(w.dua, fn, f.em, mw, 1); if (L[0].em < f.em * .80) L = fit_lines(w.dua, fn, f.em * .76, mw, 2, .97);
                for (auto& l : L) R.push_back({l.em, l.em * (q ? 1.35 : 1), l.em * (st - (q ? 1.35 : 1)), l.em * (st - (q ? 1.35 : 1)) * .5, 0, text(l, fn, f.col)});
            }
        }
        const size_t phrase = R.size(); auto add = [&](const Str& t, double mw, double gap, int kind) { const Str fn = small_face(t); auto L = fit_lines(t, fn, SMALL / (has_arabic(t) ? .42 : .50), mw, 2, .94); for (size_t i = 0; i < L.size(); i++) R.push_back({L[i].em, L[i].em, i ? L[i].em * .35 : gap, i ? L[i].em * .15 : gap * .35, kind, text(L[i], fn, f.small)}); return L.size(); };
        if (w.on("count") && !w.count.empty()) add(w.count, f.mw, 6.4, 2);
        if (w.on("late") && !w.late_line.empty() && any_late()) { const size_t n = add(w.late_line, f.mw - 50, 6.0, 3); auto& r = R[R.size() - n]; auto d = r.draw; r.draw = [&, d](double y) { const double tw = d(y); LeafLook k = f.look; k.seed = 3; for (int sg : {-1, 1}) hleaf(c, 350 + sg * (tw / 2 + 14), y, sg > 0 ? 0 : M_PI, 17.5, 7.8, f.leaf, k); return tw; }; }
        if (R.empty()) return; double all = 0, low = 0; for (size_t i = 0; i < R.size(); i++) all += R[i].h + (i ? R[i].gap : 0), low += R[i].h + (i ? R[i].least : 0); double y = f.y - (phrase ? R[0].h / 2 : -8) + (is_verse(w.dua) ? 2.2 : 0), u = 1;   // without a prayer the small lines keep near their place
        if (y + all > f.bottom) { y = std::max(f.top, f.bottom - all); if (y + all > f.bottom) u = clip((f.bottom - y - low) / std::max(1e-6, all - low), 0, 1); } double first = 0, last = 0, wide = 0;
        for (size_t i = 0; i < R.size(); i++) { if (i) y += R[i].least + (R[i].gap - R[i].least) * u; const double m = y + R[i].h / 2, tw = R[i].draw(m); if (i < phrase && R[i].kind == 0) { if (!i) first = m; last = m; wide = std::max(wide, tw); } y += R[i].h; } if (phrase && beside) beside((first + last) / 2, wide);
    }
    static double em_width(const Str& t, const Str& fn) { return 1 / em_for_width(t, fn, 1); }
    // ---- people
    void leaves(Rec& c, const LeafLook& late_look, const Str& late_body, const LeafLook& look, const std::function<Str(int, PyRandom&)>& body, const std::function<void(LeafLook&, int)>& more = nullptr) const {
        auto B = A; std::stable_sort(B.begin(), B.end(), [](auto* a, auto* b) { return a->y < b->y; }); const bool on = w.on("late");
        for (auto* p : B) { if (p == f.root() || !p->leaf()) continue; PyRandom r(int64_t(p->id)); int i = fam.at(p); bool l = p->late && on; LeafLook k = l ? late_look : look; k.seed = p->id; Str b = l ? late_body : body(i, r); if (!l && more) more(k, i); hleaf(c, p->x, p->y, p->ang, p->L, p->W, b, k, p->name, face(p->name, F.name), p->em, p->note); }
    }
    void plates(Rec& c, const Str& late_body, const Str& late_ink, const Str& son, const Str& other, const Str& ink, const Str& line) const {
        for (auto* p : A) { if (p == f.root() || !p->med()) continue; bool g2 = p->gen == 2; Str fn = face(p->name, F.name); if (p->late && w.on("late")) latecart(c, *p, fn, late_body, late_ink, g2 ? son : Str(), line); else hcart(c, *p, fn, g2 ? son : other, .15, ink, line); }
    }
    /// Outline of the foliage: the crown, and where a name stands at its edge or beyond it a hem of leaves round that name, on every side alike. It never reaches the frame.
    Pts green() const {
        if (A.size() > 100) return t.can.P; constexpr double HEM = 17; std::vector<Region> v{Region::from(t.can.P)}; const double low = plate.y - plate_h - 24;
        for (auto* p : A) { if (p == f.root()) continue; const V2 h = polar(p->ang, p->L / 2); bool out = false; for (V2 q : p->leaf() ? Pts{p->pos() - h, p->pos(), p->pos() + h} : Pts{p->pos() - V2{p->w, 0}, p->pos(), p->pos() + V2{p->w, 0}, p->pos() - V2{0, p->r}, p->pos() + V2{0, p->r}}) out |= t.can.d(q.x, q.y) > -HEM * .5; if (out) v.push_back(p->leaf() ? Region::line({p->pos() - h * .8, p->pos() + h * .8}, p->W / 2 + HEM * .8) : Region::ellipse(p->pos(), p->w + HEM, p->r + HEM)); }
        if (v.size() == 1) return t.can.P; const Region room = layl ? (Region::from(field(17)) & Region::rect(0, 0, W, low)).moved(0, -up) : mahtut ? (Region::circle({350, 446}, 279, 48) + Region::from(t.can.P)) & Region::rect(0, 0, W, low) : Region::rect(najd ? 58 : 36, najd ? 172 : 40, W - (najd ? 58 : 36), low);
        const Region g = ((Region::unite(v).buffer(12).buffer(-12)) & room).largest(); return g.empty() ? t.can.P : g.simplified(.4).r[0];
    }
    void twigs(Rec& c, const Str& a, const Str& b, const Str& stem, const std::function<Str(const Str&)>& line) const {
        if (!w.on("twigs")) return; std::vector<Limb> br = t.br; br.insert(br.end(), spare.begin(), spare.end()); foliage(c, A, br, green(), a, b, stem, [&](double x, double y, double g, double L, double Wd, const Str& col) { LeafLook k; k.strokes = false; k.veins = 0; k.seed = int64_t(x * 13 + y * 7); k.line = line(col); hleaf(c, x, y, g, L, Wd, col, k); });
    }
    void wood(Rec& c, const std::vector<Wood>& rt, WoodLook k, double root_bright) const {
        std::vector<Wood> b; if (w.on("twigs")) for (auto& q : spare) b.push_back(wood_of(q)); for (auto& q : t.br) b.push_back(wood_of(q)); hwood(c, b, k); if (rt.empty()) return; k.seed = 5; k.bright = root_bright; k.gold.clear(); hwood(c, rt, k);
    }
    static Path toranj_in(double x, double y, double W_, double H_, double d) { return scale_about(toranj(W_, H_), x, y, 1 - d / W_, 1 - d / H_); }
    // ---- المذهّبة: gilded manuscript
    static constexpr const char* LINE = "#2a1608";
    void panel(Rec& c, double x, double y, double pw, double ph, const Str& ground, bool scroll) const {
        auto Q = [&](double d) { return toranj_in(x, y, pw, ph, d); }; c.setdir(0, .45); c.fill(Q(-.45), LINE); c.fill(Q(0), "#c79a45"); c.fill(Q(2.3), LINE); c.setdir(0, .7); c.fill(Q(2.6), ground);
        if (scroll) { c.save(); c.clip(Q(3.4)); Orn o(c, 4, .12, "#0b241d"); o.motif = "#1c4c3d"; c.translate(x - pw * .93, y); rinceau(o, pw * 1.86, ph * 1.72, 6, {}, "#25594a"); c.restore(); }
        c.stroke(Q(4.6), "#e9cb84", .35);
    }
    void border(Rec& c, double x, double y, double bw, double bh, double tk, const Str& ground, Orn& o, const std::vector<Cols>& bloom, const Str& accent) const {   // four scrolls growing from the middle of each side; one palmette sits on each seam
        ring(c, x, y, bw, bh, tk, ground); const double T = tk * .80, Lx = bw - 2 * tk, Ly = bh - 2 * tk; { PB q; q.setFillType(SkPathFillType::kEvenOdd); q.addPath(ring_shape(x + .7, y + .7, bw - 1.4, bh - 1.4, tk - 1.4)); c.save(); c.clip(q.detach()); }
        struct Side { double x, y, a, L; }; for (auto [px, py, a, L] : {Side{x + tk, y + tk / 2, 0, Lx}, Side{x + bw - tk / 2, y + tk, 90, Ly}, Side{x + bw - tk, y + bh - tk / 2, 180, Lx}, Side{x + tk / 2, y + bh - tk, 270, Ly}}) {
            int n = std::max(1, int(pyround(L / (tk * .86) / 2))); for (int m : {0, 1}) { c.save(); c.translate(px, py); c.rotate(a); if (m) { c.translate(L, 0); c.scale(-1, 1); } rinceau(o, L / 2, T, n, bloom, accent); c.restore(); }
            c.save(); c.translate(px, py); c.rotate(a); c.translate(L / 2, 0); c.fill(Path::Oval(SkRect::MakeLTRB(-7.4f, SkScalar(-tk * .43), 7.4f, SkScalar(tk * .43))), ground); o.palmette(0, tk * .30, -M_PI / 2, tk * .62, bloom[0]); for (int sg : {-1, 1}) o.leaf(sg * 1.5, tk * .30, -M_PI / 2 + sg * 1.15, tk * .34, tk * .17, sg, accent); c.restore();
        }
        c.restore(); for (V2 p : {V2{x + tk / 2, y + tk / 2}, V2{x + bw - tk / 2, y + tk / 2}, V2{x + bw - tk / 2, y + bh - tk / 2}, V2{x + tk / 2, y + bh - tk / 2}}) { c.save(); c.translate(p.x, p.y); corner_star(o, tk * .86); c.restore(); }
    }
    void draw_mahtut(Rec& c) const {
        const Str G = "#c79a45"; if (w.on("frame")) {
            Orn o(c, 1, .14, LINE); double m = 13; auto R = [&](double tk, const Str& col) { ring(c, m, m, W - 2 * m, H - 2 * m, tk, col); }; auto GR = [&](double tk) { hrule(c, m, m, W - 2 * m, H - 2 * m, tk); };
            GR(2.0); m += 2.2; R(1.1, "#8a2f20"); m += 1.1; GR(.6); m += .8; c.setdir(0, .2); border(c, m, m, W - 2 * m, H - 2 * m, 29, "#133a30", o, {{"", "#f1e6cc", "", "#b04a30"}, {"#f1e6cc", "", "#b04a30", ""}}, "#86ad91"); m += 29; GR(.6); m += 4.2; GR(1.3); m += 1.6; R(.35, "#8a2f20");
        }
        c.rnd.seed(21); if (w.on("halo")) { c.circle_line(350, 446, 284, LINE, 1.75); c.circle_line(350, 446, 284, G, 1.25); c.circle_line(350, 446, 287.6, G, .35); }
        manuscript_tree(c, buttress(s.base, 30, .7, 185, 24)); c.rnd.seed(24); panel(c, plate.x, plate.y, plate_w, plate_h, "#7f2a1d", false); founder(c, plate, "#f8edcf"); c.rnd.seed(22);
        if (w.on("title") && !w.title.empty()) { bool ar = has_arabic(w.title); Path q = brush_title(w.title, 350, ar ? 110.5 : 112, {55, 272, 68}, 1, 46.84); if (w.on("panel")) { panel(c, 350, 111, 172, 42, "#123629", true); c.stroke(q, "#0b1f18", 1.1, 1, InColor | InFoil); c.letter(q, "", true); } else c.letter(q, "#143a2f"); }
        c.rnd.seed(23); foot(c, {899, 862, 943, 15.8808, 440, "#2a1608", "#5c3d20", G, gold_leaf()}, [&](double y, double tw) { for (int sg : {-1, 1}) { Orn o(c, 9, .12, LINE); c.save(); c.translate(350 + sg * (tw / 2 + 18), y); c.scale(sg, 1); o.leaf(0, 0, 0, 15, 8); o.leaf(1, 0, .7, 11, 6, -1); o.leaf(1, 0, -.7, 11, 6); c.circle(0, 0, 1.4, "#8a2f20"); c.restore(); } });
    }
    static LeafLook gold_leaf() { LeafLook k; k.ink = "#2b1608"; k.dark = "#8f6222"; k.light = "#efd28c"; k.line = "#5a3a12"; return k; }
    void manuscript_tree(Rec& c, std::vector<Wood> rt) const {   // mahtut and mural
        static const Cols G5{"#23563f", "#4a6530", "#1f5250", "#66692f", "#35624c"}; WoodLook k; k.cols = {"#1a0f08", "#3a2413", "#5f4024", "#8a653e", "#b58c5a", "#dcbf90"}; k.gold = "#f6dc9c"; c.save(); c.translate(0, up); c.save();
        if (!w.on("roots")) { rt.clear(); /* the trunk ends behind the plate */ c.clip(Path::Rect(SkRect::MakeLTRB(0, 0, SkScalar(W), SkScalar(mahtut ? s.base.y - 48 : plate.y)))); } wood(c, rt, k, .92); c.restore(); if (mahtut) c.rnd.seed(25);
        twigs(c, "#6f8a5c", "#93a06a", "#6a5836", [](const Str& q) { return mix(q, "#4a5230", .5); });
        leaves(c, gold_leaf(), "#c99a45", LeafLook{}, [&](int i, PyRandom& r) { double a = r.random() * .25, b = r.random() * .15; return mix(mix(G5[size_t(i % 5)], G5[size_t((i + 1) % 5)], a), "#0c2018", b); });
        plates(c, "#c99a45", "#2b1608", "#8c2f20", "#15392f", "#f8edcf", LINE); c.restore();
    }
    // ---- جدارية: wall piece, 1 unit = 2.857 mm
    void draw_mural(Rec& c) const {
        double m = 15; c.setdir(0, .2); hrule(c, m, m, W - 2 * m, H - 2 * m, 2.2); ring(c, m + 4.4, m + 4.4, W - 2 * m - 8.8, H - 2 * m - 8.8, .6, "#8a2f20"); hrule(c, m + 7, m + 7, W - 2 * m - 14, H - 2 * m - 14, .6);
        std::vector<Wood> rt; for (auto& b : buttress(s.base, 34, .8, 170, 5)) if (bounds(b.C).y1 < 664) rt.push_back(b); manuscript_tree(c, rt); c.save(); c.translate(0, up); auto Q = [&](double d) { return toranj_in(plate.x, plate.y, plate_w, plate_h, d); };
        c.setdir(0, .45); c.fill(Q(-.45), LINE); c.fill(Q(0), "#c79a45"); c.fill(Q(2.5), LINE); c.setdir(0, .7); c.fill(Q(2.9), "#7f2a1d"); c.stroke(Q(4.6), "#e9cb84", .35); founder(c, plate, "#f8edcf"); c.restore();
        if (w.on("title") && !w.title.empty()) { bool ar = has_arabic(w.title); Path q = brush_title(w.title, 908, ar ? 82 : 84, {56, 224, 69}, 1.1, 39.5715); double r = tight(q).right(); c.letter(r > 1006.5 ? moved(q, 1006.5 - r, 0) : q, "#12372a"); }
        Scene probe; Rec dry(probe); double low = mural_texts(dry, 0); mural_texts(c, std::max(0.0, std::min(18.0, low)));   // a longer block grows upwards, away from the crown
    }
    double mural_texts(Rec& c, double rise) const {   // prayer, count and legend in the free corner at the left; returns how much lower than the sample the block ends
        double e = -30 - rise; if (w.on("dua") && !w.dua.empty()) {
            const bool q = is_verse(w.dua); Str fn = q ? face(w.dua, "AmiriQuran-Regular.ttf") : phrase_face(w.dua); const auto own = poem(w.dua); const Str dua = own ? own->a + " * " + own->b : w.dua; auto L = fit_lines(dua, fn, 13.658, 136, 2, .94); if (L.size() == 2 && L[0].em < 10.5) L = fit_lines(dua, fn, 11.5, q ? 190 : 150, 3, .97);
            const bool three = L.size() == 3; const double wide = three ? q ? 190 : 150 : 136, step = three ? q ? 17 : 15 : 18; double y = 62 - rise; for (auto& l : L) { TextOpt o; o.size = std::min(L.size() == 2 ? 13.658 : l.em, em_for_width(l.text, fn, wide)); o.cx = 140; o.cy = y; c.letter(text_path(l.text, fn, o), LINE); y += step; } e = L.size() == 1 ? -14 - rise : y - step - 80; if (own && !own->poet.empty()) { small(c, own->poet, 140, y - step * .25, 3.6, LINE, 136, nullptr, 1); e += step * .75; }
        }
        if (w.on("count")) small(c, w.count, 140, 97 + e, 3.0, "#5c3d20", 170, &e); else e -= 13; if (w.on("late")) e += legend(c, 140, 110 + e, "#6b471a", 2.9, "#c99a45", gold_leaf(), 112); return e + rise;
    }
    // ---- الزمرّد: one pointed arch that springs out of the frame, the family name at the foot
    static constexpr double X0 = 31, X1 = 669, YS = 398, YA = 68, YB = 969;
    static Pts sidecurve() { Pts o; double h = YS - YA, q = 350 - X0; V2 P0{X0, YS}, P1{X0, YS - h * .50}, P2{X0 + q * .40, YA + h * .24}, P3{350, YA}; for (double t : linspace(0, 1, 80)) { double u = 1 - t; o.push_back(P0 * (u * u * u) + P1 * (3 * u * u * t) + P2 * (3 * u * t * t) + P3 * (t * t * t)); } return o; }
    static Path field(double d = 0) {   // the arch-shaped field, d mm inside the frame
        Pts L = sidecurve(), T = gradient(L), o{{X0 + d, YB - d}}, l; for (size_t i = 0; i < L.size(); i++) { V2 u = T[i] / T[i].len(), p = L[i] + V2{-u.y, u.x} * d; if (d == 0 || p.x <= 350) l.push_back(p); } o.insert(o.end(), l.begin(), l.end()); o.push_back({350, l.back().y - (350 - l.back().x) * .42}); for (size_t i = l.size(); i-- > 0;) o.push_back({700 - l[i].x, l[i].y}); o.push_back({X1 - d, YB - d}); return poly(o);
    }
    void draw_layl(Rec& c) const {
        const Str G = "#c79a45", IV = "#efe3c6"; const Cols &B1 = *new_bloom(0), &B2 = *new_bloom(1); double m = 18; c.setdir(0, .2); hrule(c, m, m, W - 2 * m, H - 2 * m, 1.8, "#07110d"); hrule(c, m + 4.4, m + 4.4, W - 2 * m - 8.8, H - 2 * m - 8.8, .45, "#07110d");
        if (w.on("arch")) {
            Path A0 = field(); auto sp_ = op(Path::Rect(SkRect::MakeLTRB(X0, X0, X1, YS)), A0, kDifference_SkPathOp); c.setdir(0, .35); if (sp_) { c.fill(*sp_, "#133a2d"); c.stroke(*sp_, G, .5); }
            if (w.on("vine")) {
                Pts P{{X0, X0}, {322, X0}}, L = sidecurve(); for (size_t i = L.size(); i-- > 0;) if (L[i].x < 322) P.push_back(L[i]); Region area = Region::from(P); auto C = pack_circles(area, 41, 6, 24, {80, 80}, 3.4);
                for (int sg : {-1, 1}) { c.save(); c.translate(350, 0); c.scale(sg, 1); c.translate(-350, 0); Orn o(c, 3, .16, "#0b2119"); vine(o, area, C, 3.4, {B1, B2}, "#6fa088"); c.restore(); }
                Orn o(c, 8, .16, "#0b2119"); o.palmette(350, 60.5, -M_PI / 2, 25, B1); for (int q : {-1, 1}) o.leaf(350 + q * 3, 59, -M_PI / 2 + q * 1.25, 17, 8, q, "#6fa088");
            }
            for (auto [k, col] : {std::pair<double, Str>{3.6, "#07110d"}, {2.7, G}, {1.25, "#07110d"}, {.62, G}}) c.stroke(A0, col, k); c.stroke(field(8), G, .34);
        }
        c.save(); c.translate(0, up); emerald_tree(c, IV); c.restore();
        double half = -19; if (w.on("title") && !w.title.empty()) { Path q = brush_title(w.title, 350, has_arabic(w.title) ? 871 : 872, {60, 330, 74}, 1.1, 42.8018); c.letter(q, "", true); half = std::max(.5 * tight(q).width(), 60.0); }
        if (w.on("rules")) for (int sg : {-1, 1}) { double hx = 350 + sg * (half + 25.6), ex = 350 + sg * 282; c.stroke(poly({{hx, 871}, {ex, 871}}, false), G, .5); Orn o(c, 9, .12, "#07110d"); c.save(); c.translate(hx, 871); c.scale(sg, 1); o.leaf(0, 0, 0, 17, 9); o.leaf(1, 0, .7, 12, 7, -1); o.leaf(1, 0, -.7, 12, 7); c.restore(); c.circle(ex, 871, 1.5, G); }
        LeafLook k; k.line = "#d2ac5f"; k.light = "#fffaf0"; k.dark = "#c2aa78"; foot(c, {922.5, 911, 958.5, 13.788, 470, "#f3dfa6", "#dcc68f", IV, k});
    }
    static const Cols* new_bloom(int i) { static const Cols B[2] = {{"", "#f3e6c6", "", "#9c3a27"}, {"#f3e6c6", "", "#9c3a27", ""}}; return &B[i]; }
    void emerald_tree(Rec& c, const Str& IV) const {
        WoodLook k; k.cols = {"#0a1511", "#3b2a12", "#6a4a1d", "#97702f", "#c59a4c", "#ecd08f"}; k.gold = "#f6dc9c"; k.outline = "#050c09"; c.save(); std::vector<Wood> rt; if (w.on("roots")) rt = buttress(s.base, 28, .62, 185, 10); else c.clip(Path::Rect(SkRect::MakeLTRB(0, 0, SkScalar(W), SkScalar(s.base.y - 48)))); wood(c, rt, k, .95); c.restore();
        twigs(c, "#2f6b52", "#3f7d5f", "#8a6a30", [](const Str&) { return Str("#0a1c15"); }); static const Cols PAL{"#25694f", "#2f7050", "#1f6257", "#376c45", "#226a5c"};
        LeafLook a, b; a.ink = "#2b1a08"; a.dark = "#c2aa78"; a.light = "#fffaf0"; a.line = "#d2ac5f"; b.ink = "#fbeec6"; b.line = "#d2ac5f"; b.light = "#8cc0a0"; leaves(c, a, IV, b, [&](int i, PyRandom& r) { return mix(PAL[size_t(i % 5)], "#0d2a20", r.random() * .16); });
        plates(c, IV, "#2b1a08", "#7a2a1c", "#0f3a2c", "#fbeecb", "#07110d"); auto Q = [&](double d) { return toranj_in(plate.x, plate.y, plate_w, plate_h, d); }; c.fill(Q(-.6), "#050c09"); c.fill(Q(0), "#c79a45"); c.fill(Q(2.2), "#07110d"); c.setdir(0, .5); c.fill(Q(2.7), "#7a2a1c"); c.stroke(Q(4.0), "#e9cb84", .3); founder(c, plate, "#fbeecb");
    }
    // ---- باب نجد: carved gypsum tree on a mud-plaster wall, painted-door frieze below, crenellated band above
    void draw_najd(Rec& c) const {
        const Str INK = "#2a180d", GY = "#efe5d0"; c.setdir(0, .3); if (w.on("parapet")) najd_parapet(c, W);
        const double cy = 120; if (w.on("title") && !w.title.empty()) { c.seth(1); Path q = slab_title(w.title, 350, cy, {61.12, 372, 80, 1.2}, 52.897); c.fill(q, GY); if (w.on("bands")) najd_bands(c, cy, tight(q).width() / 2 + 20); c.seth(0); }
        if (w.on("jambs")) najd_jambs(c, 64, 898); if (w.on("frieze")) najd_frieze(c, W, 898, 970); if (w.on("ground")) najd_ground(c, 828 + up); c.save(); c.translate(0, up); plaster_tree(c); c.restore();
        LeafLook k; k.light = "#ffffff"; k.line = "#6b4a2a"; k.dark = "#cdb48c"; foot(c, {846, 827, 893, 16.127, 470, INK, "#4a2c17", "#f7f0e0", k});
    }
    void plaster_tree(Rec& c) const {
        std::vector<Wood> rt; for (auto& b : buttress(s.base, 26, .5, 60, 2, 11)) if (b.w8 == 12) { rt.push_back(b); for (auto& p : rt.back().C) p.y = std::min(p.y, s.base.y + 1.5); }
        c.seth(.75); WoodLook k; k.cols = {"#20130b", "#4b2f1a", "#74502f", "#9a7348", "#c09a68", "#e2c696"}; wood(c, rt, k, .95); c.seth(0); if (w.on("twigs")) c.seth(.8); twigs(c, "#7c8a55", "#8f9a62", "#6b4a2c", [](const Str&) { return Str("#4d5a34"); });
        static const Cols PAL{"#4f6b3c", "#5c6f38", "#456743", "#677238", "#51704a"}; c.seth(1); LeafLook a, b; a.ink = "#2a180d"; a.dark = "#cdb48c"; a.light = "#ffffff"; a.line = "#6b4a2a"; b.ink = "#fbf3dc"; b.light = "#a9b87c"; b.line = "#22301a";
        leaves(c, a, "#f7f0e0", b, [&](int i, PyRandom& r) { return mix(PAL[size_t(i % 5)], "#2c3f22", r.random() * .20); }, [&](LeafLook& q, int i) { q.dark = mix(PAL[size_t(i % 5)], "#1c2a14", .45); });
        for (auto* p : A) if (p != f.root() && p->med()) najd_board(c, *p, face(p->name, F.name), p->late && w.on("late")); c.seth(0); najd_founder_board(c, plate.x, plate.y, plate_w, plate_h); founder(c, plate, "#f8eed6");
    }
};
}  // namespace
std::unique_ptr<Artwork> make_tree(Family&& f, const Wishes& w) { return std::make_unique<TreeArt>(std::move(f), w); }
}  // namespace ar
