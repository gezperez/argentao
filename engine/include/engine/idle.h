#pragma once
// What a creature or soldier does with its tick before it thinks (World._creature_dispatch, docs/ENGINE.md E5e): falls
// asleep (`_may_sleep`), idles (`_dormant`, `_idle`: the once-a-second 45 % step), or goes on to its turn. Whether
// anyone is near (Senses.anyone_near) and whether loot lies under it are recorded context; the step is a reaction.
#include <cstdint>
#include <functional>
#include <string>
#include <vector>

#include "engine/dice.h"
#include "engine/json.h"

namespace engine::idle {

constexpr int64_t WANDER_RADIUS = 6;
constexpr double IDLE_STEP_CHANCE = 0.45;

struct Body {
    int64_t id = 0, target = -1, hp = 0, max_hp = 0, mana = 0, max_mana = 0, sta = 0, max_sta = 0;
    int64_t move_at = 0, attack_at = 0, cast_at = 0, item_at = 0, x = 0, y = 0, home_x = 0, home_y = 0;
    bool guard_post = false, hostile = false, threat = false, gaze = false, rain = false, effects = false, ground = false;
    std::string faction;
};
Body body_from_json(const json::Value& v);

struct Context {
    int64_t tick = 0, ztick = 0, zone_step = 1, decision_steps = 1, ticks_per_second = 20, dice_after_move = 0;
    bool quiet = false, sleeping = true, move_ok = false;
    std::vector<bool> near;  // each anyone_near answer, in the order asked
    size_t next_near = 0;
    // The zone step's own move (E7a): when set, the wander step is done by this (it returns try_move's answer) instead of read from the line.
    std::function<bool(int64_t id, int64_t dx, int64_t dy)> mover;
    // Likewise for Senses.anyone_near: when set it answers instead of the recorded `near` list.
    std::function<bool()> near_fn;
};

// "sleep", "idle" or "think". The step of an idle comes back as the reaction `move:id,dx,dy,ok@before@after`.
std::string dispatch(Dice& dice, Context& ctx, const Body& e, std::vector<std::string>& reactions);

}  // namespace engine::idle
