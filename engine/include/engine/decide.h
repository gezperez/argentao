#pragma once
// The adventurer's decision (Reasoner.decide, docs/AI.md 3.2) and its memory (Memory, 3.9): docs/ENGINE.md E6a. The grudges
// fade, a team member's reasons to leave and notes come back as reactions, the options of the profile are scored highest
// rank first with their curves, the running option gets its 1.2 inertia, and the winner is applied (speak, target, activity, its
// extra, why). What the inputs answer is recorded context for now (E6b ports them): each comes back as a reaction
// `ask:input,bits@before@after` (the float's IEEE bits), the target choice as `target:input,id`.
#include <cstdint>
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
    int slots(const std::string& profile) const;

private:
    std::map<std::string, std::vector<Option>> options_;
    std::map<std::string, int> slots_;
};

struct Body {
    int64_t id = 0, group = -1, decisions = 0, target_id = -1;
    std::vector<std::pair<int64_t, int64_t>> threat;  // insertion order
    std::string why, activity;
    bool operator==(const Body& o) const {
        return id == o.id && group == o.group && decisions == o.decisions && target_id == o.target_id && threat == o.threat && why == o.why &&
               activity == o.activity;
    }
};
Body body_from_json(const json::Value& v);

struct Nested {
    int64_t dice_after = 0;
    int64_t value = 0;  // an input's answer (the float's bits), or a chosen target's id
};

struct Context {
    int64_t tick = 0, g1 = -1, g2 = -1;  // the team id after check_leave, and when the options are scored
    std::vector<Nested> nested;
    size_t next = 0;
};

void decide(const Table& table, Dice& dice, Context& ctx, const std::string& profile, Body& e, std::vector<std::string>& reactions);

// Memory.note on `people` (id -> -100..100), and Memory.level_cap.
void note(std::map<int64_t, int64_t>& people, int64_t self_id, int64_t other_id, int64_t amount);
int64_t level_cap(bool has_died, const std::string& died_zone, int64_t died_level, int64_t died_tick, const std::string& zone, int64_t tick);

}  // namespace engine::decide
