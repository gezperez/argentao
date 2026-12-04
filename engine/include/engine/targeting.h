#pragma once
// World._choose_target (sim/world.gd, docs/PEOPLE.md 6.2): a creature's target from its threat table. docs/ENGINE.md E5a.
// No dice. The questions only the world can answer (is this body there, may it be a target, how far is it, who stands
// in aggro range) come with the recording as context.
#include <cstdint>
#include <map>
#include <string>
#include <utility>
#include <vector>

#include "engine/json.h"

namespace engine::targeting {

constexpr int64_t THREAT_SWITCH_MELEE_PCT = 110, THREAT_SWITCH_RANGED_PCT = 130, THREAT_DECAY_PCT = 95, THREAT_NEAR = 50, AGGRO_LEVEL_GAP = 10;

// What the choice reads and writes of the creature. The threat table keeps the order its keys were added in (ties go to the first).
struct Creature {
    int64_t id = 0, level = 1, aggro_range = 0, target_id = -1, decisions = 0;
    std::string faction;
    bool boss = false;
    std::vector<std::pair<int64_t, int64_t>> threat;
    bool operator==(const Creature& o) const;
    int64_t* find(int64_t id);
};
Creature creature_from_json(const json::Value& v);

struct Near {
    int64_t id = 0, level = 1;
    bool is_char = false;
};

struct Context {
    int64_t ztick = 0, steps = 1;
    std::map<int64_t, bool> exists, valid;
    std::map<int64_t, int64_t> dist;
    std::vector<Near> near;
    int64_t cur_dist = 0;
};

// Returns the chosen target's id, or -1. Reactions: `token_release:old,id` when the old target had a token to give back.
int64_t choose_target(Creature& e, const Context& ctx, std::vector<std::string>& reactions);

}  // namespace engine::targeting
