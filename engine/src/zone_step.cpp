#include "engine/zone_step.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <map>
#include <set>

#include "engine/ground.h"
#include "engine/idle.h"
#include "engine/space.h"
#include "engine/upkeep.h"

namespace engine::zone_step {

namespace {

// Entity._regrid's plane: 0 characters, 1 soldiers, 2 hostile creatures, 3 the rest.
int plane_of(const Hot& h) {
    if (h.kind != Kind::Npc) return 0;
    return h.faction >= 0 ? 1 : (h.hostile ? 2 : 3);
}
void file(Runtime& rt, const Hot& h) { rt.grid.file(rt.grid_id, h.id, h.alive ? plane_of(h) : -1, h.x, h.y); }

}  // namespace

Runtime make_runtime(const Zone& z, int width, int height) {
    Runtime rt;
    rt.grid.reset(rt.grid_id, width, height);
    for (const Hot& h : z.hot) {
        if (!h.live) continue;
        if (h.alive && !h.ghost) rt.occupancy[h.y * width + h.x] = h.id;
        if (h.alive) file(rt, h);
    }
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
    if (h.faction >= 0) rt.stopped = "a soldier moving (it wakes the sleepers round it)";
    rt.occupancy.erase(int32_t(h.y * env.width + h.x));
    h.prev_x = h.x;
    h.prev_y = h.y;
    h.x = int32_t(tx);
    h.y = int32_t(ty);
    rt.occupancy[int32_t(ty * env.width + tx)] = h.id;
    file(rt, h);
    const int64_t step_ticks = int64_t(std::llround(double(h.move_delay) * 1.0));
    h.move_at = after(env, h, h.move_at, step_ticks, zone_step);
    h.moved_tick = env.tick;
    (void)z;
    return true;
}


// World._free_near: the nearest walkable tile within 5 of `origin`, ring by ring; (-1, -1) when there is none.
bool free_near(const Runtime& rt, const Env& env, int32_t ox, int32_t oy, int32_t& rx, int32_t& ry) {
    for (int r = 0; r <= 5; ++r)
        for (int y = oy - r; y <= oy + r; ++y)
            for (int x = ox - r; x <= ox + r; ++x) {
                if (std::max(std::abs(x - ox), std::abs(y - oy)) != r) continue;
                const bool inside = x >= 0 && y >= 0 && x < env.width && y < env.height;
                if (!inside || (env.flags[size_t(y * env.width + x)] & kBlocked) || rt.occupancy.count(int32_t(y * env.width + x))) continue;
                rx = x;
                ry = y;
                return true;
            }
    return false;
}

// World._spawn_tiles_of: the open tiles (not blocked, not safe) of the largest 4-connected area, a way out's RANDOM_SPAWN_CLEARANCE away.
constexpr int RANDOM_SPAWN_CLEARANCE = 6, RANDOM_SPAWN_TRIES = 12;
const std::vector<int32_t>& spawn_tiles(Runtime& rt, const Env& env) {
    if (rt.spawn_tiles_made) return rt.spawn_tiles;
    rt.spawn_tiles_made = true;
    const int w = env.width, h = env.height;
    std::vector<uint8_t> open(size_t(w * h));
    for (int i = 0; i < w * h; ++i) open[size_t(i)] = (env.flags[size_t(i)] & (kBlocked | kSafe)) ? 0 : 1;
    std::vector<int32_t> label(size_t(w * h), 0);
    int32_t best = 0, next_label = 0;
    int64_t best_size = 0;
    for (int start = 0; start < w * h; ++start) {
        if (!open[size_t(start)] || label[size_t(start)] != 0) continue;
        ++next_label;
        int64_t size = 0;
        std::vector<int> stack{start};
        label[size_t(start)] = next_label;
        while (!stack.empty()) {
            const int i = stack.back();
            stack.pop_back();
            ++size;
            const int x = i % w, y = i / w;
            auto push = [&](int j) {
                if (open[size_t(j)] == 1 && label[size_t(j)] == 0) {
                    label[size_t(j)] = next_label;
                    stack.push_back(j);
                }
            };
            if (x > 0) push(i - 1);
            if (x < w - 1) push(i + 1);
            if (y > 0) push(i - w);
            if (y < h - 1) push(i + w);
        }
        if (size > best_size) {
            best_size = size;
            best = next_label;
        }
    }
    if (best > 0) {
        std::vector<uint8_t> near_exit(size_t(w * h), 0);
        for (int i = 0; i < w * h; ++i) {
            if (!(env.flags[size_t(i)] & kExit)) continue;
            const int ex = i % w, ey = i / w;
            for (int y = std::max(0, ey - RANDOM_SPAWN_CLEARANCE); y < std::min(h, ey + RANDOM_SPAWN_CLEARANCE + 1); ++y)
                for (int x = std::max(0, ex - RANDOM_SPAWN_CLEARANCE); x < std::min(w, ex + RANDOM_SPAWN_CLEARANCE + 1); ++x) near_exit[size_t(y * w + x)] = 1;
        }
        for (int i = 0; i < w * h; ++i)
            if (label[size_t(i)] == best && !near_exit[size_t(i)]) rt.spawn_tiles.push_back(i);
    }
    return rt.spawn_tiles;
}

// World.spawns_anywhere: a hostile creature that is neither a boss, a lair, a soldier nor townsfolk.
bool spawns_anywhere(const World& w, int32_t template_id) {
    if (template_id < 0) return false;
    const json::Value* t = w.npcs.find(w.templates.name(template_id));
    if (t == nullptr) return false;
    auto flag = [&](const char* k) { const json::Value* v = t->find(k); return v != nullptr && v->type == json::Value::Type::Bool && v->b; };
    const json::Value* side = t->find("side");
    return flag("hostile") && !flag("boss") && !flag("lair") && (side == nullptr || side->type != json::Value::Type::String || side->s.empty()) && !flag("townsfolk");
}

// World._random_spot on the zone's dice: a free tile among the spawn tiles within RANDOM_SPAWN_TRIES draws, never within 6 of a player.
bool random_spot(Zone& z, Runtime& rt, const Env& env, Dice& dice, int32_t& rx, int32_t& ry) {
    const std::vector<int32_t>& tiles = spawn_tiles(rt, env);
    if (tiles.empty()) return false;
    for (int t = 0; t < RANDOM_SPAWN_TRIES; ++t) {
        const int32_t at = tiles[size_t(dice.between(0, int64_t(tiles.size()) - 1))];
        if (rt.occupancy.count(at)) continue;
        const int32_t x = at % env.width, y = at / env.width;
        bool near = false;
        for (const Hot& o : z.hot)
            if (o.live && o.kind == Kind::Player && std::max(std::abs(o.x - x), std::abs(o.y - y)) <= RANDOM_SPAWN_CLEARANCE) { near = true; break; }
        if (!near) { rx = x; ry = y; return true; }
    }
    return false;
}

// World._tick_respawn_rules for a creature (no zone change).
void tick_respawn(Zone& z, size_t i, Runtime& rt, const Env& env, const World& w) {
    Hot& h = z.hot[i];
    if (env.tick < h.respawn_at) return;
    int32_t ax = 0, ay = 0;
    bool found;
    if (env.random_spawns && spawns_anywhere(w, h.template_id)) {
        Dice dice;
        dice.set_state(uint64_t(z.rng));
        found = random_spot(z, rt, env, dice, ax, ay);
        z.rng = int64_t(dice.state());
        if (found) { h.home_x = ax; h.home_y = ay; }  // TWEAKS R4: the spot becomes its home
    } else {
        found = free_near(rt, env, h.home_x, h.home_y, ax, ay);
    }
    if (!found) {
        h.respawn_at = env.tick + env.clock.ticks_per_second;
        return;
    }
    Warm& m = z.warm[i];
    h.alive = true;
    h.ghost = false;
    m.effects.clear();
    m.effect_power.clear();
    m.effect_source.clear();
    m.ability_ready.clear();
    h.hp = h.max_hp;
    h.mana = h.max_mana;
    h.sta = h.max_sta;
    h.x = h.prev_x = ax;
    h.y = h.prev_y = ay;
    h.move_at = h.attack_at = h.cast_at = 0;
    rt.occupancy[int32_t(ay * env.width + ax)] = h.id;
    file(rt, h);
}

// World._respawn_due over the dead list.
void respawn_due(Zone& z, Runtime& rt, const Env& env, const World& w, std::set<int32_t>& asleep) {
    if (z.dead.empty() || env.tick < z.dead_next) return;
    std::vector<int64_t> dead(z.dead.begin(), z.dead.end());
    std::set<int64_t> sleep64(asleep.begin(), asleep.end());
    std::map<int64_t, ground::DueBody> bodies;
    for (int64_t id : dead) {
        auto it = z.slot.find(int32_t(id));
        ground::DueBody b;
        if (it != z.slot.end() && z.hot[size_t(it->second)].live) {
            b.exists = true;
            b.alive_before = z.hot[size_t(it->second)].alive;
            if (!b.alive_before) tick_respawn(z, size_t(it->second), rt, env, w);
            b.alive_after = z.hot[size_t(it->second)].alive;
            b.respawn_at_after = z.hot[size_t(it->second)].respawn_at;
        }
        bodies[id] = b;
    }
    int64_t next = z.dead_next;
    ground::respawn_due(dead, sleep64, next, bodies);
    z.dead.assign(dead.begin(), dead.end());
    z.dead_next = next;
    asleep.clear();
    for (int64_t id : sleep64) asleep.insert(int32_t(id));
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
    // Who sleeps (the zone's list; membership only counts); the dead rest in it too.
    std::set<int32_t> asleep(z.asleep.begin(), z.asleep.end());
    for (int32_t id : z.dead) asleep.insert(id);
    if (clock.second_tick) ground::sweep(z, env.tick);
    respawn_due(z, rt, env, w, asleep);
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
        if (!h.alive) return "a dead body outside the dead list";
        const Warm& m = z.warm[i];
        if (!m.effects.empty()) return "effects";
        if (h.kind == Kind::Player) {
            // A player standing still, whole and not meditating: nothing of its own happens in the step (its turns come from its keys).
            if (h.hp < h.max_hp || h.mana < h.max_mana || h.sta < h.max_sta || h.meditating || h.regen > 0) return "a player who is hurt, tired or meditating";
            continue;
        }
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
        // Senses.anyone_near: a live body in the buckets round it (characters; for a soldier, the other soldiers too).
        c.near_fn = [&]() {
            std::vector<int32_t> ids;
            rt.grid.candidates(rt.grid_id, h.x, h.y, int(h.aggro_range), h.faction >= 0, h.id, 1 << 30, ids);
            for (int32_t id : ids) {
                auto sl = z.slot.find(id);
                if (sl != z.slot.end() && z.hot[size_t(sl->second)].live && z.hot[size_t(sl->second)].alive) return true;
            }
            return false;
        };
        std::vector<std::string> reactions;
        const std::string out = idle::dispatch(dice, c, e, reactions);
        if (!rt.stopped.empty()) return rt.stopped;
        if (out == "sleep") asleep.insert(h.id);
        else if (out == "think") return "creatures that think (body " + std::to_string(h.id) + " at " + std::to_string(h.x) + "," + std::to_string(h.y) + ", aggro " + std::to_string(h.aggro_range) + ", threat " + std::to_string(e.threat) + ", target " + std::to_string(h.target_id) + ")";
        (void)reactions;
    }
    z.rng = int64_t(dice.state());
    z.asleep.assign(asleep.begin(), asleep.end());
    return "";
}

