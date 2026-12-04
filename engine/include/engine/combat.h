#pragma once
// Combat formulas of sim/combat.gd as pure functions (docs/ENGINE.md E4a):
// over a Body (what the formulas read of one body), the game's tables, and the
// dice. The same numbers as GDScript in the same order: C++ does not fix the
// order in which arguments are evaluated, so every draw is its own statement.
#include <cstdint>
#include <map>
#include <string>
#include <unordered_map>
#include <vector>

#include "engine/dice.h"
#include "engine/json.h"

namespace engine::combat {

// The constants of sim/data.gd and combat.gd that are not in content/ (the
// replay of the recordings, tools/record_e4.sh, is what proves them).
constexpr int64_t SKILL_CAP = 100;
constexpr int64_t FIST_MIN = 1, FIST_MAX = 3;
constexpr int64_t BASE_ATTRIBUTE = 18;
constexpr double WAR_CRY_DAMAGE = 1.2, BANE_MULTIPLIER = 1.25, UNARMED_MOD_DEFAULT = 0.6;
constexpr double BLOCK_BASE = 0.05, BLOCK_PER_SKILL = 0.002, BLOCK_PER_LEVEL = 0.002, BLOCK_CAP = 0.4;
constexpr double LEVEL_POWER = 1.0, LEVEL_GAP_PER_LEVEL = 0.01, LEVEL_GAP_CAP = 0.1;

// What combat.gd reads of an attacker or a defender (sim/recorder.gd writes it).
struct Body {
    bool is_char = false;  // kind is "player" or "adventurer"
    std::string cls, race, family, mounted;
    int64_t level = 1, min_hit = 0, max_hit = 0, armor = 0;
    std::map<std::string, int64_t> skills, attrs, worn, effect_power, practice;
    std::vector<std::pair<std::string, std::string>> equipment;  // slot, item
    std::vector<std::string> effects;

    bool has_effect(const std::string& e) const;
    const std::string* worn_in(const std::string& slot) const;  // nullptr when empty
};

Body body_from_json(const json::Value& v);

// content/classes.json, items.json and races.json.
class Tables {
public:
    explicit Tables(const std::string& root);
    Tables(const Tables&) = delete;
    Tables& operator=(const Tables&) = delete;
    const json::Value* item(const std::string& id) const;
    const json::Value* klass(const std::string& id) const;
    double race_block(const std::string& id) const;  // 1.0 when unlisted

private:
    json::Value classes_, items_, races_;
    std::unordered_map<std::string, const json::Value*> item_, class_, race_;
};

int64_t attr(const Body& e, const char* key);
double class_mod(const Tables& t, const Body& e, const char* key);
bool is_unarmed(const Tables& t, const Body& e);
double attack_power(const Tables& t, const Body& e);
double ranged_power(const Tables& t, const Body& e);
double evasion_power(const Tables& t, const Body& e);
double hit_chance(const Tables& t, const Body& attacker, const Body& defender);
double shot_chance(const Tables& t, const Body& attacker, const Body& defender);
double block_chance(const Tables& t, const Body& defender);
// Damage dealt, or -1 on a miss (Combat.roll_melee / roll_shot).
int64_t roll_melee(const Tables& t, Dice& dice, const Body& attacker, const Body& defender);
int64_t roll_shot(const Tables& t, Dice& dice, const Body& attacker, const Body& defender, const std::string& ammo, bool pierce);

// Combat.absorb (draws dice for a character) and Combat.bonus (a sum over the worn items), for the spells.
int64_t absorb_of(const Tables& t, Dice& dice, const Body& defender);
int64_t bonus_of(const Tables& t, const Body& e, const char* key);

}  // namespace engine::combat
