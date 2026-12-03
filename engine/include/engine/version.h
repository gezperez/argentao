#pragma once
// The engine's identity: what the GDExtension reports to Godot, what the
// server prints at start (docs/ENGINE.md E0).
#include <string>

namespace engine {

// Bumped when the simulation's rules change (the port is bit-for-bit until
// the flip, E9; then rule changes bump it).
constexpr int kRulesVersion = 0;

std::string version();

}  // namespace engine
