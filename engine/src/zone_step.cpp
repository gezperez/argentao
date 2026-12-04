#include <stdexcept>
#include "engine/zone_step.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <set>
#include <sstream>

#include "engine/adventurer.h"
#include "engine/creature.h"
#include "engine/senses.h"
#include "engine/ground.h"
#include "engine/idle.h"
#include "engine/space.h"
#include "engine/targeting.h"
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
int64_t jint(const json::Value* v, int64_t fallback = 0) {
    if (v == nullptr) return fallback;
    if (v->type == json::Value::Type::Int) return v->i;
    if (v->type == json::Value::Type::Double) return int64_t(v->d);
    return fallback;
}
std::string jstr(const json::Value* v) { return v != nullptr && v->type == json::Value::Type::String ? v->s : std::string(); }
}  // namespace

// A name of the warm block's tables as its number: the tables hold every name of the content, so an unknown one is a bug, not a case.
Name nm(const Interner& table, const std::string& name) {
    const Name n = table.find(name);
    if (n < 0) throw std::runtime_error("the warm block has no name " + name);
    return n;
}

// The effects a body carries, as the combat formulas read them (Combat.blinded, war_cry, warded, blessed).
void cb_fx(combat::Body& b, const Warm& m, const World& w) {
    b.effects.clear();
    b.effect_power.clear();
    for (size_t k = 0; k < m.effects.size(); ++k) b.effects.push_back(w.names.effects.name(m.effects.at(k).first));
    for (size_t k = 0; k < m.effect_power.size(); ++k) b.effect_power[w.names.effects.name(m.effect_power.at(k).first)] = m.effect_power.at(k).second;
}

// World._blocked: an effect on the body forbids the action.
bool fx_blocks(const Env& env, const World& w, const Warm& m, const char* action) {
    if (env.fx == nullptr) return false;
    for (size_t k = 0; k < m.effects.size(); ++k)
        if (const effects::Info* in = env.fx->find(w.names.effects.name(m.effects.at(k).first)))
            for (const std::string& b : in->blocks)
                if (b == action) return true;
    return false;
}

// World._cooldown_scale: slowed makes a cooldown longer, frenzy and fury shorter (for a blow or a shot).
double fx_scale(const Env& env, const World& w, const Warm& m, bool attacking) {
    double k = 1.0;
    if (env.fx == nullptr) return k;
    for (size_t i = 0; i < m.effects.size(); ++i)
        if (const effects::Info* in = env.fx->find(w.names.effects.name(m.effects.at(i).first))) {
            k *= in->slow;
            if (attacking) k *= in->haste;
        }
    return k;
}

CharState& char_state(Zone& z, Runtime& rt, const Env& env, const World& w, size_t row) {
    Hot& h = z.hot[row];
    auto have = rt.chars.find(h.id);
    if (have != rt.chars.end()) {
        cb_fx(have->second.cb, z.warm[row], w);
        return have->second;
    }
    const Warm& m = z.warm[row];
    // A player's record is the character itself; an adventurer's holds it under "character".
    const json::Value* inner = z.cold[row].saved.find("character");
    const json::Value& saved = inner != nullptr ? *inner : z.cold[row].saved;
    CharState cs;
    cs.speak_ready = jint(z.cold[row].saved.find("speak_ready"), 0);
    cs.last_hit = jint(saved.find("last_hit"), -1);
    cs.xp = jint(saved.find("xp"), 0);
    if (const json::Value* nc = saved.find("newcomer")) cs.newcomer = nc->type == json::Value::Type::Bool && nc->b;
    combat::Body& cb = cs.cb;
    cb.is_char = true;
    cb.cls = jstr(saved.find("class_id"));
    cb.race = jstr(saved.find("race_id"));
    cb.level = h.level;
    cb.min_hit = h.min_hit;
    cb.max_hit = h.max_hit;
    cb.armor = h.armor;
    for (size_t k = 0; k < m.skills.size(); ++k) cb.skills[w.names.skills.name(m.skills.at(k).first)] = m.skills.at(k).second;
    for (size_t k = 0; k < m.attrs.size(); ++k) cb.attrs[w.names.attrs.name(m.attrs.at(k).first)] = m.attrs.at(k).second;
    for (size_t k = 0; k < m.equipment.size(); ++k) {
        const std::string& worn = w.names.items.name(m.equipment.at(k).second);
        cb.equipment.emplace_back(w.names.slots.name(m.equipment.at(k).first), worn);
        // Combat.worn_attrs: what the worn pieces add to each attribute
        if (env.combat != nullptr)
            if (const json::Value* item = env.combat->item(worn))
                if (const json::Value* at = item->find("attrs"))
                    for (const auto& kv : at->o) cb.worn[kv.first] += jint(&kv.second);
    }
    upkeep::Body& ub = cs.ub;
    ub.id = h.id;
    ub.level = h.level;
    ub.is_char = true;
    ub.last_fight = jint(saved.find("last_fight"), -100000);
    ub.survival = cb.skills.count("survival") ? cb.skills["survival"] : 0;
    ub.sta_carry = jint(saved.find("sta_carry"), 0);
    ub.meditation = cb.skills.count("meditation") ? cb.skills["meditation"] : 0;
    if (const json::Value* pr = saved.find("practice"))
        for (const auto& kv : pr->o) ub.practice[kv.first] = jint(&kv.second);
    if (const json::Value* sb = saved.find("skill_base"))
        for (const auto& kv : sb->o) ub.skill_base[kv.first] = jint(&kv.second);
    if (const json::Value* tk = saved.find("tokens"))
        for (const auto& kv : tk->o) cs.tokens[std::strtoll(kv.first.c_str(), nullptr, 10)] = {jstr(kv.second.find("kind")), jint(kv.second.find("until"))};
    cb_fx(cs.cb, m, w);
    return rt.chars.emplace(h.id, std::move(cs)).first->second;
}

bool hurt_player_of(const Zone& z, const Runtime& rt, size_t row) {
    auto it = rt.hurt_player.find(z.hot[row].id);
    if (it != rt.hurt_player.end()) return it->second;
    const json::Value* v = z.cold[row].saved.find("hurt_player");
    return v != nullptr && v->type == json::Value::Type::Bool && v->b;
}

