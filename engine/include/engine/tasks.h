#pragma once
// Task lists (sim/ai/tasks.gd, docs/AI.md 3.8) and logging out (sim/ai/actions/logout.gd): docs/ENGINE.md E6d. The lists are
// run step by step against the body; the town, the queue and the shop are the world's, so each call of it is a recorded
// reaction (`book`, `walk_queue`, `shop`, `say`, `unbook`, `ask:folk`, `ask:gold_to_bank`).
#include <cstdint>
#include <string>

#include "engine/calls.h"
#include "engine/json.h"

namespace engine::tasks {

constexpr int RUNNING = 0, DONE = 1, FAILED = 2, HANDOVER = 3;
constexpr int64_t LOGOUT_TICKS = 10 * 20;

struct Body {
    int64_t id = 0, group = -1, x = 0, y = 0, heading_x = 0, heading_y = 1, booked = -1, wait_until = 0, errands_done = 0, task_at = 0;
    int64_t target_id = -1, logout_at = -1;
    int64_t blocked_ticks = 0, path_fails = 0;  // what a walk of the world leaves (not compared by the task and logout lines)
    bool has_task = false;
    std::string errand, task_name, next, activity;
    bool operator==(const Body& o) const;
};
Body body_from_json(const json::Value& v);

// Tasks.tick: the result (RUNNING, DONE, FAILED, HANDOVER).
int tick(calls::Log& log, int64_t tick, Body& e);

// Logout.run: whether it is busy leaving.
bool logout(calls::Log& log, int64_t tick, Body& e);

}  // namespace engine::tasks
