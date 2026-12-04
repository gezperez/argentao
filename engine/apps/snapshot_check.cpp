// Builds the viewer's sections of a series of saves, each against the last (docs/SCALE.md 15), with the visibility rule and relation
// flags worked out here too (engine/src/snapshot.cpp): prints each section as hex.
// tools/section_check.gd applies the sections with GDScript's Wire2 and compares.
//   snapshot_check <repo root> <viewer id> <save1> [<save2> ...]
#include <cstdio>
#include <fstream>
#include <sstream>

#include "engine/snapshot.h"

int main(int argc, char** argv) {
    if (argc < 4) {
        std::fprintf(stderr, "usage: snapshot_check <repo root> <viewer id> <save> [<save> ...]\n");
        return 2;
    }
    try {
        const int32_t viewer = std::atoi(argv[2]);
        engine::Sent base;
        std::unordered_map<int32_t, bool> view;
        for (int a = 3; a < argc; ++a) {
            std::ifstream in(argv[a], std::ios::binary);
            std::stringstream ss;
            ss << in.rdbuf();
            engine::World w = engine::load_save(argv[1], ss.str());
            const engine::Zone* zone = nullptr;
            for (const auto& kv : w.zones)
                if (kv.second.slot.count(viewer)) zone = &kv.second;
            if (!zone) throw std::runtime_error("the viewer is in no zone");
            engine::ZoneCells cells = engine::build_cells(w, *zone);
            std::vector<engine::Shown> now =
                engine::visible_to(w, *zone, cells, size_t(zone->slot.at(viewer)), engine::Box(), view, w.tick);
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
