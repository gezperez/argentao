#include "engine/space.h"

#include <algorithm>
#include <cmath>
#include <cstdlib>

namespace engine {
namespace {

// World.DIRS: up, down, left, right.
constexpr int kDx[4] = {0, 0, -1, 1};
constexpr int kDy[4] = {-1, 1, 0, 0};

inline int chebyshev(int ax, int ay, int bx, int by) { return std::max(std::abs(ax - bx), std::abs(ay - by)); }

}  // namespace

void Space::set_map(int zone, int width, int height, std::vector<uint8_t> flags) {
    Zone& z = zones_[zone];
    z.width = width;
    z.height = height;
    z.flags = std::move(flags);
    size_t size = size_t(width) * size_t(height);
    z.stamp.assign(size, 0);
    z.came.assign(size, 0);
    z.occ.assign(size, 0);
    z.queue.clear();
    z.gen = 0;
}

std::vector<Tile> Space::find_path(int zone, Tile start, Tile goal, int radius, bool avoid_safe, bool npc, const std::vector<int32_t>& occupied) {
    std::vector<Tile> route;
    auto it = zones_.find(zone);
    if (it == zones_.end()) return route;
    Zone& z = it->second;
    const int width = z.width, height = z.height;
    if (start.x < 0 || start.y < 0 || start.x >= width || start.y >= height) return route;
    ++z.gen;
    const int32_t gen = z.gen;
    for (int32_t t : occupied)
        if (t >= 0 && size_t(t) < z.occ.size()) z.occ[size_t(t)] = 1;
    z.queue.clear();
    const int32_t start_index = start.y * width + start.x;
    z.stamp[size_t(start_index)] = gen;
    z.queue.push_back(start_index);
    size_t head = 0;
    bool found = false;
    while (head < z.queue.size() && !found) {
        int32_t pi = z.queue[head++];
        int px = pi % width, py = pi / width;
        for (int k = 0; k < 4; ++k) {
            int nx = px + kDx[k], ny = py + kDy[k];
            if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
            int32_t ni = ny * width + nx;
            if (z.stamp[size_t(ni)] == gen || chebyshev(nx, ny, start.x, start.y) > radius) continue;
            if (nx == goal.x && ny == goal.y) {
                route.push_back({nx, ny});
                int ax = px, ay = py;
                while (!(ax == start.x && ay == start.y)) {
                    route.push_back({ax, ay});
                    int d = z.came[size_t(ay * width + ax)];
                    ax -= kDx[d];
                    ay -= kDy[d];
                }
                std::reverse(route.begin(), route.end());
                found = true;
                break;
            }
            uint8_t f = z.flags[size_t(ni)];
            if ((f & kBlocked) || z.occ[size_t(ni)] || (avoid_safe && (f & kSafe))) continue;
            if (npc && (f & kExit)) continue;
            z.stamp[size_t(ni)] = gen;
            z.came[size_t(ni)] = k;
            z.queue.push_back(ni);
        }
    }
    for (int32_t t : occupied)
        if (t >= 0 && size_t(t) < z.occ.size()) z.occ[size_t(t)] = 0;
    return route;
}

bool Space::has_los(int zone, Tile a, Tile b) const {
    auto it = zones_.find(zone);
    if (it == zones_.end()) return true;
    const Zone& z = it->second;
    int steps = std::max(std::abs(b.x - a.x), std::abs(b.y - a.y));
    for (int i = 1; i < steps; ++i) {
        double t = double(i) / double(steps);
        // lerpf(from, to, t) = from + (to - from) * t, rounded half away from zero.
        // Kept in separate statements: no fused multiply-add (the build also
        // says -ffp-contract=off), so the result is the plain IEEE one.
        volatile double dx = double(b.x - a.x) * t;
        volatile double dy = double(b.y - a.y) * t;
        int px = int(std::llround(double(a.x) + dx));
        int py = int(std::llround(double(a.y) + dy));
        bool inside = px >= 0 && py >= 0 && px < z.width && py < z.height;
        if (!inside || (z.flags[size_t(py * z.width + px)] & kSight)) return false;
    }
    return true;
}

std::vector<int32_t> Space::flow(int zone, Tile goal, int x0, int y0, int x1, int y1, const std::vector<int32_t>& still) const {
    auto it = zones_.find(zone);
    if (it == zones_.end()) return {};
    const Zone& z = it->second;
    const int width = z.width, height = z.height;
    std::vector<int32_t> field(size_t(width) * size_t(height), -1);
    if (goal.x < 0 || goal.y < 0 || goal.x >= width || goal.y >= height) return field;
    std::vector<uint8_t> stays(field.size(), 0);
    for (int32_t t : still)
        if (t >= 0 && size_t(t) < stays.size()) stays[size_t(t)] = 1;
    field[size_t(goal.y * width + goal.x)] = 0;
    std::vector<int32_t> queue{goal.y * width + goal.x};
    size_t head = 0;
    while (head < queue.size()) {
        int32_t pi = queue[head++];
        int px = pi % width, py = pi / width;
        int32_t next = field[size_t(pi)] + 1;
        for (int k = 0; k < 4; ++k) {
            int nx = px + kDx[k], ny = py + kDy[k];
            if (nx < x0 || ny < y0 || nx >= x1 || ny >= y1) continue;
            if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
            size_t ni = size_t(ny * width + nx);
            if ((z.flags[ni] & (kBlocked | kExit)) || stays[ni] || field[ni] >= 0) continue;
            field[ni] = next;
            queue.push_back(int32_t(ni));
        }
    }
    return field;
}

}  // namespace engine
