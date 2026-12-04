#pragma once
// A creature's turn: Reasoner._creature_turn, the "beast" profile walked by hand, for a creature with no abilities
// (docs/ENGINE.md E5b): its inputs (CreatureInputs), CreatureMelee, CreatureCast, CreatureChase, HoldPost and
// CreatureWander, and World._take_token. The world's own work stays nested: the blow (`try_attack`), the cast
// (`try_cast`), a step (`try_move`) and the walk toward a goal (`Steer.toward`) come back as reactions with the dice
// before and after them, and what they answered (a cast that went off, a step taken) is recorded context.
#include <cstdint>
#include <functional>
#include <map>
#include <string>
#include <vector>

#include "engine/dice.h"
#include "engine/json.h"
#include "engine/spells.h"

namespace engine::creature {

constexpr int64_t TOKEN_TICKS = 60, MELEE_TOKENS = 3, RANGED_TOKENS = 2, WANDER_RADIUS = 6;
constexpr double WANDER_CHANCE = 0.03;

struct Token {
    std::string kind;
    int64_t until = 0;
    bool operator==(const Token& o) const { return kind == o.kind && until == o.until; }
};

// What a creature's abilities write: when each is ready, a gaze or a strike from the sky being gathered.
struct Abilities {
    std::map<std::string, int64_t> ready;
    bool has_gaze = false, has_rain = false;
    std::string gaze_ability, rain_ability;
    int64_t gaze_at = 0, rain_at = 0, rain_x = 0, rain_y = 0;
    bool operator==(const Abilities& o) const {
        return ready == o.ready && has_gaze == o.has_gaze && has_rain == o.has_rain && gaze_ability == o.gaze_ability && rain_ability == o.rain_ability &&
               gaze_at == o.gaze_at && rain_at == o.rain_at && rain_x == o.rain_x && rain_y == o.rain_y;
    }
};
Abilities abilities_from_json(const json::Value& v);

struct Body {
    int64_t id = 0, x = 0, y = 0, home_x = 0, home_y = 0, aggro_range = 0, move_at = 0, move_delay = 0, flank_until = -1, cast_at = 0, last_turn = -1;
    int64_t heading_x = 0, heading_y = 0;
    bool hostile = false, boss = false, guard_post = false;
    std::string faction, casts;  // casts: the id of its ranged spell, "" for none
    int64_t hp = 0, max_hp = 0;
    bool fury = false;  // has_effect(e, "fury"), read before the turn
    std::vector<std::string> abilities;
    Abilities ab;  // compared apart: the abilities' state after the turn is its own field of the line
    bool operator==(const Body& o) const;
};
Body body_from_json(const json::Value& v);

struct Target {
    int64_t id = 0, x = 0, y = 0;
    bool is_char = false, alive = true;
    std::map<int64_t, Token> tokens;
    bool operator==(const Target& o) const { return x == o.x && y == o.y && is_char == o.is_char && tokens == o.tokens; }
};
Target target_from_json(const json::Value& v);

struct Nested {
    int64_t dice_after = 0;
    bool ok = true;
};

struct Context {
    int64_t tick = 0, zone_step = 1;
    bool turns_open = false, has_target = false;
    std::map<int64_t, bool> holders;  // token holders that are there and alive
    std::vector<Nested> nested;
    std::vector<bool> los;       // World.has_los, in the order it was asked
    std::vector<int64_t> rally;  // the allies a rally reaches (Senses.near, same family), in order
    size_t next_los = 0;
    size_t next = 0;
    // Driven (E7a): the world's calls answered over its own rows, in the place of the recorded ones. With `steer_fn` set the turn stops
    // (`unbuilt` says why) where a call is not built yet: abilities, melee, casts.
    std::function<bool(int64_t gx, int64_t gy, int64_t radius, bool onto)> steer_fn;
    std::function<bool(int64_t dx, int64_t dy)> move_fn;
    std::function<void()> attack_fn;  // World.try_attack for a creature beside a target that is not a character
    std::string unbuilt;
};

// Abilities (E5d): the hold of a gaze or a strike, and the seven kinds (fury, gaze, charge, rain, rally, pull, pounce). Reactions
// `rain_falls:id`, `apply:id,effect,ticks[,0,source]`, `charge:id,ok`, `pounce:id,ok`, `pull:id,x,y,steps`.
// Reactions: `attack:id`, `cast:id,spell,tx,ty,ok`, `steer:id,gx,gy,radius,onto`, `move:id,dx,dy,ok`, each `@before@after`.
void turn(const spells::Table& spells, Dice& dice, Context& ctx, Body& e, Target& t, std::vector<std::string>& reactions);

}  // namespace engine::creature
