#pragma once
// The zone's step over the real rows (World._step_zone, docs/ENGINE.md E7a), first slice: the clock, the upkeep of every body, and
// the creatures' sleep / idle / wander (the creature dispatch of E5e with its try_move done here, on the rows and the occupancy),
// for a zone no character is near and where nobody dies. What it does not do yet stops it (`unsupported` says what), not guesses:
// effects, creatures that think (threats, targets), characters, towns and travel.
#include <cstdint>
#include <map>
#include <set>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <vector>

#include "engine/combat.h"
#include "engine/creature.h"
#include "engine/upkeep.h"
#include "engine/dice.h"
#include "engine/effects.h"
#include "engine/grid.h"
#include "engine/kill.h"
#include "engine/space.h"
#include "engine/items.h"
#include "engine/spells.h"
#include "engine/steer.h"
#include "engine/think.h"
#include "engine/world.h"
#include "engine/zoneclock.h"

namespace engine::zone_step {

// What the step needs of the world around the zone: its map's flags (GameMap.native_flags: blocked 1, sight 2, safe 4, exit 8)
// and the switches of the tick.
struct Env {
    int64_t tick = 0;
    int width = 0, height = 0;
    std::vector<uint8_t> flags;
    bool town_here = false, event_here = false;  // the map has a town; an event is on in this zone (not built: the step stops when it is asked)
    int64_t level_lo = 0, level_hi = 0;      // the map's level band (GameMap.levels), 0 and 0: none
    bool beginner = false;                  // GameMap.beginner(): the Isle and the grounds (no fights between characters)
    bool has_player = false, quiet = true, sleeping = true, turns_open = true, random_spawns = true;
    zoneclock::Consts clock;
    int ladder_level = 0;                   // the overload ladder A (SCALE 18.12): a zone with no player uses the row of this level (an input, never measured here)
    const json::Value* stab_aptitude = nullptr;  // content/stab_aptitude.json
    const json::Value* items = nullptr;   // content/items.json (a drop's line decides whether it is named in the bestiary)
    const kill::Speech* speech = nullptr;
    const spells::Table* spells = nullptr;  // the creatures' spells (a turn reads them)
    const effects::Table* fx = nullptr;     // content/effects.json (applying an effect reads it)
    const combat::Tables* combat = nullptr;  // classes, items and races (a blow reads them)
    const items::Table* item_table = nullptr;  // items, spells and classes for the casts of characters (E7a e5)
    const think::Tables* think = nullptr;    // the adventurers' rules (decisions, reflexes, acts), E7a e1b
    std::string side;                       // the map's side ("concord", "host", ...), "" for none
    int32_t side_faction = -1;              // the faction id of the map's side (GameMap.side), -1 for none
};

// What a character's row does not hold (the player's private part stays a cold record, ENGINE.md E7a): made on first use from the saved
// record, then kept by the step.
struct CharState {
    combat::Body cb;                            // what a blow reads of it (skills, attributes, what it wears)
    upkeep::Body ub;                            // its practice, skill bases, last fight, survival and meditation skills
    std::map<int64_t, creature::Token> tokens;  // the attack tokens held on it, by attacker
    bool newcomer = false;                      // still on the Isle's level cap
    int64_t speak_ready = 0, last_hit = -1, xp = 0;     // Entity.speak_ready, Entity.last_hit (the id of the last body it struck)
                       // an adventurer's next word (Entity.speak_ready)
};

// A team (sim/ai/group.gd): the record of w.groups, kept by the step for the teams whose members are all in the zone.
struct Team {
    int32_t id = 0, leader = -1, focus = -1;
    std::vector<int32_t> members;  // the leader first
    std::string intent = "hunt", anchor_zone;
    int32_t ax = 0, ay = 0;
    bool hold = false, has_guard = false;
    int64_t formed = 0;
    int32_t guard_at_x = 0, guard_at_y = 0, guard_safe_x = 0, guard_safe_y = 0;
    int64_t guard_until = 0;
    std::string guard_zone;
};

// The zone's runtime: the tiles bodies stand on (World.occupancy) kept beside the rows.
struct Runtime {
    std::unordered_map<int32_t, int32_t> occupancy;  // y * width + x -> id
    std::vector<int32_t> spawn_tiles;                // World._spawn_tiles_of, in reading order (made on first use)
    bool spawn_tiles_made = false;
    Grid grid;                                       // the senses grid (Senses): the bodies filed by plane, kept with the rows
    int grid_id = 1;
    Space space;                                     // the zone's walls for find_path (zone id 1)
    std::unordered_map<int32_t, steer::Walker> walkers;  // Steer's per-body state (path, waits), made from the saved record on first use
    std::unordered_map<int32_t, CharState> chars;    // the characters of the zone
    std::unordered_map<int32_t, think::Chain> minds; // the adventurers' minds (docs/ENGINE.md E7a e1b), made from the saved record on first use
    std::unordered_map<int32_t, bool> hurt_player;   // World.hurt_player of a creature that struck a player
    std::unordered_set<int32_t> arrived;             // who came back to life this tick (Senses.near leaves them out)
    int64_t searches_left = 0;                       // World.searches_left: the zone's path searches of this step
    std::set<int32_t>* sleepers = nullptr;           // the step's asleep set (a blow wakes its target)
    bool any_asleep = false;                         // something sleeps (a mover of a soldier wakes it: not built)
    int64_t needy_tick = -1;                         // Senses.needy: the list is made once a tick, at the first ask
    std::vector<int32_t> needy;                      // those hurt (under half health) or ailing when it was made
    std::map<int32_t, Team> teams;                   // the teams of the zone (World.groups), loaded from the save at the first step
    bool teams_made = false;
    std::map<std::string, int64_t> cast_kinds;       // casts that went off, by kind (a count for the shadow's report, not state)
    int64_t next_group = 1;
    std::string stopped;                             // set by a rule that needs what is not built yet
};
Runtime make_runtime(const Zone& z, int width, int height);
CharState& char_state(Zone& z, Runtime& rt, const Env& env, const World& w, size_t row);
bool hurt_player_of(const Zone& z, const Runtime& rt, size_t row);

// A creature's death by nothing a character did (killer = itself): World._kill for a creature, on the rows (the kill rules of E4b, the pile
// on its tile, the dead list). `turns_open` is the Env's. `killer` is the body that struck it (-1: itself). Returns "" or what it cannot do.
std::string kill_creature(Zone& z, Runtime& rt, const Env& env, const World& w, int32_t id, int32_t killer = -1);

// One tick of the zone. Returns "" or what it cannot do yet (the zone is then left as it was at the first such body).
std::string step(Zone& z, Runtime& rt, const Env& env, const World& w);

}  // namespace engine::zone_step
