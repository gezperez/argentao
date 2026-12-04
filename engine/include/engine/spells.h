#pragma once
// World.try_cast (sim/world.gd, docs/SPELLS.md): what every spell shares (alive, known, gate, held, cooldown,
// price) and the spells of one target: bolt, heal, cure. docs/ENGINE.md E4c. The world around the cast (who is
// aimed at, the range and the sight, the fights the heal draws) is context the recording carries; the damage
// and the effects the cast leads to are the nested calls `damage` and `apply_effect` already proven, written
// down as reactions with the dice before and after them.
#include <cstdint>
#include <functional>
#include <map>
#include <string>
#include <vector>

#include "engine/combat.h"
#include "engine/effects.h"
#include "engine/items.h"
#include "engine/json.h"

namespace engine::spells {

constexpr double SPELL_SCALE_PER_LEVEL = 0.03;
constexpr int64_t THREAT_HEAL_PCT = 50;
constexpr double RESIST_PER_SKILL = 0.005, RESIST_PER_LEVEL = 0.002, RESIST_CAP = 0.6;
constexpr int64_t MEMORY_HEAL = 15;
constexpr int64_t GATE_CALM_TICKS = 10 * 20;

// content/spells.json, creature_spells.json and the effects that block casting.
class Table {
public:
    explicit Table(const std::string& root);
    const json::Value* find(bool character, const std::string& id) const;
    bool blocks_cast(const std::string& effect) const;

private:
    json::Value spells_, creature_, effects_;
};

// What a cast reads and writes of a body (sim/recorder.gd cast_body).
struct Body {
    combat::Body cb;
    effects::FxBody fx;
    std::string class_id;
    int64_t mana = 0, max_mana = 0, cast_at = 0, ward = 0, sta = 0, max_sta = 0;
    bool ghost = false, carries_relic = false;
    std::map<std::string, int64_t> spell_ready, skill_base;
    std::vector<std::string> learned, grandfathered;
    bool operator==(const Body& o) const;
    std::string diff(const Body& o) const;  // the names of the fields that differ
};
Body body_from_json(const json::Value& v);

// Where the aim landed (World._foe_target, _friendly_target: range, sight, law), as the recording says.
enum class Aim { None, Self, Other, Area };

// What came back of the nested calls (World._damage, apply_effect): the dice after each, and whether the
// target was still alive after a damage.
struct Nested {
    uint64_t dice_after = 0;
    bool alive = true;
};

struct Context {
    int64_t tick = 0, zone_step = 1;
    bool turns_open = false;
    Aim aim = Aim::None;
    std::vector<Nested> nested;
    std::vector<Body*> area;       // area: the bodies the spell strikes, in order (the world's choice)
    std::vector<int64_t> touched;  // aura: the caster, then the teammates in reach (World._cast_aura), as the recording says
    size_t next = 0;
    // Live (the zone step): the world does the nested call as the cast reaches it, with the same dice, and answers what became of the target.
    // Unset: the recording's own answers, in `nested`.
    std::function<Nested(const char* kind, const std::string& args)> live;
};

// True when the cast went off. `target` is the other body when aim is Other. Reactions: `kind:args@before@after`.
bool cast(const items::Table& items, const Table& table, const combat::Tables& combat, Dice& dice, Context& ctx, Body& caster,
          Body* target, const std::string& spell_id, std::vector<std::string>& reactions);

}  // namespace engine::spells
