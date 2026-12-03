#pragma once
// The core state of the simulation (docs/ENGINE.md E2): a world is zones, a
// zone is its bodies in three parallel tiers (hot, warm, cold) in the order
// GDScript walks them, and the save the GDScript game writes loads into it.
// Plain C++: no Godot. E2's first commit: the layout, the loader and the dump
// of G3's format; the rules that run on it come with E4 to E7.
#include <cstdint>
#include <map>
#include <string>
#include <unordered_map>
#include <vector>

#include "engine/json.h"
#include "engine/small_map.h"

namespace engine {

// Strings of the rules turned to small integers once, on first sight (or, for
// content tables, in the key order of the file so both engines number alike).
class Interner {
public:
    int32_t intern(const std::string& s);
    int32_t find(const std::string& s) const;  // -1 when unknown
    const std::string& name(int32_t i) const { return names_[size_t(i)]; }
    size_t size() const { return names_.size(); }

private:
    std::vector<std::string> names_;
    std::unordered_map<std::string, int32_t> ids_;
};

enum class Kind : uint8_t { Npc, Adventurer, Player };
const char* kind_name(Kind k);

// Hot: read in the decisions of every tick (docs/ENGINE.md E2 point 3).
struct Hot {
    int32_t id = 0;
    bool live = true;  // false: a tombstone (the body left the zone)
    Kind kind = Kind::Npc;
    int32_t template_id = -1;  // index in World::templates, -1 for characters
    int32_t faction = -1, side = -1, family = -1, activity = -1;  // interned
    // flags
    bool alive = true, hostile = false, vendor = false, banker = false, crafter = false, boss = false,
         hidden = false, ghost = false, meditating = false, mounted = false, sailing = false, safe_mode = false,
         rich = false, fight_seen = true, guard_post = false;
    int32_t x = 0, y = 0, prev_x = 0, prev_y = 0, heading_x = 0, heading_y = 1, home_x = 0, home_y = 0,
            goal_x = -1, goal_y = -1, loot_x = -1, loot_y = -1;
    int64_t hp = 0, max_hp = 0, mana = 0, max_mana = 0, sta = 0, max_sta = 0, level = 1;
    int64_t min_hit = 0, max_hit = 0, armor = 0, hp_gain = 0, mana_gain = 0, regen = 0, aggro_range = 0, attack_delay = 0, move_delay = 0;
    int64_t move_at = 0, attack_at = 0, cast_at = 0, item_at = 0, wait_until = 0, flank_until = -1, last_turn = -1,
            moved_tick = -1000, last_hit_tick = 0, respawn_at = 0, blocked_ticks = 0, decisions = 0;
    int64_t target_id = -1, claimed_by = -1, group = -1, fight_seen_id = -1;
};

// Warm: fixed-size state read in fights.
struct Warm {
    SmallMap<std::string, int64_t> skills, attrs, effects, effect_power, effect_source, ability_ready;
    SmallMap<std::string, std::string> equipment;
    SmallMap<int64_t, int64_t> threat;
    int64_t xp_reward = 0, gold_min = 0, gold_max = 0;
};

// Cold: rare state. `inventory` is parsed (the dump hashes the bag); `saved`
// keeps the body's whole record from the save, so a later save loses nothing.
struct Cold {
    std::string display_name;
    SmallMap<std::string, int64_t> inventory;
    json::Value saved;
};

// A pile on the ground (sim/world.gd drop_on_ground) and a tile being worked on.
struct Pile {
    int32_t x = 0, y = 0;
    int64_t gold = 0, expires = -1, owner = -1, owned_until = 0;
    bool bag = false;
    SmallMap<std::string, int64_t> items;
};
struct Worked {
    int32_t x = 0, y = 0;
    int64_t value = 0;
};

struct Zone {
    std::string name;
    int64_t steps = -1, last = -1, as_of = -1, due = -1, saved_at = 0;
    bool has_rng = false;
    int64_t rng = 0;
    // The bodies, appended in the order GDScript's Dictionary keeps them;
    // a body that leaves leaves a tombstone (hot[i].live == false).
    std::vector<Hot> hot;
    std::vector<Warm> warm;
    std::vector<Cold> cold;
    std::unordered_map<int32_t, int32_t> slot;  // id -> index in the vectors
    std::vector<int32_t> asleep, dead;
    std::vector<Pile> ground;    // in the order the piles were made (GDScript's Dictionary order)
    std::vector<Worked> worked;  // tiles being worked on, in order
    size_t live_count() const { return slot.size(); }
};

// Constants of the rules that are not in content/ (sim/world.gd ATTACK_DELAY
// and CREATURE_MIN_MOVE_DELAY, sim/data.gd CREATURE_ATTACK_NORMAL); the
// extra-lines check of tools/native_test.sh compares what they produce.
constexpr int64_t ATTACK_DELAY = 16;
constexpr int64_t CREATURE_MIN_MOVE_DELAY = 6;
constexpr int64_t CREATURE_ATTACK_NORMAL = 16;

struct World {
    int64_t tick = 0;
    int64_t rng = 0;
    int64_t next_id = 0, player_id = -1;
    std::map<std::string, Zone> zones;  // by name (the dump's order)
    std::vector<std::string> zone_order;  // the order GDScript walks zones in (the save's key order)
    Interner templates;                  // content/npcs.json key order
    Interner activities, factions, families, sides;
    json::Value npcs, classes;                   // content/npcs.json, for the templates
    json::Value roster, event, groups;   // kept as saved
};

// Parses a save (what sim/world.gd's save_state writes, as JSON text) into a
// world. `root`: the repo, for content/. Throws json::ParseError on a save it
// cannot read.
World load_save(const std::string& root, const std::string& save_json);

// Godot's String.hash() of UTF-8 text, as GDScript's hash() returns it.
uint32_t godot_hash(const std::string& utf8);

// The dump of docs/ENGINE.md 4.3 for the world as it stands (no events).
std::string dump(const World& w);
// What a save holds that those lines do not: per body its delays, per zone its
// piles and worked tiles (tools/save_dump.gd writes the same from GDScript).
std::string dump_extra(const World& w);

}  // namespace engine
