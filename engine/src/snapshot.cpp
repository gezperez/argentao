#include "engine/snapshot.h"

namespace engine {
namespace {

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

}  // namespace engine
