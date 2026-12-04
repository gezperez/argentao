#pragma once
// The adventurers' actions and the townsperson's errand (sim/ai/actions/*.gd, docs/ENGINE.md E6f): fight, flee, loot, rest, roam,
// follow_slot, follow_out, invite, guard, stay, hold_here, town_trip (the part before its task list), return_home, event, errand
// and idle. Each is the rule's decisions and its dice; every call of the world (a step, a blow, a pickup, a line spoken, the
// town's queue) and every question of it (who is the leader, what does the exit table say) is a recorded reaction
// (`calls::Log`), taken in the order the rule makes it. The step of a walk comes back as `ok/x/y/hx/hy/path_fails/blocked_ticks`:
// the walk itself was proven by the `steer` lines.
#include <cstdint>
#include <map>
#include <string>
#include <utility>
#include <vector>

#include "engine/calls.h"
#include "engine/json.h"

namespace engine::act {

constexpr int RUNNING = 0, DONE = 1, FAILED = 2, HANDOVER = 3, SEE_TASK_LINE = -1;

struct Body {
    int64_t id = 0, x = 0, y = 0, heading_x = 0, heading_y = 1, move_at = 0, target_id = -1, group = -1, loot_x = -1, loot_y = -1;
    int64_t home_x = 0, home_y = 0, path_fails = 0, blocked_ticks = 0, fight_seen_id = -1, mana = 0, wait_until = 0, booked = -1;
    int64_t errands_done = 0, goal_x = -1, goal_y = -1, ztick = 0;
    bool fight_seen = true, has_last_seen = false, has_hold = false, has_invitee = false, has_asked_at = false, has_task = false;
    int64_t last_seen[4] = {0, 0, 0, 0};
    int64_t hold_x = 0, hold_y = 0, invitee = -1, asked_at = 0;
    std::vector<std::pair<int64_t, int64_t>> asked;
    std::string errand, next, activity;
    // The fields that differ, by name (what the actions change: not move_at, mana, ztick, which are inputs).
    std::string diff(const Body& o) const;
};
Body body_from_json(const json::Value& v);

struct Consts {
    int64_t hunt = 12, roam = 22, keep_away = 3;  // content/profiles.json
    int64_t search_ticks = 100, sight_every = 4, invite_ticks = 200, ask_every = 3 * 60 * 20, ask_again = 10 * 60 * 20, invite_calm = 100;
    int64_t keep_steps = 8, give_up = 10 * 20;
};
// "" when `k` (the recorded constants) equals ours, else which one differs.
std::string check_consts(const Consts& c, const json::Value& k);

struct Errand {
    int64_t weight = 0, lo = 0, hi = 0;
};
using Errands = std::map<std::string, Errand>;  // content/errands.json
Errands errands_from(const json::Value& table);

// Runs `action` (as Reasoner._action_name names it) and the dispatch of its result (DONE/FAILED end the activity, HANDOVER starts
// `next`); returns the result, or SEE_TASK_LINE for the town trip that goes on in its task list.
int run(const std::string& action, calls::Log& log, const Consts& k, const Errands& errands, int64_t tick, Body& e);

// Reasoner._action_name: the action an activity runs.
std::string action_name(const std::string& activity);
// The end of Reasoner._act for a result that came later (the town trip's task list): DONE and FAILED end the activity, HANDOVER
// starts `next`.
void finish(Body& e, int result);

}  // namespace engine::act
