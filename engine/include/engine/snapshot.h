#pragma once
// The native snapshot builder's section (docs/SCALE.md 15): what a viewer is sent of the bodies, against what it was last sent
// (removed ids, full blocks, deltas, relation flags), in wire v2's byte layout. Plain C++. Which bodies a viewer sees and their
// relation flags are the caller's (the interest box and the rules of who sees whom come next); this builds the bytes.
#include <cstdint>
#include <unordered_map>
#include <vector>

#include "engine/body_block.h"

namespace engine {

// One body as shown to a viewer this tick: its fields and relation flags (bit 0 friend, 1 enemy, 2 mate, 3 ghost_friend, 4 ignores_me).
struct Shown {
    int32_t id = 0;
    Fields fields;
    uint8_t flags = 0;
};

// What a viewer was last sent: id -> the same. A viewer keeps one per tick it may acknowledge (the server's history).
using Sent = std::unordered_map<int32_t, Shown>;

// The section for `now` against `base` (an empty base: everything full); `next` becomes the new base.
std::vector<uint8_t> build_section(const Sent& base, const std::vector<Shown>& now, Sent& next);

}  // namespace engine
