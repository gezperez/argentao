#pragma once
// World._kill for a creature (docs/ENGINE.md E4b): the death of an npc, its
// gold and drops, its experience shared with a team, the killer's luck,
// level-ups and words. What touches the world beyond the bodies is returned
// as deposits (the ground, next slice) and an ordered list of reactions.
#include <cstdint>
#include <map>
#include <string>
#include <vector>

#include "engine/dice.h"
#include "engine/effects.h"

namespace engine::kill {

// Constants of sim/data.gd and sim/world.gd the kill reads.
constexpr double LUCK_GOLD = 0.002, LUCK_DROPS = 0.003;
constexpr int64_t SKILL_CAP = 100, MAX_LEVEL = 50, ISLE_LEVEL_CAP = 15;
constexpr int64_t PRACTICE_SUCCESS = 50, PRACTICE_FAILURE = 20, PRACTICE_FIRST_POINT = 200, PRACTICE_EFFORT = PRACTICE_SUCCESS / 4;
constexpr double PRACTICE_GROWTH = 1.05;
constexpr int64_t SPEAK_EVERY = 400, LOOT_OWNED_TICKS = 600;
constexpr int64_t PARDON_MAX_TICKS = 10 * 3600 * 20, PARDON_PER_KILL = 5 * 60 * 20;

// What the kill reads and writes of a character (sim/recorder.gd kill_state).
struct Char {
    int64_t id = 0, group = -1;
    std::string kind, side, former_side;
    int64_t level = 1, xp = 0, hp = 0, max_hp = 0, hp_gain = 10, mana = 0, max_mana = 0, mana_gain = 5, sta = 0, max_sta = 0;
    int64_t min_hit = 1, max_hit = 1, luck = 0, luck_base = 0, luck_practice = 0, speak_ready = 0, concord_kills = 0, pardon_left = -1;
    bool newcomer = false;
    bool is_character() const { return kind == "player" || kind == "adventurer"; }
    bool operator==(const Char& o) const;
};
Char char_from_json(const json::Value& v);

// The numbers of the creature that dies (its template and its tile).
struct Drop {
    std::string item;
    double chance = 0;
    bool found = false;  // a signature or boss item: named in the bestiary
};
struct Creature {
    int64_t respawn = 0, gold_min = 0, gold_max = 0, xp = 0;
    std::vector<Drop> drops;
    bool pile_is_bag = false;  // the tile already holds a death bag
};
Creature creature_from_json(const json::Value& v);

// content/speech.json: how many lines each situation has.
class Speech {
public:
    explicit Speech(const std::string& root);
    int64_t lines(const std::string& situation) const;

private:
    std::map<std::string, int64_t> counts_;
};

struct Deposit {
    std::string item;  // "" for gold only
    int64_t count = 0, gold = 0;
};

struct Result {
    int64_t respawn_at = 0;
    std::vector<Deposit> deposits;  // World.drop_on_ground calls, in order
    int64_t owner = -1, owned_until = 0;  // the pile's owner (-1: none set)
    std::vector<std::string> found;  // signature/boss drops, in order
    std::vector<effects::Reaction> reactions;
};

// Combat.grant_xp: the levels gained.
int64_t grant_xp(Char& e, int64_t amount);
// Combat.try_raise for luck.
bool try_raise_luck(Char& e, bool success);
// World.speak: draws a line when `e` is an adventurer that may speak now.
bool speak(const Speech& speech, Dice& dice, int64_t tick, Char& e, const std::string& situation, std::vector<effects::Reaction>& reactions);

// The creature branch of World._kill. `team` holds the killer's teammates that
// are alive and near the creature (the caller filters), in the group's order.
// The player killer's own experience is a reaction (grant_xp), because the
// quest bonus it adds comes from the quest rules.
Result kill_creature(const Speech& speech, Dice& dice, int64_t tick, bool turns_open, effects::FxBody& target, const Creature& creature,
                     Char& killer, std::vector<Char>& team, const std::string& target_faction);

}  // namespace engine::kill
