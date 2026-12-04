#pragma once
// The zone's step over the real rows (World._step_zone, docs/ENGINE.md E7a), first slice: the clock, the upkeep of every body, and
// the creatures' sleep / idle / wander (the creature dispatch of E5e with its try_move done here, on the rows and the occupancy),
// for a zone no character is near and where nobody dies. What it does not do yet stops it (`unsupported` says what), not guesses:
// effects, the dead and their respawn, creatures that think (threats, targets), characters, towns and travel.
#include <cstdint>
#include <string>
#include <unordered_map>
#include <vector>

#include "engine/dice.h"
#include "engine/world.h"
#include "engine/zoneclock.h"

namespace engine::zone_step {

// What the step needs of the world around the zone: its map's flags (GameMap.native_flags: blocked 1, sight 2, safe 4, exit 8)
// and the switches of the tick.
struct Env {
    int64_t tick = 0;
    int width = 0, height = 0;
    std::vector<uint8_t> flags;
    bool has_player = false, quiet = true, sleeping = true, turns_open = true;
    zoneclock::Consts clock;
};

// The zone's runtime: the tiles bodies stand on (World.occupancy) kept beside the rows.
struct Runtime {
    std::unordered_map<int32_t, int32_t> occupancy;  // y * width + x -> id
};
Runtime make_runtime(const Zone& z, int width);

// One tick of the zone. Returns "" or what it cannot do yet (the zone is then left as it was at the first such body).
std::string step(Zone& z, Runtime& rt, const Env& env, const World& w);

}  // namespace engine::zone_step
