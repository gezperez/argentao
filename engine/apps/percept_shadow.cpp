// The C++ half of tools/percept_dump.gd (docs/ENGINE.md E7a e1a): loads the save of the bench world and prints, for every adventurer, what
// Senses.look and foes_on see over the rows, in the format the GDScript half wrote.
//   percept_shadow <repo root> <folder with save.json and zones.txt>
#include <algorithm>
#include <cstdio>
#include <fstream>
#include <map>
#include <sstream>

#include "engine/senses.h"

using namespace engine;

static std::string read(const std::string& path) {
    std::ifstream in(path, std::ios::binary);
    std::stringstream ss;
    ss << in.rdbuf();
    return ss.str();
}

static std::string ids(const std::vector<int32_t>& v) {
    std::string out;
    for (size_t i = 0; i < v.size(); ++i) out += (i ? "," : "") + std::to_string(v[i]);
    return out.empty() ? "-" : out;
}

int main(int argc, char** argv) {
    if (argc < 3) return 2;
    try {
        const std::string dir = argv[2];
        World w = load_save(argv[1], read(dir + "/save.json"));
        struct Facts {
            int width = 0, height = 0;
            std::string side;
            bool beginner = false;
            std::vector<uint8_t> flags;
        };
        std::map<std::string, Facts> facts;
        std::istringstream zs(read(dir + "/zones.txt"));
        std::string line;
        while (std::getline(zs, line)) {
            std::istringstream ls(line);
            std::string key, name, hex, side;
            int beginner = 0;
            Facts f;
            ls >> key >> name >> f.width >> f.height >> side >> beginner >> hex;
            if (key != "zone") continue;
            f.side = side == "-" ? "" : side;
            f.beginner = beginner != 0;
            for (size_t i = 0; i + 1 < hex.size(); i += 2) f.flags.push_back(uint8_t(std::stoi(hex.substr(i, 2), nullptr, 16)));
            facts[name] = std::move(f);
        }
        struct Out {
            int32_t id;
            std::string text;
        };
        std::vector<Out> outs;
        for (const std::string& name : w.zone_order) {
            Zone& z = w.zones.at(name);
            auto fi = facts.find(name);
            if (fi == facts.end()) continue;
            zone_step::Env env;
            env.tick = w.tick;
            env.width = fi->second.width;
            env.height = fi->second.height;
            env.flags = fi->second.flags;
            env.side = fi->second.side;
            zone_step::Runtime rt = zone_step::make_runtime(z, env.width, env.height);
            senses::Area ar{&w, &z, &env, &rt, fi->second.beginner};
            for (size_t i = 0; i < z.hot.size(); ++i) {
                const Hot& h = z.hot[i];
                if (!h.live || h.kind != Kind::Adventurer) continue;
                const senses::Look l = senses::look(ar, i);
                char buf[400];
                std::snprintf(buf, sizeof buf, "percept %d foes %s ally_foe %d prey %d enemies %s allies %lld hostiles %lld pile %d,%d foes_on ", h.id, ids(l.foes).c_str(),
                              l.ally_foe, l.prey, ids(l.enemies).c_str(), (long long)l.allies, (long long)l.hostiles, l.pile_x, l.pile_y);
                outs.push_back({h.id, std::string(buf) + ids(senses::foes_on(ar, i))});
            }
        }
        std::sort(outs.begin(), outs.end(), [](const Out& a, const Out& b) { return a.id < b.id; });
        for (const Out& o : outs) std::puts(o.text.c_str());
    } catch (const std::exception& e) {
        std::fprintf(stderr, "%s\n", e.what());
        return 1;
    }
    return 0;
}
