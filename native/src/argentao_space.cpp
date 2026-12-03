#include "argentao_space.h"

#include <godot_cpp/core/class_db.hpp>

using namespace godot;

void ArgentaoSpace::_bind_methods() {
    ClassDB::bind_method(D_METHOD("set_map", "zone", "width", "height", "flags"), &ArgentaoSpace::set_map);
    ClassDB::bind_method(D_METHOD("has_map", "zone"), &ArgentaoSpace::has_map);
    ClassDB::bind_method(D_METHOD("find_path", "zone", "start", "goal", "radius", "avoid_safe", "npc", "occupancy"), &ArgentaoSpace::find_path);
    ClassDB::bind_method(D_METHOD("has_los", "zone", "a", "b"), &ArgentaoSpace::has_los);
    ClassDB::bind_method(D_METHOD("flow", "zone", "goal", "bounds", "still"), &ArgentaoSpace::flow);
    ClassDB::bind_method(D_METHOD("grid_reset", "zone", "width", "height"), &ArgentaoSpace::grid_reset);
    ClassDB::bind_method(D_METHOD("grid_file", "zone", "id", "slot", "x", "y"), &ArgentaoSpace::grid_file);
    ClassDB::bind_method(D_METHOD("grid_near", "zone", "x", "y", "radius", "kinds"), &ArgentaoSpace::grid_near);
    ClassDB::bind_method(D_METHOD("grid_candidates", "zone", "x", "y", "aggro_range", "soldier", "self", "limit"), &ArgentaoSpace::grid_candidates);
}

void ArgentaoSpace::set_map(int zone, int width, int height, const PackedByteArray &flags) {
    std::vector<uint8_t> v(size_t(flags.size()));
    for (int i = 0; i < flags.size(); ++i) v[size_t(i)] = flags[i];
    space_.set_map(zone, width, height, std::move(v));
}

bool ArgentaoSpace::has_map(int zone) const {
    return space_.has_map(zone);
}

TypedArray<Vector2i> ArgentaoSpace::find_path(int zone, Vector2i start, Vector2i goal, int radius, bool avoid_safe, bool npc, const Dictionary &occupancy) {
    int width = space_.width(zone);
    std::vector<int32_t> occupied;
    Array keys = occupancy.keys();
    occupied.reserve(size_t(keys.size()));
    for (int i = 0; i < keys.size(); ++i) {
        Vector2i p = keys[i];
        if (p.x >= 0 && p.y >= 0 && p.x < width) occupied.push_back(p.y * width + p.x);
    }
    std::vector<engine::Tile> route = space_.find_path(zone, {start.x, start.y}, {goal.x, goal.y}, radius, avoid_safe, npc, occupied);
    TypedArray<Vector2i> out;
    out.resize(int64_t(route.size()));
    for (size_t i = 0; i < route.size(); ++i) out[int64_t(i)] = Vector2i(route[i].x, route[i].y);
    return out;
}

bool ArgentaoSpace::has_los(int zone, Vector2i a, Vector2i b) const {
    return space_.has_los(zone, {a.x, a.y}, {b.x, b.y});
}

PackedInt32Array ArgentaoSpace::flow(int zone, Vector2i goal, const Rect2i &bounds, const PackedInt32Array &still) const {
    std::vector<int32_t> stay(size_t(still.size()));
    for (int i = 0; i < still.size(); ++i) stay[size_t(i)] = still[i];
    std::vector<int32_t> field = space_.flow(zone, {goal.x, goal.y}, bounds.position.x, bounds.position.y, bounds.position.x + bounds.size.x, bounds.position.y + bounds.size.y, stay);
    PackedInt32Array out;
    out.resize(int64_t(field.size()));
    for (size_t i = 0; i < field.size(); ++i) out[int64_t(i)] = field[i];
    return out;
}

void ArgentaoSpace::grid_reset(int zone, int width, int height) {
    grid_.reset(zone, width, height);
}

void ArgentaoSpace::grid_file(int zone, int id, int slot, int x, int y) {
    grid_.file(zone, id, slot, x, y);
}

static PackedInt32Array to_packed(const std::vector<int32_t> &v) {
    PackedInt32Array out;
    out.resize(int64_t(v.size()));
    for (size_t i = 0; i < v.size(); ++i) out[int64_t(i)] = v[i];
    return out;
}

PackedInt32Array ArgentaoSpace::grid_near(int zone, int x, int y, int radius, int kinds) const {
    std::vector<int32_t> ids;
    grid_.near(zone, x, y, radius, kinds, ids);
    return to_packed(ids);
}

PackedInt32Array ArgentaoSpace::grid_candidates(int zone, int x, int y, int aggro_range, bool soldier, int self, int limit) const {
    std::vector<int32_t> ids;
    grid_.candidates(zone, x, y, aggro_range, soldier, self, limit, ids);
    return to_packed(ids);
}
