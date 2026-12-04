#pragma once
// Steering decisions: Steer.toward and Steer.away (sim/ai/steer.gd, docs/ENGINE.md E5c). Decisions only: the kept
// path, the straight step, the other axis, the search budget, the waits after a failed search. What the world answers
// stays recorded context until E7/E9: whether a step was clear (`_clear`), whether `try_move` took it, the route
// `find_path` found, which neighbours of a tile are free. The steps come back as reactions `move:id,dx,dy,ok@before@after`.
#include <cstdint>
#include <string>
#include <utility>
#include <vector>

#include "engine/json.h"

namespace engine::steer {

constexpr int64_t KEEP_STEPS = 8;

struct Vec {
    int64_t x = 0, y = 0;
    bool operator==(const Vec& o) const { return x == o.x && y == o.y; }
    bool operator!=(const Vec& o) const { return !(*this == o); }
};

// The walker. Its position and `move_at` are inputs only: a step is the world's, so after it they are not compared.
struct Walker {
    int64_t id = 0, move_at = 0, path_wait = 0, path_fails = 0, blocked_ticks = 0;
    Vec pos, path_goal{-1, -1};
    std::vector<Vec> path;
    bool operator==(const Walker& o) const {
        return path_wait == o.path_wait && path_fails == o.path_fails && blocked_ticks == o.blocked_ticks && path_goal == o.path_goal &&
               path == o.path;
    }
};
Walker walker_from_json(const json::Value& v);

struct Move {
    int64_t dice_after = 0;
    bool ok = false;
};

struct Context {
    int64_t tick = 0, searches_left = 0, dice = 0;
    std::vector<bool> clear;  // each `_clear` answer, in the order they are asked
    std::vector<Move> moves;  // each `try_move`, in order
    bool has_route = false;
    std::vector<Vec> route;
    bool free_tile[4] = {false, false, false, false};  // `away`: DIRS order, walkable and not a way out
    size_t next_clear = 0, next_move = 0;
};

bool toward(Context& c, Walker& e, Vec goal, int64_t radius, bool onto, std::vector<std::string>& reactions);
bool away(Context& c, Walker& e, Vec from, std::vector<std::string>& reactions);

}  // namespace engine::steer
