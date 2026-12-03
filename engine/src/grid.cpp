#include "engine/grid.h"

#include <algorithm>
#include <cstdlib>

namespace engine {
namespace {

inline int clampi(int v, int lo, int hi) { return v < lo ? lo : (v > hi ? hi : v); }

}  // namespace

void Grid::reset(int zone, int width, int height) {
    Zone& z = zones_[zone];
    z.cols = std::max(1, (width + kCell - 1) / kCell);
    z.rows = std::max(1, (height + kCell - 1) / kCell);
    z.cells.assign(size_t(4) * size_t(z.cols) * size_t(z.rows), {});
    z.bodies.clear();
}

void Grid::file(int zone, int id, int slot, int x, int y) {
    auto it = zones_.find(zone);
    if (it == zones_.end()) return;
    Zone& z = it->second;
    int bucket = -1;
    if (slot >= 0) {
        // GDScript: clampi(pos / CELL if pos >= 0 else 0, 0, n - 1); integer division.
        int cy = clampi(y >= 0 ? y / kCell : 0, 0, z.rows - 1);
        int cx = clampi(x >= 0 ? x / kCell : 0, 0, z.cols - 1);
        bucket = slot * z.cols * z.rows + cy * z.cols + cx;
    }
    Body& b = z.bodies[id];
    b.x = x;
    b.y = y;
    if (bucket == b.bucket) {
        if (bucket < 0) z.bodies.erase(id);
        return;
    }
    if (b.bucket >= 0) {
        auto& old = z.cells[size_t(b.bucket)];
        auto at = std::find(old.begin(), old.end(), id);  // Array.erase: the first one
        if (at != old.end()) old.erase(at);
    }
    if (bucket >= 0) z.cells[size_t(bucket)].push_back(id);
    b.bucket = bucket;
    if (bucket < 0) z.bodies.erase(id);
}

void Grid::near(int zone, int ax, int ay, int radius, int kinds, std::vector<int32_t>& out) const {
    out.clear();
    auto it = zones_.find(zone);
    if (it == zones_.end()) return;
    const Zone& z = it->second;
    const int plane = z.cols * z.rows;
    // clampi(maxi(0, at - r) / CELL, 0, n - 1)
    int x0 = clampi(std::max(0, ax - radius) / kCell, 0, z.cols - 1);
    int x1 = clampi(std::max(0, ax + radius) / kCell, 0, z.cols - 1);
    int y0 = clampi(std::max(0, ay - radius) / kCell, 0, z.rows - 1);
    int y1 = clampi(std::max(0, ay + radius) / kCell, 0, z.rows - 1);
    for (int slot = 0; slot < 4; ++slot) {
        if ((kinds & (1 << slot)) == 0) continue;
        for (int cy = y0; cy <= y1; ++cy)
            for (int cx = x0; cx <= x1; ++cx)
                for (int32_t id : z.cells[size_t(slot * plane + cy * z.cols + cx)]) {
                    const Body& b = z.bodies.at(id);
                    if (std::max(std::abs(b.x - ax), std::abs(b.y - ay)) <= radius) out.push_back(id);
                }
    }
}

void Grid::candidates(int zone, int x, int y, int aggro_range, bool soldier, int self, int limit, std::vector<int32_t>& out) const {
    out.clear();
    auto it = zones_.find(zone);
    if (it == zones_.end()) return;
    const Zone& z = it->second;
    const int plane = z.cols * z.rows;
    int rings = std::max(1, (aggro_range + kCell - 1) / kCell);
    int cx = clampi(x >= 0 ? x / kCell : 0, 0, z.cols - 1);
    int cy = clampi(y >= 0 ? y / kCell : 0, 0, z.rows - 1);
    for (int by = std::max(0, cy - rings); by <= std::min(z.rows - 1, cy + rings); ++by)
        for (int bx = std::max(0, cx - rings); bx <= std::min(z.cols - 1, cx + rings); ++bx) {
            int i = by * z.cols + bx;
            for (int32_t id : z.cells[size_t(i)]) {
                out.push_back(id);
                if (int(out.size()) >= limit) return;
            }
            if (soldier)
                for (int32_t id : z.cells[size_t(plane + i)]) {
                    if (id == self) continue;
                    out.push_back(id);
                    if (int(out.size()) >= limit) return;
                }
        }
}

}  // namespace engine
