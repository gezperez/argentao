// The C++ half of tools/zone_shadow.gd (docs/ENGINE.md E7a): loads the save, steps the creature zone over its rows on the ticks the
// spec lists, prints the dump of that zone (its zone line and its bodies).
//   zone_shadow <repo root> <folder with save.json and spec.txt>
#include <cstdio>
#include <fstream>
#include <sstream>

#include "engine/world.h"
#include "engine/zone_step.h"

using namespace engine;

static std::string read(const std::string& path) {
    std::ifstream in(path, std::ios::binary);
    std::stringstream ss;
    ss << in.rdbuf();
    return ss.str();
}

int main(int argc, char** argv) {
    if (argc < 3) return 2;
    try {
        const std::string dir = argv[2];
        World w = load_save(argv[1], read(dir + "/save.json"));
        zone_step::Env env;
        std::string zone;
        std::vector<int64_t> run;
        std::istringstream spec(read(dir + "/spec.txt"));
        std::string line;
        int64_t tier = 0;
        while (std::getline(spec, line)) {
            std::istringstream ls(line);
            std::string key;
            ls >> key;
            if (key == "zone") ls >> zone;
            else if (key == "size") ls >> env.width >> env.height;
            else if (key == "flags") {
                std::string hex;
                ls >> hex;
                for (size_t i = 0; i + 1 < hex.size(); i += 2) env.flags.push_back(uint8_t(std::stoi(hex.substr(i, 2), nullptr, 16)));
            } else if (key == "tier") ls >> tier;
            else if (key == "quiet") { int q; ls >> q; env.quiet = q != 0; }
            else if (key == "sleeping") { int q; ls >> q; env.sleeping = q != 0; }
            else if (key == "run") { int64_t t; while (ls >> t) run.push_back(t); }
        }
        Zone& z = w.zones.at(zone);
        z.tier = tier;
        zone_step::Runtime rt = zone_step::make_runtime(z, env.width);
        for (int64_t t : run) {
            env.tick = t;
            const std::string why = zone_step::step(z, rt, env, w);
            if (!why.empty()) {
                std::fprintf(stderr, "zone_shadow: cannot do yet at tick %lld: %s\n", (long long)t, why.c_str());
                return 3;
            }
            w.tick = t;
        }
        const std::string all = dump(w);
        std::istringstream in(all);
        while (std::getline(in, line))
            if (line.rfind("zone " + zone + " ", 0) == 0 || (line.rfind("body ", 0) == 0 && line.find(" " + zone + " ") != std::string::npos))
                std::puts(line.c_str());
    } catch (const std::exception& e) {
        std::fprintf(stderr, "%s\n", e.what());
        return 1;
    }
    return 0;
}
