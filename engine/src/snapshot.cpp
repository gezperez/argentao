#include "engine/snapshot.h"

#include <cstdlib>

#include "engine/senses.h"

namespace engine {
namespace {

constexpr int CELL_SHIFT = 3;
constexpr int64_t AGGRO_LEVEL_GAP = 10;
int64_t cell_key(int cx, int cy) { return (int64_t(cx) << 32) ^ int64_t(uint32_t(cy)); }

void varint(std::vector<uint8_t>& o, uint64_t n) {
    while (true) {
        uint8_t low = n & 0x7F;
        n >>= 7;
        if (n == 0) {
            o.push_back(low);
            return;
        }
        o.push_back(low | 0x80);
    }
}

bool same_value(const Fields& a, size_t i, const Fields& b, size_t j) {
    size_t la = a.end_of(i) - a.start[i], lb = b.end_of(j) - b.start[j];
    if (la != lb) return false;
    for (size_t k = 0; k < la; ++k)
        if (a.vals[a.start[i] + k] != b.vals[b.start[j] + k]) return false;
    return true;
}

}  // namespace

void SharedBlocks::begin(int64_t tick) {
    if (tick == tick_) return;
    // The ones nobody asked for this tick are dropped: a body that is gone from the zone must not keep a version.
    prev_ = std::move(cur_);
    cur_.clear();
    tick_ = tick;
}

const SharedBlocks::Entry& SharedBlocks::get(const World& w, const Zone& z, size_t row, int64_t tick) {
    begin(tick);
    const int32_t id = z.hot[row].id;
    auto it = cur_.find(id);
    if (it != cur_.end()) {
        ++reused;
        return it->second;
    }
    Entry e;
    e.fields = body_fields(w, z, row, look_of(w, z, row), tick);
    e.ver = tick;
    auto p = prev_.find(id);
    if (p != prev_.end() && p->second.fields.idx == e.fields.idx && p->second.fields.start == e.fields.start &&
        p->second.fields.vals == e.fields.vals)
        e.ver = p->second.ver, ++kept;
    ++built;
    return cur_.emplace(id, std::move(e)).first->second;
}

std::vector<uint8_t> build_section(const Sent& base, const std::vector<Shown>& now, Sent& next) {
    std::vector<uint8_t> removed, full, delta, rel;
    uint64_t nrem = 0, nfull = 0, ndelta = 0, nrel = 0;
    std::unordered_map<int32_t, bool> seen;
    seen.reserve(now.size());
    for (const Shown& s : now) seen[s.id] = true;
    // Removed: in the base, not shown now (in the base's own order only for a vector base; an unordered map's order is fine: a
    // set of ids).
    for (const auto& kv : base)
        if (!seen.count(kv.first)) {
            varint(removed, uint64_t(kv.first));
            ++nrem;
        }
    for (const Shown& s : now) {
        auto it = base.find(s.id);
        if (it == base.end()) {
            varint(full, uint64_t(s.id));
            block_of(s.fields, full);
            ++nfull;
            if (s.flags) {
                varint(rel, uint64_t(s.id));
                rel.push_back(s.flags);
                ++nrel;
            }
            continue;
        }
        const Shown& o = it->second;
        if (o.flags != s.flags) {
            varint(rel, uint64_t(s.id));
            rel.push_back(s.flags);
            ++nrel;
        }
        // The same version of the same body: nothing to compare.
        if (o.ver >= 0 && o.ver == s.ver) continue;
        // Fields set or changed, fields cleared (both lists ascending: a merge).
        std::vector<int> set_idx, clear_idx;
        std::vector<size_t> set_at;
        size_t i = 0, j = 0;
        const Fields& a = o.fields;
        const Fields& b = s.fields;
        while (i < a.idx.size() || j < b.idx.size()) {
            if (j >= b.idx.size() || (i < a.idx.size() && a.idx[i] < b.idx[j])) {
                clear_idx.push_back(a.idx[i++]);
            } else if (i >= a.idx.size() || b.idx[j] < a.idx[i]) {
                set_idx.push_back(b.idx[j]);
                set_at.push_back(j++);
            } else {
                if (!same_value(a, i, b, j)) {
                    set_idx.push_back(b.idx[j]);
                    set_at.push_back(j);
                }
                ++i;
                ++j;
            }
        }
        if (set_idx.empty() && clear_idx.empty()) continue;
        varint(delta, uint64_t(s.id));
        write_bitset(set_idx, delta);
        for (size_t k : set_at) delta.insert(delta.end(), b.vals.begin() + b.start[k], b.vals.begin() + long(b.end_of(k)));
        write_bitset(clear_idx, delta);
        ++ndelta;
    }
    next.clear();
    for (const Shown& s : now) next[s.id] = s;
    std::vector<uint8_t> out;
    varint(out, nrem);
    out.insert(out.end(), removed.begin(), removed.end());
    varint(out, nfull);
    out.insert(out.end(), full.begin(), full.end());
    varint(out, ndelta);
    out.insert(out.end(), delta.begin(), delta.end());
    varint(out, nrel);
    out.insert(out.end(), rel.begin(), rel.end());
    return out;
}

ZoneCells build_cells(const World& w, const Zone& z) {
    ZoneCells zc;
    for (const auto& g : w.groups.o)
        if (const json::Value* members = g.second.find("members"))
            for (const auto& m : members->a) zc.teams[std::atoll(g.first.c_str())].push_back(int32_t(m.i));
    for (size_t i = 0; i < z.hot.size(); ++i) {
        const Hot& h = z.hot[i];
        if (!h.live || h.hidden) continue;
        zc.cells[cell_key(h.x >> CELL_SHIFT, h.y >> CELL_SHIFT)].push_back(int32_t(i));
    }
    return zc;
}

std::vector<Shown> visible_to(const World& w, const Zone& z, const ZoneCells& zc, size_t viewer_row, const Box& box,
                              std::unordered_map<int32_t, bool>& view, int64_t tick, SharedBlocks* shared) {
    const Hot& p = z.hot[viewer_row];
    std::vector<int32_t> rows;
    std::unordered_map<int32_t, bool> seen;
    for (int cy = (p.y - box.out_y) >> CELL_SHIFT; cy <= ((p.y + box.out_y) >> CELL_SHIFT); ++cy)
        for (int cx = (p.x - box.out_x) >> CELL_SHIFT; cx <= ((p.x + box.out_x) >> CELL_SHIFT); ++cx) {
            auto it = zc.cells.find(cell_key(cx, cy));
            if (it == zc.cells.end()) continue;
            for (int32_t r : it->second) {
                const Hot& h = z.hot[size_t(r)];
                const int dx = std::abs(h.x - p.x), dy = std::abs(h.y - p.y);
                if ((dx <= box.in_x && dy <= box.in_y) || (view.count(h.id) && dx <= box.out_x && dy <= box.out_y)) {
                    rows.push_back(r);
                    seen[h.id] = true;
                }
            }
        }
    if (p.group >= 0) {
        auto it = zc.teams.find(p.group);
        if (it != zc.teams.end())
            for (int32_t id : it->second) {
                auto at = z.slot.find(id);
                if (at == z.slot.end() || !z.hot[size_t(at->second)].live) continue;
                const int32_t r = at->second;
                if (!seen.count(id) && size_t(r) != viewer_row) {
                    rows.push_back(r);
                    seen[id] = true;
                }
            }
    }
    view = seen;
    const int32_t host = w.sides.find("host"), unsworn = w.sides.find("unsworn");
    std::vector<Shown> out;
    for (int32_t r : rows) {
        if (size_t(r) == viewer_row) continue;
        const Hot& e = z.hot[size_t(r)];
        if (e.hidden) continue;
        Shown s;
        s.id = e.id;
        if (shared) {
            const SharedBlocks::Entry& sh = shared->get(w, z, size_t(r), tick);
            s.fields = sh.fields;
            s.ver = sh.ver;
        } else {
            s.fields = body_fields(w, z, size_t(r), look_of(w, z, size_t(r)), tick);
        }
        const bool character = senses::is_character(e);
        const bool friend_ = e.alive && !e.ghost && character && (e.id == p.id || e.side == p.side || ((p.side == host || p.side == unsworn) && (e.side == host || e.side == unsworn)));
        const bool enemy = senses::enemies(w, p, e);
        const bool mate = p.group >= 0 && p.group == e.group;
        const bool ghost_friend = e.id != p.id && e.ghost && character && (mate || !enemy);
        const bool ignores_me = e.kind == Kind::Npc && e.hostile && e.faction < 0 && !e.boss && senses::is_character(p) && p.level >= e.level + AGGRO_LEVEL_GAP;
        s.flags = uint8_t((friend_ ? 1 : 0) | (enemy ? 2 : 0) | (mate ? 4 : 0) | (ghost_friend ? 8 : 0) | (ignores_me ? 16 : 0));
        out.push_back(std::move(s));
    }
    return out;
}

}  // namespace engine
