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
#include <functional>
#include <map>
#include <string>

#include "engine/act.h"
#include "engine/decide.h"
#include "engine/reflex.h"
#include "engine/tasks.h"

namespace engine::think {

using json::Value;
constexpr int64_t ASKED_AT_DEFAULT = -3 * 60 * 20;

// The body the phases share: the four bodies of the families, kept in step. A phase changes its own; `publish_*` puts what it
// changed into the others.
struct Chain {
    decide::Body d;
    act::Body a;
    tasks::Body t;
    reflex::Body r;

    void parse(const Value& b, bool first) {
        decide::Body nd = decide::body_from_json(b);
        act::Body na = act::body_from_json(b);
        tasks::Body nt = tasks::body_from_json(b);
        reflex::Body nr = reflex::body_from_json(b);
        if (first) {
            d = nd;
            a = na;
            t = nt;
            r = nr;
            return;
        }
        // What the world changed between two phases (a potion, a cast) and the rules do not: the health, the mana, the
        // potions, the spells' readiness and the clocks.
        const decide::Facts keep = d.facts;
        d.facts = nd.facts;
        d.facts.x = keep.x;
        d.facts.y = keep.y;
        d.facts.home_x = keep.home_x;
        d.facts.home_y = keep.home_y;
        d.facts.errand = keep.errand;
        d.facts.asked_at = keep.asked_at;
        a.move_at = na.move_at;
        a.mana = na.mana;
        a.ztick = na.ztick;
        nr.group = r.group;
        nr.target_id = r.target_id;
        nr.activity = r.activity;
        nr.x = r.x;
        nr.y = r.y;
        r = nr;
    }

    // What the phases' bodies differ in from `b`, the body the recording shows at the start of a phase.
    std::string differs(const Value& b) const {
        const decide::Body wd = decide::body_from_json(b);
        const act::Body wa = act::body_from_json(b);
        const tasks::Body wt = tasks::body_from_json(b);
        std::string s = a.diff(wa);
        if (!s.empty()) return "act body: " + s;
        if (!(d == wd)) return "decide body (group " + std::to_string(d.group) + "/" + std::to_string(wd.group) + ", target " + std::to_string(d.target_id) + "/" +
                               std::to_string(wd.target_id) + ", activity " + d.activity + "/" + wd.activity + ", why " + d.why + "/" + wd.why + ")";
        if (!(t == wt)) return "task body (activity " + t.activity + "/" + wt.activity + ")";
        return "";
    }

    void publish_d() {
        a.group = t.group = r.group = d.group;
        a.target_id = t.target_id = r.target_id = d.target_id;
        a.activity = t.activity = r.activity = d.activity;
        a.errand = t.errand = d.facts.errand;
        a.booked = t.booked = d.booked;
        a.wait_until = t.wait_until = d.wait_until;
        a.has_task = t.has_task = d.has_task;
        t.task_name = d.task_name;
        t.task_at = d.task_at;
        a.loot_x = d.loot_x;
        a.loot_y = d.loot_y;
        a.has_invitee = d.invitee >= 0;
        a.invitee = d.invitee;
        a.asked = d.asked;
        if (d.facts.asked_at != ASKED_AT_DEFAULT || a.has_asked_at) {
            a.has_asked_at = true;
            a.asked_at = d.facts.asked_at;
        }
    }

    void publish_a() {
        d.group = t.group = r.group = a.group;
        d.target_id = t.target_id = r.target_id = a.target_id;
        d.activity = t.activity = r.activity = a.activity;
        d.facts.errand = t.errand = a.errand;
        d.booked = t.booked = a.booked;
        d.wait_until = t.wait_until = a.wait_until;
        t.errands_done = a.errands_done;
        d.facts.x = t.x = r.x = a.x;
        d.facts.y = t.y = r.y = a.y;
        t.heading_x = a.heading_x;
        t.heading_y = a.heading_y;
        t.blocked_ticks = a.blocked_ticks;
        t.path_fails = a.path_fails;
        d.facts.home_x = a.home_x;
        d.facts.home_y = a.home_y;
        d.loot_x = a.loot_x;
        d.loot_y = a.loot_y;
        d.invitee = a.has_invitee ? a.invitee : -1;
        d.asked = a.asked;
        if (a.has_asked_at) d.facts.asked_at = a.asked_at;
        t.next = a.next;
        if (a.has_task && !t.has_task) {  // Tasks.start
            t.task_name = d.task_name = "town_trip";
            t.task_at = d.task_at = 0;
        }
        if (!a.has_task) {
            t.task_name.clear();
            d.task_name.clear();
            t.task_at = d.task_at = 0;
        }
        t.has_task = d.has_task = a.has_task;
    }

    void publish_t() {
        d.group = a.group = r.group = t.group;
        d.target_id = a.target_id = r.target_id = t.target_id;
        d.activity = a.activity = r.activity = t.activity;
        d.facts.errand = a.errand = t.errand;
        d.booked = a.booked = t.booked;
        d.wait_until = a.wait_until = t.wait_until;
        a.errands_done = t.errands_done;
        d.facts.x = a.x = r.x = t.x;
        d.facts.y = a.y = r.y = t.y;
        a.heading_x = t.heading_x;
        a.heading_y = t.heading_y;
        a.blocked_ticks = t.blocked_ticks;
        a.path_fails = t.path_fails;
        a.next = t.next;
        a.has_task = d.has_task = t.has_task;
        d.task_name = t.task_name;
        d.task_at = t.task_at;
    }
};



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

// A world that answers what an adventurer's phases ask of it (docs/ENGINE.md E7a e1b): the zone step's rows implement it.
struct Live {
    // A call of the reflexes, the acts and the task list (`kind`, `args` as the reactions write them): does what the world does, drawing the
    // dice as it does, and returns the value the recording would hold.
    std::function<std::string(const std::string& kind, const std::string& args)> call;
    // A call of the decision (the head as its reaction: "ask:<input>", "target:<name>", "say:<situation>", "then:<effect>"); the value is
    // an input's answer (the float's bits) or a chosen target's id. `ctx` is the decision's context (the team ids and the percept are set
    // before the decision runs).
    std::function<int64_t(const std::string& head, decide::Context& ctx)> decide_call;
    // The context of the decision, before it runs: the percept from the senses, the team the body is in.
    std::function<void(decide::Context& ctx)> context;
    std::string phase;    // "reflex" while the reflexes run, "act" after: the same call is answered in the form its recording has
    std::string stopped;  // set by the world when something is not built: the tick's result is then not to be used
};

// One tick of an adventurer (Reasoner._think_adventurer): the reflexes, the logout pre-check, the decision when it is due, the action and
// the task list. `c` holds the four bodies, already refreshed from the row; they are changed as the phases change them. Returns "" or what
// `live.stopped` says.
std::string run(const Tables& t, Chain& c, Dice& dice, int64_t tick, int64_t ztick, int64_t steps, int64_t session_end, Live& live);

// Runs the line in C++ and returns "" when it came out the same (the body, the reactions in order, the dice), else what differed.
std::string check(const Tables& t, const std::string& line, Counts& counts);

}  // namespace engine::think
