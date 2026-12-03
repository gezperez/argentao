// Loads a save the GDScript game wrote and prints the dump of docs/ENGINE.md
// 4.3: tools/native_test.sh compares it with the dump GDScript wrote of the
// same world at the moment of the save (tools/save_dump.gd).
//   load_dump <repo root> <save.json> [extra]   (extra: the lines of dump_extra)
#include <cstdio>
#include <fstream>
#include <sstream>

#include "engine/world.h"

int main(int argc, char** argv) {
    if (argc < 3) {
        std::fprintf(stderr, "usage: load_dump <repo root> <save.json>\n");
        return 2;
    }
    try {
        std::ifstream in(argv[2], std::ios::binary);
        std::stringstream ss;
        ss << in.rdbuf();
        engine::World w = engine::load_save(argv[1], ss.str());
        std::fputs((argc > 3 ? engine::dump_extra(w) : engine::dump(w)).c_str(), stdout);
    } catch (const std::exception& e) {
        std::fprintf(stderr, "%s\n", e.what());
        return 1;
    }
    return 0;
}
