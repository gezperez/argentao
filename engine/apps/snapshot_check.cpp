// Builds the viewer's sections of a series of saves, each against the last (docs/SCALE.md 15): for each step `save.json vis.txt`
// it prints the section as hex. vis.txt: one body the viewer is shown per line, `zone id flags`, in the order of the snapshot.
// tools/section_check.gd applies the sections with GDScript's Wire2 and compares.
//   snapshot_check <repo root> <save1> <vis1> [<save2> <vis2> ...]
#include <cstdio>
#include <fstream>
#include <sstream>

#include "engine/snapshot.h"

int main(int argc, char** argv) {
    if (argc < 4 || (argc - 2) % 2 != 0) {
        std::fprintf(stderr, "usage: snapshot_check <repo root> <save> <vis> [<save> <vis> ...]\n");
        return 2;
    }
    try {
        engine::Sent base;
        for (int a = 2; a + 1 < argc; a += 2) {
            std::ifstream in(argv[a], std::ios::binary);
            std::stringstream ss;
            ss << in.rdbuf();
            engine::World w = engine::load_save(argv[1], ss.str());
            std::vector<engine::Shown> now;
            std::ifstream vis(argv[a + 1]);
            std::string zone;
            int id, flags;
            while (vis >> zone >> id >> flags) {
                const engine::Zone& z = w.zones.at(zone);
                size_t row = size_t(z.slot.at(id));
                engine::Shown s;
                s.id = id;
                s.fields = engine::body_fields(w, z, row, engine::look_of(w, z, row), w.tick);
                s.flags = uint8_t(flags);
                now.push_back(std::move(s));
            }
            engine::Sent next;
            std::vector<uint8_t> sec = engine::build_section(base, now, next);
            base = std::move(next);
            for (uint8_t x : sec) std::printf("%02x", x);
            std::printf("\n");
        }
    } catch (const std::exception& e) {
        std::fprintf(stderr, "%s\n", e.what());
        return 1;
    }
    return 0;
}
