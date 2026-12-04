#pragma once
// The hot row of a body: the layout the Server line's native update builder and snapshot phase read (docs/ENGINE.md E7a,
// docs/SCALE.md S5 and S7). Plain fields only: no strings, no heap pieces, int64 ticks and amounts, int32 ids, coordinates and
// interned names (numbered in the order of the content files). A zone keeps one array of these in the order GDScript walks its
// bodies; a body that leaves leaves a tombstone (`live == false`) until the zone is compacted, so a reader skips the dead rows and
// never assumes the index of a body stays. Ids are never reused.
//
// ROWS_VERSION changes whenever a field of the row is added, removed, moved or changes type: the reader checks it at start. The
// static_asserts below fix the size and where each field sits, so a change that forgets to bump the version does not compile.
// The warm block (effects, threat, skills...) and the cold record are not part of this promise.
#include <cstddef>
#include <cstdint>
#include <type_traits>

namespace engine {

constexpr int32_t ROWS_VERSION = 1;

enum class Kind : uint8_t { Npc, Adventurer, Player };
const char* kind_name(Kind k);

// Hot: read in the decisions of every tick (docs/ENGINE.md E2 point 3). Eight-byte fields first, then four, then the flags.
struct Hot {
    // 8 bytes: amounts, delays and timers (ticks), and the ids of other bodies (-1: none)
    int64_t hp = 0, max_hp = 0, mana = 0, max_mana = 0, sta = 0, max_sta = 0, level = 1;
    int64_t min_hit = 0, max_hit = 0, armor = 0, hp_gain = 0, mana_gain = 0, regen = 0, aggro_range = 0, attack_delay = 0, move_delay = 0;
    int64_t move_at = 0, attack_at = 0, cast_at = 0, item_at = 0, wait_until = 0, flank_until = -1, last_turn = -1,
            moved_tick = -1000, last_hit_tick = 0, respawn_at = 0, blocked_ticks = 0, decisions = 0;
    int64_t target_id = -1, claimed_by = -1, group = -1, fight_seen_id = -1;
    // 4 bytes: the id, interned names (-1: none) and tiles
    int32_t id = 0;
    int32_t template_id = -1;  // index in World::templates, -1 for characters
    int32_t faction = -1, side = -1, family = -1, activity = -1;
    int32_t x = 0, y = 0, prev_x = 0, prev_y = 0, heading_x = 0, heading_y = 1, home_x = 0, home_y = 0,
            goal_x = -1, goal_y = -1, loot_x = -1, loot_y = -1;
    // 1 byte each
    Kind kind = Kind::Npc;
    bool live = true;  // false: a tombstone (the body left the zone)
    bool alive = true, hostile = false, vendor = false, banker = false, crafter = false, boss = false, hidden = false, ghost = false,
         meditating = false, mounted = false, sailing = false, safe_mode = false, rich = false, fight_seen = true, guard_post = false;
};

static_assert(std::is_standard_layout_v<Hot> && std::is_trivially_copyable_v<Hot>, "a row is plain data");
static_assert(sizeof(Hot) == 352, "ROWS_VERSION: the size of a hot row changed");
static_assert(offsetof(Hot, hp) == 0 && offsetof(Hot, max_hp) == 8 && offsetof(Hot, mana) == 16 && offsetof(Hot, level) == 48, "ROWS_VERSION: amounts moved");
static_assert(offsetof(Hot, min_hit) == 56 && offsetof(Hot, move_delay) == 120, "ROWS_VERSION: combat fields moved");
static_assert(offsetof(Hot, move_at) == 128 && offsetof(Hot, decisions) == 216, "ROWS_VERSION: timers moved");
static_assert(offsetof(Hot, target_id) == 224 && offsetof(Hot, fight_seen_id) == 248, "ROWS_VERSION: ids of others moved");
static_assert(offsetof(Hot, id) == 256 && offsetof(Hot, template_id) == 260 && offsetof(Hot, activity) == 276, "ROWS_VERSION: ids and names moved");
static_assert(offsetof(Hot, x) == 280 && offsetof(Hot, loot_y) == 324, "ROWS_VERSION: tiles moved");
static_assert(offsetof(Hot, kind) == 328 && offsetof(Hot, live) == 329 && offsetof(Hot, alive) == 330 && offsetof(Hot, guard_post) == 344, "ROWS_VERSION: flags moved");

// What a reader gets of a zone: its rows in walk order (tombstones included) and how many there are. The occupancy array and the
// grid cells arrive with the zone step (E7a's next commit) as more members after these, under the same version rule.
struct ZoneView {
    int32_t version = ROWS_VERSION;
    const Hot* rows = nullptr;
    size_t count = 0;
};

}  // namespace engine
