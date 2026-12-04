#pragma once
// The native snapshot builder's section (docs/SCALE.md 15): what a viewer is sent of the bodies, against what it was last sent
// (removed ids, full blocks, deltas, relation flags), in wire v2's byte layout. Plain C++. Which bodies a viewer sees and their
// relation flags are the caller's (the interest box and the rules of who sees whom come next); this builds the bytes.
#include <cstdint>
#include <unordered_map>
#include <vector>

#include "engine/body_block.h"

namespace engine {

// One body as shown to a viewer this tick: its fields and relation flags (bit 0 friend, 1 enemy, 2 mate, 3 ghost_friend, 4 ignores_me).
struct Shown {
    int32_t id = 0;
    Fields fields;
    uint8_t flags = 0;
    // The tick this body's fields last changed (SharedBlocks), or -1 when not known. Equal versions of one id mean equal fields, so
    // a viewer's section need not compare the values.
    int64_t ver = -1;
};

// What a viewer was last sent: id -> the same. A viewer keeps one per tick it may acknowledge (the server's history).
using Sent = std::unordered_map<int32_t, Shown>;

// The bodies' fields of one zone, made once a tick for every viewer of it (the per-viewer part is only who is shown and the
// relation flags), with the tick each last changed (its version): the same fields as last tick keep their version, so a section
// skips them by version. `begin(tick)` per tick; `get` per body, computed on the first ask.
class SharedBlocks {
public:
    struct Entry {
        Fields fields;
        int64_t ver = 0;
    };
    void begin(int64_t tick);
    const Entry& get(const World& w, const Zone& z, size_t row, int64_t tick);
    // Counters since the last reset: fields built, and asks answered from this tick's.
    uint64_t built = 0, reused = 0, kept = 0;  // kept: built, but equal to last tick's (its version kept)

private:
    int64_t tick_ = -1;
    std::unordered_map<int32_t, Entry> prev_, cur_;
};

// The section for `now` against `base` (an empty base: everything full); `next` becomes the new base.
std::vector<uint8_t> build_section(const Sent& base, const std::vector<Shown>& now, Sent& next);

// Who a viewer is shown (LocalLink._ids_in_box, _share_bodies and _relate_sparse over the rows): the bodies of its zone not hidden
// and not itself, inside the inner box, or inside the outer box and shown last time, or a teammate; with their relation flags.
struct Box {
    int in_x = 20, in_y = 15, out_x = 24, out_y = 18;
};

// A zone's bodies by cell (8x8 tiles, as CELL_SHIFT) and by team, built once a tick for all its viewers.
struct ZoneCells {
    std::unordered_map<int64_t, std::vector<int32_t>> cells;  // rows, in row order
    std::unordered_map<int64_t, std::vector<int32_t>> teams;  // group id -> member ids (the world's list of teams, as GDScript reads it)
};
ZoneCells build_cells(const World& w, const Zone& z);

// `view` is the ids shown last time (updated: the hysteresis of the outer box).
// `shared` (optional): the zone's fields made once for all viewers and versioned.
std::vector<Shown> visible_to(const World& w, const Zone& z, const ZoneCells& cells, size_t viewer_row, const Box& box,
                              std::unordered_map<int32_t, bool>& view, int64_t tick, SharedBlocks* shared = nullptr);

}  // namespace engine
