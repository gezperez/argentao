#pragma once
// The adventurer's decision (Reasoner.decide, docs/AI.md 3.2) and its memory (Memory, 3.9): docs/ENGINE.md E6a. The grudges
// fade, a team member's reasons to leave and notes come back as reactions, the options of the profile are scored highest
// rank first with their curves, the running option gets its 1.2 inertia, and the winner is applied (speak, target, activity, its
// extra, why). What the inputs answer is recorded context for now (E6b ports them): each comes back as a reaction
// `ask:input,bits@before@after` (the float's IEEE bits), the target choice as `target:input,id`.
#include <cstdint>
#include <functional>
#include <map>
#include <string>
#include <utility>
#include <vector>

#include "engine/dice.h"
#include "engine/json.h"

namespace engine::decide {

constexpr double INERTIA = 1.2;
constexpr int64_t DIED_TICKS = 10 * 60 * 20;
constexpr int64_t MAX_PEOPLE = 8, MEMORY_LIMIT = 100;

struct Consideration {
    std::string input;
    int curve = 0;  // see Curve
    bool a_is_input = false, b_is_input = false;
    std::string a_input, b_input;
    double a = 0.0, b = 0.0;
    int slot = -1;  // a pure input's place in the per-decision cache
};
enum Curve { SWITCH, NOT, BELOW, ABOVE, RISING, FALLING, BELL };

struct Option {
    std::string name, activity, say, say_change, target, then;
    int64_t rank = 0;
    double weight = 1.0;
    bool clear = false, gated = false;
    std::vector<Consideration> why;
};

// content/profiles.json: each profile's options sorted by rank (highest first, written order within a rank).
class Table {
public:
    explicit Table(const std::string& root);
    const std::vector<Option>& options(const std::string& profile) const;
    double constant(const std::string& name) const { return constants_.at(name); }
    int slots(const std::string& profile) const;

private:
    std::map<std::string, std::vector<Option>> options_;
    std::map<std::string, int> slots_;
    std::map<std::string, double> constants_;
};

// What the inputs read of the body (E6b); the floats come as IEEE bits. Inputs only: not compared.
struct Facts {
    int64_t hp = 0, max_hp = 0, mana = 0, max_mana = 0, red = 0, level = 0, x = 0, y = 0, home_x = 0, home_y = 0, gold = 0;
    int64_t asked_at = -3 * 60 * 20, short_since = 0;
    bool has_short_since = false, rich = false, meditating = false;
    double bold = 0.0, loyal = 0.0, greedy = 0.0, sociable = 0.0;
    std::string side, errand;
};

struct Body {
    int64_t id = 0, group = -1, decisions = 0, target_id = -1;
    Facts facts;
    std::vector<std::pair<int64_t, int64_t>> threat;  // insertion order
    std::string why, activity;
    // What the winning option's effect sets (E6d): the town-trip task, the queue place, the loot tile, the team rest, the invitee.
    bool has_task = false, team_resting = false;
    std::string task_name;
    int64_t task_at = 0, booked = -1, wait_until = 0, loot_x = -1, loot_y = -1, invitee = -1;
    std::vector<std::pair<int64_t, int64_t>> asked;  // insertion order
    bool operator==(const Body& o) const {
        return id == o.id && group == o.group && decisions == o.decisions && target_id == o.target_id && threat == o.threat && why == o.why &&
               activity == o.activity && has_task == o.has_task && team_resting == o.team_resting && task_name == o.task_name &&
               task_at == o.task_at && booked == o.booked && wait_until == o.wait_until && loot_x == o.loot_x && loot_y == o.loot_y &&
               invitee == o.invitee && asked == o.asked && facts.errand == o.facts.errand && facts.asked_at == o.facts.asked_at;
    }
};
Body body_from_json(const json::Value& v);

struct Nested {
    int64_t dice_after = 0;
    int64_t value = 0;  // an input's answer (the float's bits), or a chosen target's id
};

struct Enemy {
    int64_t id = 0, level = 0, hp = 0, max_hp = 0;
    bool enemies = false;  // World.enemies(e, c)
};
struct Team {
    int64_t leader = -1, moved = 0, leader_x = 0, leader_y = 0;
    bool leader_found = false, leader_here = false, hold = false, guard_here = false, leader_safe = false;
    std::string intent, role;
};
// What Senses.look saw (recorded until the world is the engine's), and the answers of the world the inputs ask.
struct Percept {
    std::vector<int64_t> foes;
    int64_t ally_foe = -1, prey = -1, pile_x = -1, pile_y = -1, allies = 0, hostiles = 0;
    std::vector<Enemy> enemies;
    bool has_team = false, banker = false;
    Team team;
};

struct Context {
    // Driven by the world's rows (E7a e1b): answers the head of a call ("ask:<input>", "target:<name>", "say:<situation>", ...) itself,
    // drawing the dice as the world does; the value is an input's answer (the float's bits) or a chosen target's id.
    std::function<int64_t(const std::string& head)> world;
    int64_t tick = 0, g1 = -1, g2 = -1, invitee = -1;  // the team id after check_leave, and when the options are scored
    Percept p;
    int64_t brave = -1;           // what the brave input chose (kept for who_brave)
    std::vector<std::string> errors;  // an input that answered other than the recording
    std::vector<Nested> nested;
    size_t next = 0;
};

// The context of a recorded decision: its `context` JSON (the team ids, the percept) and its reactions (the answers of the world).
Context context_from(int64_t tick, const json::Value& ctx, const std::string& reactions);

void decide(const Table& table, Dice& dice, Context& ctx, const std::string& profile, Body& e, std::vector<std::string>& reactions);

// Memory.note on `people` (id -> -100..100), and Memory.level_cap.
void note(std::map<int64_t, int64_t>& people, int64_t self_id, int64_t other_id, int64_t amount);
int64_t level_cap(bool has_died, const std::string& died_zone, int64_t died_level, int64_t died_tick, const std::string& zone, int64_t tick);

}  // namespace engine::decide
