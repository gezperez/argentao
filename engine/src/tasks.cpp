#include "engine/tasks.h"

#include <algorithm>
#include <cstdlib>

namespace engine::tasks {

using json::Value;
using calls::split;

namespace {

int64_t as_int(const Value* v, int64_t fallback) {
    if (v == nullptr) return fallback;
    if (v->type == Value::Type::Int) return v->i;
    return fallback;
}
std::string as_str(const Value* v) { return v != nullptr && v->type == Value::Type::String ? v->s : std::string(); }

// Tasks.LISTS["town_trip"]: queue at the merchant, trade, stay two seconds; with gold to spare the same at the banker; then home.
const char* const TOWN_TRIP[] = {"walk:merchant", "trade", "wait:40", "if:gold_to_bank", "walk:banker", "bank", "wait:40", "end", "return_home"};
constexpr int TOWN_TRIP_STEPS = 9;

constexpr int NEXT = -1;

int step(calls::Log& log, int64_t tick, Body& e, const std::string& s) {
    const size_t colon = s.find(':');
    const std::string verb = s.substr(0, colon);
    const std::string arg = colon == std::string::npos ? std::string() : s.substr(colon + 1);
    int result = NEXT;
    if (verb == "walk") {
        if (e.errand != arg || e.booked < 0) {
            e.errand = arg;  // Towns.book
            e.booked = tick;
            log.call("book", arg);
            return RUNNING;
        }
        // Towns.walk_queue: it may have moved (and turned); what it left of the body comes with the answer: ok/x/y/heading.
        auto w = split(log.call("walk_queue", ""), '/');
        if (w.size() == 5 || w.size() == 7) {
            e.x = std::strtoll(w[1].c_str(), nullptr, 10);
            e.y = std::strtoll(w[2].c_str(), nullptr, 10);
            e.heading_x = std::strtoll(w[3].c_str(), nullptr, 10);
            e.heading_y = std::strtoll(w[4].c_str(), nullptr, 10);
            if (w.size() == 7) {  // the step's counters (E6g)
                e.blocked_ticks = std::strtoll(w[5].c_str(), nullptr, 10);
                e.path_fails = std::strtoll(w[6].c_str(), nullptr, 10);
            }
        }
        if (w.empty() || w[0] != "1") return RUNNING;
        const std::string folk = log.call("ask", "folk," + arg);  // fx/fy/ex/ey, the counter's folk and where e stands now
        if (folk != "-" && !folk.empty()) {
            auto p = split(folk, '/');
            e.heading_x = std::strtoll(p[0].c_str(), nullptr, 10) - std::strtoll(p[2].c_str(), nullptr, 10);
            e.heading_y = std::strtoll(p[1].c_str(), nullptr, 10) - std::strtoll(p[3].c_str(), nullptr, 10);
        }
    } else if (verb == "trade") {
        const std::string heading = log.call("shop", "");  // Towns.adventurer_shop: the heading it left
        if (heading != "-" && !heading.empty()) {
            auto p = split(heading, '/');
            e.heading_x = std::strtoll(p[0].c_str(), nullptr, 10);
            e.heading_y = std::strtoll(p[1].c_str(), nullptr, 10);
        }
        log.call("say", "shop");
    } else if (verb == "bank") {
        log.call("bank", "");
    } else if (verb == "wait") {
        const int64_t ticks = std::strtoll(arg.c_str(), nullptr, 10);
        if (e.wait_until <= 0) {
            e.wait_until = tick + ticks;
            return RUNNING;
        }
        if (tick < e.wait_until) return RUNNING;
        e.wait_until = 0;
        e.booked = -1;  // Towns.unbook
        log.call("unbook", "");
        e.errands_done += 1;
    } else if (verb == "if") {
        if (!log.ask("gold_to_bank", "")) {
            int i = e.task_at + 1;
            while (i < TOWN_TRIP_STEPS && std::string(TOWN_TRIP[i]) != "end") ++i;
            e.task_at = i + 1;
            return NEXT;
        }
    } else if (verb == "end") {
    } else if (verb == "return_home") {
        e.errand.clear();
        e.next = e.group >= 0 ? "follow_slot" : "return_home";
        return HANDOVER;
    } else {
        return FAILED;
    }
    if (result == NEXT) e.task_at += 1;
    return result;
}

}  // namespace

bool Body::operator==(const Body& o) const {
    return id == o.id && group == o.group && x == o.x && y == o.y && heading_x == o.heading_x && heading_y == o.heading_y &&
           booked == o.booked && wait_until == o.wait_until && errands_done == o.errands_done && task_at == o.task_at &&
           target_id == o.target_id && logout_at == o.logout_at && has_task == o.has_task && errand == o.errand &&
           task_name == o.task_name && next == o.next && activity == o.activity;
}

Body body_from_json(const Value& v) {
    Body b;
    b.id = as_int(v.find("id"), 0);
    b.group = as_int(v.find("group"), -1);
    if (const Value* p = v.find("pos")) { b.x = p->a.at(0).i; b.y = p->a.at(1).i; }
    if (const Value* p = v.find("heading")) { b.heading_x = p->a.at(0).i; b.heading_y = p->a.at(1).i; }
    b.booked = as_int(v.find("booked"), -1);
    b.wait_until = as_int(v.find("wait_until"), 0);
    b.errands_done = as_int(v.find("errands_done"), 0);
    b.target_id = as_int(v.find("target_id"), -1);
    b.logout_at = as_int(v.find("logout_at"), -1);
    if (const Value* t = v.find("task"))
        if (t->type == Value::Type::Array) {
            b.has_task = true;
            b.task_name = t->a.at(0).s;
            b.task_at = t->a.at(1).i;
        }
    b.errand = as_str(v.find("errand"));
    b.next = as_str(v.find("next"));
    b.activity = as_str(v.find("activity"));
    b.blocked_ticks = as_int(v.find("blocked_ticks"), 0);
    b.path_fails = as_int(v.find("path_fails"), 0);
    return b;
}

int tick(calls::Log& log, int64_t tick, Body& e) {
    if (!e.has_task) return FAILED;
    while (true) {
        if (e.task_at >= TOWN_TRIP_STEPS) {
            e.has_task = false;
            e.task_at = 0;
            e.task_name.clear();
            return DONE;
        }
        const int result = step(log, tick, e, TOWN_TRIP[e.task_at]);
        if (result == NEXT) continue;
        if (result != RUNNING) {
            e.has_task = false;
            e.task_at = 0;
            e.task_name.clear();
        }
        return result;
    }
}

bool logout(calls::Log& log, int64_t tick, Body& e) {
    if (log.ask("foes_on", std::to_string(e.id))) {
        e.logout_at = -1;
        return false;
    }
    if (e.target_id >= 0) {
        const std::string t = log.call("ask", "entity," + std::to_string(e.target_id));
        if (t != "-" && !t.empty()) {
            auto p = split(t, '/');
            const int64_t d = std::max(std::llabs(std::strtoll(p[5].c_str(), nullptr, 10) - e.x), std::llabs(std::strtoll(p[6].c_str(), nullptr, 10) - e.y));
            if (p[0] == "1" && e.activity == "fight" && d <= 6) return false;
        }
    }
    if (e.activity == "town" && !e.errand.empty()) return false;
    e.target_id = -1;
    if (e.group >= 0) {
        e.group = -1;
        log.call("leave", "session");
    }
    if (log.ask("safe_here", "") || (e.logout_at >= 0 && tick >= e.logout_at)) {
        if (log.call("log_out", "") == "1") {
            e.booked = -1;
            e.logout_at = -1;
            e.activity.clear();
            e.target_id = -1;
        }
        return true;
    }
    if (e.logout_at < 0 && log.ask("town_open", "")) {
        const int64_t steps = std::strtoll(log.call("ask", "steps_to_spawn").c_str(), nullptr, 10);
        if (steps >= 0 && steps <= 25) {
            e.activity = "leaving";
            auto w = split(log.call("walk_to_spawn", ""), '/');  // Towns.walk_to moved it: x/y/heading
            if (w.size() == 4 || w.size() == 6) {
                e.x = std::strtoll(w[0].c_str(), nullptr, 10);
                e.y = std::strtoll(w[1].c_str(), nullptr, 10);
                e.heading_x = std::strtoll(w[2].c_str(), nullptr, 10);
                e.heading_y = std::strtoll(w[3].c_str(), nullptr, 10);
                if (w.size() == 6) {
                    e.blocked_ticks = std::strtoll(w[4].c_str(), nullptr, 10);
                    e.path_fails = std::strtoll(w[5].c_str(), nullptr, 10);
                }
            }
            return true;
        }
    }
    if (e.logout_at < 0) e.logout_at = tick + LOGOUT_TICKS;
    e.activity = "logout";
    return true;
}

}  // namespace engine::tasks
