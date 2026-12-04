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
            // `save` or `save:own.hex`: the viewer's own block (its private part is GDScript's) goes in the section too.
            std::string arg = argv[a], own_path;
            if (size_t colon = arg.find(':'); colon != std::string::npos) {
                own_path = arg.substr(colon + 1);
                arg = arg.substr(0, colon);
            }
            std::ifstream in(arg, std::ios::binary);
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
            if (!own_path.empty()) {
                std::ifstream oh(own_path);
                std::string hex;
                oh >> hex;
                std::vector<uint8_t> block;
                for (size_t i = 0; i + 1 < hex.size(); i += 2) block.push_back(uint8_t(std::stoi(hex.substr(i, 2), nullptr, 16)));
                engine::Shown me;
                me.id = viewer;
                if (!engine::fields_from_block(block, me.fields)) throw std::runtime_error("the own block is not a block");
                now.insert(now.begin(), std::move(me));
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
