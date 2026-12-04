#pragma once
// The adventurer's reflexes (sim/ai/reflexes.gd, docs/AI.md A4, H1-H3): docs/ENGINE.md E6c. Every tick, before any decision: a
// potion (drink) and then at most one spell (spells: itself first, a revive, a friend; or a warrior's technique). What the world
// answers stays recorded until the world is the engine's: each question is a reaction `ask:name,args=value@before@after`
// (foes on someone, the ghost of a teammate, the ward, the needy around, a target's state), each call of the world `cast:spell,x,y=ok`
// and `use:item=count after`, `say:situation=`, with the dice before and after. The dice the reflex draws itself (the loyalty
// roll of a friend's cure) are drawn here.
#include <cstdint>
#include <functional>
#include <map>
#include <string>
#include <vector>

#include "engine/dice.h"
#include "engine/json.h"

namespace engine::reflex {

struct Consts {
    double drink_at = 0.4, mana_drink_at = 0.3, rest_below = 0.6;
};

struct Body {
    int64_t id = 0, hp = 0, max_hp = 0, mana = 0, max_mana = 0, item_at = 0, cast_at = 0, red = 0, blue = 0, sta = 0, max_sta = 0;
    int64_t level = 1, magic = 0, group = -1, target_id = -1, x = 0, y = 0;
    bool mender = false, next_blow_empty = true;
    double loyal = 0.0;
    std::string activity;
    std::vector<std::string> effects, class_spells, learned, grandfathered;
    std::map<std::string, int64_t> spell_ready;
};
Body body_from_json(const json::Value& v);

// What a call of the world answered: the dice after it, and its value.
struct Nested {
    int64_t dice_after = 0;
    std::string value;
};

struct Context {
    // Driven by the world's rows (E7a e1b): answers a call of the world itself, drawing the dice as the world does.
    std::function<std::string(const std::string& kind, const std::string& args)> world;
    int64_t tick = 0, ztick = 0;
    std::vector<Nested> nested;
    size_t next = 0;
    std::vector<std::string> errors;
};

class SpellTable {
public:
    explicit SpellTable(const std::string& root);
    const json::Value* find(const std::string& id) const;

private:
    json::Value spells_;
};

// The context of a recorded reflex: the answers of its reactions.
Context context_from(int64_t tick, int64_t ztick, const std::string& reactions);

void drink(const Consts& k, Dice& dice, Context& ctx, const Body& e, std::vector<std::string>& reactions);
void spells(const Consts& k, const SpellTable& table, Dice& dice, Context& ctx, const Body& e, std::vector<std::string>& reactions);

}  // namespace engine::reflex
