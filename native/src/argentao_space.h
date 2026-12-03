#pragma once
// Space for Godot (docs/ENGINE.md E3): find_path, has_los and the towns'
// flow field over maps the world hands in once. One per World.
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/rect2i.hpp>
#include <godot_cpp/variant/typed_array.hpp>
#include <godot_cpp/variant/vector2i.hpp>

#include "engine/grid.h"
#include "engine/space.h"

namespace godot {

class ArgentaoSpace : public RefCounted {
    GDCLASS(ArgentaoSpace, RefCounted)

    engine::Space space_;
    engine::Grid grid_;

protected:
    static void _bind_methods();

public:
    // `flags`: one byte per tile (engine::TileFlag), width * height of them.
    void set_map(int zone, int width, int height, const PackedByteArray &flags);
    bool has_map(int zone) const;
    // The route's tiles, first step to goal; empty when there is none.
    // `occupancy`: the world's Dictionary keyed by tile (Vector2i).
    TypedArray<Vector2i> find_path(int zone, Vector2i start, Vector2i goal, int radius, bool avoid_safe, bool npc, const Dictionary &occupancy);
    bool has_los(int zone, Vector2i a, Vector2i b) const;
    // `bounds`: the tiles searched (Rect2i); `still`: tile indices to walk round.
    PackedInt32Array flow(int zone, Vector2i goal, const Rect2i &bounds, const PackedInt32Array &still) const;

    // The senses grid (engine::Grid): see sim/ai/senses.gd for the GDScript it mirrors.
    void grid_reset(int zone, int width, int height);
    void grid_file(int zone, int id, int slot, int x, int y);
    PackedInt32Array grid_near(int zone, int x, int y, int radius, int kinds) const;
    PackedInt32Array grid_candidates(int zone, int x, int y, int aggro_range, bool soldier, int self, int limit) const;
};

}  // namespace godot
