#pragma once
// Space (docs/ENGINE.md E3): the walls, sight, safe ground and ways out of a
// zone, and the three searches over them that the rules run most:
// find_path, has_los and the towns' flow fields. Bit-for-bit what
// sim/world.gd and sim/towns.gd compute in GDScript, which stays the
// fall-back and the proof (tools/native_test.sh, tests).
#include <cstdint>
#include <unordered_map>
#include <vector>

namespace engine {

// A tile's flags, as GameMap.native_flags() writes them.
enum TileFlag : uint8_t {
    kBlocked = 1,  // GameMap.is_blocked (water, trees, walls, solid props)
    kSight = 2,    // GameMap.blocks_sight
    kSafe = 4,     // GameMap.is_safe
    kExit = 8,     // GameMap.exits has the tile
};

struct Tile {
    int x = 0, y = 0;
    bool operator==(const Tile&) const = default;
};

class Space {
public:
    // Sets or replaces zone `zone`'s map: width * height flag bytes.
    void set_map(int zone, int width, int height, std::vector<uint8_t> flags);
    bool has_map(int zone) const { return zones_.count(zone) != 0; }
    int width(int zone) const { auto it = zones_.find(zone); return it == zones_.end() ? 0 : it->second.width; }

    // The shortest route from `start` to `goal` within `radius` tiles
    // (Chebyshev distance from start), every tile from the first step to
    // the goal; empty when there is none. Breadth-first, neighbours in
    // World.DIRS order. `occupied`: tile indices (y * width + x) of
    // bodies; the goal itself may be one.
    std::vector<Tile> find_path(int zone, Tile start, Tile goal, int radius, bool avoid_safe, bool npc, const std::vector<int32_t>& occupied);

    // True when nothing solid stands on the straight line between two tiles
    // (World.has_los).
    bool has_los(int zone, Tile a, Tile b) const;

    // Towns.flow: steps from every tile to `goal` (-1: no way), searching
    // only tiles x in [x0, x1) and y in [y0, y1). `still`: tile indices that
    // are walls to walk around.
    std::vector<int32_t> flow(int zone, Tile goal, int x0, int y0, int x1, int y1, const std::vector<int32_t>& still) const;

private:
    struct Zone {
        int width = 0, height = 0;
        std::vector<uint8_t> flags;
        // Reused by find_path: which search last reached a tile, and from
        // which direction.
        std::vector<int32_t> stamp, came, queue;
        int32_t gen = 0;
        std::vector<uint8_t> occ;
    };
    std::unordered_map<int, Zone> zones_;
};

}  // namespace engine
