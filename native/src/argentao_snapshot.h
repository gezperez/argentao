#pragma once
// The native snapshot builder for Godot (docs/SCALE.md 15 and 18; engine/src/snapshot.cpp): the body section a viewer is sent, built
// in C++ from the world's rows, byte for byte what Wire2.section makes. The server uses it behind --native-snap. The rows come from
// a save today (`load`); from E9 the world's own rows are live and `load` is replaced by a bind. Per viewer it keeps what it last
// built for each tick (the server's acked history) so a section is against the tick the client has.
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/string.hpp>

#include <map>
#include <memory>
#include <unordered_map>

#include "engine/snapshot.h"

namespace godot {

class ArgentaoSnapshot : public RefCounted {
    GDCLASS(ArgentaoSnapshot, RefCounted)

protected:
    static void _bind_methods();

public:
    // The world to build from: a save's JSON text, content under `root`. False when it could not be read.
    bool load(const String &root, const String &save_json);
    // The section for `viewer` at the loaded world's tick against what it was last built for it at `base_tick` (-1: nothing, all
    // full). `own_block`: the viewer's own body block (its private part is GDScript's), put first; may be empty. Empty array when
    // the viewer is in no zone or `base_tick` is unknown (ask for a full one with -1).
    PackedByteArray section(int viewer, int base_tick, const PackedByteArray &own_block, const PackedInt32Array &held = PackedInt32Array());
    // `held`: ids the send budget holds back this send. Each is sent as the viewer already has it (its fields and version in the
    // base), so it makes no delta, and the history keeps what the client believes; its relation flags are still current. An id the
    // base does not hold is sent in full whatever.
    // What is kept for `viewer` older than `tick` is dropped; `forget` drops the viewer (it left).
    void forget_before(int viewer, int tick);
    void forget(int viewer);
    // The tick of the loaded world.
    int tick() const;
    // {built, reused, kept}: bodies' fields made, asks answered from the tick's shared ones, and fields found equal to the tick before's
    // (their version kept, so a section skips them without comparing), since the instance was made. Versions carry over `load`.
    Dictionary stats() const;

private:
    struct Viewer {
        std::map<int64_t, engine::Sent> history;
        std::unordered_map<int32_t, bool> view;
    };
    std::unique_ptr<engine::World> world_;
    std::string root_;
    std::unordered_map<std::string, engine::SharedBlocks> shared_;
    std::unordered_map<std::string, engine::ZoneCells> cells_;
    std::unordered_map<int32_t, Viewer> viewers_;
};

}  // namespace godot
