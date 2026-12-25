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
        plate = layl ? V2{350, 728} : najd ? V2{350, 760} : mural ? V2{525, 583} : V2{350, 756}; plate_h = najd ? 20 : mural ? 22.5 : 20.5; double base = najd ? 64 : mural ? 62 : 54, tw = founder_line().second; plate_w = std::max(base, tw / 2 + (najd ? 26 : 15));   // a long name gets a wider plate
    }
    // ---- interface
    void solve(const Progress& p) override { t = place_tree(f, s, F, w.seed, p); placed = true; more_boughs(); std::lock_guard<std::mutex> g(mx); scene.reset(); }
    nlohmann::json layout_json() const override { if (!placed) throw std::runtime_error("the family has not been placed yet"); auto j = t.to_json(f); j["art"] = s.art; return j; }
    void load_layout(const nlohmann::json& j) override { if (j.contains("art") && j["art"] != s.art) throw std::runtime_error("layout belongs to another artwork"); t = TreePlan::from_json(f, j, s); placed = true; more_boughs(); std::lock_guard<std::mutex> g(mx); scene.reset(); }
    std::map<std::string, int> faults() const override { if (f.size() == 1) return {{"misread", 0}, {"cross", 0}, {"under", 0}, {"overlap", 0}, {"touched", 0}}; return tree_faults(const_cast<Family&>(f), t, F); }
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
    std::pair<double, double> founder_line() const {   // letter size and ink width of the founder's name
        if (w.founder.empty()) return {0, 0}; const Str fn = founder_face(); double em = (has_latin(w.founder) && !has_arabic(w.founder) ? 13.485 : 19.112) * (najd ? 76. / 78 : mural ? 95.04 / 78 : 1), k = em / em_for_width(w.founder, fn, 1), mw = najd ? 132 : mural ? 164 : 140; return k > mw ? std::pair{em * mw / k, mw} : std::pair{em, k};
    }
    void founder(Rec& c, V2 p, const Str& col, double dy = -4.4) const {
        double k = mural ? 1.08 : 1; auto [em, tw] = founder_line(); bool note = !w.founder_note.empty(); if (em > 0) { TextOpt o; o.size = em; o.cx = p.x; o.cy = p.y + (note ? dy * k : 0); c.letter(text_path(w.founder, founder_face(), o), col); }
        if (note) { Str fn = face(w.founder_note, has_arabic(w.founder_note) ? "Amiri-Bold.ttf" : F.title); double e = std::min(has_arabic(w.founder_note) ? 9.0456 * k : 6.4 * k, em_for_width(w.founder_note, fn, plate_w * 1.35)); TextOpt o; o.size = e; o.cx = p.x; o.cy = p.y + 9.6 * k; c.letter(text_path(w.founder_note, fn, o), col); }
    }
    double small(Rec& c, const Str& tx, double x, double y, double h, const Str& col, double mw, double* extra = nullptr, int max_lines = 2) const {   // small line set by letter height, so every foot line has the same voice; extra: room a second line takes
        if (tx.empty()) return 0; bool ar = has_arabic(tx); Str fn = face(tx, ar ? "Amiri-Bold.ttf" : F.small == "Amiri-Bold.ttf" ? "Fondamento-Regular.ttf" : F.small); auto L = fit_lines(tx, fn, ar ? h / .62 : h / .70, mw, max_lines); double st = 1.55, add = (double(L.size()) - 1) * L[0].em * st; if (extra) *extra += add; return lines(c, L, fn, x, y + add / 2, col, st);
    }
    double legend(Rec& c, double x, double y, const Str& col, double h, const Str& body, const LeafLook& k, double mw, int max_lines = 2) const {
        if (w.late_line.empty() || !any_late()) return 0; double e = 0, tw = small(c, w.late_line, x, y, h, col, mw, &e, max_lines); LeafLook q = k; q.seed = 3; for (int sg : {-1, 1}) hleaf(c, x + sg * (tw / 2 + 13), y + e / 2, sg > 0 ? 0 : M_PI, 16, 7.2, body, q); return e;
    }
    /// The prayer: one line while the letters stay large, else two; returns its width. lift: how far two lines may reach up; extra: what they take below.
    double dua(Rec& c, double x, double y, double em, double mw, const Str& col, double& extra, double lift = 5) const {
        if (w.dua.empty()) return 0; const bool q = is_verse(w.dua); const double st = q ? 1.95 : 1.5; if (q) mw = 510, lift += 5; Str fn = q ? face(w.dua, "AmiriQuran-Regular.ttf") : phrase_face(w.dua); auto L = fit_lines(w.dua, fn, em, mw, 1); if (L[0].em < em * .80) L = fit_lines(w.dua, fn, em * .76, mw, 2, .97); double add = (double(L.size()) - 1) * L[0].em * st; if (L.size() > 1) { extra += add - lift; y += add / 2 - lift; } else if (q) extra += 3; return lines(c, L, fn, x, y, col, st);
    }
    // ---- people
    void leaves(Rec& c, const LeafLook& late_look, const Str& late_body, const LeafLook& look, const std::function<Str(int, PyRandom&)>& body, const std::function<void(LeafLook&, int)>& more = nullptr) const {
        auto B = A; std::stable_sort(B.begin(), B.end(), [](auto* a, auto* b) { return a->y < b->y; }); const bool on = w.on("late");
        for (auto* p : B) { if (p == f.root() || !p->leaf()) continue; PyRandom r(int64_t(p->id)); int i = fam.at(p); bool l = p->late && on; LeafLook k = l ? late_look : look; k.seed = p->id; Str b = l ? late_body : body(i, r); if (!l && more) more(k, i); hleaf(c, p->x, p->y, p->ang, p->L, p->W, b, k, p->name, face(p->name, F.name), p->em); }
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
        c.rnd.seed(23); double y = 899, e = 0; const double mw = 440;
        if (w.on("dua") && !w.dua.empty()) { double tw = dua(c, 350, y, 15.8808, mw, "#2a1608", e); for (int sg : {-1, 1}) { Orn o(c, 9, .12, LINE); c.save(); c.translate(350 + sg * (tw / 2 + 18), y); c.scale(sg, 1); o.leaf(0, 0, 0, 15, 8); o.leaf(1, 0, .7, 11, 6, -1); o.leaf(1, 0, -.7, 11, 6); c.circle(0, 0, 1.4, "#8a2f20"); c.restore(); } }
        if (w.on("count")) small(c, w.count, 350, y + 17 + e * .85, 3.2, "#5c3d20", mw, &e); if (w.on("late")) legend(c, 350, y + 31 + e * .6, "#6b471a", 3.1, G, gold_leaf(), mw, e > 0 ? 1 : 2);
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
            const bool q = is_verse(w.dua); Str fn = q ? face(w.dua, "AmiriQuran-Regular.ttf") : phrase_face(w.dua); auto L = fit_lines(w.dua, fn, 13.658, 136, 2, .94); if (L.size() == 2 && L[0].em < 10.5) L = fit_lines(w.dua, fn, 11.5, q ? 190 : 150, 3, .97);
            const bool three = L.size() == 3; const double wide = three ? q ? 190 : 150 : 136, step = three ? q ? 17 : 15 : 18; double y = 62 - rise; for (auto& l : L) { TextOpt o; o.size = std::min(L.size() == 2 ? 13.658 : l.em, em_for_width(l.text, fn, wide)); o.cx = 140; o.cy = y; c.letter(text_path(l.text, fn, o), LINE); y += step; } e = L.size() == 1 ? -14 - rise : y - step - 80;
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
        double e = 0; if (w.on("dua")) dua(c, 350, 925, 13.788, 470, "#f3dfa6", e, 8); LeafLook k; k.line = "#d2ac5f"; k.light = "#fffaf0"; k.dark = "#c2aa78"; e *= .5; if (w.on("count")) small(c, w.count, 350, 941.5 + e, 3.1, "#dcc68f", 500, nullptr, 1); if (w.on("late")) legend(c, 350, 955 + std::min(e, .8), "#dcc68f", 3.0, IV, k, 480, 1);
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
        double e = 0; const double mw = 470; if (w.on("dua")) dua(c, 350, 847, 16.127, mw, INK, e, 10); e *= .5; LeafLook k; k.light = "#ffffff"; k.line = "#6b4a2a"; k.dark = "#cdb48c"; if (w.on("count")) small(c, w.count, 350, 865 + e, 3.2, "#4a2c17", mw, &e); if (w.on("late")) legend(c, 350, 880 + std::min(e, 6.0), "#4a2c17", 3.1, "#f7f0e0", k, mw, 1);
    }
    void plaster_tree(Rec& c) const {
        std::vector<Wood> rt; for (auto& b : buttress(s.base, 26, .5, 60, 2, 11)) if (b.w8 == 12) { rt.push_back(b); for (auto& p : rt.back().C) p.y = std::min(p.y, s.base.y + 1.5); }
        c.seth(.75); WoodLook k; k.cols = {"#20130b", "#4b2f1a", "#74502f", "#9a7348", "#c09a68", "#e2c696"}; wood(c, rt, k, .95); c.seth(0); if (w.on("twigs")) c.seth(.8); twigs(c, "#7c8a55", "#8f9a62", "#6b4a2c", [](const Str&) { return Str("#4d5a34"); });
        static const Cols PAL{"#4f6b3c", "#5c6f38", "#456743", "#677238", "#51704a"}; c.seth(1); LeafLook a, b; a.ink = "#2a180d"; a.dark = "#cdb48c"; a.light = "#ffffff"; a.line = "#6b4a2a"; b.ink = "#fbf3dc"; b.light = "#a9b87c"; b.line = "#22301a";
        leaves(c, a, "#f7f0e0", b, [&](int i, PyRandom& r) { return mix(PAL[size_t(i % 5)], "#2c3f22", r.random() * .20); }, [&](LeafLook& q, int i) { q.dark = mix(PAL[size_t(i % 5)], "#1c2a14", .45); });
        for (auto* p : A) if (p != f.root() && p->med()) najd_board(c, *p, face(p->name, F.name), p->late && w.on("late")); c.seth(0); najd_founder_board(c, plate.x, plate.y, plate_w, plate_h); founder(c, plate, "#f8eed6", -4.6);
    }
};
}  // namespace
std::unique_ptr<Artwork> make_tree(Family&& f, const Wishes& w) { return std::make_unique<TreeArt>(std::move(f), w); }
}  // namespace ar
