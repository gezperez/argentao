#include "engine/steer.h"

#include <algorithm>
#include <cstdlib>

namespace engine::steer {

namespace {

int64_t as_int(const json::Value* v) {
    if (v == nullptr) return 0;
    if (v->type == json::Value::Type::Int) return v->i;
    if (v->type == json::Value::Type::Double) return int64_t(v->d);
    return 0;
}

Vec vec_of(const json::Value* v) {
    Vec r;
    if (v != nullptr && v->type == json::Value::Type::Array && v->a.size() == 2) {
        r.x = as_int(&v->a[0]);
        r.y = as_int(&v->a[1]);
    }
    return r;
}

int64_t sign(int64_t v) { return v > 0 ? 1 : (v < 0 ? -1 : 0); }
int64_t distance(Vec a, Vec b) { return std::max(std::llabs(a.x - b.x), std::llabs(a.y - b.y)); }

bool clear_step(Context& c, const Walker& e, int64_t dx, int64_t dy, Vec goal, bool onto) {
    (void)e;
    if (c.clear_fn) return c.clear_fn(Vec{dx, dy}, goal, onto);
    bool r = c.next_clear < c.clear.size() ? bool(c.clear[c.next_clear]) : false;
    ++c.next_clear;
    return r;
}

// World.try_move, answered from the recording; the step comes back as a reaction.
bool step(Context& c, Walker& e, int64_t dx, int64_t dy, std::vector<std::string>& reactions) {
    if (c.move_fn) return c.move_fn(dx, dy);
    Move m;
    if (c.next_move < c.moves.size()) m = c.moves[c.next_move];
    ++c.next_move;
    reactions.push_back("move:" + std::to_string(e.id) + "," + std::to_string(dx) + "," + std::to_string(dy) + "," + (m.ok ? "1" : "0") + "@" +
                        std::to_string(c.dice) + "@" + std::to_string(m.dice_after));
    c.dice = m.dice_after;
    return m.ok;
}

void moved(Walker& e) {
    e.path_fails = 0;
    e.blocked_ticks = 0;
}

}  // namespace

Walker walker_from_json(const json::Value& v) {
    Walker w;
    w.id = as_int(v.find("id"));
    w.pos = vec_of(v.find("pos"));
    w.move_at = as_int(v.find("move_at"));
    w.path_wait = as_int(v.find("path_wait"));
    w.path_fails = as_int(v.find("path_fails"));
    w.blocked_ticks = as_int(v.find("blocked_ticks"));
    if (const json::Value* g = v.find("path_goal")) w.path_goal = vec_of(g);
    if (const json::Value* p = v.find("path"))
        for (const auto& q : p->a) w.path.push_back(vec_of(&q));
    return w;
}

bool toward(Context& c, Walker& e, Vec goal, int64_t radius, bool onto, std::vector<std::string>& reactions) {
    if (c.tick < e.move_at || c.tick < e.path_wait) return false;
    Vec d0{goal.x - e.pos.x, goal.y - e.pos.y};
    if (d0.x == 0 && d0.y == 0) return false;
    if (!onto && std::llabs(d0.x) + std::llabs(d0.y) == 1) return false;
    if (!e.path.empty() && distance(e.path_goal, goal) <= 2) {
        Vec next = e.path[0];
        Vec dir{next.x - e.pos.x, next.y - e.pos.y};
        if (std::llabs(dir.x) + std::llabs(dir.y) == 1 && (next != goal || onto) && step(c, e, dir.x, dir.y, reactions)) {
            e.path.erase(e.path.begin());
            moved(e);
            return true;
        }
        e.path.clear();
    }
    bool x_longer = std::llabs(d0.x) >= std::llabs(d0.y);
    Vec straight = x_longer ? Vec{sign(d0.x), 0} : Vec{0, sign(d0.y)};
    if (clear_step(c, e, straight.x, straight.y, goal, onto) && step(c, e, straight.x, straight.y, reactions)) {
        moved(e);
        return true;
    }
    Vec other = x_longer ? Vec{0, sign(d0.y)} : Vec{sign(d0.x), 0};
    if (clear_step(c, e, other.x, other.y, goal, onto) && step(c, e, other.x, other.y, reactions)) {
        moved(e);
        return true;
    }
    if (c.searches_left <= 0) return false;
    c.searches_left -= 1;
    std::vector<Vec> route = c.route_fn ? c.route_fn(goal, radius) : (c.has_route ? c.route : std::vector<Vec>());
    if (!onto && !route.empty() && route.back() == goal) route.pop_back();
    if (!route.empty() && step(c, e, route[0].x - e.pos.x, route[0].y - e.pos.y, reactions)) {
        e.path.assign(route.begin() + 1, route.begin() + std::min<size_t>(route.size(), size_t(KEEP_STEPS)));
        e.path_goal = goal;
        moved(e);
        return true;
    }
    e.path.clear();
    e.path_fails += 1;
    e.path_wait = c.tick + std::min<int64_t>(80, 20 * (int64_t(1) << std::min<int64_t>(e.path_fails - 1, 2)));
    e.blocked_ticks += 1;
    return false;
}

bool away(Context& c, Walker& e, Vec from, std::vector<std::string>& reactions) {
    if (c.tick < e.move_at) return false;
    static const int64_t DX[4] = {0, 0, -1, 1}, DY[4] = {-1, 1, 0, 0};
    int64_t bx = 0, by = 0;
    int64_t best_far = distance(e.pos, from);
    for (int k = 0; k < 4; ++k) {
        Vec to{e.pos.x + DX[k], e.pos.y + DY[k]};
        if (c.free_tile[k] && distance(to, from) > best_far) {
            bx = DX[k];
            by = DY[k];
            best_far = distance(to, from);
        }
    }
    if (bx != 0 || by != 0) return step(c, e, bx, by, reactions);
    return false;
}

}  // namespace engine::steer
