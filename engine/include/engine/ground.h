#pragma once
// The ground of a zone (sim/world.gd drop_on_ground, the sweep of expired
// piles, loot_owned_by_other) and the dead list with its respawns
// (_rest_dead, _respawn_due, _tick_respawn): docs/ENGINE.md E4b.
#include <cstdint>
#include <map>
#include <set>
#include <string>
#include <vector>

#include "engine/dice.h"
#include "engine/json.h"
#include "engine/kill.h"
#include "engine/world.h"

namespace engine::ground {

constexpr int64_t LOOT_TICKS = 6000;  // 300 s

Pile* find(Zone& z, int32_t x, int32_t y);
// World.drop_on_ground.
void drop(Zone& z, int64_t tick, int32_t x, int32_t y, const std::string& item, int64_t count, int64_t gold);
// The deposits and the owner of a creature's death (kill::Result) on its tile.
void apply_kill(Zone& z, int64_t tick, int32_t x, int32_t y, const kill::Result& r);
// World.loot_owned_by_other.
bool owned_by_other(const Pile& p, int64_t tick, int64_t id);
// The once-a-second sweep: erases the piles whose time is up, keeps the order. Returns how many.
size_t sweep(Zone& z, int64_t tick);

Pile pile_from_json(const json::Value& v);
bool same_pile(const Pile& a, const Pile& b);  // items compared as maps

// World._rest_dead: the id joins the dead list (once), is asleep, and the next respawn is the earliest.
void rest_dead(std::vector<int64_t>& dead, std::set<int64_t>& asleep, int64_t& dead_next, int64_t id, int64_t respawn_at);

// What World._respawn_due finds of one listed body once its respawn was tried.
struct DueBody {
    bool exists = false, alive_before = false, alive_after = false;
    int64_t respawn_at_after = 0;
};
// World._respawn_due's bookkeeping over the dead list, in its order.
void respawn_due(std::vector<int64_t>& dead, std::set<int64_t>& asleep, int64_t& dead_next, const std::map<int64_t, DueBody>& bodies);

}  // namespace engine::ground

namespace engine::respawn {

constexpr int64_t RANDOM_SPAWN_TRIES = 12, TICKS_PER_SECOND = 20;

// What _tick_respawn reads and writes of a body (sim/recorder.gd respawn_state).
struct Body {
    int64_t id = 0, hp = 0, max_hp = 0, mana = 0, max_mana = 0, sta = 0, max_sta = 0, move_at = 0, attack_at = 0, cast_at = 0,
            first_blow_tick = -1, respawn_at = 0;
    int32_t x = 0, y = 0, px = 0, py = 0, hx = 0, hy = 0;
    std::string kind;
    bool alive = false, ghost = false, hurt_player = false;
    std::map<std::string, int64_t> effects, ability_ready;
    bool operator==(const Body& o) const;
};
Body body_from_json(const json::Value& v);

// One draw of World._random_spot as GDScript saw it: the tile and why it was refused (or not).
struct Spot {
    int32_t x = 0, y = 0;
    bool occupied = false, near_player = false;
};

// Context only the world can give: `mode` bit 1 = the body spawns anywhere (R4), bit 2 = a player whose
// home is another zone; the walkable window of radius 5 round `origin` (121 flags, rows from the top);
// for a random spot, the number of spawn tiles and what each draw found.
struct Context {
    int64_t mode = 0;
    int32_t origin_x = 0, origin_y = 0;
    std::string window;
    int64_t tiles = 0;
    std::vector<Spot> spots;
};

// World._free_near over the window: (-1, -1) when none within 5 tiles.
std::pair<int32_t, int32_t> free_near(const Context& c);

// World._tick_respawn. Returns false when it is not yet time. `reactions` as "kind:id", in order
// (switch_zone, senses_touch, restock). The dice are drawn for the random spot, one draw per try.
bool tick_respawn(Dice& dice, int64_t tick, Body& e, const Context& c, std::vector<std::string>& reactions);

}  // namespace engine::respawn
