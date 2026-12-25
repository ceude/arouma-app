// treeplan_test <refjson dir> <work dir>: limbs and crown distance against the reference engine
#include "treeplan.h"
#include "nlohmann/json.hpp"
#include <fstream>
#include <cstdio>
using namespace ar; using json = nlohmann::json;
static json rd(const std::string& f) { std::ifstream i(f); return json::parse(i); }
int main(int, char** a) {
    int bad = 0;
    for (std::string n : {"mahtut", "layl", "najd", "mural"}) {
        auto req = rd(std::string(a[1]) + "/" + n + ".request.json"); Family f = Family::from_json(req["family"]); auto lay = rd(std::string(a[1]) + "/" + n + ".layout.json"); TreePlan t = TreePlan::from_json(f, lay, tree_spec(n)); auto L = rd(std::string(a[2]) + "/limbs_" + n + ".json"); double mc = 0, mr = 0, mt = 0, mu = 0; int ids = 0;
        for (size_t i = 0; i < L.size(); i++) { ids += L[i]["id"] != t.br[i].p->id; for (size_t k = 0; k < t.br[i].C.size(); k++) { mc = std::max(mc, std::hypot(L[i]["C"][k][0].get<double>() - t.br[i].C[k].x, L[i]["C"][k][1].get<double>() - t.br[i].C[k].y)); mr = std::max(mr, std::abs(L[i]["r"][k].get<double>() - t.br[i].r[k])); mt = std::max(mt, std::abs(L[i]["t"][k].get<double>() - t.br[i].trunk[k])); mu = std::max(mu, std::abs(L[i]["u"][k].get<double>() - t.br[i].across[k])); } }
        double md = 0; for (auto& g : rd(std::string(a[2]) + "/can_" + n + ".json")) md = std::max(md, std::abs(g[2].get<double>() - t.can.d(g[0], g[1]))); Pts spec = tree_spec(n).crown; double ms = 0; if (spec.size() == t.can.P.size()) for (size_t i = 0; i < spec.size(); i++) ms = std::max(ms, (spec[i] - t.can.P[i]).len()); else ms = -1;
        printf("%s limbs %zu/%zu order %d centre %.4f width %.4f trunk %.4f across %.4f crown %.4f outline %.4f\n", n.c_str(), t.br.size(), L.size(), ids, mc, mr, mt, mu, md, ms); bad += ids || mc > .01 || mr > .01 || md > 1.5;   // the outline raster differs by single 2 mm cells
    }
    puts(bad ? "FAIL" : "OK"); return bad;
}
