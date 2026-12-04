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
#include "engine/rows.h"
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

// Warm: fixed-size state read in fights.
// WARM_VERSION (docs/ENGINE.md E7a, the warm block): the names of skills, attributes, effects, slots, items and abilities are interned
// numbers (`World::names`, numbered in the order of their content files: skill_labels, attributes, effects, slots, items, and the
// abilities of npcs.json in first-seen order), never strings; every field is plain data.
using Name = int32_t;
// WARM_VERSION changes whenever a field of Warm is added, removed, moved or changes type, or the numbering of a name table changes.
// The static_assert below makes a change that forgets to bump it fail to compile (as ROWS_VERSION does for the hot row).
constexpr int32_t WARM_VERSION = 1;
struct Warm {
    SmallMap<Name, int64_t> skills, attrs, effects, effect_power, effect_source, ability_ready;
    SmallMap<Name, Name> equipment;  // slot -> item
    SmallMap<int64_t, int64_t> threat;
    SmallMap<Name, int64_t> reputation;  // per side (World::sides numbers), -100..100: a character's standing with each side
    // A readied blow (SPELLS S4): `what` is a number of `World::names.blows`, left in blows, until in ticks (an absolute tick), ticks its length.
    struct NextBlow {
        Name what = -1;
        int64_t left = 0, until = 0, ticks = 0;
    } next_blow;                          // what == -1: none
    int64_t gate_at = 0;                  // a gate opening (SPELLS S3): the tick it opens, 0: none
    Name class_id = -1, race_id = -1;     // identity: numbers of World::names.classes and .races, -1: none (a creature)
    int64_t xp_reward = 0, gold_min = 0, gold_max = 0;
};

static_assert(sizeof(Warm) == 1448, "WARM_VERSION: the size of the warm block changed");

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
    int64_t steps = -1, last = -1, as_of = -1, due = -1, saved_at = 0, env_last = -1;  // env_last: the ground sweep's own clock, only while the overload ladder slowed it (SCALE 18.12)
    int64_t tier = 0, dead_next = int64_t(1) << 60;  // not saved: the tier is worked out by the zone clock, dead_next again at the first respawn pass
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

// What the Server line reads of a zone (engine/include/engine/rows.h).
inline ZoneView view(const Zone& z) { return {ROWS_VERSION, z.hot.data(), z.hot.size()}; }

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
    int64_t next_group = 1;  // the id the next team gets (World._next_group)
    std::map<std::string, Zone> zones;  // by name (the dump's order)
    std::vector<std::string> zone_order;  // the order GDScript walks zones in (the save's key order)
    Interner templates;                  // content/npcs.json key order
    Interner activities, factions, families, sides;
    struct Names {
        Interner skills, attrs, effects, slots, items, abilities, blows, classes, races;
    } names;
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
