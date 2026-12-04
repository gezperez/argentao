#include "engine/decide.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <set>

#include "engine/content.h"

namespace engine::decide {

using json::Value;

namespace {

int64_t as_int(const Value* v, int64_t fallback) {
    if (v == nullptr) return fallback;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    return fallback;
}
double as_double(const Value& v) { return v.type == Value::Type::Int ? double(v.i) : v.d; }
std::string as_str(const Value* v) { return v != nullptr && v->type == Value::Type::String ? v->s : std::string(); }

// Inputs that only read: asked once a decision (Reasoner.PURE), and the ones whose first test gates an option off for a body in no team.
const std::set<std::string> PURE = {"foes_on_me", "hp_share", "fighting", "follower", "holding", "in_team"};
const std::set<std::string> TEAM_GATES = {"follower", "in_team"};

int curve_code(const std::string& n) {
    if (n == "switch") return SWITCH;
    if (n == "not") return NOT;
    if (n == "below") return BELOW;
    if (n == "above") return ABOVE;
    if (n == "rising") return RISING;
    if (n == "falling") return FALLING;
    return BELL;
}

void note_reaction(std::vector<std::string>& out, const std::string& what, uint64_t before, uint64_t after) {
    char buf[64];
    std::snprintf(buf, sizeof buf, "@%lld@%lld", (long long)before, (long long)after);
    out.push_back(what + buf);
}

// A world call or an input, answered from the recording; it comes back as a reaction.
Nested nested(Dice& dice, Context& ctx, std::vector<std::string>& reactions, const std::string& head, bool with_value) {
    Nested n = ctx.next < ctx.nested.size() ? ctx.nested[ctx.next] : Nested{};
    ++ctx.next;
    const uint64_t before = dice.state();
    std::string what = head;
    if (with_value) what += "," + std::to_string((long long)n.value);
    note_reaction(reactions, what, before, uint64_t(n.dice_after));
    dice.set_state(uint64_t(n.dice_after));
    return n;
}

double bits_to_double(int64_t b) {
    double d;
    std::memcpy(&d, &b, sizeof d);
    return d;
}

double clampf(double v, double lo, double hi) { return v < lo ? lo : (v > hi ? hi : v); }
double rising(double x, double lo, double hi) { return clampf((x - lo) / (hi - lo), 0.0, 1.0); }

double curve_value(int curve, double x, double a, double b) {
    switch (curve) {
        case BELOW: return x < a ? 1.0 : 0.0;
        case ABOVE: return x >= a ? 1.0 : 0.0;
        case RISING: return rising(x, a, b);
        case FALLING: return 1.0 - rising(x, a, b);
        default: return std::max(0.0, 1.0 - std::fabs(x - a) / b);
    }
}

}  // namespace

Table::Table(const std::string& root) {
    Value doc = content::load_table(root, "profiles");
    const Value* profiles = doc.find("profiles");
    const Value* packages = doc.find("packages");
    const Value* activities = doc.find("activities");
    for (const auto& pk : profiles->o) {
        struct Row { int64_t order; const Value* o; };
        std::vector<Row> rows;
        int64_t order = 0;
        for (const auto& pname : pk.second.a)
            for (const auto& o : packages->find(pname.s)->a) rows.push_back({order++, &o});
        std::stable_sort(rows.begin(), rows.end(), [](const Row& x, const Row& y) {
            const int64_t rx = as_int(x.o->find("rank"), 0), ry = as_int(y.o->find("rank"), 0);
            return rx > ry || (rx == ry && x.order < y.order);
        });
        std::map<std::string, int> slot_of;
        std::vector<Option> out;
        for (const auto& row : rows) {
            const Value& o = *row.o;
            Option op;
            op.name = as_str(o.find("name"));
            op.rank = as_int(o.find("rank"), 0);
            if (const Value* w = o.find("weight")) op.weight = as_double(*w);
            const std::string action = as_str(o.find("do"));
            if (!action.empty()) op.activity = as_str(activities->find(action));
            op.target = as_str(o.find("target"));
            const Value* cl = o.find("clear_target");
            op.clear = cl != nullptr && cl->type == Value::Type::Bool && cl->b;
            op.say = as_str(o.find("say"));
            op.say_change = as_str(o.find("say_on_change"));
            op.then = as_str(o.find("then"));
            for (const auto& c : o.find("why")->a) {
                Consideration k;
                k.input = c.a.at(0).s;
                k.curve = curve_code(c.a.at(1).s);
                if (c.a.size() > 2) {
                    if (c.a[2].type == Value::Type::String) { k.a_is_input = true; k.a_input = c.a[2].s; }
                    else k.a = as_double(c.a[2]);
                }
                if (c.a.size() > 3) {
                    if (c.a[3].type == Value::Type::String) { k.b_is_input = true; k.b_input = c.a[3].s; }
                    else k.b = as_double(c.a[3]);
                }
                if (PURE.count(k.input)) {
                    if (!slot_of.count(k.input)) { const int n = int(slot_of.size()); slot_of[k.input] = n; }
                    k.slot = slot_of[k.input];
                }
                op.why.push_back(k);
            }
            op.gated = !op.why.empty() && op.why[0].curve == SWITCH && TEAM_GATES.count(op.why[0].input) > 0;
            out.push_back(op);
        }
        options_[pk.first] = out;
        slots_[pk.first] = int(slot_of.size());
    }
}

const std::vector<Option>& Table::options(const std::string& profile) const { return options_.at(profile); }
int Table::slots(const std::string& profile) const { return slots_.at(profile); }

Body body_from_json(const Value& v) {
    Body b;
    b.id = as_int(v.find("id"), 0);
    b.group = as_int(v.find("group"), -1);
    b.decisions = as_int(v.find("decisions"), 0);
    b.target_id = as_int(v.find("target_id"), -1);
    b.why = as_str(v.find("why"));
    b.activity = as_str(v.find("activity"));
    if (const Value* t = v.find("threat"))
        for (const auto& p : t->a) b.threat.push_back({as_int(&p.a.at(0), 0), as_int(&p.a.at(1), 0)});
    return b;
}

void decide(const Table& table, Dice& dice, Context& ctx, const std::string& profile, Body& e, std::vector<std::string>& reactions) {
    const std::string me = std::to_string(e.id);
    e.decisions += 1;
    // Grudges fade: threat drops a tenth a decision.
    for (auto it = e.threat.begin(); it != e.threat.end();) {
        it->second = it->second * 9 / 10;
        if (it->second < 50) it = e.threat.erase(it);
        else ++it;
    }
    if (e.group >= 0) nested(dice, ctx, reactions, "check_leave:" + me, false);
    e.group = ctx.g1;  // the team it still belongs to: check_leave is the world's
    if (e.group >= 0) nested(dice, ctx, reactions, "member_notes:" + me, false);
    e.group = ctx.g2;
    const auto& options = table.options(profile);
    const std::string running = e.why;
    std::vector<double> cache(size_t(std::max(1, table.slots(profile))), std::nan(""));
    const bool teamless = ctx.g2 < 0;
    int best = -1;
    double best_score = 0.0;
    auto ask = [&](const std::string& input) {
        return bits_to_double(nested(dice, ctx, reactions, "ask:" + input, true).value);
    };
    for (size_t i = 0; i < options.size(); ++i) {
        const Option& o = options[i];
        if (best >= 0 && o.rank < options[size_t(best)].rank) break;
        if (teamless && o.gated) continue;
        double score = o.weight;
        for (const auto& c : o.why) {
            double x;
            if (c.slot >= 0) {
                x = cache[size_t(c.slot)];
                if (std::isnan(x)) {
                    x = ask(c.input);
                    cache[size_t(c.slot)] = x;
                }
            } else {
                x = ask(c.input);
            }
            if (c.curve == SWITCH) {
                if (x <= 0.0) { score = 0.0; break; }
            } else if (c.curve == NOT) {
                if (x > 0.0) { score = 0.0; break; }
            } else {
                const double a = c.a_is_input ? ask(c.a_input) : c.a;
                const double b = c.b_is_input ? ask(c.b_input) : c.b;
                score *= curve_value(c.curve, x, a, b);
                if (score == 0.0) break;
            }
        }
        if (score <= 0.0) continue;
        if (o.name == running) score *= INERTIA;
        if (best < 0 || score > best_score || (score == best_score && o.name == running)) {
            best = int(i);
            best_score = score;
        }
    }
    if (best < 0) return;
    const Option& o = options[size_t(best)];
    if (!o.say.empty()) nested(dice, ctx, reactions, "say:" + o.say, false);
    if (!o.say_change.empty() && e.activity != o.activity) nested(dice, ctx, reactions, "say:" + o.say_change, false);
    if (!o.activity.empty()) {
        if (!o.target.empty()) e.target_id = nested(dice, ctx, reactions, "target:" + o.target, true).value;
        else if (o.clear) e.target_id = -1;
        e.activity = o.activity;
    }
    if (!o.then.empty()) nested(dice, ctx, reactions, "then:" + o.then, false);
    e.why = o.name;
}

void note(std::map<int64_t, int64_t>& people, int64_t self_id, int64_t other_id, int64_t amount) {
    if (other_id == self_id || other_id < 0) return;
    if (!people.count(other_id) && int64_t(people.size()) >= MAX_PEOPLE) {
        int64_t drop = -1;
        bool have = false;
        for (const auto& kv : people) {
            if (!have || std::llabs(kv.second) < std::llabs(people[drop]) || (std::llabs(kv.second) == std::llabs(people[drop]) && kv.first < drop)) {
                drop = kv.first;
                have = true;
            }
        }
        people.erase(drop);
    }
    const int64_t cur = people.count(other_id) ? people[other_id] : 0;
    people[other_id] = std::max<int64_t>(-MEMORY_LIMIT, std::min<int64_t>(MEMORY_LIMIT, cur + amount));
}

int64_t level_cap(bool has_died, const std::string& died_zone, int64_t died_level, int64_t died_tick, const std::string& zone, int64_t tick) {
    if (!has_died || died_zone != zone || tick - died_tick >= DIED_TICKS) return int64_t(1) << 30;
    return died_level - 1;
}

}  // namespace engine::decide
