#include "engine/think.h"

#include <cstdlib>
#include <vector>

#include "engine/calls.h"
#include "engine/content.h"
#include "engine/dice.h"
#include "engine/tasks.h"

namespace engine::think {

using json::Value;

Tables::Tables(const std::string& root) : decide(root), spells(root) {
    reflex_k.drink_at = decide.constant("drink_at");
    reflex_k.mana_drink_at = decide.constant("mana_drink_at");
    reflex_k.rest_below = decide.constant("rest_below");
    const Value profiles = content::load_table(root, "profiles");
    if (const Value* k = profiles.find("constants")) {
        if (const Value* h = k->find("hunt_radius")) act_k.hunt = h->i;
        if (const Value* r = k->find("roam_radius")) act_k.roam = r->i;
        if (const Value* a = k->find("keep_away")) act_k.keep_away = a->i;
    }
    errands = act::errands_from(content::load_table(root, "errands"));
}

namespace {

constexpr int64_t ASKED_AT_DEFAULT = -3 * 60 * 20;

std::vector<std::string> split(const std::string& s, char sep, size_t max = 0) {
    std::vector<std::string> out;
    size_t start = 0;
    while (true) {
        const size_t at = s.find(sep, start);
        if (at == std::string::npos || (max != 0 && out.size() + 1 == max)) {
            out.push_back(s.substr(start));
            return out;
        }
        out.push_back(s.substr(start, at - start));
        start = at + 1;
    }
}

std::string join(const std::vector<std::string>& v) {
    std::string s;
    for (const auto& r : v) s += (s.empty() ? "" : ";") + r;
    return s;
}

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

std::string result_name(int r) {
    return r == act::DONE ? "done" : r == act::FAILED ? "failed" : r == act::HANDOVER ? "handover" : "running";
}

}  // namespace

std::string check(const Tables& tb, const std::string& line, Counts& counts) {
    const auto f = split(line, '|', 9);
    if (f.size() < 9) return "the line has too few fields";
    Dice dice;
    dice.set_state(uint64_t(std::strtoll(f[1].c_str(), nullptr, 10)));
    const int64_t tick = std::strtoll(f[2].c_str(), nullptr, 10);
    const int64_t ztick = std::strtoll(f[3].c_str(), nullptr, 10);
    const int64_t steps = std::strtoll(f[4].c_str(), nullptr, 10);
    const int64_t session_end = std::strtoll(f[5].c_str(), nullptr, 10);
    const Value after = json::parse(f[6]);
    const int64_t dice_after = std::strtoll(f[7].c_str(), nullptr, 10);
    const Value phases = json::parse(f[8]);

    Chain c;
    size_t at = 0;
    bool first = true;
    // The next phase of the recording must be `name`; its body is checked against the chain's and its world's changes taken.
    auto enter = [&](const char* name, const Value*& ph) -> std::string {
        if (at >= phases.a.size()) return std::string("the recording has no phase ") + name;
        ph = &phases.a[at++];
        const std::string got = ph->find("p")->s;
        if (got != name) return std::string("the phase after ") + (at > 1 ? phases.a[at - 2].find("p")->s : "the start") + " is " + got + ", C++ runs " + name;
        const Value& b = *ph->find("b");
        if (b.type == Value::Type::Null) {  // the body the phase before started with: nothing changed
            if (first) return "the first phase has no body";
        } else {
            if (!first) {
                const std::string bad = c.differs(b);
                if (!bad.empty()) return std::string("before ") + name + " the " + bad;
            }
            c.parse(b, first);
            first = false;
        }
        counts[std::string("phase:") + name] += 1;
        return "";
    };
    auto reactions_differ = [&](const char* name, const std::string& got, const Value& ph) -> std::string {
        const std::string want = ph.find("rx")->s;
        return got == want ? "" : std::string(name) + " reactions " + got.substr(0, 300) + " // recorded " + want.substr(0, 300);
    };

    const Value* ph = nullptr;
    std::string err;
    // The reflexes: a potion, then a spell.
    for (const char* part : {"drink", "spells"}) {
        if (!(err = enter(part, ph)).empty()) return err;
        reflex::Context rc = reflex::context_from(tick, ztick, ph->find("rx")->s);
        std::vector<std::string> out;
        if (std::string(part) == "drink") reflex::drink(tb.reflex_k, dice, rc, c.r, out);
        else reflex::spells(tb.reflex_k, tb.spells, dice, rc, c.r, out);
        if (!rc.errors.empty()) return std::string(part) + " " + rc.errors[0];
        if (rc.next != rc.nested.size()) return std::string(part) + " left answers unused";
        if (!(err = reactions_differ(part, join(out), *ph)).empty()) return err;
    }
    bool ended = false;
    // The pre-check of a session that is over.
    if (session_end >= 0 && tick >= session_end) {
        if (!(err = enter("logout", ph)).empty()) return err;
        calls::Log log(dice, calls::parse(ph->find("rx")->s));
        const bool busy = tasks::logout(log, tick, c.t);
        if (!log.errors.empty()) return "logout " + log.errors[0];
        if (log.next != log.answers.size()) return "logout left answers unused";
        if (!(err = reactions_differ("logout", log.joined(), *ph)).empty()) return err;
        if (busy != (ph->find("r")->i == 1)) return "logout busy differs";
        c.publish_t();
        counts[busy ? "logout:busy" : "logout:free"] += 1;
        ended = busy;
    }
    if (!ended) {
        // The decision, when it is the turn of this id on the zone's clock, or nothing is being done.
        if ((ztick + c.d.id) % steps == 0 || c.d.activity.empty()) {
            if (!(err = enter("decide", ph)).empty()) return err;
            const std::string profile = ph->find("pf")->s;
            decide::Context dc = decide::context_from(tick, *ph->find("ctx"), ph->find("rx")->s);
            std::vector<std::string> out;
            decide::decide(tb.decide, dice, dc, profile, c.d, out);
            if (!dc.errors.empty()) return "decide " + dc.errors[0];
            if (!(err = reactions_differ("decide", join(out), *ph)).empty()) return err;
            c.publish_d();
            counts["decide:" + c.d.why] += 1;
        }
        // The action, and the task list the town trip goes on in.
        if (!(err = enter("act", ph)).empty()) return err;
        const std::string name = act::action_name(c.a.activity);
        if (ph->find("n")->s != name) return "the action is " + ph->find("n")->s + ", C++ runs " + name;
        calls::Log log(dice, calls::parse(ph->find("rx")->s));
        int result = act::run(name, log, tb.act_k, tb.errands, tick, c.a);
        if (!log.errors.empty()) return "act " + name + " " + log.errors[0];
        if (log.next != log.answers.size()) return "act " + name + " left answers unused";
        if (!(err = reactions_differ(("act " + name).c_str(), log.joined(), *ph)).empty()) return err;
        if (result != ph->find("r")->i) return "act " + name + " result " + std::to_string(result) + " // recorded " + std::to_string(ph->find("r")->i);
        c.publish_a();
        if (result == act::SEE_TASK_LINE) {
            counts["act:" + name + ":started"] += 1;
            if (!(err = enter("task", ph)).empty()) return err;
            calls::Log tl(dice, calls::parse(ph->find("rx")->s));
            result = tasks::tick(tl, tick, c.t);
            if (!tl.errors.empty()) return "task " + tl.errors[0];
            if (tl.next != tl.answers.size()) return "task left answers unused";
            if (!(err = reactions_differ("task", tl.joined(), *ph)).empty()) return err;
            if (result != ph->find("r")->i) return "task result " + std::to_string(result) + " // recorded " + std::to_string(ph->find("r")->i);
            c.publish_t();
            c.a.next = c.t.next;
            act::finish(c.a, result);
            c.publish_a();
            counts["act:" + name + ":task:" + result_name(result)] += 1;
        } else {
            counts["act:" + name + ":" + result_name(result)] += 1;
        }
        counts["act:" + name] += 1;
    }
    if (at != phases.a.size()) return "the recording has " + std::to_string(phases.a.size() - at) + " more phases than C++ ran";

    // The body at the end, and the dice.
    const act::Body wa = act::body_from_json(after);
    const decide::Body wd = decide::body_from_json(after);
    const tasks::Body wt = tasks::body_from_json(after);
    std::string s = c.a.diff(wa);
    if (!s.empty()) return "act body at the end differs in " + s;
    if (!(c.d == wd)) return "decide body at the end differs (activity " + c.d.activity + "/" + wd.activity + ", target " + std::to_string(c.d.target_id) + "/" + std::to_string(wd.target_id) + ", why " + c.d.why + "/" + wd.why + ")";
    if (!(c.t == wt)) return "task body at the end differs (activity " + c.t.activity + "/" + wt.activity + ")";
    if (int64_t(dice.state()) != dice_after) return "dice at the end differ";
    counts["tick:" + (c.d.activity.empty() ? std::string("-") : c.d.activity)] += 1;
    return "";
}

}  // namespace engine::think
