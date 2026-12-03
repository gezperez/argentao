#pragma once
// Status effects of sim/world.gd (docs/ENGINE.md E4b): apply_effect and the
// time-out half of _tick_effects, over the fields they read and write. Damage
// over time calls _damage, which comes with the next slice of E4b.
#include <cstdint>
#include <map>
#include <string>

#include "engine/dice.h"
#include "engine/json.h"

namespace engine::effects {

constexpr int64_t STEADIED_TICKS = 40;
constexpr int64_t HIDE_REST_TICKS = 200;

struct Info {
    bool harmful = false, dot = false;
    int64_t regen = 0;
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
    double shrug = 0.0, control = 1.0;
    std::map<std::string, int64_t> effects, power, source;  // absolute ticks, power, source id

    bool operator==(const FxBody& o) const;
};

FxBody fxbody_from_json(const json::Value& v);

// The tick a timer of `n` ticks set now comes due (World._due).
int64_t due(int64_t tick, bool turns_open, const FxBody& e, int64_t n);

// World.apply_effect: true when the effect took hold. `source` is the id of the
// one who applied it, or -1 for none.
bool apply_effect(const Table& table, Dice& dice, int64_t tick, bool turns_open, FxBody& e, const std::string& effect,
                  int64_t ticks, int64_t power, int64_t source, int64_t stacks);

// World._tick_effects without damage over time: regeneration and the effects
// whose time is up. Returns false when a damage-over-time effect would bite
// (seconds > 0): that is _damage's business, the caller skips the case.
bool expire_effects(const Table& table, int64_t tick, bool turns_open, FxBody& e, int64_t seconds);

}  // namespace engine::effects