std::string kill_creature(Zone& z, Runtime& rt, const Env& env, const World& w, int32_t id) {
    auto it = z.slot.find(id);
    if (it == z.slot.end()) return "no such body";
    const size_t i = size_t(it->second);
    Hot& h = z.hot[i];
    Warm& m = z.warm[i];
    if (h.kind != Kind::Npc || !h.alive) return "a kill of something that is not a living creature";
    if (!m.effects.empty()) return "effects";
    if (env.items == nullptr || env.speech == nullptr) return "no items table";
    const std::string tname = w.templates.name(h.template_id);
    const json::Value* t = w.npcs.find(tname);
    kill::Creature c;
    c.respawn = 20 * env.clock.ticks_per_second;
    if (t != nullptr) {
        if (const json::Value* r = t->find("respawn")) c.respawn = r->type == json::Value::Type::Int ? r->i : int64_t(r->d);
        if (const json::Value* d = t->find("drops"))
            for (const json::Value& drop : d->a) {
                kill::Drop dr;
                dr.item = drop.a.at(0).s;
                dr.chance = drop.a.at(1).type == json::Value::Type::Int ? double(drop.a.at(1).i) : drop.a.at(1).d;
                const json::Value* item = env.items->find(dr.item);
                const json::Value* line = item != nullptr ? item->find("line") : nullptr;
                dr.found = line != nullptr && line->type == json::Value::Type::String && (line->s == "signature" || line->s == "boss");
                c.drops.push_back(dr);
            }
    }
    c.gold_min = m.gold_min;
    c.gold_max = m.gold_max;
    c.xp = m.xp_reward;
    for (const Pile& p : z.ground)
        if (p.x == h.x && p.y == h.y) c.pile_is_bag = p.bag;
    effects::FxBody t_body;
    t_body.id = h.id;
    t_body.hp = h.hp;
    t_body.max_hp = h.max_hp;
    t_body.alive = h.alive;
    t_body.kind = "npc";
    t_body.faction = h.faction >= 0 ? w.factions.name(h.faction) : std::string();
    t_body.last_turn = h.last_turn;
    for (size_t k = 0; k < m.threat.size(); ++k) t_body.threat[m.threat.at(k).first] = m.threat.at(k).second;
    kill::Char killer;
    killer.id = h.id;
    killer.kind = "npc";
    std::vector<kill::Char> team;
    Dice dice;
    dice.set_state(uint64_t(z.rng));
    kill::Result r = kill::kill_creature(*env.speech, dice, env.tick, env.turns_open, t_body, c, killer, team, t_body.faction);
    z.rng = int64_t(dice.state());
    h.hp = 0;
    h.alive = false;
    m.effects.clear();
    m.effect_power.clear();
    m.effect_source.clear();
    rt.occupancy.erase(int32_t(h.y * env.width + h.x));
    file(rt, h);  // dead: out of the grid
    h.respawn_at = r.respawn_at;
    ground::apply_kill(z, env.tick, h.x, h.y, r);
    m.threat.clear();
    h.target_id = -1;
    h.claimed_by = -1;
    // World._rest_dead
    std::vector<int64_t> dead(z.dead.begin(), z.dead.end());
    std::set<int64_t> asleep(z.asleep.begin(), z.asleep.end());
    ground::rest_dead(dead, asleep, z.dead_next, h.id, r.respawn_at);
    z.dead.assign(dead.begin(), dead.end());
    z.asleep.assign(asleep.begin(), asleep.end());
    return "";
}

}  // namespace engine::zone_step
