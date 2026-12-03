#pragma once
// The senses grid (docs/ENGINE.md E3): every zone's bodies filed in buckets of
// kCell tiles a side, four planes by kind (characters, soldiers, creatures,
// the rest), and the two questions asked of it: who is near a tile, and might
// anyone be near a body. Bit-for-bit sim/ai/senses.gd: the same buckets in the
// same order (a body appended on arrival, removed in place).
#include <cstdint>
#include <unordered_map>
#include <vector>

namespace engine {

class Grid {
public:
    static constexpr int kCell = 8;  // Senses.CELL

    // A new, empty grid for `zone` of `width` x `height` tiles (or the old one cleared).
    void reset(int zone, int width, int height);

    // Files body `id` at (x, y) in the plane `slot` (0 characters, 1 soldiers,
    // 2 creatures, 3 the rest), or in no bucket when slot < 0. Moving inside
    // a bucket changes only the position; into another bucket, the body is
    // removed from the old one and appended to the new one.
    void file(int zone, int id, int slot, int x, int y);

    // Ids within `radius` tiles (Chebyshev) of (ax, ay) among the planes in
    // bit mask `kinds`, in Senses.near's order: plane, then bucket rows, then
    // bucket order.
    void near(int zone, int ax, int ay, int radius, int kinds, std::vector<int32_t>& out) const;

    // Senses.anyone_near's candidates: ids of the buckets within the rings a
    // body at (x, y) with `aggro_range` looks over (characters, and for a
    // soldier also soldiers other than `self`), in its order, at most `limit`.
    void candidates(int zone, int x, int y, int aggro_range, bool soldier, int self, int limit, std::vector<int32_t>& out) const;

private:
    struct Body {
        int x = 0, y = 0, bucket = -1;
    };
    struct Zone {
        int cols = 1, rows = 1;
        std::vector<std::vector<int32_t>> cells;  // 4 * cols * rows
        std::unordered_map<int32_t, Body> bodies;
    };
    std::unordered_map<int, Zone> zones_;
};

}  // namespace engine
