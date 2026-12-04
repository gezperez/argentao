#pragma once
// Status effects of sim/world.gd (docs/ENGINE.md E4b): apply_effect and the
// time-out half of _tick_effects, over the fields they read and write. Damage
// over time calls _damage, which comes with the next slice of E4b.
#include <cstdint>
#include <map>
#include <string>
#include <vector>

#include "engine/dice.h"
#include "engine/json.h"

namespace engine::effects {

constexpr int64_t STEADIED_TICKS = 40;
constexpr int64_t HIDE_REST_TICKS = 200;

struct Info {
    bool harmful = false, dot = false;
    int64_t regen = 0;
    double slow = 1.0, haste = 1.0;    // what the effect does to a cooldown (World._cooldown_scale)
    std::vector<std::string> blocks;   // the actions it forbids (move, attack, cast, shoot, gather)
};

// content/effects.json.
class Table {
public:
    explicit Table(const std::string& root);
    const Info* find(const std::string& name) const;

private:
    std::map<std::string, Info> infos_;
};

// What the effect rules read and write of one body (sim/recorder.gd effect_state).
struct FxBody {
    int64_t id = 0, hp = 0, max_hp = 0, hide_ready = 0, last_turn = -1;
    bool alive = true, hidden = false, asleep = false;
    // E4b damage: what _damage reads and writes of a body.
    std::string kind, faction, side;
    int64_t group = -1, last_fight = 0, gate_at = 0, first_blow_tick = -1, last_hit = -1, last_hit_tick = -100000, claimed_by = -1;
    bool ambush = false, meditating = false, hurt_player = false;
    std::map<int64_t, int64_t> threat;
    bool is_character() const { return kind == "player" || kind == "adventurer"; }
    double shrug = 0.0, control = 1.0;
    std::map<std::string, int64_t> effects, power, source;  // absolute ticks, power, source id

    bool operator==(const FxBody& o) const;
};

FxBody fxbody_from_json(const json::Value& v);

// Rules.side_group: the wallet a side counts for ("" for none).
std::string side_group(const std::string& side);

// The tick a timer of `n` ticks set now comes due (World._due).
int64_t due(int64_t tick, bool turns_open, const FxBody& e, int64_t n);

// Crafts._act_breaks_stillness for a body that attacks or casts: meditation ends, a hidden body is given away
// (and ambushes), a gate in the opening closes.
void act_breaks_stillness(FxBody& e, int64_t tick);

// World.apply_effect: true when the effect took hold. `source` is the id of the
// one who applied it, or -1 for none.
bool apply_effect(const Table& table, Dice& dice, int64_t tick, bool turns_open, FxBody& e, const std::string& effect,
                  int64_t ticks, int64_t power, int64_t source, int64_t stacks);

// A reaction of a hit that is not combat's (reputation, renegade, a team
// broken by betrayal, memory): the world-level rules E7 ports. In the order
// GDScript runs them, with their arguments.
struct Reaction {
    std::string kind;
    std::vector<int64_t> args;
};

// World._damage up to the point it calls _kill: wake, ambush, being found out,
// threat, claim, health. `source` may be the target itself. `owner_alive`: the
// body that claimed the target is alive (a world lookup the caller makes).
// Returns true when the health is gone (_kill is the next slice).
bool damage(int64_t tick, FxBody& target, FxBody& source, int64_t dmg, bool owner_alive, std::vector<Reaction>& reactions);

// World._tick_effects: regeneration, damage over time (`source_of` gives the
// body that applies a bite, or the body itself) and the effects whose time is
// up. Returns false when a bite kills (the _kill slice is not here yet).
bool tick_effects(const Table& table, int64_t tick, bool turns_open, FxBody& e, int64_t seconds,
                  std::map<int64_t, FxBody>& sources);

}  // namespace engine::effects
