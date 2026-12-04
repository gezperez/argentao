#include "engine/idle.h"

#include <algorithm>
#include <cstdlib>

namespace engine::idle {

using json::Value;

namespace {

int64_t as_int(const Value* v) {
    if (v == nullptr) return 0;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    return 0;
}
bool as_bool(const Value* v) { return v != nullptr && v->type == Value::Type::Bool && v->b; }

bool near(Context& c) {
    if (c.near_fn) return c.near_fn();
    const bool r = c.next_near < c.near.size() ? bool(c.near[c.next_near]) : false;
    ++c.next_near;
    return r;
}

}  // namespace

Body body_from_json(const Value& v) {
    Body b;
    b.id = as_int(v.find("id"));
    b.faction = v.find("faction") != nullptr ? v.find("faction")->s : std::string();
    b.guard_post = as_bool(v.find("guard_post"));
    b.hostile = as_bool(v.find("hostile"));
    b.threat = as_bool(v.find("threat"));
    b.target = as_int(v.find("target"));
    b.gaze = as_bool(v.find("gaze"));
    b.rain = as_bool(v.find("rain"));
    b.effects = as_bool(v.find("effects"));
    b.hp = as_int(v.find("hp"));
    b.max_hp = as_int(v.find("max_hp"));
    b.mana = as_int(v.find("mana"));
    b.max_mana = as_int(v.find("max_mana"));
    b.sta = as_int(v.find("sta"));
    b.max_sta = as_int(v.find("max_sta"));
    b.move_at = as_int(v.find("move_at"));
    b.attack_at = as_int(v.find("attack_at"));
    b.cast_at = as_int(v.find("cast_at"));
    b.item_at = as_int(v.find("item_at"));
    b.x = as_int(&v.find("pos")->a.at(0));
    b.y = as_int(&v.find("pos")->a.at(1));
    b.home_x = as_int(&v.find("home")->a.at(0));
    b.home_y = as_int(&v.find("home")->a.at(1));
    b.ground = as_bool(v.find("ground"));
    return b;
}

std::string dispatch(Dice& dice, Context& c, const Body& e, std::vector<std::string>& reactions) {
    const bool decision = (c.ztick + e.id) % c.decision_steps == 0;
    // _may_sleep: nothing on it that needs its turn.
    const bool may_sleep = !e.ground && e.target < 0 && !e.threat && !e.effects && !e.gaze && !e.rain && e.hp >= e.max_hp && e.mana >= e.max_mana &&
                           e.sta >= e.max_sta && c.tick >= e.move_at && c.tick >= e.attack_at && c.tick >= e.cast_at && c.tick >= e.item_at;
    if (c.sleeping && e.faction.empty() && !e.guard_post && decision && may_sleep && (c.quiet || !near(c))) return "sleep";
    // _dormant
    bool dormant;
    if (e.threat || e.target >= 0 || e.gaze || e.rain || e.guard_post) dormant = false;
    else if (c.quiet) dormant = true;
    else if (!decision) dormant = true;
    else dormant = !near(c);
    if (!dormant) return "think";
    // _idle
    if ((c.ztick + e.id) % std::max<int64_t>(1, c.ticks_per_second / c.zone_step) != 0 || c.tick < e.move_at || !(e.hostile || !e.faction.empty()))
        return "idle";
    if (dice.unit() < IDLE_STEP_CHANCE) {
        static const int64_t DIRS[4][2] = {{0, -1}, {0, 1}, {-1, 0}, {1, 0}};
        const int64_t k = dice.between(0, 3);
        if (std::max(std::llabs(e.x + DIRS[k][0] - e.home_x), std::llabs(e.y + DIRS[k][1] - e.home_y)) <= WANDER_RADIUS) {
            const uint64_t before = dice.state();
            const bool ok = c.mover ? c.mover(e.id, DIRS[k][0], DIRS[k][1]) : c.move_ok;
            if (c.mover) c.dice_after_move = int64_t(dice.state());
            reactions.push_back("move:" + std::to_string(e.id) + "," + std::to_string(DIRS[k][0]) + "," + std::to_string(DIRS[k][1]) + "," +
                                (ok ? "1" : "0") + "@" + std::to_string((long long)before) + "@" + std::to_string((long long)c.dice_after_move));
            dice.set_state(uint64_t(c.dice_after_move));
        }
    }
    return "idle";
}

}  // namespace engine::idle
