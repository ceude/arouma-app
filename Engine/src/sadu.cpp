// The Sadu cloth as an artwork: plan, woven grid, texts, tassels. The pixels are made in sadu_cloth.cpp.
#include "sadu.h"
#include "kit.h"
#include "nlohmann/json.hpp"
#include <mutex>
namespace ar {
using json = nlohmann::json;
namespace sadu {
namespace {
constexpr uint32_t THREAD = 0xf3e9d2, GOLD = 0xefb845, INK = 0x4a1416;
size_t count_cp(const std::string& s) { size_t n = 0; for (char c : s) n += (c & 0xC0) != 0x80; return n; }
/// The space between a number and the word after it is opened a little (Arabic lines).
std::string airy(const std::string& t) { std::string o; for (size_t i = 0; i < t.size(); i++) { o += t[i]; if (t[i] == ' ' && i >= 2 && (uint8_t(t[i - 2]) == 0xD9 && uint8_t(t[i - 1]) >= 0xA0 && uint8_t(t[i - 1]) <= 0xA9) && i + 1 < t.size() && t[i + 1] != ' ') o += ' '; } return o; }
uint64_t sum_of(const Family& f) { uint64_t h = 1469598103934665603ull; auto add = [&](const std::string& s) { for (char c : s) h = (h ^ uint8_t(c)) * 1099511628211ull; h = (h ^ 255) * 1099511628211ull; }; for (auto& p : f.all) { add(p->name); if (!p->note.empty()) add("\x02" + p->note); add(std::to_string(p->parent ? p->parent->id : -1) + "/" + std::to_string(p->id)); } return h; }
}  // namespace
class Sadu final : public Artwork, public SaduView {
public:
    Sadu(Family&& f, const Wishes& w_) : fam(std::move(f)), w(w_), pl(fam, w) {
        for (auto& p : fam.all) if (!has_arabic(p->name)) cells(p->name, pl.turkish);   // letters that cannot be woven are reported at once
        if (!w.on("late")) for (auto& p : fam.all) p->late = false;
        head(); foot();
    }
    void solve(const Progress& p) override { q = pl.search(p); build(); }
    json layout_json() const override {
        if (!cloth) return json(); json ex = json::object(); for (auto& [id, t] : q.ex) { json e{{"ex", t.ex}, {"st", t.st}}; if (!t.ho.empty()) e["ho"] = t.ho; if (t.tower) e["tower"] = t.tower; if (t.w) e["w"] = t.w; ex[std::to_string(id)] = e; }
        return {{"art", "sadu"}, {"version", 2}, {"family", std::to_string(sum_of(fam))}, {"latin", w.latin()}, {"z", q.z}, {"hoist", q.hoist}, {"air", {q.air[0], q.air[1], q.air[2]}}, {"order", q.order}, {"right", q.right}, {"crown", q.crown}, {"west", q.west}, {"limbs", ex}};
    }
    void load_layout(const json& j) override {
        try {
            if (j.at("family").get<std::string>() != std::to_string(sum_of(fam)) || j.at("latin").get<bool>() != w.latin()) throw std::runtime_error("this layout belongs to another family"); if (j.at("version").get<int>() != 2) throw std::runtime_error("this layout is older than the drawing"); Plan n; n.z = j.at("z").get<double>(); n.hoist = j.at("hoist").get<bool>(); for (size_t i = 0; i < 3; i++) n.air[i] = j.at("air").at(i).get<double>(); n.order = j.at("order").get<std::vector<int>>(); n.right = j.at("right").get<int>(); n.crown = j.at("crown").get<bool>(); n.west = j.at("west").get<std::vector<int>>();
            if (n.order.size() != pl.base->kids.size() || !(n.z > .2 && n.z < 3)) throw std::runtime_error("this layout is damaged"); if (n.right < 0 || n.right + n.crown > int(n.order.size())) throw std::runtime_error("this layout is damaged"); for (int i : n.order) if (i < 0 || i >= int(n.order.size())) throw std::runtime_error("this layout is damaged");
            for (auto& [k, e] : j.at("limbs").items()) { Try t; t.ex = e.at("ex").get<std::vector<int>>(); t.st = e.at("st").get<std::vector<int>>(); if (e.contains("ho")) t.ho = e.at("ho").get<std::vector<int>>(); t.tower = e.value("tower", 0); t.w = e.value("w", 0); n.ex[std::stoi(k)] = t; }
            for (auto* s : pl.base->kids) for (auto* g : s->kids) { auto i = n.ex.find(g->id); size_t m = g->kids.size(); if (i == n.ex.end() || (m && (i->second.ex.size() != m || i->second.st.size() < 1 || (!i->second.ho.empty() && i->second.ho.size() != m)) && !(i->second.ex.size() == 1 && i->second.st.size() == 1))) throw std::runtime_error("this layout is damaged"); }
            if (!pl.rebuild(n)) throw std::runtime_error("this layout does not fit any more"); q = std::move(n);
        } catch (const json::exception&) { throw std::runtime_error("this layout is damaged"); }
        build();
    }
    Sheet sheet() override { Sheet s; s.W = W_; s.H = H_; return s; }
    bool own_finish() const override { return true; }
    void weave(double k, int x, int y, int cw, int ch, uint8_t* rgba, size_t stride) override { if (!cloth) throw std::runtime_error("the family is not placed yet"); cloth->paint(k, x, y, cw, ch, rgba, stride, 3); }
    std::vector<NameBox> names() const override { std::vector<NameBox> o; for (auto& z : grid.P) o.push_back({z.p->id, z.cx(), z.cy(), z.L * PW, z.H * PH, 0}); return o; }
    std::map<std::string, int> faults() const override { return check_grid(pl, pl.face(q), grid, fam); }
    const Grid& woven() const override { return grid; } const Plan& plan() const override { return q; } std::vector<std::string> notes() const override { std::vector<std::string> n; check_grid(pl, pl.face(q), grid, fam, &n); return n; }
private:
    Family fam; Wishes w; Planner pl; Plan q; Grid grid; Path HEAD; std::vector<std::pair<Path, bool>> FOOT; std::unique_ptr<Cloth> cloth;
    void head() {
        if (!w.on("title") || w.title.empty()) return; double cy = (pl.fr.t_top + pl.fr.t_h / 2.) * PH, h = pl.fr.t_h * PH; bool ar_ = has_arabic(w.title); Path p = ar_ ? kufic_title(w.title) : latin_strokes(w.title, pl.turkish, 1.25, 2.15, 1.5); auto b = tight(p); if (b.isEmpty()) return;
        const double ref = ar_ ? 21.93 : 102.5, base = ar_ ? 250 : 330, room = W_ - 2 * (pl.fr.sbw + 14) * PW, wd = std::min(room, base * std::pow(std::max(1., b.width() / ref), .62)); HEAD = fit_box(p, 350, cy, wd, h);   // long names get a wider board
    }
    void foot() {
        struct L { std::string t; double z; std::string quran; double step = 0; }; std::vector<L> l; const double room = W_ - 2 * (pl.fr.sbw + 16) * PW; auto words = [&](const std::string& t, double z) { return has_arabic(t) ? thread_text(airy(t), z, 350, 0) : latin_line(t, pl.turkish, 350, 0, z); }; auto wide = [&](const std::string& t) { return double(tight(words(t, 13)).width()); };
        if (w.on("dua") && is_verse(w.dua)) { const std::string Q = kit::face(w.dua, "AmiriQuran-Regular.ttf"); for (auto& v : kit::fit_lines(w.dua, Q, 11.4, W_ - 2 * (pl.fr.sbw + 22) * PW, 2, .97)) l.push_back({v.text, v.em, Q}); }
        else if (w.on("dua") && !w.dua.empty()) {
            if (wide(w.dua) <= room * 1.03) l.push_back({w.dua, 13.0, ""});
            else {                                                     // too long for one line: two halves of one size, a poem at its star, and the poet or the source below them, smaller
                std::string t = w.dua, by; if (size_t p = t.rfind(" ("); p != std::string::npos && p > 0 && t.back() == ')') by = t.substr(p + 1), t.resize(p); size_t at = t.find(" * "), skip = 3; std::vector<std::string> h;
                if (at == std::string::npos && wide(t) > room * 1.03) { skip = 1; double best = 0; for (size_t i = t.find(' '); i != std::string::npos; i = t.find(' ', i + 1)) { const double a = wide(t.substr(0, i)), b = wide(t.substr(i + 1)), c = std::max(a, b) + (a < b ? .1 * (b - a) : 0); if (at == std::string::npos || c < best) at = i, best = c; } }
                if (at == std::string::npos) h = {t}; else h = {t.substr(0, at), t.substr(at + skip)}; double m = 0; for (auto& q : h) m = std::max(m, wide(q)); const double z = std::min(12.4, 13 * room / m); for (size_t i = 0; i < h.size(); i++) l.push_back({h[i], z, "", i ? z * 1.16 : 0}); if (!by.empty()) l.push_back({by, std::min({8.8, .74 * z, 13 * room / wide(by)}), "", 1 + z * .92});
            }
        }
        const bool more = l.size() > 1 && l[0].quran.empty(); for (auto* t : {&w.count, &w.late_line}) if (w.on(t == &w.count ? "count" : "late") && !t->empty()) l.push_back({*t, 9.2, "", more ? 13.6 : 0});
        const double step[4] = {0, 17.5, 15, 15}; const double F0 = (pl.fr.yroot + pl.fr.root_rows) * PH + (w.on("tassels") ? 42 : 12), F1 = (NR - pl.fr.hbh) * PH - 5; double hh = 0; for (size_t i = 1; i < l.size(); i++) hh += l[i].step > 0 ? l[i].step : step[std::min<size_t>(i, 3)]; const double sc = more ? std::min(1., (F1 - F0 - 1) / (hh + .5 * (l[0].z + l.back().z))) : 1; double y = F0 + (F1 - F0 - hh * sc) / 2 + (l.size() < 3 ? 0 : 1);
        for (size_t i = 0; i < l.size(); i++) { const double z = l[i].z * sc; y += (i ? l[i].step > 0 ? l[i].step : step[std::min<size_t>(i, 3)] : 0) * sc + (i && !l[i - 1].quran.empty() && l[i].quran.empty() ? 1.5 : 0); bool ar_ = has_arabic(l[i].t); TextOpt o; o.size = z; o.cx = 350; o.cy = y; Path p = !l[i].quran.empty() ? text_path(l[i].t, l[i].quran, o) : ar_ ? thread_text(airy(l[i].t), z, 350, y) : latin_line(l[i].t, pl.turkish, 350, y, z); auto b = tight(p); if (b.width() > room) p = fit_box(p, 350, (b.top() + b.bottom()) / 2, room, 0); FOOT.push_back({p, true}); }
    }
    void build() {
        std::vector<BoxC> B; auto box = [&](const SkRect& b, int c, int r0, int r1) { return BoxC{int(b.left() / PW) - c, r0, int(b.right() / PW) + c + 1, r1}; }; const Frame& fr = pl.fr; int rb = fr.yroot + fr.root_rows; if (!HEAD.isEmpty()) { auto b = tight(HEAD); B.push_back(box(b, 8, fr.hbh, int(b.bottom() / PH) + 4)); } if (w.on("tassels")) { int e = std::max(60, fr.topL / 2 - 10); B.push_back({CX - e, rb, CX + e, rb + 35}); } for (auto& [p, _] : FOOT) { auto b = tight(p); B.push_back(box(b, 8, int(b.top() / PH) - 3, int(b.bottom() / PH) + 4)); }
        grid = weave_grid(pl, pl.face(q), w, B); ClothSpec s; s.grid = &grid; s.head = HEAD; const Size& z = pl.sz;
        for (auto& p : grid.P) {
            V2 c = Cloth::seat(p.cx() + (p.kind == Root ? 0 : p.dx), p.cy() + (p.kind == Root ? 0 : p.dy), grid);
            if (p.kind != Root) { bool l = !has_arabic(p.p->name); const Words t = z.words(p.p, p.kind, p.k, c.x, c.y); s.thread.push_back({l ? stitches(cells(p.p->name, pl.turkish), z.K[p.kind] * p.k, c.x, c.y + t.up, uint64_t(p.p->id) + count_cp(p.p->name)) : t.name, p.p->late ? GOLD : THREAD}); if (!t.note.isEmpty()) s.thread.push_back({t.note, THREAD}); continue; }
            const bool top = p.p == fam.root(); const std::string& t = p.p->name; const bool l = !has_arabic(t), own = !p.p->note.empty(); const int H = top || !own ? p.H : p.H - (z.chain_rows(p.p) - z.H[G2] - 6); double RK = top ? (fr.root_rows - 10) / 23. : (H - 10) / 23.; const double more = std::max(0., p.L * PW - 112 * RK), high = (top ? founder_height(p.p, w) : 14.5) * RK; Path n = top ? founder_text(p.p, w, pl.turkish) : l ? stitches(cells(t, pl.turkish), 1, 0, 0, count_cp(t)) : thread_text(t, 20, 0, 0, 620); const uint32_t col = p.p->late ? GOLD : THREAD;
            std::vector<std::string> small; if (top && w.on("late") && !w.founder_note.empty()) small.push_back(w.founder_note); if (own) small.push_back(p.p->note); if (small.size() == 2 && has_arabic(small[0]) == has_arabic(small[1])) small = {small[0] + (has_arabic(small[0]) ? "، " : ", ") + small[1]};
            if (small.empty()) { s.thread.push_back({fit_box(n, c.x, c.y, 88 * RK + more, high), col}); continue; }
            bool al = false; Path m; for (auto& v : small) { const bool a = has_arabic(v); al |= a; Path q = a ? thread_text(v, 10, 0, 0) : latin_line(v, pl.turkish, 0, 0, 10); if (!m.isEmpty()) { PB b; b.addPath(m); b.addPath(moved(q, tight(m).right() + 5 - tight(q).left(), 0)); q = b.detach(); } m = q; }      // the blessing is always Arabic: beside a line in Latin letters it keeps its own script
            if (top) { s.thread.push_back({fit_box(n, c.x, c.y - 4.6 * RK, 84 * RK + more, high), col}); s.thread.push_back({fit_box(m, c.x, c.y + 8.6 * RK, 72 * RK + .6 * more, (al ? 8.0 : 5.4) * std::sqrt(RK)), THREAD}); }
            else { const double h = al ? 5.6 : 4., all = high + 1.4 + h; s.thread.push_back({fit_box(n, c.x, c.y - (all - high) / 2, 88 * RK + more, high), col}); s.thread.push_back({fit_box(m, c.x, c.y + (all - h) / 2, 80 * RK + more, h), THREAD}); }
        }
        for (auto& [p, _] : FOOT) s.thread.push_back({p, INK});
        if (w.on("tassels")) { const Plate* r = nullptr; for (auto& p : grid.P) if (p.p == fam.root()) r = &p; int e = z.inset(Root, r->H, r->H - 1); double bw = (r->L - 2 * e) * PW; int nb = int((bw - 6) / 7.2) / 2 * 2 + 1; static const int col[9] = {RED, BLACK, ORANGE, RED, GREEN, BLACK, MADDER, RED, BLACK}; for (int i = 0; i < nb; i++) { double o = i - (nb - 1) / 2., x0 = 350 + o * 7.2, y1 = rb * PH - 1.6, L = 30 - std::abs(o) * .9; L = std::max(L, 18.); s.braid.push_back({{x0, y1}, {x0 + o * .55, y1 + L}, col[std::abs(int(o)) % 9], i, 4.4}); } }
        cloth = std::make_unique<Cloth>(std::move(s));
    }
};
}  // namespace sadu
std::unique_ptr<Artwork> make_sadu(Family&& f, const Wishes& w) { return std::make_unique<sadu::Sadu>(std::move(f), w); }
}  // namespace ar
