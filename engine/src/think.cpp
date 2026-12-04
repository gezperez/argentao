#include "engine/think.h"

#include <cstdlib>
#include <vector>

#include "engine/calls.h"
#include "engine/content.h"
#include "engine/dice.h"
#include "engine/tasks.h"

namespace engine::think {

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

std::string result_name(int r) {
    return r == act::DONE ? "done" : r == act::FAILED ? "failed" : r == act::HANDOVER ? "handover" : "running";
}

}  // namespace

std::string run(const Tables& tb, Chain& c, Dice& dice, int64_t tick, int64_t ztick, int64_t steps, int64_t session_end, Live& live) {
    std::vector<std::string> out;
    // The reflexes: a potion, then a spell.
    live.phase = "reflex";
    for (const char* part : {"drink", "spells"}) {
        reflex::Context rc;
        rc.tick = tick;
        rc.ztick = ztick;
        rc.world = live.call;
        if (std::string(part) == "drink") reflex::drink(tb.reflex_k, dice, rc, c.r, out);
        else reflex::spells(tb.reflex_k, tb.spells, dice, rc, c.r, out);
        if (!live.stopped.empty()) return live.stopped;
        // What a potion or a cast changed is read back from the row by the caller before the next tick; the phases after read their own copy.
        c.d.facts.hp = c.r.hp;
        c.d.facts.mana = c.r.mana;
        c.d.facts.red = c.r.red;
        c.a.mana = c.r.mana;
    }
    live.phase = "act";
    bool ended = false;
    if (session_end >= 0 && tick >= session_end) {
        calls::Log log(dice, {});
        log.world = live.call;
        const bool busy = tasks::logout(log, tick, c.t);
        if (!live.stopped.empty()) return live.stopped;
        c.publish_t();
        ended = busy;
    }
    if (!ended) {
        if ((ztick + c.d.id) % steps == 0 || c.d.activity.empty()) {
            decide::Context dc;
            dc.tick = tick;
            dc.g1 = dc.g2 = c.d.group;
            dc.world = [&](const std::string& head) { return live.decide_call(head, dc); };
            if (live.context) live.context(dc);
            if (!live.stopped.empty()) return live.stopped;
            std::vector<std::string> reacts;
            decide::decide(tb.decide, dice, dc, "adventurer", c.d, reacts);
            if (!live.stopped.empty()) return live.stopped;
            if (!dc.errors.empty()) {
                live.stopped = "the decision: " + dc.errors[0];
                return live.stopped;
            }
            c.publish_d();
        }
        const std::string name = act::action_name(c.a.activity);
        calls::Log log(dice, {});
        log.world = live.call;
        int result = act::run(name, log, tb.act_k, tb.errands, tick, c.a);
        if (!live.stopped.empty()) return live.stopped;
        c.publish_a();
        if (result == act::SEE_TASK_LINE) {
            calls::Log tl(dice, {});
            tl.world = live.call;
            result = tasks::tick(tl, tick, c.t);
            if (!live.stopped.empty()) return live.stopped;
            c.publish_t();
            c.a.next = c.t.next;
            act::finish(c.a, result);
            c.publish_a();
        }
    }
    return "";
}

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
