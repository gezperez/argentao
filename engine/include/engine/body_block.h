#pragma once
// The native snapshot builder's first piece (docs/SCALE.md 14 and 15): the public block of one body in wire v2's layout, built
// from the rows (hot, warm, names) and a `Look`, byte for byte what Wire2.block(to_sparse(Body)) holds for the same body in GDScript
// (up to the order of dictionary keys, which a decoder does not see). Plain C++, no Godot.
#include <cstdint>
#include <string>
#include <vector>

#include "engine/world.h"

namespace engine {

// What a body shows that is not in Hot/Warm: rare changes, strings. Until E9's rows carry it, read from the save's record (look_of).
struct Look {
    std::string gender = "male", army, color = "ffffff", tint, carrying, errand, mounted;
    int64_t head = 0, rank = 0, booked = -1;
    bool townsfolk = false;
};

Look look_of(const World& w, const Zone& z, size_t row);

// A body's present fields: `idx` ascending (wire v2's field numbers), and field i's value bytes are vals[start[i]..start[i+1]).
struct Fields {
    std::vector<int> idx;
    std::vector<uint32_t> start;
    std::vector<uint8_t> vals;
    size_t end_of(size_t i) const { return i + 1 < start.size() ? start[i + 1] : vals.size(); }
};

Fields body_fields(const World& w, const Zone& z, size_t row, const Look& look, int64_t tick);
// The block of a body's fields: the bitset, then the values.
void block_of(const Fields& f, std::vector<uint8_t>& out);
// The fields of a block made elsewhere (the viewer's own body, with its private part, comes from GDScript as a block): splits the
// values by walking Wire's Variant encoding. False when the bytes are not a whole block.
bool fields_from_block(const std::vector<uint8_t>& block, Fields& out);
// The bitset of field numbers (ascending), 7 bits a byte.
void write_bitset(const std::vector<int>& idx, std::vector<uint8_t>& out);

// Appends the block of row `row` of zone `z` as the public view shows it, at tick `tick` (relative times are made here).
void body_block(const World& w, const Zone& z, size_t row, const Look& look, int64_t tick, std::vector<uint8_t>& out);

}  // namespace engine
