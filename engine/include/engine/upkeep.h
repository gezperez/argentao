#pragma once
// A body's upkeep in the zone's step (World._upkeep, docs/ENGINE.md E7a): the stamina and health it regains over the ticks since its
// zone last ran, survival out of a fight (which trains the skill), meditation each second, and the regeneration of an effect.
// Pure arithmetic on the row and its skill maps; no dice. The effects' own tick and the body's turn are other rules.
#include <cstdint>
#include <map>
#include <string>

#include "engine/json.h"

namespace engine::upkeep {

struct Consts {
    int64_t regen_interval = 40, ticks_per_second = 20, calm_ticks = 5 * 20, skill_cap = 100, max_level = 50, sta_regen_pct = 1;  // sta_regen_pct: Data.SURVIVAL_STA_REGEN_PCT (R8)
    int64_t practice_success = 50, practice_failure = 20, practice_first = 200, practice_effort = 12;
    double practice_growth = 1.05, survival_base = 0.004, survival_per_skill = 0.0002, meditate_base = 0.01, meditate_per_skill = 0.0004;
};
// "" when the recorded constants (Recorder.upkeep_k) are ours, else the first that differs.
std::string check_consts(const Consts& c, const json::Value& k);

struct Body {
    int64_t id = 0, hp = 0, max_hp = 0, mana = 0, max_mana = 0, sta = 0, max_sta = 0, regen = 0, level = 1, last_fight = 0;
    bool meditating = false, is_char = false, well_fed = false;
    int64_t survival = 0, meditation = 0;
    int64_t sta_carry = 0;  // hundredths of a stamina point earned and not yet paid (Entity.sta_carry, R8)
    std::map<std::string, int64_t> practice, skill_base;  // by skill (order does not matter to the rules; the lines compare as maps)
    bool operator==(const Body& o) const;
};
Body body_from_json(const json::Value& v);

// Combat.try_raise for a skill whose value is `value` (the caller keeps it): practice, and one more point when enough is earned.
void try_raise(const Consts& k, Body& e, const std::string& skill, int64_t& value, bool success, bool effort = false);

// The part of the zone's loop between the effects' tick and the body's turn, for the ticks `last` (when the zone last ran) to `tick`.
void run(const Consts& k, int64_t tick, int64_t last, Body& e);

}  // namespace engine::upkeep
