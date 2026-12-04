#pragma once
// One adventurer's tick, assembled (Reasoner._think_adventurer, docs/ENGINE.md E6g): the reflexes (a potion, then a spell), the
// logout pre-check, the decision when it is due (the zone's own clock and the id, or no activity), and the action, with the town
// trip's task list when the action hands over to it. The phases are the ones E6c to E6f ported, run one after the other on the
// same body: what a phase changes the next one reads, and what the world answers (a step, a blow, a cast, who is near) is the
// recorded reaction of the line. The assembly itself, which phases run and in what order, is decided here from the tick's inputs
// and checked against the phases the recording shows.
//
// Line `think|dice before|tick|ztick|decision steps|session end|body after|dice after|phases`; `phases` is a JSON array, one object
// a phase that ran, in order: {"p": drink | spells | logout | decide | act | task, "b": the body at its start, "rx": the reactions,
// and "r" (a logout's busy, an act's and a task's result), "n" (an act's name), "pf" (a decision's profile), "ctx" (its context)}.
// Each phase's body is compared with the chain's own before the phase runs (the fields the rules change; what the world changed
// between phases, the health, the mana and the potions, is taken from the recording).
#include <cstdint>
#include <map>
#include <string>

#include "engine/act.h"
#include "engine/decide.h"
#include "engine/reflex.h"

namespace engine::think {

struct Tables {
    explicit Tables(const std::string& root);
    decide::Table decide;
    reflex::SpellTable spells;
    reflex::Consts reflex_k;
    act::Consts act_k;
    act::Errands errands;
};

// What was seen, by name: `phase:<name>` (drink, spells, logout, decide, act, task), `decide:<option that won>`,
// `act:<action>` and `act:<action>:<running|done|failed|handover>`, `logout:<busy|free>`, `tick:<activity at the end>`.
using Counts = std::map<std::string, int64_t>;

// Runs the line in C++ and returns "" when it came out the same (the body, the reactions in order, the dice), else what differed.
std::string check(const Tables& t, const std::string& line, Counts& counts);

}  // namespace engine::think
