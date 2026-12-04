#pragma once
// The zone's clock and who runs this tick (World._step_zone's prologue, World._zone_order and World._work_tiers, docs/ENGINE.md E7a):
// each zone's own step count and "last ran" tick, the boundaries crossed since, how often its bodies decide; and the tiers
// (near, far, outline) with the order the tick runs the zones in. Pure integer arithmetic over the zone list and its exits.
#include <cstdint>
#include <string>
#include <vector>

#include "engine/json.h"

namespace engine::zoneclock {

struct Consts {
    int64_t far_every = 4, near_exits = 1, outline_exits = 4, decision_ticks = 10, regen_interval = 40, ticks_per_second = 20;
};
// "" when the recorded constants (Recorder.zclock_k) are ours, else the first that differs.
std::string check_consts(const Consts& c, const json::Value& k);

// One zone's step: the top of World._step_zone. `steps`/`last` < 0: the zone has none yet (a new zone's first step).
struct StepIn {
    int64_t tick = 0, steps = -1, last = -1, tier = 0;
    bool has_player = false;
};
struct StepOut {
    int64_t steps = 0, ztick = 0, zone_step = 1, decision_steps = 10, last = 0, seconds = 0, sta_n = 0, regen_n = 0;
    bool second_tick = false;
    bool operator==(const StepOut& o) const;
};
StepOut step(const Consts& k, const StepIn& in);
StepIn step_in_from_json(const json::Value& v);
StepOut step_out_from_json(const json::Value& v);

// The tiers and the order: one call of World._zone_order.
struct Zone {
    std::string name;
    std::vector<std::string> exits;  // the zones its exits lead to, in the map's order (known or not)
    int64_t tier = -1;               // before: -1 none yet
    bool has_as_of = false;          // before: outline's as_of kept
};
struct OrderIn {
    int64_t tick = 0, zone_step = 1;
    bool far = true, outline = true, players_empty = false, has_current = true;
    std::string current;
    std::vector<std::string> homes, held, far_order, zone_names;  // zone_names: zones in the dictionary's order
    std::vector<Zone> zones;                                       // same order
    std::string key_before;                                        // the tier key the world kept ("|" written "~")
};
struct Change {  // a zone's tier work: its new tier and what the world must do about it
    std::string zone;
    int64_t tier = 0;
    bool as_of = false;     // first in outline: as_of = tick, due = tick + MAX_STALE
    bool far_since = false;  // far_since = tick
    int enter = 0;           // 1: into outline, 2: out of it
    bool operator==(const Change& o) const;
};
struct OrderOut {
    bool ran = false;  // the key changed: tiers were worked out again
    std::vector<Change> changes;
    std::vector<std::string> order, far_order;
    int64_t zone_step = 1;
    std::string key;
    bool operator==(const OrderOut& o) const;
};
OrderOut order(const Consts& k, const OrderIn& in);
OrderIn order_in_from_json(const json::Value& v);
OrderOut order_out_from_json(const json::Value& v);

}  // namespace engine::zoneclock
