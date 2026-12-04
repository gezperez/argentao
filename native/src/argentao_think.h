#pragma once
// The decision shadow (docs/ENGINE.md E6g): Godot hands the extension one line of the recording at a time, a whole tick of an
// adventurer, and gets back what C++ made of it differently, if anything. The tables are loaded once.
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>

#include <memory>

#include "engine/think.h"

namespace godot {

class ArgentaoThink : public RefCounted {
    GDCLASS(ArgentaoThink, RefCounted)

protected:
    static void _bind_methods();

public:
    // Loads the content tables under `root` (the project's folder). False when it could not.
    bool load(const String &root);
    // "" when the tick came out the same in C++, else what differed.
    String check(const String &line);
    // "" when the constants the actions read (Recorder.act_k as JSON) are the engine's own, else the first that differs.
    String act_consts(const String &json);
    // What was seen so far (`phase:`, `decide:`, `act:`, `logout:`, `tick:` and their counts).
    Dictionary counts() const;
    void reset_counts();

private:
    std::unique_ptr<engine::think::Tables> tables_;
    engine::think::Counts counts_;
};

}  // namespace godot
