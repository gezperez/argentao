#pragma once
// The binding of engine/ for Godot: one RefCounted class per use, thin
// (docs/ENGINE.md section 6). E0: only its identity.
#include <godot_cpp/classes/ref_counted.hpp>

namespace godot {

class ArgentaoEngine : public RefCounted {
    GDCLASS(ArgentaoEngine, RefCounted)

protected:
    static void _bind_methods();

public:
    String version() const;
};

}  // namespace godot
