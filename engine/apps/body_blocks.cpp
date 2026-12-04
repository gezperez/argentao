// Prints the v2 block of every live body of a save, as the public view shows it: `zone id hex`, in the zones' order.
// tools/body_blocks.gd compares them with what GDScript's Wire2 makes of the same bodies.
//   body_blocks <repo root> <save.json>
#include <cstdio>
#include <fstream>
#include <sstream>

#include "engine/body_block.h"

int main(int argc, char** argv) {
    if (argc < 3) {
        std::fprintf(stderr, "usage: body_blocks <repo root> <save.json>\n");
        return 2;
    }
    try {
        std::ifstream in(argv[2], std::ios::binary);
        std::stringstream ss;
        ss << in.rdbuf();
        engine::World w = engine::load_save(argv[1], ss.str());
        for (const std::string& name : w.zone_order) {
            const engine::Zone& z = w.zones.at(name);
            for (size_t i = 0; i < z.hot.size(); ++i) {
                if (!z.hot[i].live) continue;
                std::vector<uint8_t> b;
                engine::body_block(w, z, i, engine::look_of(w, z, i), w.tick, b);
                std::printf("%s %d ", name.c_str(), z.hot[i].id);
                for (uint8_t x : b) std::printf("%02x", x);
                std::printf("\n");
            }
        }
    } catch (const std::exception& e) {
        std::fprintf(stderr, "%s\n", e.what());
        return 1;
    }
    return 0;
}
