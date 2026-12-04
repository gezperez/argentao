#include "engine/zoneclock.h"

#include <algorithm>
#include <deque>
#include <map>
#include <set>

namespace engine::zoneclock {

using json::Value;

namespace {

int64_t I(const Value* v, int64_t d) {
    if (v == nullptr) return d;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    return d;
}
bool B(const Value* v) { return v != nullptr && v->type == Value::Type::Bool && v->b; }
std::string S(const Value* v) { return v != nullptr && v->type == Value::Type::String ? v->s : std::string(); }
std::vector<std::string> strings(const Value* v) {
    std::vector<std::string> out;
    if (v != nullptr && v->type == Value::Type::Array)
        for (const Value& x : v->a) out.push_back(x.s);
    return out;
}
std::string join(const std::vector<std::string>& a) {
    std::string s;
    for (size_t i = 0; i < a.size(); ++i) s += (i ? "," : "") + a[i];
    return s;
}
// A tick never goes below zero: GDScript's integer division is C++'s.
int64_t div(int64_t a, int64_t b) { return a / b; }

}  // namespace

std::string check_consts(const Consts& c, const Value& k) {
    struct P { const char* name; int64_t ours; };
    const P ps[] = {{"far_every", c.far_every}, {"near_exits", c.near_exits}, {"outline_exits", c.outline_exits},
                    {"decision_ticks", c.decision_ticks}, {"regen_interval", c.regen_interval}, {"ticks_per_second", c.ticks_per_second}};
    for (const P& p : ps)
        if (I(k.find(p.name), -1) != p.ours) return p.name;
    return "";
}

std::string check_ladder_consts(const Consts& c, const Value& k) {
    for (int i = 1; i <= 3; ++i) {
        const std::string n = std::to_string(i);
        if (I(k.find("ladder_amb_" + n), -1) != c.ladder_amb[i]) return "ladder_amb_" + n;
        if (I(k.find("ladder_scap_" + n), -1) != c.ladder_scap[i]) return "ladder_scap_" + n;
        if (I(k.find("ladder_envp_" + n), -1) != c.ladder_envp[i]) return "ladder_envp_" + n;
    }
    return "";
}

bool StepOut::operator==(const StepOut& o) const {
    if (ladder && o.ladder && !(searches == o.searches && env_n == o.env_n && env_last == o.env_last)) return false;
    return steps == o.steps && ztick == o.ztick && zone_step == o.zone_step && decision_steps == o.decision_steps && last == o.last &&
           seconds == o.seconds && sta_n == o.sta_n && regen_n == o.regen_n && second_tick == o.second_tick;
}

StepOut step(const Consts& k, const StepIn& in) {
    StepOut o;
    o.steps = (in.steps >= 0 ? in.steps : in.tick - 1) + 1;
    o.ztick = o.steps;
    o.zone_step = in.tier == 1 ? k.far_every : 1;
    o.decision_steps = in.has_player ? k.decision_ticks : std::max<int64_t>(1, k.decision_ticks * 2 * in.amb / o.zone_step);
    const int64_t last = in.last >= 0 ? in.last : in.tick - 1;
    o.last = in.tick;
    o.seconds = div(in.tick, k.ticks_per_second) - div(last, k.ticks_per_second);
    o.second_tick = o.seconds > 0;
    o.sta_n = div(in.tick, k.regen_interval / 4) - div(last, k.regen_interval / 4);
    o.regen_n = div(in.tick, k.regen_interval) - div(last, k.regen_interval);
    // The ladder (World._step_zone): `scap` path searches; the ground swept every second, or, with `envp` > 1, once per boundary of envp seconds since the zone's own last sweep.
    o.ladder = in.ladder;
    o.searches = in.scap;
    o.env_last = in.env_last;
    if (o.second_tick) {
        if (in.envp <= 1) {
            o.env_n = 1;
            o.env_last = -1;
        } else {
            const int64_t el = in.env_last >= 0 ? in.env_last : last;
            if (div(in.tick, k.ticks_per_second * in.envp) > div(el, k.ticks_per_second * in.envp)) {
                o.env_last = in.tick;
                o.env_n = 1;
            }
        }
    }
    return o;
}

StepIn step_in_from_json(const Value& v) {
    StepIn in;
    in.tick = I(v.find("tick"), 0);
    in.steps = I(v.find("steps"), -1);
    in.last = I(v.find("last"), -1);
    in.tier = I(v.find("tier"), 0);
    in.has_player = B(v.find("player"));
    if (v.find("amb") != nullptr) {
        in.ladder = true;
        in.amb = I(v.find("amb"), 1);
        in.scap = I(v.find("scap"), 8);
        in.envp = I(v.find("envp"), 1);
        in.env_last = I(v.find("env_last"), -1);
    }
    return in;
}
StepOut step_out_from_json(const Value& v) {
    StepOut o;
    o.steps = I(v.find("steps"), 0);
    o.ztick = I(v.find("ztick"), 0);
    o.zone_step = I(v.find("zone_step"), 1);
    o.decision_steps = I(v.find("decision_steps"), 0);
    o.last = I(v.find("last"), 0);
    o.seconds = I(v.find("seconds"), 0);
    o.sta_n = I(v.find("sta_n"), 0);
    o.regen_n = I(v.find("regen_n"), 0);
    o.second_tick = B(v.find("second"));
    if (v.find("searches") != nullptr) {
        o.ladder = true;
        o.searches = I(v.find("searches"), 8);
        o.env_n = I(v.find("env_n"), 0);
        o.env_last = I(v.find("env_last"), -1);
    }
    return o;
}

bool Change::operator==(const Change& o) const {
    return zone == o.zone && tier == o.tier && as_of == o.as_of && far_since == o.far_since && enter == o.enter;
}
bool OrderOut::operator==(const OrderOut& o) const {
    return ran == o.ran && changes == o.changes && order == o.order && far_order == o.far_order && zone_step == o.zone_step && key == o.key;
}

OrderOut order(const Consts& k, const OrderIn& in) {
    OrderOut out;
    out.far_order = in.far_order;
    out.zone_step = in.zone_step;
    out.key = in.key_before;
    std::map<std::string, size_t> at;
    for (size_t i = 0; i < in.zones.size(); ++i) at[in.zones[i].name] = i;
    std::vector<int64_t> tier(in.zones.size());
    for (size_t i = 0; i < in.zones.size(); ++i) tier[i] = in.zones[i].tier < 0 ? 0 : in.zones[i].tier;

    if (in.players_empty && !in.has_current) {  // nobody and no zone in use: every zone, in its usual order
        out.order = in.zone_names;
        return out;
    }
    // World._work_tiers
    std::string key = join(in.homes) + "|" + std::to_string(in.zones.size()) + "|" + join(in.held) + "|" + (in.far ? "true" : "false") + "|" +
                      (in.outline ? "true" : "false");
    std::replace(key.begin(), key.end(), '|', '~');
    if (key != in.key_before) {
        out.ran = true;
        out.key = key;
        out.far_order = in.zone_names;
        std::map<std::string, int64_t> dist;
        std::deque<std::string> frontier;
        for (const std::string& hz : in.homes) {
            dist[hz] = 0;
            frontier.push_back(hz);
        }
        while (!frontier.empty()) {
            const std::string z = frontier.front();
            frontier.pop_front();
            if (dist[z] >= k.outline_exits) continue;
            auto it = at.find(z);
            if (it == at.end()) continue;
            for (const std::string& to : in.zones[it->second].exits)
                if (at.count(to) && !dist.count(to)) {
                    dist[to] = dist[z] + 1;
                    frontier.push_back(to);
                }
        }
        for (size_t i = 0; i < in.zones.size(); ++i) {
            const Zone& z = in.zones[i];
            auto d = dist.find(z.name);
            const int64_t dd = d == dist.end() ? (1 << 20) : d->second;
            int64_t t = 0;
            if (in.far && dd > k.near_exits) t = 1;
            const bool held = std::find(in.held.begin(), in.held.end(), z.name) != in.held.end();
            if (in.outline && dd >= k.outline_exits && !held) t = 2;
            Change c;
            c.zone = z.name;
            c.tier = t;
            const int64_t was = z.tier;
            if (t == 2 && !z.has_as_of) c.as_of = true;
            if (t == 2 && (was < 0 || was != 2)) c.far_since = true;
            if (was >= 0 && (was == 2) != (t == 2)) c.enter = t == 2 ? 1 : 2;
            tier[i] = t;
            out.changes.push_back(c);
        }
        auto cur = at.find(in.current);
        if (cur != at.end()) out.zone_step = tier[cur->second] == 1 ? k.far_every : 1;
    }
    // World._zone_order
    std::set<std::string> seen;
    for (const std::string& z : in.homes)
        if (!seen.count(z)) { seen.insert(z); out.order.push_back(z); }
    for (const std::string& z : in.homes) {
        auto it = at.find(z);
        if (it == at.end()) continue;
        for (const std::string& to : in.zones[it->second].exits)
            if (at.count(to) && !seen.count(to)) { seen.insert(to); out.order.push_back(to); }
    }
    for (size_t i = 0; i < out.far_order.size(); ++i) {
        const std::string& z = out.far_order[i];
        auto it = at.find(z);
        if (seen.count(z) || it == at.end()) continue;
        const int64_t t = tier[it->second];
        if (t == 2 || (t == 1 && (in.tick + int64_t(i)) % k.far_every != 0)) continue;
        out.order.push_back(z);
    }
    return out;
}

OrderIn order_in_from_json(const Value& v) {
    OrderIn in;
    in.tick = I(v.find("tick"), 0);
    in.zone_step = I(v.find("zone_step"), 1);
    in.far = B(v.find("far"));
    in.outline = B(v.find("outline"));
    in.players_empty = B(v.find("players_empty"));
    in.has_current = B(v.find("has_current"));
    in.current = S(v.find("current"));
    in.homes = strings(v.find("homes"));
    in.held = strings(v.find("held"));
    in.far_order = strings(v.find("far_order"));
    in.key_before = S(v.find("key"));
    if (const Value* zs = v.find("zones"))
        for (const Value& z : zs->a) {  // [name, tier, has_as_of, [exits]]
            Zone zone;
            zone.name = z.a.at(0).s;
            zone.tier = z.a.at(1).i;
            zone.has_as_of = z.a.at(2).b;
            for (const Value& e : z.a.at(3).a) zone.exits.push_back(e.s);
            in.zone_names.push_back(zone.name);
            in.zones.push_back(zone);
        }
    return in;
}

OrderOut order_out_from_json(const Value& v) {
    OrderOut out;
    out.ran = B(v.find("ran"));
    out.order = strings(v.find("order"));
    out.far_order = strings(v.find("far_order"));
    out.zone_step = I(v.find("zone_step"), 1);
    out.key = S(v.find("key"));
    if (const Value* cs = v.find("changes"))
        for (const Value& c : cs->a) {  // [zone, tier, as_of, far_since, enter]
            Change ch;
            ch.zone = c.a.at(0).s;
            ch.tier = c.a.at(1).i;
            ch.as_of = c.a.at(2).b;
            ch.far_since = c.a.at(3).b;
            ch.enter = int(c.a.at(4).i);
            out.changes.push_back(ch);
        }
    return out;
}

}  // namespace engine::zoneclock
