#include "engine/zone_step.h"

#include <algorithm>
#include <cmath>
#include <set>

#include "engine/idle.h"
#include "engine/space.h"
#include "engine/upkeep.h"

namespace engine::zone_step {

Runtime make_runtime(const Zone& z, int width) {
    Runtime rt;
    for (const Hot& h : z.hot)
        if (h.live && h.alive && !h.ghost) rt.occupancy[h.y * width + h.x] = h.id;
    return rt;
}

namespace {

// World._after for a creature's step.
int64_t after(const Env& env, const Hot& h, int64_t old_at, int64_t n, int64_t zone_step) {
    if (zone_step <= 1) return env.tick + n - (env.turns_open && h.last_turn < env.tick ? 1 : 0);
    if (old_at > env.tick - zone_step) return old_at + n;
    return env.tick - (zone_step - 1) / 2 + n;  // step == true
}

// World.try_move for a creature (npc, not ghost, no effects, nothing carried or ridden).
bool try_move(Zone& z, Runtime& rt, const Env& env, Hot& h, int64_t dx, int64_t dy, int64_t zone_step) {
    if ((!h.alive && !h.ghost) || env.tick < h.move_at || h.move_delay <= 0) return false;
    h.heading_x = int32_t(dx);
    h.heading_y = int32_t(dy);
    const int64_t tx = h.x + dx, ty = h.y + dy;
    const bool inside = tx >= 0 && ty >= 0 && tx < env.width && ty < env.height;
    const uint8_t f = inside ? env.flags[size_t(ty * env.width + tx)] : uint8_t(kBlocked);
    if ((f & kBlocked) || rt.occupancy.count(int32_t(ty * env.width + tx))) return false;
    // Creatures keep out of towns (soldiers to their own side's: not handled, the zone has no faction bodies) and off the ways out.
    if (h.kind == Kind::Npc && (f & kSafe) && (h.hostile || h.faction >= 0)) return false;
    if (h.kind == Kind::Npc && (f & kExit)) return false;
    rt.occupancy.erase(int32_t(h.y * env.width + h.x));
    h.prev_x = h.x;
    h.prev_y = h.y;
    h.x = int32_t(tx);
    h.y = int32_t(ty);
    rt.occupancy[int32_t(ty * env.width + tx)] = h.id;
    const int64_t step_ticks = int64_t(std::llround(double(h.move_delay) * 1.0));
    h.move_at = after(env, h, h.move_at, step_ticks, zone_step);
    h.moved_tick = env.tick;
    (void)z;
    return true;
}

}  // namespace

std::string step(Zone& z, Runtime& rt, const Env& env, const World& w) {
    zoneclock::StepIn in;
    in.tick = env.tick;
    in.steps = z.steps;
    in.last = z.last;
    in.tier = z.tier;
    in.has_player = env.has_player;
    const int64_t last_before = z.last >= 0 ? z.last : env.tick - 1;
    const zoneclock::StepOut clock = zoneclock::step(env.clock, in);
    z.steps = clock.steps;
    z.last = clock.last;
    if (!z.dead.empty()) return "the dead and their respawn";
    // Who sleeps (the zone's list; membership only counts).
    std::set<int32_t> asleep(z.asleep.begin(), z.asleep.end());
    // The ground a creature stands on (the sleep rule leaves a creature that stands on loot awake).
    std::set<int64_t> piles;
    for (const Pile& p : z.ground) piles.insert(int64_t(p.y) * env.width + p.x);

    Dice dice;
    dice.set_state(uint64_t(z.rng));
    upkeep::Consts uk;
    for (size_t i = 0; i < z.hot.size(); ++i) {
        Hot& h = z.hot[i];
        if (!h.live || asleep.count(h.id)) continue;
        h.last_turn = env.tick;
        if (!h.alive) return "the dead and their respawn";
        const Warm& m = z.warm[i];
        if (!m.effects.empty()) return "effects";
        // Upkeep: a creature has no skills; the survival and meditation parts do not apply.
        {
            upkeep::Body b;
            b.id = h.id;
            b.hp = h.hp; b.max_hp = h.max_hp; b.mana = h.mana; b.max_mana = h.max_mana; b.sta = h.sta; b.max_sta = h.max_sta;
            b.regen = h.regen; b.level = h.level; b.is_char = h.kind != Kind::Npc; b.meditating = h.meditating;
            if (b.is_char || b.meditating) return "characters";
            upkeep::run(uk, env.tick, last_before, b);
            h.hp = b.hp; h.mana = b.mana; h.sta = b.sta;
        }
        if (h.kind != Kind::Npc) return "characters";
        idle::Body e;
        e.id = h.id;
        e.faction = h.faction >= 0 ? w.factions.name(h.faction) : std::string();
        e.guard_post = h.guard_post;
        e.hostile = h.hostile;
        e.threat = !m.threat.empty();
        e.target = h.target_id;
        e.hp = h.hp; e.max_hp = h.max_hp; e.mana = h.mana; e.max_mana = h.max_mana; e.sta = h.sta; e.max_sta = h.max_sta;
        e.move_at = h.move_at; e.attack_at = h.attack_at; e.cast_at = h.cast_at; e.item_at = h.item_at;
        e.x = h.x; e.y = h.y; e.home_x = h.home_x; e.home_y = h.home_y;
        e.ground = piles.count(int64_t(h.y) * env.width + h.x) != 0;
        idle::Context c;
        c.tick = env.tick;
        c.ztick = clock.ztick;
        c.zone_step = clock.zone_step;
        c.decision_steps = clock.decision_steps;
        c.ticks_per_second = env.clock.ticks_per_second;
        c.quiet = env.quiet;
        c.sleeping = env.sleeping;
        c.mover = [&](int64_t, int64_t dx, int64_t dy) { return try_move(z, rt, env, h, dx, dy, clock.zone_step); };
        std::vector<std::string> reactions;
        const std::string out = idle::dispatch(dice, c, e, reactions);
        if (out == "sleep") asleep.insert(h.id);
        else if (out == "think") return "creatures that think";
        (void)reactions;
    }
    z.rng = int64_t(dice.state());
    z.asleep.assign(asleep.begin(), asleep.end());
    return "";
}

}  // namespace engine::zone_step