namespace {

// World._after for a creature's step.
int64_t after(const Env& env, const Hot& h, int64_t old_at, int64_t n, int64_t zone_step, bool step = true) {
    if (zone_step <= 1) return env.tick + n - (env.turns_open && h.last_turn < env.tick ? 1 : 0);
    if (old_at > env.tick - zone_step) return old_at + n;
    return step ? env.tick - (zone_step - 1) / 2 + n : env.tick - zone_step + 1 + n;
}

// World.try_move for a creature (npc, not ghost, no effects, nothing carried or ridden).
bool try_move(Zone& z, Runtime& rt, const Env& env, const World& w, Hot& h, int64_t dx, int64_t dy, int64_t zone_step) {
    if ((!h.alive && !h.ghost) || env.tick < h.move_at || h.move_delay <= 0) return false;
    const size_t row = size_t(&h - z.hot.data());
    if (fx_blocks(env, w, z.warm[row], "move")) return false;
    if (h.kind != Kind::Npc) {  // a character: the branches of World.try_move that are not built stop the step by name
        if (h.ghost || h.mounted || h.sailing || z.warm[row].gate_at > 0) {
            rt.stopped = "a character that is a ghost, mounted, sailing or in a gate moving";
            return false;
        }
    }
    h.heading_x = int32_t(dx);
    h.heading_y = int32_t(dy);
    const int64_t tx = h.x + dx, ty = h.y + dy;
    const bool inside = tx >= 0 && ty >= 0 && tx < env.width && ty < env.height;
    const uint8_t f = inside ? env.flags[size_t(ty * env.width + tx)] : uint8_t(kBlocked);
    if ((f & kBlocked) && h.kind != Kind::Npc && inside && !rt.occupancy.count(int32_t(ty * env.width + tx))) {
        // water is a road with a boat in the bag (by_boat): not built
        const json::Value* ch = z.cold[row].saved.find("character");
        const json::Value* inv = ch != nullptr ? ch->find("inventory") : nullptr;
        if (inv != nullptr && env.items != nullptr)
            for (const auto& kv : inv->o) {
                const json::Value* it = env.items->find(kv.first);
                const json::Value* boat = it != nullptr ? it->find("boat") : nullptr;
                if (boat != nullptr && boat->type == json::Value::Type::Bool && boat->b) {
                    rt.stopped = "a character with a boat at the water";
                    return false;
                }
            }
    }
    if ((f & kBlocked) || rt.occupancy.count(int32_t(ty * env.width + tx))) return false;
    // Creatures keep out of towns (soldiers to their own side's: not handled, the zone has no faction bodies) and off the ways out.
    if (h.kind == Kind::Npc && (f & kSafe) && (h.hostile || (h.faction >= 0 && h.faction != env.side_faction))) return false;
    if (h.kind == Kind::Npc && (f & kExit)) return false;
    if (h.faction >= 0 && rt.sleepers != nullptr)  // _wake_round wakes the sleepers filed in the buckets round it: a dead body is in none
        for (int32_t id : *rt.sleepers) {
            auto sl = z.slot.find(id);
            if (sl != z.slot.end() && z.hot[size_t(sl->second)].live && z.hot[size_t(sl->second)].alive) rt.stopped = "a soldier moving while others sleep (it wakes the sleepers round it)";
        }
    rt.occupancy.erase(int32_t(h.y * env.width + h.x));
    h.prev_x = h.x;
    h.prev_y = h.y;
    h.x = int32_t(tx);
    h.y = int32_t(ty);
    rt.occupancy[int32_t(ty * env.width + tx)] = h.id;
    file(rt, h);
    const int64_t step_ticks = int64_t(std::llround(double(h.move_delay) * fx_scale(env, w, z.warm[row], false)));
    h.move_at = after(env, h, h.move_at, step_ticks, zone_step);
    h.moved_tick = env.tick;
    if (h.kind != Kind::Npc && h.meditating) h.meditating = false;  // _still_broken(e, "move"): it stands up
    (void)z;
    return true;
}

// Steer.toward / Steer.away over a row (the walker is made from the saved record on first use); the walker's state after is the answer.
steer::Walker& walker_of(Zone& z, Runtime& rt, Hot& h, size_t i) {
    auto wit = rt.walkers.find(h.id);
    if (wit == rt.walkers.end()) wit = rt.walkers.emplace(h.id, steer::walker_from_json(z.cold[i].saved)).first;
    steer::Walker& wk = wit->second;
    wk.id = h.id;
    wk.pos = {h.x, h.y};
    wk.move_at = h.move_at;
    wk.blocked_ticks = h.blocked_ticks;
    return wk;
}

steer::Context steer_context(Zone& z, Runtime& rt, const Env& env, const World& w, Hot& h, int64_t zone_step) {
    steer::Context sc;
    sc.tick = env.tick;
    sc.searches_left = rt.searches_left;
    sc.clear_fn = [&](steer::Vec dir, steer::Vec goal, bool on) {  // Steer._clear
        if (dir.x == 0 && dir.y == 0) return false;
        const int64_t tx = h.x + dir.x, ty = h.y + dir.y;
        if (tx < 0 || ty < 0 || tx >= env.width || ty >= env.height) return false;
        const uint8_t f = env.flags[size_t(ty * env.width + tx)];
        return (steer::Vec{tx, ty} != goal || on) && !(f & kBlocked) && !rt.occupancy.count(int32_t(ty * env.width + tx)) && !(f & kExit);
    };
    sc.move_fn = [&, zone_step](int64_t dx, int64_t dy) { return try_move(z, rt, env, w, h, dx, dy, zone_step); };
    sc.route_fn = [&](steer::Vec goal, int64_t rad) {  // World.find_path
        std::vector<int32_t> occupied;
        occupied.reserve(rt.occupancy.size());
        for (const auto& kv : rt.occupancy) occupied.push_back(kv.first);
        const bool avoid_safe = h.hostile || (h.faction >= 0 && h.faction != env.side_faction);
        std::vector<steer::Vec> route;
        for (const Tile& p : rt.space.find_path(1, {h.x, h.y}, {int(goal.x), int(goal.y)}, int(rad), avoid_safe, true, occupied)) route.push_back({p.x, p.y});
        return route;
    };
    return sc;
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

// Adventurers.restock: its kit again (worn gear, potions, arrows), what it has kept staying. Gear that moves constitution or intelligence
// (refresh_worn) stops the step by name.
void restock(Zone& z, size_t i, Runtime& rt, const Env& env, const World& w) {
    Cold& cd = z.cold[i];
    Warm& m = z.warm[i];
    const json::Value* top = cd.saved.find("mind");
    const json::Value* kit = top != nullptr ? top->find("kit") : nullptr;
    if (kit == nullptr || kit->type != json::Value::Type::Object || kit->o.empty()) return;
    const json::Value* eq = kit->find("equipment");
    if (eq == nullptr || env.combat == nullptr) { rt.stopped = "a kit without equipment"; return; }
    auto moves = [&](const std::string& item) {
        const json::Value* it = env.combat->item(item);
        const json::Value* at = it != nullptr ? it->find("attrs") : nullptr;
        return at != nullptr && (at->find("constitution") != nullptr || at->find("intelligence") != nullptr);
    };
    for (size_t k = 0; k < m.equipment.size(); ++k)
        if (moves(w.names.items.name(m.equipment.at(k).second))) { rt.stopped = "a restock over gear that gives constitution or intelligence"; return; }
    for (const auto& kv : eq->o)
        if (moves(kv.second.s)) { rt.stopped = "a restock of gear that gives constitution or intelligence"; return; }
    CharState& cs = char_state(z, rt, env, w, i);
    m.equipment = SmallMap<Name, Name>();
    cs.cb.equipment.clear();
    cs.cb.worn.clear();
    for (const auto& kv : eq->o) {
        m.equipment.set(nm(w.names.slots, kv.first), nm(w.names.items, kv.second.s));
        cs.cb.equipment.emplace_back(kv.first, kv.second.s);
        if (const json::Value* item = env.combat->item(kv.second.s))
            if (const json::Value* at = item->find("attrs"))
                for (const auto& a : at->o) cs.cb.worn[a.first] += a.second.i;
    }
    auto stock = [&](const char* item, const char* key) {
        const json::Value* n = kit->find(key);
        const int64_t want = n != nullptr ? n->i : 0;
        const int64_t* have = cd.inventory.find(item);
        if (std::string(item) == "red_potion" || want > 0) cd.inventory.set(item, std::max<int64_t>(have != nullptr ? *have : 0, want));
    };
    stock("red_potion", "red");
    stock("blue_potion", "blue");
    stock("arrow", "arrows");
}

// World._tick_respawn_rules for a creature (no zone change).
void tick_respawn(Zone& z, size_t i, Runtime& rt, const Env& env, const World& w) {
    Hot& h = z.hot[i];
    if (env.tick < h.respawn_at) return;
    if (h.kind == Kind::Player) {
        rt.stopped = "a player coming back";
        return;
    }
    int32_t ax = 0, ay = 0;
    bool found;
    if (h.kind == Kind::Npc && env.random_spawns && spawns_anywhere(w, h.template_id)) {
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
    rt.hurt_player[h.id] = false;
    h.hp = h.max_hp;
    h.mana = h.max_mana;
    h.sta = h.max_sta;
    h.x = h.prev_x = ax;
    h.y = h.prev_y = ay;
    h.move_at = h.attack_at = h.cast_at = 0;
    rt.arrived.insert(h.id);
    rt.occupancy[int32_t(ay * env.width + ax)] = h.id;
    file(rt, h);
    if (h.kind == Kind::Adventurer) restock(z, i, rt, env, w);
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

std::string side_group(const std::string& s) {
    if (s == "concord" || s == "host") return s;
    return s == "unsworn" ? "renegade" : "";
}

// Rules.group_of: a character's side, anything else's faction, as a side-group.
std::string group_of(const World& w, const Hot& h) {
    if (h.kind != Kind::Npc) return side_group(h.side >= 0 ? w.sides.name(h.side) : std::string());
    return side_group(h.faction >= 0 ? w.factions.name(h.faction) : std::string());
}

// What a body's effects may be here: every one of content/effects.json but the hide of a body (hidden, veiled: the world's stillness rules).
bool effect_built(const std::string& name) { return name != "hidden" && name != "veiled"; }

// World.apply_effect on a creature's row, through the engine's own rules (the shrug and the share of a boss come from its template).
void apply_effect_row(Zone& z, Runtime& rt, const Env& env, const World& w, Dice& dice, size_t ti, const std::string& effect, int64_t ticks, int64_t power,
                      int32_t source, int64_t stacks, int64_t zone_step) {
    (void)zone_step;
    Hot& t = z.hot[ti];
    Warm& tm = z.warm[ti];
    if (!effect_built(effect)) {
        rt.stopped = "the effect " + effect;
        return;
    }
    if (env.fx == nullptr) {
        rt.stopped = "no effects table";
        return;
    }
    effects::FxBody fb;
    fb.id = t.id;
    fb.hp = t.hp;
    fb.max_hp = t.max_hp;
    fb.alive = t.alive;
    fb.kind = t.kind == Kind::Npc ? "npc" : (t.kind == Kind::Player ? "player" : "adventurer");
    fb.last_turn = t.last_turn;
    for (size_t k = 0; k < tm.effects.size(); ++k) fb.effects[w.names.effects.name(tm.effects.at(k).first)] = tm.effects.at(k).second;
    for (size_t k = 0; k < tm.effect_power.size(); ++k) fb.power[w.names.effects.name(tm.effect_power.at(k).first)] = tm.effect_power.at(k).second;
    for (size_t k = 0; k < tm.effect_source.size(); ++k) fb.source[w.names.effects.name(tm.effect_source.at(k).first)] = tm.effect_source.at(k).second;
    const json::Value* tpl = t.kind == Kind::Npc ? w.npcs.find(w.templates.name(t.template_id)) : nullptr;  // a character takes the whole effect
    auto num = [&](const char* k, double fallback) {
        const json::Value* v = tpl != nullptr ? tpl->find(k) : nullptr;
        return v == nullptr ? fallback : (v->type == json::Value::Type::Int ? double(v->i) : v->d);
    };
    fb.shrug = num("shrug", 0.0);
    fb.control = num("control", t.boss ? 0.5 : 1.0);  // Data.BOSS_EFFECT_SHARE
    rt.sleepers->erase(t.id);  // wake
    if (!effects::apply_effect(*env.fx, dice, env.tick, env.turns_open, fb, effect, ticks, power, source, stacks)) return;
    for (const auto& kv : fb.effects) tm.effects.set(nm(w.names.effects, kv.first), kv.second);
    for (const auto& kv : fb.power) tm.effect_power.set(nm(w.names.effects, kv.first), kv.second);
    for (const auto& kv : fb.source) tm.effect_source.set(nm(w.names.effects, kv.first), kv.second);
}

void kill_character(Zone& z, Runtime& rt, const Env& env, const World& w, Dice& dice, size_t ti, int32_t killer_id);

// World._damage from a bite of an effect (from `source`, a body of the zone; the body itself when that one has left): wake, the threat on the one
// hit (a creature), the fight on and the hit points (a character), and at zero the kill with the striker as its killer.
void damage_row(Zone& z, Runtime& rt, const Env& env, const World& w, Dice& dice, size_t ti, int32_t source, int64_t dmg) {
    Hot& t = z.hot[ti];
    Warm& tm = z.warm[ti];
    rt.sleepers->erase(t.id);
    rt.any_asleep = !rt.sleepers->empty();
    auto sl = z.slot.find(source);
    const bool known = sl != z.slot.end() && z.hot[size_t(sl->second)].live;
    const int32_t from = known ? source : t.id;
    if (t.kind != Kind::Npc) {  // a character: the fight is on (unless it is its own doing), the player is hurt by a creature, the hit points fall
        if (from != t.id) {
            if ((t.hidden && !tm.effects.find(nm(w.names.effects, "veiled"))) || tm.gate_at > 0) {
                rt.stopped = "a character struck while hidden or in a gate";
                return;
            }
            t.meditating = false;  // _still_broken(target, "hit")
            char_state(z, rt, env, w, ti).ub.last_fight = env.tick;
            if (t.kind == Kind::Player && z.hot[size_t(z.slot.at(from))].kind == Kind::Npc) rt.hurt_player[from] = true;
        }
        t.hp -= dmg;
        if (t.hp <= 0) kill_character(z, rt, env, w, dice, ti, from);
        return;
    }
    if (from != t.id) {
        if (int64_t* th = tm.threat.find(from)) *th += dmg * 100;
        else tm.threat.set(from, dmg * 100);
    }
    t.hp -= dmg;
    if (t.hp > 0) return;
    z.asleep.assign(rt.sleepers->begin(), rt.sleepers->end());
    z.rng = int64_t(dice.state());
    const std::string why = kill_creature(z, rt, env, w, t.id, from);
    dice.set_state(uint64_t(z.rng));
    rt.sleepers->clear();
    rt.sleepers->insert(z.asleep.begin(), z.asleep.end());
    rt.any_asleep = !rt.sleepers->empty();
    if (!why.empty()) rt.stopped = why;
}

// World._tick_effects for a creature: each effect's bite (once a second) and its end, in the order they were put on.
void tick_effects_row(Zone& z, Runtime& rt, const Env& env, const World& w, Dice& dice, size_t i, int64_t seconds) {
    Hot& h = z.hot[i];
    Warm& m = z.warm[i];
    std::vector<Name> keys;
    for (size_t k = 0; k < m.effects.size(); ++k) keys.push_back(m.effects.at(k).first);
    for (const Name key : keys) {
        const std::string& effect = w.names.effects.name(key);
        if (!h.alive) return;
        if (!effect_built(effect)) {
            rt.stopped = "the effect " + effect;
            return;
        }
        const effects::Info* info = env.fx != nullptr ? env.fx->find(effect) : nullptr;
        if (info != nullptr && info->regen > 0 && seconds > 0) h.hp = std::min(h.max_hp, h.hp + info->regen * seconds);  // the cook's stew mends each second
        for (int64_t k = 0; info != nullptr && info->dot && k < seconds; ++k) {
            const int64_t* src = m.effect_source.find(key);
            const int64_t* pw = m.effect_power.find(key);
            damage_row(z, rt, env, w, dice, i, src != nullptr ? int32_t(*src) : h.id, std::max<int64_t>(1, pw != nullptr ? *pw : 1));
            if (!rt.stopped.empty() || !h.alive) return;
        }
        if (env.tick < *m.effects.find(key)) continue;
        m.effects.erase(key);
        m.effect_power.erase(key);
        m.effect_source.erase(key);
        if (effect == "paralysed") {  // a hold ends, and no new one for a while
            effects::FxBody fb;
            fb.id = h.id;
            fb.last_turn = h.last_turn;
            m.effects.set(nm(w.names.effects, "steadied"), effects::due(env.tick, env.turns_open, fb, effects::STEADIED_TICKS));
        }
    }
}

// A creature's blow on a creature (World.try_attack, then _damage and, if it kills, _kill): the target is whoever stands on the tile the
// attacker faces. The attacker has no effects and no abilities here (a turn that would use them stops first), the target is not a character.
// Combat.try_raise for one of a character's skills: practice, and a point when enough is earned (the skill is on the row's map too).
void raise_skill(Zone& z, const World& w, size_t row, CharState& cs, const std::string& skill, bool success, bool effort = false) {
    const upkeep::Consts k;
    int64_t v = cs.cb.skills.count(skill) ? cs.cb.skills[skill] : 0;
    const int64_t before = v;
    upkeep::try_raise(k, cs.ub, skill, v, success, effort);
    if (v == before) return;
    if (skill == "survival") cs.ub.survival = v;  // the upkeep reads it from there
    cs.cb.skills[skill] = v;
    z.warm[row].skills.set(nm(w.names.skills, skill), v);
}

// Armies._war_points: a character killed by a character counts in the killer's kill counters (the same victim again within WAR_REPEAT_TICKS does
// not; a renegade killing the faction it left lengthens its pardon). A member of an army (its rank follows its kills) stops the step by name; the
// world's count of such kills (`stats["pvp_kills"]`, for tests and the debug overlay) is not kept.
void war_points(Zone& z, Runtime& rt, const World& w, const Env& env, size_t kr, size_t vr) {
    const Hot& k = z.hot[kr];
    const Hot& v = z.hot[vr];
    json::Value* ch = const_cast<json::Value*>(z.cold[kr].saved.find("character"));
    if (ch == nullptr || ch->type != json::Value::Type::Object) {
        rt.stopped = "a killer without a character record";
        return;
    }
    auto field = [&](const char* key) -> json::Value* {
        for (auto& kv : ch->o)
            if (kv.first == key) return &kv.second;
        ch->o.emplace_back(key, json::Value());
        return &ch->o.back().second;
    };
    json::Value* wk = field("war_kills");
    if (wk->type != json::Value::Type::Object) {
        *wk = json::Value();
        wk->type = json::Value::Type::Object;
    }
    const std::string vkey = std::to_string(v.id);
    json::Value* seen = nullptr;
    for (auto& kv : wk->o)
        if (kv.first == vkey) seen = &kv.second;
    const int64_t last = seen != nullptr ? seen->i : -999999;
    if (seen != nullptr) seen->i = env.tick;
    else wk->o.emplace_back(vkey, json::Value::make_int(env.tick));
    if (env.tick - last < 10 * 60 * env.clock.ticks_per_second) return;  // WAR_REPEAT_TICKS
    auto int_of = [&](const char* key, int64_t def) { const json::Value* f = ch->find(key); return f != nullptr && f->type == json::Value::Type::Int ? f->i : def; };
    auto put = [&](const char* key, int64_t val) { *field(key) = json::Value::make_int(val); };
    auto side_name = [&](const Hot& h) { return h.side >= 0 ? w.sides.name(h.side) : std::string(); };
    const std::string ks = side_name(k), vs = side_name(v);
    auto standing = [](const std::string& side) { return side == "concord" || side == "unsworn" || side == "host"; };
    const json::Value* former = ch->find("former_side");
    const std::string former_side = former != nullptr && former->type == json::Value::Type::String ? former->s : std::string();
    auto grp = [](const std::string& side) { return side == "concord" ? std::string("concord") : std::string("ash"); };
    if (ks == "unsworn" && !former_side.empty() && grp(vs) == grp(former_side)) {
        put("concord_kills", int_of("concord_kills", 0) + 1);
        const int64_t left = int_of("pardon_left", -1);
        if (left > 0) put("pardon_left", std::min(kill::PARDON_MAX_TICKS, left + kill::PARDON_PER_KILL));
    }
    if (standing(ks) && standing(vs) && v.level > k.level - 10) {  // Rules.kill_counts (KILL_GAP)
        if (vs == "unsworn" || vs == "host") put("army_kills", int_of("army_kills", 0) + 1);
        put("ember_kills", int_of("ember_kills", 0) + 1);
    }
    // Armies.sync_rank: a member's rank catches up with its kills (the experience of a rank is a player's: a player's war point stops before this).
    const json::Value* army = ch->find("army");
    if (army != nullptr && army->type == json::Value::Type::String && !army->s.empty()) {
        const bool dawn = army->s == "dawn_guard", ember = army->s == "ember_host";
        const int64_t start = dawn ? 300 : (ember ? 500 : 0);  // Rules.ARMY_START
        const int64_t counted = int_of(dawn ? "army_kills" : (ember ? "ember_kills" : "-"), 0);
        const int64_t r = start == 0 || counted < start ? 0 : std::min<int64_t>(10, 1 + (counted - start) / 100);  // Rules.rank_from_kills (RANK_EVERY, MAX_RANK)
        if (r > int_of("rank", 0)) put("rank", r);
    }
}

// World._kill for an adventurer killed by a creature (_kill_rules, then _adventurer_dies): it joins the dead list, says a word, remembers where and
// to what level it died, and out in the open drops what it carries in a bag. Its coming back and the other killers stop by name.
void kill_character(Zone& z, Runtime& rt, const Env& env, const World& w, Dice& dice, size_t ti, int32_t killer_id) {
    Hot& t = z.hot[ti];
    Warm& tm = z.warm[ti];
    Cold& cd = z.cold[ti];
    auto ks = z.slot.find(killer_id);
    if (t.kind != Kind::Adventurer) { rt.stopped = "the death of a player"; return; }
    if (ks == z.slot.end() || !z.hot[size_t(ks->second)].live) { rt.stopped = "the death of a character killed by a body that has left"; return; }
    if (z.hot[size_t(ks->second)].kind == Kind::Player) { rt.stopped = "the death of a character killed by a player"; return; }
    const json::Value* ch = cd.saved.find("character");
    const json::Value* carry = ch != nullptr ? ch->find("carrying") : nullptr;
    if (carry != nullptr && carry->type == json::Value::Type::String && !carry->s.empty()) { rt.stopped = "the death of a carrier of the Relic"; return; }
    tm.effects.clear();  // _kill_rules: what was on it ends with it
    tm.effect_power.clear();
    tm.effect_source.clear();
    CharState& cs = char_state(z, rt, env, w, ti);
    const Hot& killer = z.hot[size_t(ks->second)];
    t.hp = 0;
    t.alive = false;
    rt.occupancy.erase(int32_t(t.y * env.width + t.x));
    file(rt, t);
    if (killer.kind == Kind::Adventurer && killer.id != t.id) war_points(z, rt, w, env, size_t(ks->second), ti);  // Armies._war_points (_kill_rules, before the death)
    if (!rt.stopped.empty()) return;
    // speak(e, "died")
    const int64_t lines = env.speech != nullptr ? env.speech->lines("died") : 0;
    if (env.tick >= cs.speak_ready && lines > 0) {
        dice.between(0, lines - 1);
        cs.speak_ready = env.tick + kill::SPEAK_EVERY;
    }
    // e.mind["died_at"] = {zone, level, tick}
    json::Value* top = const_cast<json::Value*>(cd.saved.find("mind"));
    json::Value* state = top != nullptr ? const_cast<json::Value*>(top->find("state")) : nullptr;
    if (state == nullptr || state->type != json::Value::Type::Object) { rt.stopped = "an adventurer without a mind record"; return; }
    json::Value died;
    died.type = json::Value::Type::Object;
    died.o.emplace_back("zone", json::Value());
    died.o.back().second.type = json::Value::Type::String;
    died.o.back().second.s = z.name;
    died.o.emplace_back("level", json::Value::make_int(killer.level));
    died.o.emplace_back("tick", json::Value::make_int(env.tick));
    bool had = false;
    for (auto& kv : state->o)
        if (kv.first == "died_at") { kv.second = died; had = true; }
    if (!had) state->o.emplace_back("died_at", died);
    effects::FxBody fb;
    fb.id = t.id;
    fb.last_turn = t.last_turn;
    t.respawn_at = effects::due(env.tick, env.turns_open, fb, 30 * env.clock.ticks_per_second);  // ADVENTURER_RESPAWN_TICKS
    std::vector<int64_t> dead(z.dead.begin(), z.dead.end());
    std::set<int64_t> asleep(z.asleep.begin(), z.asleep.end());
    ground::rest_dead(dead, asleep, z.dead_next, t.id, t.respawn_at);
    z.dead.assign(dead.begin(), dead.end());
    z.asleep.assign(asleep.begin(), asleep.end());
    rt.sleepers->insert(t.id);  // the step's own set: the body rests from now
    rt.any_asleep = true;
    t.activity = -1;
    t.target_id = -1;
    if (auto mi = rt.minds.find(t.id); mi != rt.minds.end()) {  // e.activity = "": its mind starts the next life undecided
        mi->second.d.activity.clear();
        mi->second.d.target_id = -1;
        mi->second.publish_d();
    }
    // Out in the open (not safe ground, or an enemy's town) it drops all it carries and wears but permanent gear, and its purse under 10,000.
    const bool safe = env.flags[size_t(t.y) * size_t(env.width) + size_t(t.x)] & kSafe;
    auto group_of_side = [&](const std::string& side) { return effects::side_group(side); };
    const bool enemy_town = (env.side == "concord" || env.side == "host") && group_of_side(t.side >= 0 ? w.sides.name(t.side) : std::string()) != env.side;
    if (safe && !enemy_town) return;
    auto permanent = [&](const std::string& item) {
        const json::Value* it = env.items != nullptr ? env.items->find(item) : nullptr;
        const json::Value* pm = it != nullptr ? it->find("permanent") : nullptr;
        return pm != nullptr && pm->type == json::Value::Type::Bool && pm->b;
    };
    for (size_t k = 0; k < tm.equipment.size(); ++k) {
        const std::string& worn = w.names.items.name(tm.equipment.at(k).second);
        const json::Value* it = env.combat != nullptr ? env.combat->item(worn) : nullptr;
        const json::Value* at = it != nullptr ? it->find("attrs") : nullptr;
        if (permanent(worn) || (at != nullptr && (at->find("constitution") != nullptr || at->find("intelligence") != nullptr))) {
            rt.stopped = "an adventurer's death with permanent or attribute-giving gear (refresh_worn)";
            return;
        }
    }
    std::vector<std::string> kept;
    for (size_t k = 0; k < cd.inventory.size(); ++k) {
        const std::string item = cd.inventory.at(k).first;
        if (permanent(item)) kept.push_back(item);
    }
    for (size_t k = 0; k < cd.inventory.size(); ++k) {
        const std::string& item = cd.inventory.at(k).first;
        if (!permanent(item)) ground::drop(z, env.tick, t.x, t.y, item, cd.inventory.at(k).second, 0);
    }
    SmallMap<std::string, int64_t> left;
    for (const std::string& item : kept) left.set(item, *cd.inventory.find(item));
    cd.inventory = left;
    for (size_t k = 0; k < tm.equipment.size(); ++k) ground::drop(z, env.tick, t.x, t.y, w.names.items.name(tm.equipment.at(k).second), 1, 0);
    tm.equipment = SmallMap<Name, Name>();
    cs.cb.equipment.clear();
    cs.cb.worn.clear();
    json::Value* gold = const_cast<json::Value*>(ch != nullptr ? ch->find("gold") : nullptr);
    if (gold != nullptr && gold->type == json::Value::Type::Int && gold->i > 0 && gold->i < 10000) {
        ground::drop(z, env.tick, t.x, t.y, "", 0, gold->i);
        gold->i = 0;
    }
    if (Pile* p = ground::find(z, t.x, t.y)) {
        p->bag = true;
        p->expires = -1;
    }
}

// Memory.note on an adventurer's saved mind: `people` {id: -100..100}, at most 8; the entry nearest zero (then the lowest id) makes room.
void memory_note(Zone& z, size_t row, int64_t other, int64_t amount) {
    json::Value* top = const_cast<json::Value*>(z.cold[row].saved.find("mind"));
    if (top == nullptr || top->type != json::Value::Type::Object) return;
    json::Value* mind = const_cast<json::Value*>(top->find("state"));  // Entity.mind is the record's `state`
    if (mind == nullptr || mind->type != json::Value::Type::Object) return;
    json::Value* people = const_cast<json::Value*>(mind->find("people"));
    if (people == nullptr) {
        mind->o.emplace_back("people", json::Value());
        people = &mind->o.back().second;
        people->type = json::Value::Type::Object;
    }
    const std::string key = std::to_string(other);
    json::Value* have = nullptr;
    for (auto& kv : people->o)
        if (kv.first == key) have = &kv.second;
    if (have == nullptr && people->o.size() >= 8) {
        size_t drop = 0;
        for (size_t k = 1; k < people->o.size(); ++k) {
            const int64_t a = std::llabs(people->o[k].second.i), b = std::llabs(people->o[drop].second.i);
            if (a < b || (a == b && std::strtoll(people->o[k].first.c_str(), nullptr, 10) < std::strtoll(people->o[drop].first.c_str(), nullptr, 10))) drop = k;
        }
        people->o.erase(people->o.begin() + long(drop));
    }
    if (have == nullptr) {
        people->o.emplace_back(key, json::Value::make_int(0));
        have = &people->o.back().second;
    }
    have->i = std::clamp<int64_t>(have->i + amount, -100, 100);
}

// World.next_blow_is: whether the body's next blow or shot is readied as `what` and still in time; a stale one is dropped.
bool next_blow_is(Zone& z, const Env& env, const World& w, size_t row, const char* what) {
    Warm::NextBlow& nb = z.warm[row].next_blow;
    if (nb.what < 0) return false;
    if (env.tick > nb.until || nb.left <= 0) {
        nb = Warm::NextBlow{};
        return false;
    }
    return w.names.blows.name(nb.what) == what;
}

// World._spend_next_blow.
void spend_next_blow(Zone& z, size_t row) {
    Warm::NextBlow& nb = z.warm[row].next_blow;
    if (--nb.left <= 0) nb = Warm::NextBlow{};
}

// A creature as the defender of a blow: its skills, family, level, hits, armour and the effects that change a blow (a ward's power).
combat::Body creature_defender(const Zone& z, const World& w, size_t ti) {
    const Hot& t = z.hot[ti];
    const Warm& tm = z.warm[ti];
    combat::Body defender;
    for (size_t k = 0; k < tm.skills.size(); ++k) defender.skills[w.names.skills.name(tm.skills.at(k).first)] = tm.skills.at(k).second;
    defender.is_char = false;
    defender.family = t.family >= 0 ? w.families.name(t.family) : std::string();
    defender.level = t.level;
    defender.min_hit = t.min_hit;
    defender.max_hit = t.max_hit;
    defender.armor = t.armor;
    for (size_t k = 0; k < tm.effects.size(); ++k) {
        const Name n = tm.effects.at(k).first;
        defender.effects.push_back(w.names.effects.name(n));
        if (const int64_t* pw = tm.effect_power.find(n)) defender.effect_power[w.names.effects.name(n)] = *pw;
    }
    return defender;
}

// What _damage does for a character's blow or shot that landed on `ti` (a creature or a character): wake, last fight, threat, the claim, the blow
// remembered, the hit points and, at zero, the kill.
void land_blow_char(Zone& z, Runtime& rt, const Env& env, const World& w, Dice& dice, size_t si, size_t ti, int64_t dmg) {
    Hot& s = z.hot[si];
    Hot& t = z.hot[ti];
    Warm& tm = z.warm[ti];
    const bool tchar = t.kind != Kind::Npc;
    CharState& cs = char_state(z, rt, env, w, si);
    CharState* tcs = tchar ? &char_state(z, rt, env, w, ti) : nullptr;
    // _damage: wake, last fight, threat, the claim, the blow remembered, the hit points.
    rt.sleepers->erase(t.id);
    rt.any_asleep = !rt.sleepers->empty();
    if (tchar) t.meditating = false;  // _still_broken(target, "hit")
    cs.ub.last_fight = env.tick;
    cs.last_hit = t.id;
    s.last_hit_tick = env.tick;
    if (tchar) {
        tcs->ub.last_fight = env.tick;
        if (int64_t* th = tm.threat.find(s.id)) *th += dmg * 100;
        else tm.threat.set(s.id, dmg * 100);
        memory_note(z, ti, s.id, -60);  // a character striking an adventurer is remembered
    } else if (int64_t* th = tm.threat.find(s.id)) {
        *th += dmg * 100;
    } else {
        tm.threat.set(s.id, dmg * 100);
    }
    if (tchar) {
        t.hp -= dmg;
        if (t.hp <= 0) kill_character(z, rt, env, w, dice, ti, s.id);
        return;
    }
    if (t.faction < 0) {
        auto owner = t.claimed_by >= 0 ? z.slot.find(int32_t(t.claimed_by)) : z.slot.end();
        if (owner == z.slot.end() || !z.hot[size_t(owner->second)].live || !z.hot[size_t(owner->second)].alive) t.claimed_by = s.id;
    } else if (side_group(w.factions.name(t.faction)) == side_group(s.side >= 0 ? w.sides.name(s.side) : std::string())) {
        // FACTIONS 8 and 11: a blow on a soldier of its own side costs reputation and makes a renegade (the world's; can_harm lets only a player do it).
        rt.stopped = "a character striking a soldier of its own side (reputation, renegade)";
        return;
    }
    // A soldier of another side: no claim (only a creature without a faction is claimed), the hit points fall like a creature's.
    t.hp -= dmg;
    if (t.hp > 0) return;
    z.asleep.assign(rt.sleepers->begin(), rt.sleepers->end());
    z.rng = int64_t(dice.state());
    const std::string why = kill_creature(z, rt, env, w, t.id, s.id);
    dice.set_state(uint64_t(z.rng));
    rt.sleepers->clear();
    rt.sleepers->insert(z.asleep.begin(), z.asleep.end());
    rt.any_asleep = !rt.sleepers->empty();
    if (!why.empty()) rt.stopped = why;
}

// World.try_attack for a character striking a creature (the target a character, a stabbing or paralysing blow, a readied blow, a hidden
// attacker and a kill are not built: they stop the step by name). Combat's skill raises and the dice come in GDScript's order.
void try_attack_char(Zone& z, Runtime& rt, const Env& env, const World& w, Dice& dice, size_t si, int64_t zone_step) {
    Hot& s = z.hot[si];
    if (!s.alive || env.tick < s.attack_at) return;
    if (env.combat == nullptr) {
        rt.stopped = "no combat tables";
        return;
    }
    CharState& cs = char_state(z, rt, env, w, si);
    const std::string* weapon = cs.cb.worn_in("weapon");
    const json::Value* wi = weapon != nullptr ? env.combat->item(*weapon) : nullptr;
    auto flag = [&](const json::Value* v, const char* k) {
        const json::Value* f = v != nullptr ? v->find(k) : nullptr;
        return f != nullptr && f->type == json::Value::Type::Bool && f->b;
    };
    if (fx_blocks(env, w, z.warm[si], "attack")) return;
    if (flag(wi, "ranged")) {  // "A bow is no use up close"
        s.attack_at = after(env, s, s.attack_at, ATTACK_DELAY / 2, zone_step, false);
        return;
    }
    s.attack_at = after(env, s, s.attack_at, int64_t(std::llround(double(s.attack_delay) * fx_scale(env, w, z.warm[si], true))), zone_step, false);
    if (s.sta < 5) return;  // ATTACK_STAMINA
    s.sta -= 5;
    raise_skill(z, w, si, char_state(z, rt, env, w, si), "survival", true, true);  // R8b: effort trains Survival, a quarter of a blow
    if (s.hidden || z.warm[si].gate_at > 0) {
        rt.stopped = "a character that strikes while hidden or in a gate";
        return;
    }
    s.meditating = false;  // _act_breaks_stillness
    auto occ = rt.occupancy.find(int32_t((s.y + s.heading_y) * env.width + s.x + s.heading_x));
    if (occ == rt.occupancy.end()) return;
    const size_t ti = size_t(z.slot.at(occ->second));
    Hot& t = z.hot[ti];
    if (!t.alive) return;
    const senses::Area ar{&w, &z, &env, &rt, env.beginner};
    if (!senses::can_harm(ar, si, ti) || senses::peaceful(ar, si, ti)) return;
    const bool tchar = t.kind != Kind::Npc;
    CharState* tcs = tchar ? &char_state(z, rt, env, w, ti) : nullptr;
    if (tchar) {  // the reactions of a blow between characters: only the plain ones are built
        const std::string sa = s.side >= 0 ? w.sides.name(s.side) : std::string(), sb = t.side >= 0 ? w.sides.name(t.side) : std::string();
        if (sa == "concord" && sb == "concord") rt.stopped = "a blow between two of the Concord (a renegade: only a player strikes its own)";
        else if (s.group >= 0 && s.group == t.group) rt.stopped = "a blow on a teammate (betrayal)";
        else if (t.hidden || z.warm[ti].gate_at > 0) rt.stopped = "a blow on a character who is hidden or in a gate";
        else if (t.kind == Kind::Player) rt.stopped = "a blow on a player";
        else
            for (size_t k = 0; k < z.warm[ti].effects.size(); ++k)
                if (!effect_built(w.names.effects.name(z.warm[ti].effects.at(k).first))) rt.stopped = "the effect " + w.names.effects.name(z.warm[ti].effects.at(k).first);
        if (!rt.stopped.empty()) return;
    }
    const json::Value* cls = env.combat->klass(cs.cb.cls);
    const bool unarmed = combat::is_unarmed(*env.combat, cs.cb);
    combat::Body defender;
    if (tchar) {
        defender = tcs->cb;
    } else {
        defender = creature_defender(z, w, ti);
    }
    int64_t dmg = combat::roll_melee(*env.combat, dice, cs.cb, defender);
    int64_t dmg_stab = -1;
    raise_skill(z, w, si, cs, unarmed ? "brawling" : "melee", dmg >= 0);
    if (tchar) raise_skill(z, w, ti, *tcs, "evasion", dmg < 0);  // every blow aimed at a character trains its Tactics; a dodge teaches most
    if (dmg < 0) return;  // a miss (its event is not built: E7b)
    if (tchar) {  // a blow that would land can still be stopped on a shield
        const double guard = combat::block_chance(*env.combat, tcs->cb);
        if (guard > 0.0) {
            const double roll = dice.unit();
            const bool stopped = roll < guard;
            raise_skill(z, w, ti, *tcs, "defense", stopped);
            if (stopped) return;
        }
    }
    // Combat.stab_chance: a stabbing weapon sometimes strikes deep (Stabbing is a skill: practice on every blow).
    if (flag(wi, "stab")) {
        auto dbl = [](const json::Value* v, double fallback) { return v == nullptr ? fallback : v->type == json::Value::Type::Int ? double(v->i) : v->d; };
        const int64_t skill = std::min<int64_t>(cs.cb.skills.count("stabbing") ? cs.cb.skills["stabbing"] : 0, 100);
        const double chance = 0.04 + double(skill) * 0.0025 + double(std::max<int64_t>(0, s.level - 1)) * 0.001;
        const double deep = std::min(chance * dbl(env.stab_aptitude != nullptr ? env.stab_aptitude->find(cs.cb.cls) : nullptr, 0.6), 0.45);
        const double roll = dice.unit();
        const bool stabbed = roll < deep;
        raise_skill(z, w, si, cs, "stabbing", stabbed);
        if (stabbed) {
            const json::Value* mods = cls != nullptr ? cls->find("mods") : nullptr;
            dmg_stab = int64_t(double(dmg) * 1.6 * dbl(mods != nullptr ? mods->find("stab_damage") : nullptr, 1.0));
        }
    }
    if (dmg_stab >= 0) dmg = dmg_stab;
    double stun = 0.0;
    if (unarmed && flag(cls, "paralyse")) {
        const int64_t skill = std::min<int64_t>(cs.cb.skills.count("brawling") ? cs.cb.skills["brawling"] : 0, 100);
        stun = std::min(0.05 + double(skill) * 0.002 + double(std::max<int64_t>(0, s.level - 1)) * 0.002, 0.35);
    }
    land_blow_char(z, rt, env, w, dice, si, ti, dmg);
    if (!rt.stopped.empty()) return;
    // Blessed Edge: the next blow that lands disarms its target (the stale check runs whether or not the target lives).
    if (next_blow_is(z, env, w, si, "disarm") && z.hot[ti].alive) {
        const int64_t disarm_ticks = z.warm[si].next_blow.ticks;
        spend_next_blow(z, si);
        ++rt.cast_kinds["disarm"];
        apply_effect_row(z, rt, env, w, dice, ti, "disarmed", disarm_ticks, 0, s.id, 1, zone_step);
    }
    // Eclipse Fist: the next fist blow that lands surely paralyses; a class of fists (the gladiator) paralyses now and then (Combat.paralyse_chance).
    if (unarmed && next_blow_is(z, env, w, si, "eclipse")) {
        spend_next_blow(z, si);
        stun = 1.0;
    }
    if (stun > 0.0 && z.hot[ti].alive && dice.unit() < stun) {
        ++rt.cast_kinds["paralyse"];
        apply_effect_row(z, rt, env, w, dice, ti, "paralysed", 60, 0, s.id, 1, zone_step);  // Data.PARALYSE_TICKS
    }
}

// World.try_shoot for a character with a bow at the body on tile (tx, ty): true when the shot left the bow (it may still miss or be stopped on a
// shield). Its event is not built (E7b); a readied blow (Piercing Shot) and a stillness to break stop by name.
bool try_shoot_char(Zone& z, Runtime& rt, const Env& env, const World& w, Dice& dice, size_t si, int64_t tx, int64_t ty, int64_t zone_step) {
    Hot& s = z.hot[si];
    if (!s.alive || env.tick < s.attack_at || env.combat == nullptr || env.items == nullptr) return false;
    if (fx_blocks(env, w, z.warm[si], "shoot")) return false;
    CharState& cs = char_state(z, rt, env, w, si);
    const std::string* weapon = cs.cb.worn_in("weapon");
    const json::Value* bow = weapon != nullptr ? env.items->find(*weapon) : nullptr;
    auto flag = [&](const json::Value* v, const char* k) {
        const json::Value* f = v != nullptr ? v->find(k) : nullptr;
        return f != nullptr && f->type == json::Value::Type::Bool && f->b;
    };
    if (!flag(bow, "ranged")) return false;
    auto occ = rt.occupancy.find(int32_t(ty * env.width + tx));
    if (occ == rt.occupancy.end()) return false;
    const size_t ti = size_t(z.slot.at(occ->second));
    Hot& t = z.hot[ti];
    if (!t.alive) return false;
    const senses::Area ar{&w, &z, &env, &rt, env.beginner};
    if (!senses::can_harm(ar, si, ti)) return false;
    const std::string ammo = bow->find("ammo")->s;
    Cold& cd = z.cold[si];
    const int64_t* have = cd.inventory.find(ammo);
    if (have == nullptr || *have <= 0) return false;
    const json::Value* range = bow->find("range");
    if (std::max(std::abs(s.x - tx), std::abs(s.y - ty)) > (range->type == json::Value::Type::Int ? range->i : int64_t(range->d))) return false;
    if (!rt.space.has_los(1, {s.x, s.y}, {int32_t(tx), int32_t(ty)})) return false;
    if (senses::peaceful(ar, si, ti)) return false;
    if (s.sta < 5) return false;  // ATTACK_STAMINA
    if (s.hidden || z.warm[si].gate_at > 0) {
        rt.stopped = "a character that shoots while hidden or in a gate";
        return false;
    }
    s.meditating = false;  // _act_breaks_stillness
    s.sta -= 5;
    raise_skill(z, w, si, char_state(z, rt, env, w, si), "survival", true, true);  // R8b
    s.attack_at = after(env, s, s.attack_at, int64_t(std::llround(double(ATTACK_DELAY) * fx_scale(env, w, z.warm[si], true))), zone_step, false);
    if (*have > 1) cd.inventory.set(ammo, *have - 1);
    else cd.inventory.erase(ammo);
    const int64_t dx = tx - s.x, dy = ty - s.y;
    if (std::abs(dx) >= std::abs(dy)) { s.heading_x = int32_t(dx > 0) - int32_t(dx < 0); s.heading_y = 0; }
    else { s.heading_x = 0; s.heading_y = int32_t(dy > 0) - int32_t(dy < 0); }
    const bool tchar = t.kind != Kind::Npc;
    CharState* tcs = tchar ? &char_state(z, rt, env, w, ti) : nullptr;
    combat::Body defender;
    if (tchar) {
        defender = tcs->cb;
    } else {
        defender = creature_defender(z, w, ti);
    }
    const bool pierce = next_blow_is(z, env, w, si, "pierce");  // Piercing Shot: the next shot that lands ignores armour
    const int64_t dmg = combat::roll_shot(*env.combat, dice, cs.cb, defender, ammo, pierce);
    if (pierce && dmg >= 0) spend_next_blow(z, si);
    raise_skill(z, w, si, cs, "archery", dmg >= 0);
    if (dmg < 0) return true;  // a miss (its event is not built: E7b)
    if (tchar) {  // _shield_stops
        const double guard = combat::block_chance(*env.combat, tcs->cb);
        if (guard > 0.0) {
            const double roll = dice.unit();
            const bool stopped = roll < guard;
            raise_skill(z, w, ti, *tcs, "defense", stopped);
            if (stopped) return true;
        }
    }
    land_blow_char(z, rt, env, w, dice, si, ti, dmg);
    return true;
}

// What World.knows / spells_of say: the class's spells, then the ones it learned (the record's `learned`).
std::vector<std::string> spells_of_char(const Zone& z, const Env& env, size_t row, const std::string& cls) {
    std::vector<std::string> out;
    if (env.item_table != nullptr)
        if (const items::ClassInfo* k = env.item_table->klass(cls)) out = k->spells;
    const json::Value* ch = z.cold[row].saved.find("character");
    const json::Value* learned = ch != nullptr ? ch->find("learned") : nullptr;
    if (learned != nullptr && learned->type == json::Value::Type::Array)
        for (const json::Value& v : learned->a)
            if (std::find(out.begin(), out.end(), v.s) == out.end()) out.push_back(v.s);
    return out;
}

// The body a cast reads and writes (sim/recorder.gd cast_body), built from the rows (a character's record or a creature's row).
spells::Body spell_body(Zone& z, Runtime& rt, const Env& env, const World& w, size_t row) {
    Hot& h = z.hot[row];
    Warm& m = z.warm[row];
    spells::Body b;
    if (h.kind != Kind::Npc) {
        CharState& cs = char_state(z, rt, env, w, row);
        b.cb = cs.cb;
        b.cb.practice = cs.ub.practice;
        b.class_id = cs.cb.cls;
        const json::Value* ch = z.cold[row].saved.find("character");
        auto map_of = [&](const char* key) {
            std::map<std::string, int64_t> out;
            const json::Value* v = ch != nullptr ? ch->find(key) : nullptr;
            if (v != nullptr && v->type == json::Value::Type::Object)
                for (const auto& kv : v->o) out[kv.first] = jint(&kv.second);
            return out;
        };
        b.spell_ready = map_of("spell_ready");
        b.skill_base = map_of("skill_base");
        const json::Value* carry = ch != nullptr ? ch->find("carrying") : nullptr;
        b.carries_relic = carry != nullptr && carry->type == json::Value::Type::String && !carry->s.empty();
        b.learned.clear();
        if (const json::Value* l = ch != nullptr ? ch->find("learned") : nullptr)
            if (l->type == json::Value::Type::Array)
                for (const json::Value& v : l->a) b.learned.push_back(v.s);
        // Spells known but above the Magic gate stay castable (Entity.from_dict: "grandfathered").
        for (const std::string& id : spells_of_char(z, env, row, b.class_id)) {
            const json::Value* sp = env.spells != nullptr ? env.spells->find(true, id) : nullptr;
            const json::Value* mg = sp != nullptr ? sp->find("magic") : nullptr;
            const int64_t skill = b.cb.skills.count("magic") ? b.cb.skills["magic"] : 0;
            if (mg != nullptr && skill < jint(mg) && std::find(b.grandfathered.begin(), b.grandfathered.end(), id) == b.grandfathered.end()) b.grandfathered.push_back(id);
        }
    } else {
        for (size_t k = 0; k < m.skills.size(); ++k) b.cb.skills[w.names.skills.name(m.skills.at(k).first)] = m.skills.at(k).second;
        b.cb.is_char = false;
        b.cb.family = h.family >= 0 ? w.families.name(h.family) : std::string();
        b.cb.level = h.level;
        b.cb.min_hit = h.min_hit;
        b.cb.max_hit = h.max_hit;
        b.cb.armor = h.armor;
        const json::Value* tpl = w.npcs.find(w.templates.name(h.template_id));
        b.ward = jint(tpl != nullptr ? tpl->find("ward") : nullptr, 0);
    }
    b.fx.id = h.id;
    b.fx.hp = h.hp;
    b.fx.max_hp = h.max_hp;
    b.fx.alive = h.alive;
    b.fx.kind = h.kind == Kind::Npc ? "npc" : (h.kind == Kind::Player ? "player" : "adventurer");
    b.fx.last_turn = h.last_turn;
    b.fx.hidden = h.hidden;
    b.fx.meditating = h.meditating;
    for (size_t k = 0; k < m.effects.size(); ++k) b.fx.effects[w.names.effects.name(m.effects.at(k).first)] = m.effects.at(k).second;
    for (size_t k = 0; k < m.effect_power.size(); ++k) b.fx.power[w.names.effects.name(m.effect_power.at(k).first)] = m.effect_power.at(k).second;
    for (size_t k = 0; k < m.effect_source.size(); ++k) b.fx.source[w.names.effects.name(m.effect_source.at(k).first)] = m.effect_source.at(k).second;
    b.mana = h.mana;
    b.max_mana = h.max_mana;
    b.cast_at = h.cast_at;
    b.sta = h.sta;
    b.max_sta = h.max_sta;
    return b;
}

// The skills a cast raised (and the practice) go back to a character's rows.
void spell_skills_back(Zone& z, Runtime& rt, const Env& env, const World& w, size_t row, const spells::Body& b) {
    if (z.hot[row].kind == Kind::Npc) return;
    CharState& cs = char_state(z, rt, env, w, row);
    for (const auto& kv : b.cb.skills)
        if (!cs.cb.skills.count(kv.first) || cs.cb.skills[kv.first] != kv.second) {
            cs.cb.skills[kv.first] = kv.second;
            z.warm[row].skills.set(nm(w.names.skills, kv.first), kv.second);
            if (kv.first == "survival") cs.ub.survival = kv.second;  // a technique's stamina trained it (R8)
        }
    cs.ub.practice = b.cb.practice;
}

// What a cast changed of a body goes back to the rows: mana, the shared cooldown, a skill raised and its practice.
void spell_write_back(Zone& z, Runtime& rt, const Env& env, const World& w, size_t row, const spells::Body& b) {
    Hot& h = z.hot[row];
    if (h.kind == Kind::Npc) return;
    h.mana = b.mana;
    h.sta = b.sta;  // a technique is paid in stamina
    h.cast_at = b.cast_at;
    h.hp = b.fx.hp;
    h.meditating = b.fx.meditating;  // a cast breaks the stillness
    Warm& m = z.warm[row];
    for (const auto& kv : b.fx.effects) {  // an effect cured is gone, one the cast put on stays (the effect callbacks write the rows directly)
        const Name n = nm(w.names.effects, kv.first);
        if (m.effects.find(n) == nullptr) m.effects.set(n, kv.second);
    }
    for (size_t k = m.effects.size(); k-- > 0;) {
        const Name n = m.effects.at(k).first;
        if (!b.fx.effects.count(w.names.effects.name(n))) {
            m.effects.erase(n);
            m.effect_power.erase(n);
            m.effect_source.erase(n);
        }
    }
    spell_skills_back(z, rt, env, w, row, b);
    // The spells on a cooldown of their own (World._pay_spell writes e.spell_ready[id]).
    if (json::Value* ch = const_cast<json::Value*>(z.cold[row].saved.find("character")); ch != nullptr && ch->type == json::Value::Type::Object) {
        json::Value* sr = nullptr;
        for (auto& kv : ch->o)
            if (kv.first == "spell_ready") sr = &kv.second;
        if (sr == nullptr) {
            ch->o.emplace_back("spell_ready", json::Value());
            sr = &ch->o.back().second;
        }
        if (sr->type != json::Value::Type::Object) {
            *sr = json::Value();
            sr->type = json::Value::Type::Object;
        }
        for (const auto& want : b.spell_ready) {
            json::Value* slot = nullptr;
            for (auto& kv : sr->o)
                if (kv.first == want.first) slot = &kv.second;
            if (slot == nullptr) {
                sr->o.emplace_back(want.first, json::Value());
                slot = &sr->o.back().second;
            }
            *slot = json::Value::make_int(want.second);
        }
    }
}

// Combat.meets_gate: the Magic skill and level for a mana spell (a spell above the gate stays castable if grandfathered), the level for the rest.
bool gate_ok(const spells::Body& b, const json::Value& sp, const std::string& id) {
    const int64_t level = jint(sp.find("level"), 1);
    if (sp.find("magic") == nullptr) return b.cb.level >= level;
    const int64_t magic = b.cb.skills.count("magic") ? b.cb.skills.at("magic") : 0;
    return std::find(b.grandfathered.begin(), b.grandfathered.end(), id) != b.grandfathered.end() || (magic >= jint(sp.find("magic")) && b.cb.level >= level);
}

bool flag_of(const json::Value& sp, const char* key) {
    const json::Value* f = sp.find(key);
    return f != nullptr && f->type == json::Value::Type::Bool && f->b;
}

// Fight._can_cast: the gate, the mana, the reach (for a spell with a range) and the clock (its own cooldown, or the shared one).
bool can_cast_char(const spells::Body& b, const json::Value& sp, const std::string& id, int64_t far, int64_t tick) {
    const int64_t ready_at = flag_of(sp, "own_cooldown") ? (b.spell_ready.count(id) ? b.spell_ready.at(id) : 0) : b.cast_at;
    const int64_t cost = sp.find("mana_pct") != nullptr ? std::max<int64_t>(1, b.max_mana * jint(sp.find("mana_pct")) / 100) : jint(sp.find("mana"));
    return gate_ok(b, sp, id) && b.mana >= cost && (sp.find("range") == nullptr || far <= jint(sp.find("range"))) && tick >= ready_at;
}

// Fight._remembered_spell / attack_spell: the strongest bolt it may cast, "" for none.
std::string attack_spell_char(Zone& z, Runtime& rt, const Env& env, const World& w, size_t row) {
    const spells::Body b = spell_body(z, rt, env, w, row);
    std::string best;
    for (const std::string& id : spells_of_char(z, env, row, b.class_id)) {
        const json::Value* sp = env.spells->find(true, id);
        if (sp == nullptr) continue;
        const json::Value* kind = sp->find("kind");
        if (kind == nullptr || kind->s != "bolt" || flag_of(*sp, "own_cooldown") || !gate_ok(b, *sp, id)) continue;
        if (best.empty() || jint(sp->find("max")) > jint(env.spells->find(true, best)->find("max"))) best = id;
    }
    return best;
}

// Fight._opener: a ward or aura to open with, a bolt on its own cooldown, an area spell on three foes, a snare on a runner, a bind on a caster.
// "" for none; what is found but not built stops the step by name when it is cast.
std::string opener_char(Zone& z, Runtime& rt, const Env& env, const World& w, size_t row, size_t trow, int64_t far) {
    const spells::Body b = spell_body(z, rt, env, w, row);
    const std::vector<std::string> list = spells_of_char(z, env, row, b.class_id);
    for (const std::string& id : list) {
        const json::Value* sp = env.spells->find(true, id);
        if (sp == nullptr) continue;
        const json::Value* kind = sp->find("kind");
        if (kind == nullptr || (kind->s != "ward" && kind->s != "aura") || sp->find("sta") != nullptr || !can_cast_char(b, *sp, id, far, env.tick)) continue;
        std::string gives;
        if (const json::Value* ef = sp->find("effect")) gives = ef->s;
        else if (const json::Value* efs = sp->find("effects"); efs != nullptr && !efs->a.empty()) gives = efs->a[0].a[0].s;
        if (!gives.empty() && b.fx.effects.count(gives)) continue;
        if (sp->find("next_blow") != nullptr && z.warm[row].next_blow.what >= 0) continue;
        return id;
    }
    for (const std::string& id : list) {
        const json::Value* sp = env.spells->find(true, id);
        if (sp == nullptr) continue;
        const json::Value* kind = sp->find("kind");
        if (kind != nullptr && kind->s == "bolt" && flag_of(*sp, "own_cooldown") && can_cast_char(b, *sp, id, far, env.tick)) return id;
    }
    for (const std::string& id : list) {
        const json::Value* sp = env.spells->find(true, id);
        const json::Value* kind = sp != nullptr ? sp->find("kind") : nullptr;
        if (kind == nullptr || kind->s != "area" || !can_cast_char(b, *sp, id, far, env.tick)) continue;
        // _foes_near: the bodies within the radius of the target it may harm and that are no friends.
        const senses::Area ar{&w, &z, &env, &rt, env.beginner};
        const Hot& me = z.hot[row];
        const std::string mine = me.side >= 0 ? w.sides.name(me.side) : std::string();
        int64_t n = 0;
        for (size_t k = 0; k < z.hot.size(); ++k) {
            const Hot& c = z.hot[k];
            if (!c.live || !c.alive || k == row || std::max(std::abs(c.x - z.hot[trow].x), std::abs(c.y - z.hot[trow].y)) > jint(sp->find("radius"))) continue;
            if (!senses::can_harm(ar, row, k)) continue;
            const std::string theirs = c.side >= 0 ? w.sides.name(c.side) : std::string();
            const bool friend_ = !c.ghost && c.kind != Kind::Npc && (mine == theirs || ((mine == "host" || mine == "unsworn") && (theirs == "host" || theirs == "unsworn")));
            if (!friend_) ++n;
        }
        if (n >= 3) return id;
    }
    const Hot& t = z.hot[trow];
    const Warm& tm = z.warm[trow];
    auto has_fx = [&](const char* name) { return tm.effects.find(nm(w.names.effects, name)) != nullptr; };
    auto can = [&](const char* id) {
        const json::Value* sp = env.spells->find(true, id);
        return sp != nullptr && std::find(list.begin(), list.end(), id) != list.end() && can_cast_char(b, *sp, id, far, env.tick);
    };
    if (t.activity >= 0 && w.activities.name(t.activity) == "flee" && !has_fx("rooted") && can("snare")) return "snare";
    if (t.kind != Kind::Npc && t.max_mana > 0 && env.tick >= t.cast_at && !has_fx("paralysed") && !has_fx("steadied") && can("bind")) return "bind";
    return "";
}

// World.try_cast for a character, for the kinds built: a bolt at the body on tile (tx, ty). True when the spell went off. The rest stop by name.
bool try_cast_char(Zone& z, Runtime& rt, const Env& env, const World& w, Dice& dice, size_t si, const std::string& id, int64_t tx, int64_t ty,
                   int64_t zone_step) {
    Hot& s = z.hot[si];
    if (!s.alive || env.spells == nullptr || env.item_table == nullptr || env.combat == nullptr) return false;
    const json::Value* sp = env.spells->find(true, id);
    if (sp == nullptr) return false;
    const json::Value* kind = sp->find("kind");
    const bool built = kind != nullptr && (kind->s == "bolt" || kind->s == "heal" || kind->s == "cure" || kind->s == "hold" || kind->s == "ward" || kind->s == "aura" || kind->s == "area" || kind->s == "blow");
    if (!built) {
        // What stops a cast whatever its aim: the checks every spell shares fail before anything is done, so only a spell that would go off stops.
        spells::Body probe = spell_body(z, rt, env, w, si);
        const items::ClassInfo* kl = env.item_table->klass(probe.class_id);
        const bool knows = (kl != nullptr && std::find(kl->spells.begin(), kl->spells.end(), id) != kl->spells.end()) ||
                           std::find(probe.learned.begin(), probe.learned.end(), id) != probe.learned.end();
        if (!knows) return false;
        rt.stopped = "a spell of the kind " + (kind != nullptr ? kind->s : std::string("?")) + " (" + id + ")";
        return false;
    }
    if (s.hidden || z.warm[si].gate_at > 0) {
        rt.stopped = "a cast while hidden or in a gate";
        return false;
    }
    spells::Body caster = spell_body(z, rt, env, w, si);
    spells::Context ctx;
    ctx.tick = env.tick;
    ctx.zone_step = zone_step;
    ctx.turns_open = env.turns_open;
    // World._foe_target: a body of the tile the caster may harm, in reach, in the open (not the town's peace) and in sight.
    size_t ti = 0;
    bool have_target = false;
    auto occ = rt.occupancy.find(int32_t(ty * env.width + tx));
    if (occ != rt.occupancy.end()) {
        ti = size_t(z.slot.at(occ->second));
        const senses::Area ar{&w, &z, &env, &rt, env.beginner};
        const Hot& t = z.hot[ti];
        const json::Value* rg = sp->find("range");
        have_target = t.alive && senses::can_harm(ar, si, ti) && std::max(std::abs(s.x - t.x), std::abs(s.y - t.y)) <= jint(rg) &&
                      !senses::peaceful(ar, si, ti) && rt.space.has_los(1, {s.x, s.y}, {t.x, t.y});
    }
    spells::Body target;
    const bool foe_aim = kind->s == "bolt" || kind->s == "hold";
    const bool friend_aim = kind->s == "heal" || kind->s == "cure" || kind->s == "ward";
    std::vector<spells::Body> struck_bodies;  // area: the bodies struck, in the world's order
    std::vector<size_t> struck_rows;
    if (!foe_aim && !friend_aim) have_target = false;
    if (kind->s == "area") {
        // World._cast_area: a point in reach and sight; every body the caster may harm within the radius, never friends or teammates.
        if (std::max(std::abs(s.x - tx), std::abs(s.y - ty)) > jint(sp->find("range"))) return false;
        if (!rt.space.has_los(1, {s.x, s.y}, {int(tx), int(ty)})) return false;
        const senses::Area ar{&w, &z, &env, &rt, env.beginner};
        const std::string mine = s.side >= 0 ? w.sides.name(s.side) : std::string();
        for (size_t k = 0; k < z.hot.size(); ++k) {  // the rows are in the order GDScript walks `entities` (a respawned body stands last)
            if (!z.hot[k].live || !z.hot[k].alive || k == si) continue;
            const Hot& t = z.hot[k];
            if (std::max(std::abs(t.x - tx), std::abs(t.y - ty)) > jint(sp->find("radius"))) continue;
            if (!senses::can_harm(ar, si, k) || senses::peaceful(ar, si, k)) continue;
            const std::string theirs = t.side >= 0 ? w.sides.name(t.side) : std::string();
            const bool friend_ = !t.ghost && t.kind != Kind::Npc && (mine == theirs || ((mine == "host" || mine == "unsworn") && (theirs == "host" || theirs == "unsworn")));
            if (friend_ || (s.group >= 0 && s.group == t.group)) continue;
            if (t.kind == Kind::Player) {
                rt.stopped = "an area spell striking a player";
                return false;
            }
            if (t.kind != Kind::Npc && (t.hidden || z.warm[k].gate_at > 0)) {
                rt.stopped = "an area spell striking a character who is hidden or in a gate";
                return false;
            }
            struck_rows.push_back(k);
        }
        for (size_t k : struck_rows) struck_bodies.push_back(spell_body(z, rt, env, w, k));
        ctx.aim = spells::Aim::Area;
        for (spells::Body& b : struck_bodies) ctx.area.push_back(&b);
    } else if (kind->s == "aura") {
        // World._cast_aura: the caster, then the teammates alive within reach (the team must be in the zone).
        ctx.touched.push_back(s.id);
        if (s.group >= 0) {
            auto tm = rt.teams.find(int32_t(s.group));
            if (tm == rt.teams.end()) {
                rt.stopped = "an aura with a team not in the zone";
                return false;
            }
            for (int32_t mid : tm->second.members) {
                auto mr = z.slot.find(mid);
                if (mr == z.slot.end() || mid == s.id) continue;
                const Hot& m = z.hot[size_t(mr->second)];
                if (m.live && m.alive && std::max(std::abs(m.x - s.x), std::abs(m.y - s.y)) <= (sp->find("reach") != nullptr ? jint(sp->find("reach")) : 5))
                    ctx.touched.push_back(mid);
            }
        }
    }
    if (friend_aim) {
        // World._friendly_target: a friend standing on the tile (not the caster), in reach and in sight; otherwise the caster itself.
        have_target = false;
        ctx.aim = spells::Aim::Self;
        auto at = rt.occupancy.find(int32_t(ty * env.width + tx));
        if (at != rt.occupancy.end() && at->second != s.id && flag_of(*sp, "friendly")) {
            ti = size_t(z.slot.at(at->second));
            const Hot& t = z.hot[ti];
            const std::string mine = s.side >= 0 ? w.sides.name(s.side) : std::string();
            const std::string theirs = t.side >= 0 ? w.sides.name(t.side) : std::string();
            const bool friend_ = t.alive && !t.ghost && t.kind != Kind::Npc && (mine == theirs || ((mine == "host" || mine == "unsworn") && (theirs == "host" || theirs == "unsworn")));
            if (friend_) {
                if (std::max(std::abs(s.x - t.x), std::abs(s.y - t.y)) > (sp->find("reach") != nullptr ? jint(sp->find("reach")) : 6)) return false;
                if (!rt.space.has_los(1, {s.x, s.y}, {t.x, t.y})) return false;
                if (t.kind == Kind::Player) {
                    rt.stopped = "a " + kind->s + " on a player (" + id + ")";
                    return false;
                }
                target = spell_body(z, rt, env, w, ti);
                have_target = true;
                ctx.aim = spells::Aim::Other;
            }
        }
    } else if (foe_aim && have_target) {
        target = spell_body(z, rt, env, w, ti);
        if (z.hot[ti].kind != Kind::Npc && (z.hot[ti].hidden || z.warm[ti].gate_at > 0)) {
            rt.stopped = "a spell on a character who is hidden or in a gate";
            return false;
        }
        if (z.hot[ti].kind == Kind::Player) {
            rt.stopped = "a spell on a player";
            return false;
        }
        ctx.aim = spells::Aim::Other;
    }
    bool flushed = false;
    auto flush = [&]() {
        if (flushed) return;
        flushed = true;
        spell_write_back(z, rt, env, w, si, caster);
        if (have_target) spell_write_back(z, rt, env, w, ti, target);
    };
    ctx.live = [&](const char* what, const std::string& args) -> spells::Nested {
        flush();
        spells::Nested n;
        std::vector<std::string> parts;
        for (size_t at = 0; at <= args.size();) {
            const size_t c = args.find(',', at);
            parts.push_back(args.substr(at, c == std::string::npos ? std::string::npos : c - at));
            if (c == std::string::npos) break;
            at = c + 1;
        }
        const size_t row = size_t(z.slot.at(int32_t(std::stoll(parts[0]))));
        if (std::string(what) == "damage") {
            const int64_t dmg = std::stoll(parts[1]);
            for (size_t k = 0; k < struck_rows.size(); ++k)
                if (struck_rows[k] == row) spell_skills_back(z, rt, env, w, row, struck_bodies[k]);  // the Resistance it raised comes first
            land_blow_char(z, rt, env, w, dice, si, row, dmg);  // a hold's blow-less hit (no_hit) is the same with 0
            caster.cb.level = char_state(z, rt, env, w, si).cb.level;  // a kill may have raised the level: the next target of an area spell is struck with it
            n.alive = z.hot[row].alive;
        } else {
            apply_effect_row(z, rt, env, w, dice, row, parts[1], std::stoll(parts[2]), std::stoll(parts[3]), s.id, 1, zone_step);
            n.alive = z.hot[row].alive;
        }
        return n;
    };
    std::vector<std::string> reactions;
    const bool ok = spells::cast(*env.item_table, *env.spells, *env.combat, dice, ctx, caster, have_target ? &target : nullptr, id, reactions);
    if (ok) flush();
    if (ok) ++rt.cast_kinds[kind->s + (flag_of(*sp, "own_cooldown") ? "*" : "")];
    if (ok) {
        for (const std::string& r : reactions) {
            if (r.rfind("threat_add:", 0) == 0) {  // a hold: some threat for the caster on the one held
                const std::string args = r.substr(11, r.find('@') - 11);
                const size_t c1 = args.find(',');
                const size_t c2 = args.find(',', c1 + 1);
                const int64_t amount = std::stoll(args.substr(c2 + 1));
                Warm& tw = z.warm[size_t(z.slot.at(int32_t(std::stoll(args.substr(0, c1)))))];
                if (int64_t* th = tw.threat.find(s.id)) *th += amount;
                else tw.threat.set(s.id, amount);
            } else if (r.rfind("next_blow:", 0) == 0) {  // a ward: the next blow readied (id,what,until,ticks)
                std::vector<std::string> a;
                const std::string args = r.substr(10, r.find('@') - 10);
                for (size_t at = 0; at <= args.size();) {
                    const size_t c = args.find(',', at);
                    a.push_back(args.substr(at, c == std::string::npos ? std::string::npos : c - at));
                    if (c == std::string::npos) break;
                    at = c + 1;
                }
                Warm::NextBlow& nb = z.warm[si].next_blow;
                nb.what = nm(w.names.blows, a[1]);
                nb.left = 1;
                nb.until = std::stoll(a[2]);
                nb.ticks = a.size() > 3 ? std::stoll(a[3]) : 0;  // a technique's readied blow carries no length
            }
        }
    }
    if (ok && have_target && friend_aim) {  // _mend on another: it is remembered, and the foes on the one healed turn to the healer
        for (const std::string& r : reactions) {
            if (r.rfind("memory_note:", 0) == 0) {
                if (z.hot[ti].kind == Kind::Adventurer) memory_note(z, ti, s.id, 15);
            } else if (r.rfind("threat_drawn:", 0) == 0) {
                const std::string args = r.substr(13, r.find('@') - 13);
                const int64_t drawn = std::stoll(args.substr(args.rfind(',') + 1));
                const int64_t healed = z.hot[ti].id;
                for (size_t k = 0; k < z.hot.size(); ++k) {
                    if (!z.hot[k].live || z.hot[k].kind != Kind::Npc || !z.hot[k].alive) continue;
                    if (z.warm[k].threat.find(healed) == nullptr) continue;
                    if (int64_t* th = z.warm[k].threat.find(s.id)) *th += drawn;
                    else z.warm[k].threat.set(s.id, drawn);
                }
            }
        }
    }
    return ok;
}

void try_attack(Zone& z, Runtime& rt, const Env& env, const World& w, Dice& dice, size_t si, int64_t zone_step) {
    Hot& s = z.hot[si];
    if (!s.alive || env.tick < s.attack_at) return;
    if (env.combat == nullptr) {
        rt.stopped = "no combat tables";
        return;
    }
    if (fx_blocks(env, w, z.warm[si], "attack")) return;
    s.attack_at = after(env, s, s.attack_at, int64_t(std::llround(double(s.attack_delay) * fx_scale(env, w, z.warm[si], true))), zone_step, false);
    auto occ = rt.occupancy.find(int32_t((s.y + s.heading_y) * env.width + s.x + s.heading_x));
    if (occ == rt.occupancy.end()) return;
    const size_t ti = size_t(z.slot.at(occ->second));
    Hot& t = z.hot[ti];
    Warm& tm = z.warm[ti];
    if (!t.alive) return;
    const bool tchar = t.kind != Kind::Npc;
    // _can_harm: soldiers of opposite sides fight each other, creatures do not; a soldier fights a character of the other side, a creature
    // any character it is hostile to.
    const std::string ga = group_of(w, s), gb = group_of(w, t);
    const bool enemies = !ga.empty() && !gb.empty() && ga != gb;
    if (s.id == t.id) return;
    if (!(tchar ? (s.faction >= 0 ? enemies : s.hostile) : (s.faction >= 0 && t.faction >= 0 && enemies))) return;
    // peaceful: where either stands on safe ground
    const bool safe = (env.flags[size_t(s.y) * size_t(env.width) + size_t(s.x)] & kSafe) || (env.flags[size_t(t.y) * size_t(env.width) + size_t(t.x)] & kSafe);
    if (safe && (env.side != "concord" && env.side != "host" ? true : !enemies)) return;
    auto body = [&](const Hot& h, const Warm& m) {
        combat::Body b;
        cb_fx(b, m, w);
        for (size_t k = 0; k < m.skills.size(); ++k) b.skills[w.names.skills.name(m.skills.at(k).first)] = m.skills.at(k).second;  // a creature's melee and evasion
        b.is_char = false;
        b.family = h.family >= 0 ? w.families.name(h.family) : std::string();
        b.level = h.level;
        b.min_hit = h.min_hit;
        b.max_hit = h.max_hit;
        b.armor = h.armor;
        return b;
    };
    const combat::Body attacker = body(s, z.warm[si]);
    CharState* cs = tchar ? &char_state(z, rt, env, w, ti) : nullptr;
    const combat::Body defender = tchar ? cs->cb : body(t, tm);
    const int64_t dmg = combat::roll_melee(*env.combat, dice, attacker, defender);
    if (tchar) raise_skill(z, w, ti, *cs, "evasion", dmg < 0);  // every blow aimed at a character trains its Tactics; a dodge teaches most
    if (dmg < 0) return;  // a miss (its event is not built: E7b)
    if (tchar) {
        // A blow that would land can still be stopped on a shield (a creature has no stabbing weapon, no paralysing blow).
        const double guard = combat::block_chance(*env.combat, cs->cb);
        if (guard > 0.0) {
            const double roll = dice.unit();
            const bool stopped = roll < guard;
            raise_skill(z, w, ti, *cs, "defense", stopped);
            if (stopped) return;
        }
        // _damage on a character: the fight is on, the player is hurt by it, the hit points fall.
        if (t.hidden) {
            rt.stopped = "a character struck while hidden";
            return;
        }
        t.meditating = false;  // _still_broken(target, "hit")
        cs->ub.last_fight = env.tick;
        if (t.kind == Kind::Player) rt.hurt_player[s.id] = true;
        t.hp -= dmg;
        if (t.hp <= 0) {
            kill_character(z, rt, env, w, dice, ti, s.id);
            return;
        }
    } else {
        damage_row(z, rt, env, w, dice, ti, s.id, dmg);
        if (!rt.stopped.empty() || !t.alive) return;
    }
    // A creature's on-hit abilities (venom, rending, burning): a chance each after a blow that landed.
    const json::Value* tpl = w.npcs.find(w.templates.name(s.template_id));
    const json::Value* abilities = tpl != nullptr ? tpl->find("abilities") : nullptr;
    if (abilities == nullptr) return;
    for (const json::Value& ab : abilities->a) {
        const json::Value* sp = env.spells->find(false, ab.s);
        if (sp == nullptr || sp->find("kind") == nullptr || sp->find("kind")->s != "on_hit") continue;
        const json::Value* chance = sp->find("chance");
        if (chance == nullptr) {
            rt.stopped = "an on-hit ability with no chance (" + ab.s + ")";
            return;
        }
        const double roll = dice.unit();
        if (!(roll < (chance->type == json::Value::Type::Int ? double(chance->i) : chance->d))) continue;
        auto num = [&](const char* k, int64_t fallback) {
            const json::Value* v = sp->find(k);
            return v == nullptr ? fallback : (v->type == json::Value::Type::Int ? v->i : int64_t(v->d));
        };
        apply_effect_row(z, rt, env, w, dice, ti, sp->find("effect")->s, num("ticks", 0), num("power", 0), s.id, num("stacks", 1), zone_step);
        if (!rt.stopped.empty()) return;
    }
}

// Reasoner.think_creature for the beast profile: World._choose_target over the rows and the senses grid, then the creature's turn
// (creature::turn driven by the rows). Returns "" or what it cannot do yet.
std::string think(Zone& z, Runtime& rt, const Env& env, const World& w, Dice& dice, size_t i, const zoneclock::StepOut& clock) {
    Hot& h = z.hot[i];
    Warm& m = z.warm[i];
    const std::string tname = w.templates.name(h.template_id);
    const json::Value* tpl = w.npcs.find(tname);
    if (tpl != nullptr)
        if (const json::Value* ai = tpl->find("ai"))
            if (ai->type == json::Value::Type::String && ai->s != "beast") return "a creature of the " + ai->s + " profile";
    if (env.spells == nullptr) return "no spells table";
    auto row = [&](int64_t id) -> Hot* {
        auto sl = z.slot.find(int32_t(id));
        return sl != z.slot.end() && z.hot[size_t(sl->second)].live ? &z.hot[size_t(sl->second)] : nullptr;
    };
    auto flag_at = [&](const Hot& t) { return env.flags[size_t(t.y) * size_t(env.width) + size_t(t.x)]; };
    // World._valid_target (the target is there).
    auto valid = [&](const Hot& t) {
        if (!h.alive || t.id == h.id || !t.alive || t.hidden) return false;  // hostile_to: nothing from a dead striker
        bool hostile;  // World.hostile_to
        if (h.faction >= 0) {
            const std::string ga = group_of(w, h), gb = group_of(w, t);
            hostile = !ga.empty() && !gb.empty() && ga != gb;
        } else {
            hostile = h.hostile && t.kind != Kind::Npc;
        }
        return hostile && (!(flag_at(t) & kSafe) || (h.faction >= 0 && h.faction == env.side_faction));
    };
    auto dist = [&](const Hot& t) { return int64_t(std::max(std::abs(t.x - h.x), std::abs(t.y - h.y))); };

    targeting::Creature c;
    c.id = h.id;
    c.level = h.level;
    c.aggro_range = h.aggro_range;
    c.target_id = h.target_id;
    c.decisions = h.decisions;
    c.faction = h.faction >= 0 ? "x" : "";  // only whether it has one is read
    c.boss = h.boss;
    for (size_t k = 0; k < m.threat.size(); ++k) c.threat.emplace_back(m.threat.at(k).first, m.threat.at(k).second);
    targeting::Context tc;
    tc.ztick = clock.ztick;
    tc.steps = clock.decision_steps;
    auto note = [&](int64_t id) {
        const Hot* t = row(id);
        tc.exists[id] = t != nullptr;
        if (t != nullptr) {
            tc.valid[id] = valid(*t);
            tc.dist[id] = dist(*t);
        }
    };
    if (c.target_id >= 0) {
        note(c.target_id);
        if (const Hot* t = row(c.target_id)) tc.cur_dist = dist(*t);
    }
    for (const auto& kv : c.threat) note(kv.first);
    if ((clock.ztick + h.id) % clock.decision_steps == 0 || !c.threat.empty()) {
        std::vector<int32_t> ids;
        rt.grid.near(rt.grid_id, h.x, h.y, int(h.aggro_range), 3, ids);  // Senses.CHARS | Senses.SOLDIERS
        std::sort(ids.begin(), ids.end());
        for (int32_t id : ids) {
            const Hot* t = row(id);
            if (t == nullptr || !t->alive || rt.arrived.count(id)) continue;
            note(id);
            tc.near.push_back({id, t->level, t->kind != Kind::Npc});
        }
    }
    const int64_t old_target = c.target_id;
    std::vector<std::string> reactions;
    const int64_t best = targeting::choose_target(c, tc, reactions);
    if (!reactions.empty()) {
        const Hot* old = row(old_target);
        if (old != nullptr && old->kind != Kind::Npc) char_state(z, rt, env, w, size_t(z.slot.at(old->id))).tokens.erase(h.id);  // _set_target hands the token back
    }
    h.decisions = c.decisions;
    h.target_id = int64_t(c.target_id);
    m.threat = SmallMap<int64_t, int64_t>();
    for (const auto& kv : c.threat) m.threat.set(kv.first, kv.second);

    creature::Body b;
    b.id = h.id; b.x = h.x; b.y = h.y; b.home_x = h.home_x; b.home_y = h.home_y;
    b.aggro_range = h.aggro_range; b.move_at = h.move_at; b.move_delay = h.move_delay; b.flank_until = h.flank_until;
    b.cast_at = h.cast_at; b.last_turn = h.last_turn; b.heading_x = h.heading_x; b.heading_y = h.heading_y;
    b.hostile = h.hostile; b.boss = h.boss; b.guard_post = h.guard_post;
    b.faction = h.faction >= 0 ? w.factions.name(h.faction) : std::string();
    b.hp = h.hp; b.max_hp = h.max_hp;
    if (tpl != nullptr) {
        if (const json::Value* c2 = tpl->find("casts")) b.casts = c2->type == json::Value::Type::String ? c2->s : std::string();
        if (const json::Value* ab = tpl->find("abilities"))
            for (const auto& q : ab->a) b.abilities.push_back(q.s);
    }
    creature::Target t;
    const Hot* tr = best >= 0 ? row(best) : nullptr;
    creature::Context cx;
    CharState* tcs = nullptr;
    if (tr != nullptr) {
        t.id = tr->id; t.x = tr->x; t.y = tr->y; t.is_char = tr->kind != Kind::Npc; t.alive = tr->alive;
        if (t.is_char) {
            tcs = &char_state(z, rt, env, w, size_t(z.slot.at(tr->id)));
            t.tokens = tcs->tokens;
            for (const auto& kv : t.tokens)  // the holders that are there and alive
                if (const Hot* holder = row(kv.first)) cx.holders[kv.first] = holder->alive;
        }
    }
    cx.tick = env.tick;
    cx.zone_step = clock.zone_step;
    cx.turns_open = env.turns_open;
    cx.has_target = tr != nullptr;
    cx.move_fn = [&](int64_t dx, int64_t dy) { return try_move(z, rt, env, w, h, dx, dy, clock.zone_step); };
    cx.attack_fn = [&]() {
        h.heading_x = int32_t(b.heading_x);  // CreatureMelee turned it toward the target before the blow
        h.heading_y = int32_t(b.heading_y);
        try_attack(z, rt, env, w, dice, i, clock.zone_step);
    };
    cx.steer_fn = [&](int64_t gx, int64_t gy, int64_t radius, bool onto) {
        steer::Walker& wk = walker_of(z, rt, h, i);
        steer::Context sc = steer_context(z, rt, env, w, h, clock.zone_step);
        std::vector<std::string> rx;
        const bool ok = steer::toward(sc, wk, steer::Vec{gx, gy}, radius, onto, rx);
        rt.searches_left = sc.searches_left;
        h.blocked_ticks = wk.blocked_ticks;
        return ok;
    };
    const int64_t heading_x0 = b.heading_x, heading_y0 = b.heading_y;
    creature::turn(*env.spells, dice, cx, b, t, reactions);
    if (!cx.unbuilt.empty()) return "a creature's " + cx.unbuilt + " (body " + std::to_string(h.id) + ")";
    if (tcs != nullptr) tcs->tokens = t.tokens;
    if (!rt.stopped.empty()) return rt.stopped;
    h.flank_until = b.flank_until;
    if (b.heading_x != heading_x0 || b.heading_y != heading_y0) {  // the turn turned it (a step turns it on the row itself)
        h.heading_x = int32_t(b.heading_x);
        h.heading_y = int32_t(b.heading_y);
    }
    return "";
}

}  // namespace

// An adventurer's tick (Reasoner._think_adventurer) over its row: the phases ask the world through the functions below, which answer from the
// rows; what is not built stops the step by name. The mind is made from the saved record on first use and kept in the runtime.
namespace {

// ---- Teams (sim/ai/group.gd) over the rows: the teams whose members are all in this zone. A team with a player in it, or one spread over zones,
// stops the step by name.
constexpr int64_t TEAM_MAX = 4;
constexpr double T_ASK_ANYONE = 0.85, T_WARD_BELOW = 0.6, T_REST_BELOW = 0.6, T_REST_UNTIL = 0.85;
constexpr int64_t T_LEVEL_FULL = 3, T_LEVEL_NONE = 10, T_GONE = 5 * 60 * 20, T_BAND = 60 * 20, T_BAND_GAP = 8, T_MEMORY_LEAVE = -40, T_LEAVING = 10 * 60 * 20,
                  T_ASK_AGAIN = 10 * 60 * 20, T_ASK_LEVELS = 5, T_INVITE_CALM = 100, T_ASK_LIKED = 10, T_POTIONS_SAY = 5 * 60 * 20, T_FOCUS_HIT = 100, T_XP_RANGE = 15;

int64_t cheb(int64_t ax, int64_t ay, int64_t bx, int64_t by) { return std::max(std::llabs(ax - bx), std::llabs(ay - by)); }

const json::Value* mind_state(const Zone& z, size_t row) {
    const json::Value* top = z.cold[row].saved.find("mind");
    return top != nullptr ? top->find("state") : nullptr;
}
json::Value* mind_state_rw(Zone& z, size_t row) { return const_cast<json::Value*>(mind_state(z, row)); }
int64_t mind_int(const Zone& z, size_t row, const char* key, int64_t def) {
    const json::Value* m = mind_state(z, row);
    const json::Value* v = m != nullptr ? m->find(key) : nullptr;
    return v != nullptr && v->type == json::Value::Type::Int ? v->i : def;
}
void mind_put(Zone& z, size_t row, const char* key, int64_t v) {
    json::Value* m = mind_state_rw(z, row);
    if (m == nullptr || m->type != json::Value::Type::Object) return;
    for (auto& kv : m->o)
        if (kv.first == key) {
            kv.second = json::Value::make_int(v);
            return;
        }
    m->o.emplace_back(key, json::Value::make_int(v));
}
void mind_drop(Zone& z, size_t row, const char* key) {
    json::Value* m = mind_state_rw(z, row);
    if (m == nullptr) return;
    for (size_t k = 0; k < m->o.size(); ++k)
        if (m->o[k].first == key) {
            m->o.erase(m->o.begin() + long(k));
            return;
        }
}
int64_t memory_value(const Zone& z, size_t row, int64_t other) {
    const json::Value* m = mind_state(z, row);
    const json::Value* pp = m != nullptr ? m->find("people") : nullptr;
    const json::Value* v = pp != nullptr ? pp->find(std::to_string(other)) : nullptr;
    return v != nullptr && v->type == json::Value::Type::Int ? v->i : 0;
}
std::string side_of(const World& w, const Hot& h) { return h.side >= 0 ? w.sides.name(h.side) : std::string(); }
bool can_team(const World& w, const Hot& a, const Hot& b) {
    return a.id != b.id && a.kind != Kind::Npc && b.kind != Kind::Npc && (side_of(w, a) == "concord") == (side_of(w, b) == "concord");
}
std::string activity_of(const World& w, const Hot& h) { return h.activity >= 0 ? w.activities.name(h.activity) : std::string(); }
// The row of a live body of the zone, or SIZE_MAX.
size_t row_of(const Zone& z, int64_t id) {
    auto it = z.slot.find(int32_t(id));
    return it != z.slot.end() && z.hot[size_t(it->second)].live ? size_t(it->second) : SIZE_MAX;
}
Team* team_of(Runtime& rt, int64_t gid) {
    auto it = rt.teams.find(int32_t(gid));
    return it == rt.teams.end() ? nullptr : &it->second;
}

// The teams of the save that have members in this zone (World.groups), once.
void load_teams(Zone& z, Runtime& rt, const World& w) {
    if (rt.teams_made) return;
    rt.teams_made = true;
    rt.next_group = w.next_group;
    if (w.groups.type != json::Value::Type::Object) return;
    for (const auto& kv : w.groups.o) {
        const json::Value& g = kv.second;
        Team t;
        t.id = int32_t(jint(g.find("id")));
        t.leader = int32_t(jint(g.find("leader"), -1));
        size_t here = 0, away = 0;
        if (const json::Value* ms = g.find("members"))
            for (const json::Value& m : ms->a) {
                t.members.push_back(int32_t(m.i));
                (row_of(z, m.i) != SIZE_MAX ? here : away)++;
            }
        if (here == 0) continue;
        if (away > 0) {
            rt.stopped = "a team spread over zones";
            return;
        }
        if (const json::Value* v = g.find("intent")) t.intent = v->s;
        t.focus = int32_t(jint(g.find("focus"), -1));
        if (const json::Value* a = g.find("anchor"); a != nullptr && a->a.size() == 2) {
            t.ax = int32_t(a->a[0].i);
            t.ay = int32_t(a->a[1].i);
        }
        if (const json::Value* v = g.find("anchor_zone")) t.anchor_zone = v->s;
        if (const json::Value* v = g.find("hold")) t.hold = v->type == json::Value::Type::Bool && v->b;
        t.formed = jint(g.find("formed"));
        if (const json::Value* gd = g.find("guard"); gd != nullptr && gd->type == json::Value::Type::Object) {
            t.has_guard = true;
            t.guard_at_x = int32_t(gd->find("at")->a[0].i);
            t.guard_at_y = int32_t(gd->find("at")->a[1].i);
            t.guard_safe_x = int32_t(gd->find("safe")->a[0].i);
            t.guard_safe_y = int32_t(gd->find("safe")->a[1].i);
            t.guard_until = jint(gd->find("until"));
            t.guard_zone = gd->find("zone")->s;
        }
        for (int32_t id : t.members)
            if (z.hot[row_of(z, id)].kind == Kind::Player) {
                rt.stopped = "a team with a player";
                return;
            }
        rt.teams[t.id] = t;
    }
}

think::Chain& chain_of(Zone& z, Runtime& rt, const World& w, size_t row) {
    auto have = rt.minds.find(z.hot[row].id);
    if (have == rt.minds.end()) have = rt.minds.emplace(z.hot[row].id, adventurer::make_chain(w, z, row)).first;
    return have->second;
}

// Group._joined: a body that joins (or forms) a team forgets how long its leader has been gone, and the band it stood in.
void team_joined(Zone& z, size_t row) {
    mind_drop(z, row, "band_since");
    mind_drop(z, row, "gone_since");
}

// Group.form: a new team of two (the leader first); its id.
int32_t team_form(Zone& z, Runtime& rt, const Env& env, size_t lr, size_t mr) {
    Hot& l = z.hot[lr];
    Hot& m = z.hot[mr];
    Team t;
    t.id = int32_t(rt.next_group++);
    t.leader = l.id;
    t.members = {l.id, m.id};
    t.ax = l.x;
    t.ay = l.y;
    t.anchor_zone = z.name;
    t.formed = env.tick;
    l.group = m.group = t.id;
    team_joined(z, mr);
    rt.teams[t.id] = t;
    return t.id;
}

// Group.join: `er` joins team `gid`; false when it is full, the body is in a team, or may not team with the leader.
bool team_join(Zone& z, Runtime& rt, const World& w, int64_t gid, size_t er) {
    Team* g = team_of(rt, gid);
    Hot& e = z.hot[er];
    if (g == nullptr || int64_t(g->members.size()) >= TEAM_MAX || e.group >= 0) return false;
    const size_t lr = row_of(z, g->leader);
    if (lr == SIZE_MAX || !can_team(w, z.hot[lr], e)) return false;
    g->members.push_back(e.id);
    e.group = g->id;
    team_joined(z, er);
    return true;
}

// Group.leave: out of its team (a team of one is gone; a team that loses its leader is led by the next member).
void team_leave(Zone& z, Runtime& rt, const Env& env, size_t er, const std::string& why) {
    Hot& e = z.hot[er];
    Team* g = team_of(rt, e.group);
    e.group = -1;
    mind_drop(z, er, "band_since");
    mind_drop(z, er, "gone_since");
    if (g == nullptr) return;
    g->members.erase(std::remove(g->members.begin(), g->members.end(), e.id), g->members.end());
    const json::Value* from = mind_state(z, er) != nullptr ? mind_state(z, er)->find("from") : nullptr;
    if (e.kind == Kind::Adventurer && from != nullptr && from->type == json::Value::Type::Object && why != "session") {
        const json::Value* fz = from->find("zone");
        if (fz == nullptr || fz->s != z.name) {
            rt.stopped = "a member who leaves away from where it logged in";
            return;
        }
    }
    (void)env;
    if (g->members.size() <= 1) {
        for (int32_t id : g->members) {
            const size_t mr = row_of(z, id);
            if (mr != SIZE_MAX) z.hot[mr].group = -1;
        }
        rt.teams.erase(g->id);
        return;
    }
    if (g->leader == e.id) g->leader = g->members[0];
}

struct Will {
    double score = 0.0;
    std::string reason;
};
// Group._willing: whether `them` would join `asker` now, and the term that held it back.
Will team_willing(Zone& z, Runtime& rt, const Env& env, const World& w, size_t ar, size_t tr) {
    const Hot& a = z.hot[ar];
    const Hot& t = z.hot[tr];
    if (!can_team(w, a, t)) return {0.0, "side"};
    if (t.group >= 0) return {0.0, "taken"};
    if (const Team* mine = team_of(rt, a.group); mine != nullptr && int64_t(mine->members.size()) >= TEAM_MAX) return {0.0, "full"};
    const std::string act = activity_of(w, t);
    if (act == "flee" || act == "town") return {0.0, "busy"};
    const json::Value* top = z.cold[tr].saved.find("mind");
    const int64_t session_end = jint(top != nullptr ? top->find("session_end") : nullptr, -1);
    if (session_end >= 0 && session_end - env.tick < T_LEAVING) return {0.0, "leaving"};
    const int64_t gap = std::llabs(a.level - t.level);
    double level_term = double(T_LEVEL_NONE - gap) / double(T_LEVEL_NONE - T_LEVEL_FULL);
    level_term = std::min(1.0, std::max(0.0, level_term));
    double memory_term = 1.0 + double(memory_value(z, tr, a.id)) / 100.0;
    memory_term = std::min(2.0, std::max(0.0, memory_term));
    const double sociable = chain_of(z, rt, w, tr).d.facts.sociable;
    std::string reason = "sociable";
    double low = sociable;
    if (level_term < low) {
        reason = "level";
        low = level_term;
    }
    if (memory_term < low) reason = "memory";
    return {sociable * level_term * memory_term, reason};
}

// Group._invitee: the nearest character of `near` that `e` would ask (row), or SIZE_MAX.
size_t team_invitee(Zone& z, Runtime& rt, const Env& env, const World& w, size_t er, const std::vector<int32_t>& near) {
    const Hot& e = z.hot[er];
    think::Chain& ec = chain_of(z, rt, w, er);
    size_t best = SIZE_MAX;
    for (int32_t id : near) {
        const size_t cr = row_of(z, id);
        if (cr == SIZE_MAX) continue;
        const Hot& c = z.hot[cr];
        if (c.id == e.id || !c.alive || c.ghost || !can_team(w, e, c)) continue;
        const std::string act = activity_of(w, c);
        if (std::llabs(c.level - e.level) > T_ASK_LEVELS || act == "fight" || act == "flee" || act == "town") continue;
        if (env.tick - char_state(z, rt, env, w, cr).ub.last_fight < T_INVITE_CALM) continue;
        if (c.group >= 0) {
            const Team* g = team_of(rt, c.group);
            if (g == nullptr || g->leader != c.id || int64_t(g->members.size()) >= TEAM_MAX) continue;
        }
        if (memory_value(z, er, c.id) < T_ASK_LIKED && ec.d.facts.sociable < T_ASK_ANYONE) continue;
        bool recent = false;
        for (const auto& kv : ec.d.asked)
            if (kv.first == c.id && env.tick - kv.second < T_ASK_AGAIN) recent = true;
        if (recent) continue;
        const int64_t d = cheb(c.x, c.y, e.x, e.y);
        if (best == SIZE_MAX || d < cheb(z.hot[best].x, z.hot[best].y, e.x, e.y) || (d == cheb(z.hot[best].x, z.hot[best].y, e.x, e.y) && c.id < z.hot[best].id)) best = cr;
    }
    return best;
}

// World.speak for the body on `row`: a line drawn from the situation's, at most one every SPEAK_EVERY ticks.
void speak_row(Zone& z, Runtime& rt, const Env& env, const World& w, Dice& dice, size_t row, const std::string& situation) {
    CharState& cs = char_state(z, rt, env, w, row);
    const int64_t n = env.speech != nullptr ? env.speech->lines(situation) : 0;
    if (env.tick < cs.speak_ready || n == 0) return;
    dice.between(0, n - 1);
    cs.speak_ready = env.tick + kill::SPEAK_EVERY;
}

// Group.needs_town: no town on this map, no need; a town is not built.
bool team_needs_town(Runtime& rt, const Env& env) {
    if (env.town_here) rt.stopped = "a team's need of a town";
    return false;
}

// The kill's view of a character (sim/recorder.gd kill_state), and what the kill did to it written back: experience, levels, luck, words.
void to_kill_char(Zone& z, Runtime& rt, const Env& env, const World& w, size_t r, kill::Char& k) {
    const Hot& kh = z.hot[r];
    CharState& cs = char_state(z, rt, env, w, r);
    k.id = kh.id;
    k.kind = "adventurer";
    k.group = kh.group;
    k.level = kh.level; k.xp = cs.xp; k.hp = kh.hp; k.max_hp = kh.max_hp; k.hp_gain = kh.hp_gain;
    k.mana = kh.mana; k.max_mana = kh.max_mana; k.mana_gain = kh.mana_gain; k.sta = kh.sta; k.max_sta = kh.max_sta;
    k.min_hit = kh.min_hit; k.max_hit = kh.max_hit;
    k.luck = cs.cb.skills.count("luck") ? cs.cb.skills["luck"] : 0;
    k.luck_base = cs.ub.skill_base.count("luck") ? cs.ub.skill_base["luck"] : 0;
    k.luck_practice = cs.ub.practice.count("luck") ? cs.ub.practice["luck"] : 0;
    k.speak_ready = cs.speak_ready;
    k.newcomer = cs.newcomer;
}
void from_kill_char(Zone& z, Runtime& rt, const Env& env, const World& w, size_t r, const kill::Char& k) {
    Hot& kh = z.hot[r];
    CharState& cs = char_state(z, rt, env, w, r);
    kh.level = k.level; kh.max_hp = k.max_hp; kh.hp = k.hp; kh.max_mana = k.max_mana; kh.mana = k.mana;
    kh.max_sta = k.max_sta; kh.sta = k.sta; kh.min_hit = k.min_hit; kh.max_hit = k.max_hit;
    cs.xp = k.xp;
    cs.cb.level = k.level; cs.cb.min_hit = k.min_hit; cs.cb.max_hit = k.max_hit; cs.ub.level = k.level;
    cs.speak_ready = k.speak_ready;
    if (k.luck != (cs.cb.skills.count("luck") ? cs.cb.skills["luck"] : 0)) {
        cs.cb.skills["luck"] = k.luck;
        z.warm[r].skills.set(nm(w.names.skills, "luck"), k.luck);
    }
    if (cs.ub.practice.count("luck") || k.luck_practice != 0) cs.ub.practice["luck"] = k.luck_practice;  // a teammate sharing the experience raises no luck: no key
}

// Group.role: a character's place in a team, from its class: "front", "back", "mender".
std::string role_of(const World& w, const Env& env, const Zone& z, size_t row) {
    const Name cid = z.warm[row].class_id;
    if (cid < 0 || env.combat == nullptr) return "front";
    const json::Value* k = env.combat->klass(w.names.classes.name(cid));
    const json::Value* r = k != nullptr ? k->find("role") : nullptr;
    return r != nullptr && r->type == json::Value::Type::String ? r->s : "front";
}

// Group._team_intent (an AI leader): "rest" when a member is under REST_BELOW and none fights; "resupply" when half need a town; else "hunt".
std::string team_intent(Zone& z, Runtime& rt, const Env& env, const World& w, const Team& g) {
    bool hurt = false, fighting = false;
    int64_t needy = 0, here = 0;
    for (int32_t id : g.members) {
        const size_t mr = row_of(z, id);
        if (mr == SIZE_MAX || !z.hot[mr].alive) continue;
        const Hot& m = z.hot[mr];
        ++here;
        if (activity_of(w, m) == "fight") fighting = true;
        if (double(m.hp) < double(m.max_hp) * T_REST_BELOW) hurt = true;
        if (team_needs_town(rt, env)) ++needy;
    }
    if (hurt && !fighting) return "rest";
    if (here > 0 && needy * 2 >= here) return "resupply";
    return "hunt";
}

// Group._update: the team's blackboard in the leader's zone: the anchor, the intent, the guard's end, the focus.
void team_update(Zone& z, Runtime& rt, const Env& env, const World& w, Team& g) {
    const size_t lr = row_of(z, g.leader);
    if (lr == SIZE_MAX) {
        rt.stopped = "a team whose leader is not in the zone";
        return;
    }
    const Hot& l = z.hot[lr];
    g.ax = l.x;
    g.ay = l.y;
    g.anchor_zone = z.name;
    g.intent = team_intent(z, rt, env, w, g);
    if (g.has_guard && l.alive && !l.ghost) g.has_guard = false;
    int32_t focus = -1;
    if (l.target_id >= 0) {
        const size_t tr = row_of(z, l.target_id);
        if (tr != SIZE_MAX && z.hot[tr].alive) focus = z.hot[tr].id;
    }
    if (focus < 0) {
        const int64_t last_hit = char_state(z, rt, env, w, lr).last_hit;
        if (last_hit >= 0 && env.tick - l.last_hit_tick <= T_FOCUS_HIT) {
            const size_t hr = row_of(z, last_hit);
            if (hr != SIZE_MAX && z.hot[hr].alive) focus = z.hot[hr].id;
        }
    }
    if (focus < 0) {
        size_t best = SIZE_MAX;
        for (size_t k = 0; k < z.hot.size(); ++k) {
            const Hot& c = z.hot[k];
            if (!c.live || c.kind != Kind::Npc || !c.alive || c.target_id < 0) continue;
            if (std::find(g.members.begin(), g.members.end(), int32_t(c.target_id)) == g.members.end()) continue;
            const int64_t d = cheb(c.x, c.y, l.x, l.y);
            if (best == SIZE_MAX || d < cheb(z.hot[best].x, z.hot[best].y, l.x, l.y) || (d == cheb(z.hot[best].x, z.hot[best].y, l.x, l.y) && c.id < z.hot[best].id)) best = k;
        }
        if (best != SIZE_MAX) focus = z.hot[best].id;
    }
    g.focus = focus;
}

// Group._focus_now: the leader's target or fresh blow at once, else what the last update found.
int32_t team_focus_now(Zone& z, Runtime& rt, const Env& env, const World& w, const Team& g) {
    const size_t lr = row_of(z, g.leader);
    if (lr != SIZE_MAX) {
        const Hot& l = z.hot[lr];
        if (l.target_id >= 0) {
            const size_t tr = row_of(z, l.target_id);
            if (tr != SIZE_MAX && z.hot[tr].alive) return z.hot[tr].id;
        }
        const int64_t last_hit = char_state(z, rt, env, w, lr).last_hit;
        if (last_hit >= 0 && env.tick - l.last_hit_tick <= T_FOCUS_HIT) {
            const size_t hr = row_of(z, last_hit);
            if (hr != SIZE_MAX && z.hot[hr].alive) return z.hot[hr].id;
        }
    }
    return g.focus;
}

// Group._check_leave: a member's reasons to leave its team at each decision. True when it left.
bool team_check_leave(Zone& z, Runtime& rt, const Env& env, const World& w, size_t er) {
    Hot& e = z.hot[er];
    Team* g = team_of(rt, e.group);
    if (g == nullptr) {
        e.group = -1;
        return true;
    }
    if (g->leader == e.id) return false;
    const size_t lr = row_of(z, g->leader);
    if (lr == SIZE_MAX) {
        rt.stopped = "a team whose leader is not in the zone";
        return false;
    }
    const Hot& l = z.hot[lr];
    if (!l.alive) {
        const int64_t since = mind_int(z, er, "gone_since", env.tick);
        mind_put(z, er, "gone_since", since);
        if (env.tick - since >= T_GONE) {
            team_leave(z, rt, env, er, "gone");
            return true;
        }
        return false;
    }
    mind_drop(z, er, "gone_since");
    if (!can_team(w, l, e)) {
        team_leave(z, rt, env, er, "side");
        return true;
    }
    if (memory_value(z, er, l.id) < T_MEMORY_LEAVE) {
        team_leave(z, rt, env, er, "memory");
        return true;
    }
    const bool banded = env.level_lo != 0 || env.level_hi != 0;
    if (banded && (e.level < env.level_lo - T_BAND_GAP || e.level > env.level_hi + T_BAND_GAP)) {
        const int64_t since = mind_int(z, er, "band_since", env.tick);
        mind_put(z, er, "band_since", since);
        if (env.tick - since >= T_BAND) {
            team_leave(z, rt, env, er, "band");
            return true;
        }
    } else {
        mind_drop(z, er, "band_since");
    }
    return false;
}

bool short_of_potions(const Zone& z, size_t er) {
    const int64_t* red = z.cold[er].inventory.find("red_potion");
    const json::Value* top = z.cold[er].saved.find("mind");
    const json::Value* kit = top != nullptr ? top->find("kit") : nullptr;
    const int64_t kit_red = jint(kit != nullptr ? kit->find("red") : nullptr, 6);
    return (red != nullptr ? *red : 0) < std::max<int64_t>(2, kit_red / 3);
}

// Group._member_notes: ready again after a team rest; short of potions in the field, says so (once in 5 minutes) and starts the count.
void team_member_notes(Zone& z, Runtime& rt, const Env& env, const World& w, Dice& dice, size_t er) {
    Hot& e = z.hot[er];
    think::Chain& c = chain_of(z, rt, w, er);
    if (c.d.team_resting && double(e.hp) >= double(e.max_hp) * T_REST_UNTIL) {
        c.d.team_resting = false;
        speak_row(z, rt, env, w, dice, er, "team_ready");
    }
    const bool safe = (env.flags[size_t(e.y * env.width + e.x)] & 4) != 0;
    if (short_of_potions(z, er) && !safe) {
        if (!c.d.facts.has_short_since) {
            c.d.facts.has_short_since = true;
            c.d.facts.short_since = env.tick;
        }
        if (env.tick - mind_int(z, er, "potions_said", -T_POTIONS_SAY) >= T_POTIONS_SAY) {
            mind_put(z, er, "potions_said", env.tick);
            speak_row(z, rt, env, w, dice, er, "team_potions");
        }
    } else if (!short_of_potions(z, er)) {
        c.d.facts.has_short_since = false;
    }
}

// Group._ward_of: the teammate here a mender heals first: under 60% health, in reach and sight, the lowest share (then nearer, then lower id).
size_t team_ward_of(Zone& z, Runtime& rt, const World& w, size_t er, int64_t reach) {
    const Hot& e = z.hot[er];
    (void)w;
    const Team* g = team_of(rt, e.group);
    if (g == nullptr) return SIZE_MAX;
    size_t best = SIZE_MAX;
    double best_share = 2.0;
    for (int32_t id : g->members) {
        const size_t mr = row_of(z, id);
        if (mr == SIZE_MAX) continue;
        const Hot& m = z.hot[mr];
        if (m.id == e.id || !m.alive || m.ghost || cheb(m.x, m.y, e.x, e.y) > reach) continue;
        const double share = double(m.hp) / double(std::max<int64_t>(1, m.max_hp));
        if (share >= T_WARD_BELOW || !rt.space.has_los(1, {e.x, e.y}, {m.x, m.y})) continue;
        const int64_t d = cheb(m.x, m.y, e.x, e.y);
        if (best == SIZE_MAX || share < best_share || (share == best_share && (d < cheb(z.hot[best].x, z.hot[best].y, e.x, e.y) || (d == cheb(z.hot[best].x, z.hot[best].y, e.x, e.y) && m.id < z.hot[best].id)))) {
            best = mr;
            best_share = share;
        }
    }
    return best;
}

}  // namespace

std::string adventurer_tick(Zone& z, Runtime& rt, const Env& env, const World& w, Dice& dice, size_t i, const zoneclock::StepOut& clock) {
    if (env.think == nullptr) return "no rules for adventurers";
    Hot& h = z.hot[i];
    auto have = rt.minds.find(h.id);
    if (have == rt.minds.end()) have = rt.minds.emplace(h.id, adventurer::make_chain(w, z, i)).first;
    think::Chain& chain = have->second;
    adventurer::refresh(chain, w, z, i, clock.ztick);
    think::Live live;
    auto speak = [&](const std::string& situation) { speak_row(z, rt, env, w, dice, i, situation); };  // World.speak
    int64_t asked_them = -1;  // the one the invite act asks about (its "invitee" answer), for its "willing"
    int32_t focus_pick = -1;  // Inputs.focus_valid's p["_focus"], for who_focus
    // What a potion or a cast changed of the body, handed to the phases after it in the same tick (the world's entity is one body; the chain keeps
    // a copy of each phase's reading).
    auto resync = [&]() {
        auto held_n = [&](const char* item) { const int64_t* n = z.cold[i].inventory.find(item); return n != nullptr ? *n : int64_t(0); };
        reflex::Body& r = chain.r;
        r.hp = h.hp; r.mana = h.mana; r.sta = h.sta; r.item_at = h.item_at; r.cast_at = h.cast_at; r.red = held_n("red_potion"); r.blue = held_n("blue_potion");
        r.next_blow_empty = z.warm[i].next_blow.what < 0;
        chain.d.facts.hp = h.hp;
        chain.d.facts.mana = h.mana;
        chain.d.facts.red = r.red;
        chain.d.facts.meditating = h.meditating;  // a cast or a blow breaks the stillness: the decision after it reads that
        chain.a.mana = h.mana;
    };
    live.call = [&](const std::string& kind, const std::string& args) -> std::string {
        auto stop = [&]() -> std::string {
            live.stopped = "an adventurer's call of the world: " + kind + " " + args;
            return "";
        };
        auto walked = [&](bool ok) {
            const steer::Walker& wk = rt.walkers.at(h.id);
            return std::string(ok ? "1/" : "0/") + std::to_string(h.x) + "/" + std::to_string(h.y) + "/" + std::to_string(h.heading_x) + "/" +
                   std::to_string(h.heading_y) + "/" + std::to_string(wk.path_fails) + "/" + std::to_string(h.blocked_ticks);
        };
        auto numbers = [&](const std::string& list) {
            std::vector<int64_t> out;
            std::istringstream in(list);
            std::string part;
            while (std::getline(in, part, ',')) out.push_back(std::strtoll(part.c_str(), nullptr, 10));
            return out;
        };
        if (kind == "ask") {
            const std::string name = args.substr(0, args.find(','));
            if (name == "fight_target") {
                auto sl = chain.a.target_id >= 0 ? z.slot.find(int32_t(chain.a.target_id)) : z.slot.end();
                if (sl == z.slot.end() || !z.hot[size_t(sl->second)].live || !z.hot[size_t(sl->second)].alive) return "-";
                const Hot& t = z.hot[size_t(sl->second)];
                return std::to_string(t.id) + "/" + std::to_string(t.x) + "/" + std::to_string(t.y);
            }
            if (name == "los") {
                auto sl = z.slot.find(int32_t(chain.a.target_id));
                if (sl == z.slot.end()) return stop();
                const Hot& t = z.hot[size_t(sl->second)];
                return rt.space.has_los(1, {h.x, h.y}, {t.x, t.y}) ? "1" : "0";
            }
            if (name == "front_d") {  // Group.front_distance: a back member in the player's zone: how far the nearest front teammate is from the target
                const Team* g = team_of(rt, h.group);
                if (g == nullptr || !env.has_player || role_of(w, env, z, i) != "back") return "-1";
                const size_t tr = row_of(z, chain.a.target_id);
                if (tr == SIZE_MAX) return stop();
                int64_t best = -1;
                for (int32_t id : g->members) {
                    const size_t mr = row_of(z, id);
                    if (mr == SIZE_MAX || mr == i || !z.hot[mr].alive || role_of(w, env, z, mr) != "front") continue;
                    const int64_t d = cheb(z.hot[mr].x, z.hot[mr].y, z.hot[tr].x, z.hot[tr].y);
                    if (best < 0 || d < best) best = d;
                }
                return std::to_string(best);
            }
            if (name == "ward") {  // Group.ward_of: the teammate a mender heals first, `x/y`
                const size_t br = team_ward_of(z, rt, w, i, std::strtoll(args.c_str() + args.find(',') + 1, nullptr, 10));
                return br == SIZE_MAX ? "-" : std::to_string(z.hot[br].x) + "/" + std::to_string(z.hot[br].y);
            }
            if (name == "leader") {  // follow_slot and stay: `x/y/moved_tick` of the leader, "-" (none or elsewhere)
                const Team* g = team_of(rt, h.group);
                const size_t lr = g != nullptr ? row_of(z, g->leader) : SIZE_MAX;
                if (lr == SIZE_MAX) return "-";
                return std::to_string(z.hot[lr].x) + "/" + std::to_string(z.hot[lr].y) + "/" + std::to_string(z.hot[lr].moved_tick);
            }
            if (name == "leader_zone") {  // follow_out: where the leader is and where it stands; teamless or leaderless: "-"
                const Team* g = team_of(rt, h.group);
                const size_t lr = g != nullptr ? row_of(z, g->leader) : SIZE_MAX;
                if (lr == SIZE_MAX) return "-";
                return z.name + "+" + z.name;
            }
            if (name == "guard") {  // after a player's death: not in a team of adventurers
                const Team* g = team_of(rt, h.group);
                return g != nullptr && g->has_guard ? stop() : "-";
            }
            if (name == "invitee") {  // Invite.tick: `kind/alive/last_fight/question/invite/group/size` of the one it asked about
                asked_them = chain.a.invitee;  // (the act has cleared has_invitee; the id stays)
                const size_t tr = row_of(z, asked_them);
                if (tr == SIZE_MAX) return "-";
                const Hot& t = z.hot[tr];
                if (t.kind == Kind::Player) return stop();
                const Team* tg = team_of(rt, t.group);
                return std::string("adventurer/") + (t.alive ? "1/" : "0/") + std::to_string(char_state(z, rt, env, w, tr).ub.last_fight) + "/0/0/" + std::to_string(t.group) + "/" +
                       (tg != nullptr ? std::to_string(tg->members.size()) : std::string("-1"));
            }
            if (name == "willing") {
                const size_t tr = row_of(z, asked_them);
                if (tr == SIZE_MAX) return stop();
                const Will r = team_willing(z, rt, env, w, i, tr);
                int64_t bits;
                std::memcpy(&bits, &r.score, sizeof bits);
                return std::to_string(bits) + "/" + r.reason;
            }
            if (name == "foe") {  // Senses.foes_on: the first, nearest
                const senses::Area ar{&w, &z, &env, &rt, env.beginner};
                const std::vector<int32_t> foes = senses::foes_on(ar, i);
                if (foes.empty()) return "-";
                const Hot& f = z.hot[size_t(z.slot.at(foes[0]))];
                return std::to_string(f.x) + "/" + std::to_string(f.y);
            }
            if (name == "loot_ground") {
                const Pile* p = ground::find(z, int32_t(chain.a.loot_x), int32_t(chain.a.loot_y));
                return p == nullptr ? "-" : p->bag ? "b" : "p";
            }
            if (name == "entity" || name == "foes_on") {
                auto sl = z.slot.find(int32_t(std::strtoll(args.c_str() + args.find(',') + 1, nullptr, 10)));
                const bool there = sl != z.slot.end() && z.hot[size_t(sl->second)].live;
                if (name == "foes_on") {
                    if (!there) return stop();
                    const senses::Area ar{&w, &z, &env, &rt, env.beginner};
                    return senses::foes_on(ar, size_t(sl->second)).empty() ? "0" : "1";
                }
                if (!there) return "-";
                const Hot& t = z.hot[size_t(sl->second)];
                const bool flee = t.activity >= 0 && w.activities.name(t.activity) == "flee";
                return std::string(t.alive ? "1/" : "0/") + (t.kind == Kind::Npc ? "1/" : "0/") + (flee ? "1/" : "0/") + std::to_string(t.hp) + "/" +
                       std::to_string(t.max_hp) + "/" + std::to_string(t.x) + "/" + std::to_string(t.y);
            }
            if (name == "npc_on_me") {
                for (const Hot& o : z.hot)
                    if (o.live && o.alive && o.kind == Kind::Npc && o.target_id == h.id) return "1";
                return "0";
            }
            if (name == "ghost_mate") {  // World._ghost_near: a ghost character to raise; the ghosts are the players' teammates (not built)
                for (const Hot& o : z.hot)
                    if (o.live && o.ghost && o.kind != Kind::Npc && o.id != h.id) return stop();
                return "-";
            }
            if (name == "needy") {  // Senses.needy within 6 of it, itself left out: `id/dist/hp/max_hp/in_world/friend/los/x/y/effects` joined by +
                if (rt.needy_tick != env.tick) {
                    rt.needy.clear();
                    rt.needy_tick = env.tick;
                    for (const Hot& o : z.hot) {
                        if (!o.live || !o.alive) continue;
                        const Warm& om = z.warm[size_t(&o - z.hot.data())];
                        bool ails = false;
                        for (const char* fx : {"paralysed", "rooted", "bleeding", "burning", "poisoned"}) ails = ails || om.effects.find(nm(w.names.effects, fx)) != nullptr;
                        if (o.hp * 2 < o.max_hp || ails) rt.needy.push_back(o.id);
                    }
                }
                std::string out;
                const std::string mine = h.side >= 0 ? w.sides.name(h.side) : std::string();
                for (int32_t id : rt.needy) {
                    if (id == h.id) continue;
                    const size_t fi = size_t(z.slot.at(id));
                    const Hot& f = z.hot[fi];
                    const int64_t d = std::max(std::abs(f.x - h.x), std::abs(f.y - h.y));
                    if (d > 6) continue;
                    const std::string theirs = f.side >= 0 ? w.sides.name(f.side) : std::string();
                    const bool friend_ = f.alive && !f.ghost && f.kind != Kind::Npc && (mine == theirs || ((mine == "host" || mine == "unsworn") && (theirs == "host" || theirs == "unsworn")));
                    std::string fx;
                    for (size_t k = 0; k < z.warm[fi].effects.size(); ++k) fx += (k ? "~" : "") + w.names.effects.name(z.warm[fi].effects.at(k).first);
                    out += (out.empty() ? "" : "+") + std::to_string(f.id) + "/" + std::to_string(d) + "/" + std::to_string(f.hp) + "/" + std::to_string(f.max_hp) + "/1/" +
                           (friend_ ? "1" : "0") + "/" + (rt.space.has_los(1, {h.x, h.y}, {f.x, f.y}) ? "1" : "0") + "/" + std::to_string(f.x) + "/" + std::to_string(f.y) + "/" +
                           (fx.empty() ? std::string("-") : fx);
                }
                return out.empty() ? "-" : out;
            }
            if (name == "ranged") {
                const CharState& cs = char_state(z, rt, env, w, i);
                const std::string* wp = cs.cb.worn_in("weapon");
                const json::Value* it = wp != nullptr && env.items != nullptr ? env.items->find(*wp) : nullptr;
                const json::Value* rg = it != nullptr ? it->find("ranged") : nullptr;
                return rg != nullptr && rg->type == json::Value::Type::Bool && rg->b ? "1" : "0";
            }
            if (name == "spell") {
                if (h.max_mana <= 0) return "-";
                const std::string id = attack_spell_char(z, rt, env, w, i);
                if (id.empty()) return "-";
                const json::Value* sp = env.spells->find(true, id);
                const int64_t cost = sp->find("mana_pct") != nullptr ? std::max<int64_t>(1, h.max_mana * jint(sp->find("mana_pct")) / 100) : jint(sp->find("mana"));
                const int64_t range = jint(sp->find("range"));
                return id + "/" + std::to_string(cost) + "/" + std::to_string(range) + "/" + std::to_string(range);  // reach: blinded halves it, not built
            }
            if (name == "opener") {
                auto sl = z.slot.find(int32_t(chain.a.target_id));
                if (sl == z.slot.end()) return stop();
                const Hot& t = z.hot[size_t(sl->second)];
                const std::string id = opener_char(z, rt, env, w, i, size_t(sl->second), std::max(std::abs(t.x - h.x), std::abs(t.y - h.y)));
                if (!rt.stopped.empty()) {
                    live.stopped = rt.stopped;
                    return "";
                }
                return id.empty() ? "-" : id;
            }
            if (name == "per_step") {
                const double p = 0.05;
                const double v = clock.zone_step <= 1 ? p : 1.0 - std::pow(1.0 - p, double(clock.zone_step));
                int64_t bits;
                std::memcpy(&bits, &v, sizeof bits);
                return std::to_string(bits);
            }
            return stop();
        }
        if (kind == "steer") {
            const bool toward = args.rfind("toward,", 0) == 0;
            if (!toward && args.rfind("away,", 0) != 0) return stop();
            const std::vector<int64_t> n = numbers(args.substr(args.find(',') + 1));
            steer::Walker& wk = walker_of(z, rt, h, i);
            steer::Context sc = steer_context(z, rt, env, w, h, clock.zone_step);
            std::vector<std::string> rx;
            bool ok = false;
            if (toward) {
                ok = steer::toward(sc, wk, steer::Vec{n[0], n[1]}, n[2], n[3] != 0, rx);
            } else {
                static const int DX[4] = {0, 0, -1, 1}, DY[4] = {-1, 1, 0, 0};
                for (int k = 0; k < 4; ++k) {
                    const int tx = h.x + DX[k], ty = h.y + DY[k];
                    const bool inside = tx >= 0 && ty >= 0 && tx < env.width && ty < env.height;
                    sc.free_tile[k] = inside && !(env.flags[size_t(ty * env.width + tx)] & kBlocked) && !rt.occupancy.count(int32_t(ty * env.width + tx)) &&
                                      !(env.flags[size_t(ty * env.width + tx)] & kExit);
                }
                ok = steer::away(sc, wk, steer::Vec{n[0], n[1]}, rx);
            }
            rt.searches_left = sc.searches_left;
            h.blocked_ticks = wk.blocked_ticks;
            return walked(ok);
        }
        if (kind == "pickup") {  // World.try_pickup: the gold and what fits in the bag (MAX_STACKS 20), the pile gone when empty
            Pile* p = ground::find(z, h.x, h.y);
            if (!h.alive || p == nullptr) return "0";
            if (ground::owned_by_other(*p, env.tick, h.id)) return "0";
            Cold& cd = z.cold[i];
            bool got = false;
            if (p->gold > 0) {
                const json::Value* ch = cd.saved.find("character");
                json::Value* gold = const_cast<json::Value*>(ch != nullptr ? ch->find("gold") : nullptr);
                if (gold == nullptr || gold->type != json::Value::Type::Int) return stop();
                gold->i += p->gold;
                p->gold = 0;
                got = true;
            }
            std::vector<std::string> taken;
            for (size_t k = 0; k < p->items.size(); ++k) {
                const std::string& item = p->items.at(k).first;
                const int64_t count = p->items.at(k).second;
                const int64_t* have_n = cd.inventory.find(item);
                if (have_n == nullptr && cd.inventory.size() >= 20) continue;
                cd.inventory.set(item, (have_n != nullptr ? *have_n : 0) + count);
                taken.push_back(item);
                got = true;
            }
            for (const std::string& item : taken) p->items.erase(item);
            if (p->items.empty()) {
                for (size_t k = 0; k < z.ground.size(); ++k)
                    if (&z.ground[k] == p) {
                        z.ground.erase(z.ground.begin() + long(k));
                        break;
                    }
            }
            return got ? "1" : "0";
        }
        if (kind == "say") {
            const size_t comma = args.find(',');
            if (comma == std::string::npos) {
                speak(args);
                return "";
            }
            const size_t who = row_of(z, std::strtoll(args.c_str(), nullptr, 10));  // "id,situation": a word of the one it asked
            if (who == SIZE_MAX) return stop();
            speak_row(z, rt, env, w, dice, who, args.substr(comma + 1));
            return "";
        }
        if (kind == "join") {  // Group.join(gid, e): the asker joins the team of the one it asked
            const std::vector<int64_t> n = numbers(args);
            team_join(z, rt, w, n[0], i);
            return "";
        }
        if (kind == "form") {  // Group.form(leader = the asker, member = the one it asked): the new team's id
            const std::vector<int64_t> n = numbers(args);
            const size_t mr = row_of(z, n[1]);
            if (mr == SIZE_MAX) return stop();
            return std::to_string(team_form(z, rt, env, i, mr));
        }
        if (kind == "set_invite") return stop();  // an invitation to a player
        if (kind == "use") {  // World.use_item for a potion: it heals, restores mana or stamina; the answer is how many are left
            Cold& cd = z.cold[i];
            const int64_t* have_n = cd.inventory.find(args);
            const json::Value* it = env.items != nullptr ? env.items->find(args) : nullptr;
            if (it == nullptr) return stop();
            for (const char* k : {"slot", "throw", "teaches", "cures", "effect"})
                if (it->find(k) != nullptr) return stop();
            if (!h.alive || have_n == nullptr || *have_n <= 0 || env.tick < h.item_at) return std::to_string(have_n != nullptr ? *have_n : 0);
            auto intof = [&](const char* k) { const json::Value* v = it->find(k); return v == nullptr ? int64_t(-1) : v->type == json::Value::Type::Int ? v->i : int64_t(v->d); };
            h.item_at = after(env, h, h.item_at, 12, clock.zone_step, false);
            const int64_t left = *have_n - 1;
            if (left > 0) cd.inventory.set(args, left);
            else cd.inventory.erase(args);
            if (intof("heal") >= 0) h.hp = std::min(h.max_hp, h.hp + intof("heal"));
            if (intof("mana") >= 0) h.mana = std::min(h.max_mana, h.mana + intof("mana"));
            if (intof("stamina") >= 0) h.sta = std::min(h.max_sta, h.sta + intof("stamina"));
            resync();
            return std::to_string(left > 0 ? left : 0);
        }
        if (kind == "attack") {
            h.heading_x = int32_t(chain.a.heading_x);  // Fight turned it toward the target before the blow
            h.heading_y = int32_t(chain.a.heading_y);
            try_attack_char(z, rt, env, w, dice, i, clock.zone_step);
            if (!rt.stopped.empty()) {
                live.stopped = rt.stopped;
                return "";
            }
            return "1/" + std::to_string(h.heading_x) + "/" + std::to_string(h.heading_y);
        }
        if (kind == "shoot") {
            const std::vector<int64_t> n = numbers(args);
            const bool ok = try_shoot_char(z, rt, env, w, dice, i, n[0], n[1], clock.zone_step);
            if (!rt.stopped.empty()) {
                live.stopped = rt.stopped;
                return "";
            }
            return std::string(ok ? "1/" : "0/") + std::to_string(h.heading_x) + "/" + std::to_string(h.heading_y);
        }
        if (kind == "cast") {
            const size_t c1 = args.find(','), c2 = args.find(',', c1 + 1);
            const bool ok = try_cast_char(z, rt, env, w, dice, i, args.substr(0, c1), std::stoll(args.substr(c1 + 1, c2 - c1 - 1)), std::stoll(args.substr(c2 + 1)), clock.zone_step);
            if (!rt.stopped.empty()) {
                live.stopped = rt.stopped;
                return "";
            }
                resync();
            if (live.phase == "reflex") return ok ? "1" : "0";  // Recorder.reflex_react("cast", ...): the bare answer
            return std::string(ok ? "1/" : "0/") + std::to_string(h.heading_x) + "/" + std::to_string(h.heading_y);
        }
        if (kind == "move") {
            const std::vector<int64_t> n = numbers(args);
            const bool ok = try_move(z, rt, env, w, h, n[1], n[2], clock.zone_step);
            if (!rt.stopped.empty()) return "";
            return std::string(ok ? "1/" : "0/") + std::to_string(h.x) + "/" + std::to_string(h.y) + "/" + std::to_string(h.heading_x) + "/" + std::to_string(h.heading_y);
        }
        return stop();
    };
    std::function<void(decide::Context&)> fill_percept;  // the percept of the decision (Senses.look and the team's blackboard), again after a team is left
    live.decide_call = [&](const std::string& head, decide::Context& ctx) -> int64_t {
        auto bits = [](double d) {
            int64_t b;
            std::memcpy(&b, &d, sizeof b);
            return b;
        };
        const senses::Area ar{&w, &z, &env, &rt, env.beginner};
        if (head == "ask:target_valid") {  // Inputs.target_valid
            bool ok = false;
            if (h.target_id >= 0) {
                auto sl = z.slot.find(int32_t(h.target_id));
                if (sl != z.slot.end() && z.hot[size_t(sl->second)].live) {
                    const Hot& t = z.hot[size_t(sl->second)];
                    ok = t.alive && senses::can_harm(ar, i, size_t(sl->second)) && !senses::peaceful(ar, i, size_t(sl->second)) &&
                         std::max(std::abs(t.x - h.x), std::abs(t.y - h.y)) <= 12 + 4;
                }
            }
            return bits(ok ? 1.0 : 0.0);
        }
        if (head == "ask:greet_players") {  // Effects.greet: the players within three tiles that are not enemies
            int64_t near = 0;
            for (const Hot& o : z.hot)
                if (o.live && o.kind == Kind::Player && o.alive && std::max(std::abs(o.x - h.x), std::abs(o.y - h.y)) <= 3 && !senses::enemies(w, o, h)) ++near;
            return near;
        }
        if (head.rfind("then:", 0) == 0) {  // the decision's own effects are done by the body; the world's part is the greeting's words and a meditation
            if (head == "then:meditate" && !h.meditating) {  // Crafts.try_meditate: sit down when there is mana to gather and no fight these last seconds
                const CharState& cs = char_state(z, rt, env, w, i);
                if (h.alive && !h.ghost && !h.mounted && h.max_mana > 0 && h.mana < h.max_mana && env.tick - cs.ub.last_fight >= 50) {  // CALM_TICKS / 2
                    if (h.hidden) live.stopped = "an adventurer meditating while hidden";
                    else h.meditating = true;
                }
            }
            return 0;
        }
        if (head.rfind("say:", 0) == 0) {
            speak(head.substr(4));
            return 0;
        }
        if (head.rfind("check_leave:", 0) == 0) {  // Group.check_leave, then the look again (it reads the team)
            team_check_leave(z, rt, env, w, i);
            if (!rt.stopped.empty()) live.stopped = rt.stopped;
            ctx.g1 = ctx.g2 = h.group;
            if (live.stopped.empty()) fill_percept(ctx);
            return 0;
        }
        if (head.rfind("member_notes:", 0) == 0) {  // Group.member_notes
            team_member_notes(z, rt, env, w, dice, i);
            ctx.g2 = h.group;
            return 0;
        }
        if (head == "ask:invite_candidate") {  // Group.invitee over the characters within ASK_RANGE
            std::vector<int32_t> near;
            rt.grid.near(rt.grid_id, h.x, h.y, 8, 1, near);  // Senses.CHARS
            const size_t best = team_invitee(z, rt, env, w, i, near);
            if (best == SIZE_MAX) return bits(0.0);
            ctx.invitee = z.hot[best].id;
            return bits(1.0);
        }
        if (head == "ask:focus_valid") {  // Inputs.focus_valid: the team's focus, when it may fight it here
            focus_pick = -1;
            const Team* g = team_of(rt, h.group);
            if (g == nullptr) return bits(0.0);
            const int32_t f = team_focus_now(z, rt, env, w, *g);
            const size_t fr = f >= 0 ? row_of(z, f) : SIZE_MAX;
            if (fr != SIZE_MAX && z.hot[fr].alive && senses::can_harm(ar, i, fr) && !senses::peaceful(ar, i, fr)) {
                focus_pick = f;
                return bits(1.0);
            }
            return bits(0.0);
        }
        if (head == "target:who_focus") return focus_pick;
        if (head == "ask:needs_town" && !env.town_here) return bits(0.0);  // Group.needs_town: no town on this map
        if (head == "ask:event_here" && !env.event_here) return bits(0.0);  // Events.answers: no event on
        live.stopped = "an adventurer's decision asks the world: " + head;
        return 0;
    };
    fill_percept = [&](decide::Context& ctx) {
        senses::Area ar{&w, &z, &env, &rt, env.beginner};
        const senses::Look l = senses::look(ar, i);
        ctx.p = decide::Percept{};
        decide::Percept& p = ctx.p;
        if (const Team* g = team_of(rt, h.group)) {  // Recorder.decide_percept's team
            const size_t lr = row_of(z, g->leader);
            if (lr == SIZE_MAX) {
                live.stopped = "a team whose leader is not in the zone";
                return;
            }
            const Hot& ld = z.hot[lr];
            p.has_team = true;
            p.team.leader = g->leader;
            p.team.leader_found = true;
            p.team.leader_here = true;
            p.team.hold = g->hold;
            p.team.intent = g->intent;
            p.team.guard_here = g->has_guard && g->guard_zone == z.name;
            p.team.leader_safe = (env.flags[size_t(ld.y * env.width + ld.x)] & 4) != 0;
            p.team.leader_x = ld.x;
            p.team.leader_y = ld.y;
            p.team.moved = ld.moved_tick;
            p.team.role = role_of(w, env, z, i);
        }
        for (int32_t id : l.foes) p.foes.push_back(id);
        p.ally_foe = l.ally_foe;
        p.prey = l.prey;
        p.pile_x = l.pile_x;
        p.pile_y = l.pile_y;
        p.allies = l.allies;
        p.hostiles = l.hostiles;
        for (int32_t id : l.enemies) {
            const Hot& c = z.hot[size_t(z.slot.at(id))];
            decide::Enemy en;
            en.id = id;
            en.level = c.level;
            en.hp = c.hp;
            en.max_hp = c.max_hp;
            en.enemies = senses::enemies(w, h, c);
            p.enemies.push_back(en);
        }
    };
    live.context = fill_percept;
    const std::string why = think::run(*env.think, chain, dice, env.tick, clock.ztick, clock.decision_steps, jint(z.cold[i].saved.find("mind") != nullptr ? z.cold[i].saved.find("mind")->find("session_end") : nullptr, -1), live);
    if (!why.empty()) return why;
    adventurer::write_back(chain, w, z, i);
    return "";
}

std::string step(Zone& z, Runtime& rt, const Env& env, const World& w) {
    zoneclock::StepIn in;
    in.tick = env.tick;
    in.steps = z.steps;
    in.last = z.last;
    in.tier = z.tier;
    in.has_player = env.has_player;
    if (env.ladder_level > 0) {  // a zone in outline never steps here; one with a player keeps level 0's row
        const int lv = env.has_player || z.tier == 2 ? 0 : env.ladder_level;
        in.ladder = true;
        in.amb = env.clock.ladder_amb[lv];
        in.scap = env.clock.ladder_scap[lv];
        in.envp = env.clock.ladder_envp[lv];
        in.env_last = z.env_last;
    }
    const int64_t last_before = z.last >= 0 ? z.last : env.tick - 1;
    const zoneclock::StepOut clock = zoneclock::step(env.clock, in);
    z.steps = clock.steps;
    z.last = clock.last;
    if (env.ladder_level > 0) z.env_last = clock.env_last;
    // Who sleeps (the zone's list; membership only counts); the dead rest in it too.
    std::set<int32_t> asleep(z.asleep.begin(), z.asleep.end());
    for (int32_t id : z.dead) asleep.insert(id);
    rt.arrived.clear();
    load_teams(z, rt, w);
    if (!rt.stopped.empty()) return rt.stopped;
    rt.searches_left = clock.searches;
    if (!rt.space.has_map(1)) rt.space.set_map(1, env.width, env.height, env.flags);
    if (clock.env_n != 0) ground::sweep(z, env.tick);
    respawn_due(z, rt, env, w, asleep);
    rt.any_asleep = !asleep.empty();
    rt.sleepers = &asleep;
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
        if (h.kind != Kind::Npc) {
            if (!m.effects.empty()) {  // _tick_effects before the upkeep, as for a creature
                tick_effects_row(z, rt, env, w, dice, i, clock.seconds);
                if (!rt.stopped.empty()) return rt.stopped;
            }
            // A player standing still: its upkeep (the health and stamina it mends, survival out of a fight); its turns come from its keys.
            if (h.meditating && h.kind == Kind::Player) return "a player who is meditating";
            CharState& cs = char_state(z, rt, env, w, i);
            upkeep::Body b = cs.ub;
            b.hp = h.hp; b.max_hp = h.max_hp; b.mana = h.mana; b.max_mana = h.max_mana; b.sta = h.sta; b.max_sta = h.max_sta;
            b.regen = h.regen; b.level = h.level; b.meditating = h.meditating;
            upkeep::run(uk, env.tick, last_before, b);
            h.hp = b.hp; h.mana = b.mana; h.sta = b.sta;
            h.meditating = b.meditating;
            if (b.meditation != cs.ub.meditation) z.warm[i].skills.set(nm(w.names.skills, "meditation"), b.meditation);
            if (b.survival != cs.ub.survival) z.warm[i].skills.set(nm(w.names.skills, "survival"), b.survival);
            cs.ub = b;
            if (h.kind == Kind::Adventurer && h.alive) {  // the dead think nothing
                const std::string why = adventurer_tick(z, rt, env, w, dice, i, clock);
                if (!why.empty()) return why;
                if (!rt.stopped.empty()) return rt.stopped;
            }
            continue;
        }
        if (!m.effects.empty()) {
            tick_effects_row(z, rt, env, w, dice, i, clock.seconds);
            if (!rt.stopped.empty()) return rt.stopped;
            // A bite that kills ends the creature, not its tick: its upkeep and dispatch follow as in the world's loop.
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
        e.effects = !m.effects.empty();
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
        c.mover = [&](int64_t, int64_t dx, int64_t dy) { return try_move(z, rt, env, w, h, dx, dy, clock.zone_step); };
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
        if (out == "sleep") {
            asleep.insert(h.id);
            rt.any_asleep = true;
        } else if (out == "think") {
            const std::string why = think(z, rt, env, w, dice, i, clock);
            if (!why.empty()) return why;
            if (!rt.stopped.empty()) return rt.stopped;
        }
        (void)reactions;
    }
    z.rng = int64_t(dice.state());
    z.asleep.assign(asleep.begin(), asleep.end());
    // Each team's blackboard, once the zone has run: on the decision steps of the zone, by the team's id (World.step_finish).
    for (auto& kv : rt.teams) {
        if ((clock.ztick + kv.second.id) % clock.decision_steps != 0) continue;
        team_update(z, rt, env, w, kv.second);
        if (!rt.stopped.empty()) return rt.stopped;
    }
    return "";
}

std::string kill_creature(Zone& z, Runtime& rt, const Env& env, const World& w, int32_t id, int32_t killer_id) {
    auto it = z.slot.find(id);
    if (it == z.slot.end()) return "no such body";
    const size_t i = size_t(it->second);
    Hot& h = z.hot[i];
    Warm& m = z.warm[i];
    if (h.kind != Kind::Npc || !h.alive) return "a kill of something that is not a living creature";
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
    killer.id = killer_id >= 0 ? killer_id : h.id;
    killer.kind = "npc";
    CharState* kcs = nullptr;
    size_t ki = 0;
    {
        auto ks = killer_id >= 0 && killer_id != h.id ? z.slot.find(killer_id) : z.slot.end();
        if (ks != z.slot.end() && z.hot[size_t(ks->second)].live && z.hot[size_t(ks->second)].kind != Kind::Npc) {
            ki = size_t(ks->second);
            const Hot& kh = z.hot[ki];
            if (kh.kind != Kind::Adventurer) return "a kill by a player";
            // _remember_kill: two friends who both had threat on it (100: one point of damage) +10 each way; the one it was attacking, under
            // 30% health and saved by someone else, +25 for the killer; the one who had claimed it, -20 for someone else's kill.
            std::vector<int32_t> fought;
            for (size_t k = 0; k < m.threat.size(); ++k) {
                auto fs = z.slot.find(int32_t(m.threat.at(k).first));
                if (fs != z.slot.end() && z.hot[size_t(fs->second)].live && z.hot[size_t(fs->second)].kind != Kind::Npc && m.threat.at(k).second >= 100)
                    fought.push_back(fs->second);
            }
            std::sort(fought.begin(), fought.end(), [&](int32_t a, int32_t b) { return z.hot[size_t(a)].id < z.hot[size_t(b)].id; });
            auto friends = [&](const Hot& a, const Hot& b) {
                if (!b.alive || b.ghost || b.kind == Kind::Npc) return false;
                if (a.id == b.id || a.side == b.side) return true;
                auto sd = [&](const Hot& x) { return x.side >= 0 ? w.sides.name(x.side) : std::string(); };
                const std::string sa = sd(a), sb = sd(b);
                return (sa == "host" || sa == "unsworn") && (sb == "host" || sb == "unsworn");
            };
            for (size_t a = 0; a < fought.size(); ++a)
                for (size_t b = a + 1; b < fought.size(); ++b)
                    if (friends(z.hot[size_t(fought[a])], z.hot[size_t(fought[b])])) {
                        if (z.hot[size_t(fought[a])].kind == Kind::Adventurer) memory_note(z, size_t(fought[a]), z.hot[size_t(fought[b])].id, 10);
                        if (z.hot[size_t(fought[b])].kind == Kind::Adventurer) memory_note(z, size_t(fought[b]), z.hot[size_t(fought[a])].id, 10);
                    }
            auto vs = h.target_id >= 0 ? z.slot.find(int32_t(h.target_id)) : z.slot.end();
            if (vs != z.slot.end() && z.hot[size_t(vs->second)].live && vs->second != int32_t(ki) && z.hot[size_t(vs->second)].alive &&
                z.hot[size_t(vs->second)].hp * 10 < z.hot[size_t(vs->second)].max_hp * 3 && z.hot[size_t(vs->second)].kind == Kind::Adventurer)
                memory_note(z, size_t(vs->second), kh.id, 25);
            auto os = h.claimed_by >= 0 ? z.slot.find(int32_t(h.claimed_by)) : z.slot.end();
            if (os != z.slot.end() && z.hot[size_t(os->second)].live && os->second != int32_t(ki) && z.hot[size_t(os->second)].kind == Kind::Adventurer)
                memory_note(z, size_t(os->second), kh.id, -20);
            kcs = &char_state(z, rt, env, w, ki);
            to_kill_char(z, rt, env, w, ki, killer);
        }
    }
    // The teammates alive within TEAM_XP_RANGE of the creature share the experience, in the team's order.
    std::vector<kill::Char> team;
    std::vector<size_t> team_rows;
    if (kcs != nullptr && z.hot[ki].group >= 0)
        if (const Team* g = team_of(rt, z.hot[ki].group))
            for (int32_t id : g->members) {
                const size_t mr = row_of(z, id);
                if (mr == SIZE_MAX || mr == ki || !z.hot[mr].alive || cheb(z.hot[mr].x, z.hot[mr].y, h.x, h.y) > T_XP_RANGE) continue;
                kill::Char mc;
                to_kill_char(z, rt, env, w, mr, mc);
                team.push_back(mc);
                team_rows.push_back(mr);
            }
    Dice dice;
    dice.set_state(uint64_t(z.rng));
    kill::Result r = kill::kill_creature(*env.speech, dice, env.tick, env.turns_open, t_body, c, killer, team, t_body.faction);
    z.rng = int64_t(dice.state());
    if (kcs != nullptr) from_kill_char(z, rt, env, w, ki, killer);  // what the kill did to the killer: experience, levels, luck, words
    for (size_t k = 0; k < team.size(); ++k) from_kill_char(z, rt, env, w, team_rows[k], team[k]);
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
