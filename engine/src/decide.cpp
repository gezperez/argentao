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
    if (ctx.world) {
        n.value = ctx.world(head);
        n.dice_after = int64_t(dice.state());
    }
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


namespace {

constexpr int64_t ASK_EVERY_TICKS = 3 * 60 * 20, STILL_TICKS = 40, POTIONS_ALONE_TICKS = 2 * 60 * 20, TEAM_LEASH = 12;

int64_t cheb(int64_t ax, int64_t ay, int64_t bx, int64_t by) { return std::max(std::llabs(ax - bx), std::llabs(ay - by)); }

// The inputs that are plain rules over the body, the look and the team (sim/ai/inputs.gd). The ones that ask the world
// (target_valid, event_here, needs_town, invite_candidate, focus_valid) are not here: their answers are recorded.
bool eval(const Table& t, const std::string& name, Context& c, const Body& e, Dice& dice, double& out) {
    const Facts& f = e.facts;
    const Percept& p = c.p;
    const double share = double(f.hp) / double(std::max<int64_t>(1, f.max_hp));
    const Team* g = p.has_team ? &p.team : nullptr;
    auto gap = [&]() -> int64_t {
        if (g == nullptr || !g->leader_found || !g->leader_here) return 0;
        return cheb(f.x, f.y, g->leader_x, g->leader_y);
    };
    if (name == "foes_on_me") out = double(p.foes.size());
    else if (name == "hp_share") out = share;
    else if (name == "red_potions") out = double(f.red);
    else if (name == "flee_at") out = t.constant("flee_at") * (1.2 - f.bold);
    else if (name == "in_team") out = e.group >= 0 ? 1.0 : 0.0;
    else if (name == "follower") out = g != nullptr && g->leader != e.id ? 1.0 : 0.0;
    else if (name == "holding") out = g != nullptr && g->hold ? 1.0 : 0.0;
    else if (name == "guarding") out = g != nullptr && g->guard_here && g->leader != e.id ? 1.0 : 0.0;
    else if (name == "leader_elsewhere") out = g != nullptr && g->leader_found && !g->leader_here ? 1.0 : 0.0;
    else if (name == "beyond_leash") out = double(gap() - TEAM_LEASH);
    else if (name == "off_leader") out = gap() >= 3 ? 1.0 : 0.0;
    else if (name == "is_front") out = g != nullptr && g->role == "front" ? 1.0 : 0.0;  // Group.role needs no team, but is only asked of one
    else if (name == "team_rest_due") {
        if (g == nullptr) out = 0.0;
        else if (g->intent == "rest") out = 1.0;
        else if (!g->leader_found || g->leader == e.id) out = 0.0;
        else out = double(f.hp) < double(f.max_hp) * t.constant("rest_below") && c.tick - g->moved >= STILL_TICKS ? 1.0 : 0.0;
    } else if (name == "town_allowed") {
        if (g == nullptr) out = 1.0;
        else if (g->leader_found && g->leader == e.id) out = g->intent == "resupply" ? 1.0 : 0.0;
        else if (g->leader_found && g->leader_here && g->leader_safe) out = 1.0;
        else if (f.has_short_since && c.tick - f.short_since >= POTIONS_ALONE_TICKS) out = 1.0;
        else out = 0.0;
    } else if (name == "sociable") out = f.sociable;
    else if (name == "may_invite") {
        if ((e.why != "roam" && e.why != "hunt") || !p.foes.empty()) out = 0.0;
        else out = c.tick - f.asked_at >= ASK_EVERY_TICKS ? 1.0 : 0.0;
    } else if (name == "ally_foe") out = p.ally_foe >= 0 ? 1.0 : 0.0;
    else if (name == "party_or_loyal") out = e.group >= 0 || dice.unit() < 0.4 + f.loyal * 0.6 ? 1.0 : 0.0;
    else if (name == "fighting") out = e.activity == "fight" ? 1.0 : 0.0;
    else if (name == "caster") out = f.max_mana > 0 ? 1.0 : 0.0;
    else if (name == "mana_short") out = f.mana < f.max_mana / 3 ? 1.0 : 0.0;
    else if (name == "meditating") out = f.meditating ? 1.0 : 0.0;
    else if (name == "resting") out = e.activity == "rest" ? 1.0 : 0.0;
    else if (name == "brave") {
        c.brave = -1;
        if (share >= t.constant("rest_below")) {
            const double need = 1.3 - 0.6 * f.bold;
            const double mine = double(f.level) * share * double(1 + p.allies);
            for (const auto& en : p.enemies) {
                const double theirs = double(en.level) * (double(en.hp) / double(std::max<int64_t>(1, en.max_hp))) * double(std::max<int64_t>(1, p.hostiles));
                double bar = need;
                if (!en.enemies) {
                    if (f.greedy <= 0.5 && f.side != "host") continue;
                    bar += 0.4;
                }
                if (mine / std::max(1.0, theirs) >= bar) {
                    c.brave = en.id;
                    break;
                }
            }
        }
        out = c.brave >= 0 ? 1.0 : 0.0;
    } else if (name == "beyond_roam") out = double(cheb(f.x, f.y, f.home_x, f.home_y) - int64_t(t.constant("roam_radius")));
    else if (name == "pile") out = p.pile_x >= 0 ? 1.0 : 0.0;
    else if (name == "prey") out = p.prey >= 0 ? 1.0 : 0.0;
    else if (name == "errand_under_way") {
        if (e.activity == "town" && !f.errand.empty()) out = 1.0;
        else out = e.activity == "return" && cheb(f.x, f.y, f.home_x, f.home_y) > int64_t(t.constant("roam_radius")) / 2 ? 1.0 : 0.0;
    } else if (name == "gold_to_bank") out = f.gold > (f.rich ? 9000 : 800) && p.banker ? 1.0 : 0.0;
    else return false;
    return true;
}

// The targets an option names, where the look or the courage rule holds them.
bool who(const Context& c, const std::string& name, int64_t& out) {
    if (name == "who_first_foe") out = c.p.foes.empty() ? -1 : c.p.foes[0];
    else if (name == "who_ally_foe") out = c.p.ally_foe;
    else if (name == "who_prey") out = c.p.prey;
    else if (name == "who_brave") out = c.brave;
    else return false;
    return true;
}

}  // namespace

Table::Table(const std::string& root) {
    Value doc = content::load_table(root, "profiles");
    const Value* profiles = doc.find("profiles");
    const Value* packages = doc.find("packages");
    const Value* activities = doc.find("activities");
    for (const auto& kv : doc.find("constants")->o) constants_[kv.first] = as_double(kv.second);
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
    Facts& f = b.facts;
    f.hp = as_int(v.find("hp"), 0);
    f.max_hp = as_int(v.find("max_hp"), 0);
    f.mana = as_int(v.find("mana"), 0);
    f.max_mana = as_int(v.find("max_mana"), 0);
    f.red = as_int(v.find("red"), 0);
    f.level = as_int(v.find("level"), 0);
    f.gold = as_int(v.find("gold"), 0);
    f.bold = bits_to_double(as_int(v.find("bold"), 0));
    f.loyal = bits_to_double(as_int(v.find("loyal"), 0));
    f.greedy = bits_to_double(as_int(v.find("greedy"), 0));
    f.sociable = bits_to_double(as_int(v.find("sociable"), 0));
    f.side = as_str(v.find("side"));
    f.errand = as_str(v.find("errand"));
    if (const Value* x = v.find("pos")) { f.x = as_int(&x->a.at(0), 0); f.y = as_int(&x->a.at(1), 0); }
    if (const Value* x = v.find("home")) { f.home_x = as_int(&x->a.at(0), 0); f.home_y = as_int(&x->a.at(1), 0); }
    const Value* rich = v.find("rich");
    f.rich = rich != nullptr && rich->type == Value::Type::Bool && rich->b;
    const Value* med = v.find("meditating");
    f.meditating = med != nullptr && med->type == Value::Type::Bool && med->b;
    if (const Value* a = v.find("asked_at")) if (a->type == Value::Type::Int) f.asked_at = a->i;
    if (const Value* a = v.find("short_since")) if (a->type == Value::Type::Int) { f.short_since = a->i; f.has_short_since = true; }
    b.id = as_int(v.find("id"), 0);
    b.group = as_int(v.find("group"), -1);
    b.decisions = as_int(v.find("decisions"), 0);
    b.target_id = as_int(v.find("target_id"), -1);
    b.why = as_str(v.find("why"));
    b.activity = as_str(v.find("activity"));
    if (const Value* t = v.find("threat"))
        for (const auto& p : t->a) b.threat.push_back({as_int(&p.a.at(0), 0), as_int(&p.a.at(1), 0)});
    if (const Value* t = v.find("task"))
        if (t->type == Value::Type::Array) {
            b.has_task = true;
            b.task_name = t->a.at(0).s;
            b.task_at = as_int(&t->a.at(1), 0);
        }
    b.booked = as_int(v.find("booked"), -1);
    b.wait_until = as_int(v.find("wait_until"), 0);
    if (const Value* x = v.find("loot_at")) { b.loot_x = as_int(&x->a.at(0), -1); b.loot_y = as_int(&x->a.at(1), -1); }
    const Value* tr = v.find("team_resting");
    b.team_resting = tr != nullptr && tr->type == Value::Type::Bool && tr->b;
    b.invitee = as_int(v.find("invitee"), -1);
    if (const Value* a = v.find("asked"))
        for (const auto& p : a->a) b.asked.push_back({as_int(&p.a.at(0), 0), as_int(&p.a.at(1), 0)});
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
        const uint64_t dice_before = dice.state();
        double computed = 0.0;
        const bool ported = eval(table, input, ctx, e, dice, computed);
        const uint64_t dice_mid = dice.state();
        if (ported && ctx.world) {  // driven by the world's rows: a ported input is the world's answer, nothing to check it against
            int64_t bits;
            std::memcpy(&bits, &computed, sizeof bits);
            ++ctx.next;
            note_reaction(reactions, "ask:" + input + "," + std::to_string((long long)bits), dice_before, dice_mid);
            return computed;
        }
        if (ported) dice.set_state(dice_before);  // the draw is checked against the recording's, below
        const Nested n = nested(dice, ctx, reactions, "ask:" + input, true);
        if (ported && (std::memcmp(&computed, &n.value, sizeof computed) != 0 || int64_t(dice_mid) != n.dice_after))
            ctx.errors.push_back("input " + input + " answered " + std::to_string(computed) + " against " + std::to_string(bits_to_double(n.value)));
        return bits_to_double(n.value);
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
        if (!o.target.empty()) {
            int64_t mine = 0;
            if (ctx.world && who(ctx, o.target, mine)) {  // driven by the world's rows: the target the look and the courage rule hold
                ++ctx.next;
                note_reaction(reactions, "target:" + o.target + "," + std::to_string((long long)mine), dice.state(), dice.state());
                e.target_id = mine;
            } else {
                const Nested n = nested(dice, ctx, reactions, "target:" + o.target, true);
                if (who(ctx, o.target, mine) && mine != n.value) ctx.errors.push_back("target " + o.target + " is " + std::to_string(mine) + " against " + std::to_string(n.value));
                e.target_id = n.value;
            }
        }
        else if (o.clear) e.target_id = -1;
        e.activity = o.activity;
    }
    if (!o.then.empty()) {
        if (o.then == "greet") {
            // Effects.greet: the players within three tiles come as an answer; the rolls are drawn here.
            const Nested n = nested(dice, ctx, reactions, "ask:greet_players", true);
            for (int64_t k = 0; k < n.value; ++k) {
                if (dice.unit() < 0.25) {
                    nested(dice, ctx, reactions, "say:greet", false);
                    break;
                }
            }
        }
        nested(dice, ctx, reactions, "then:" + o.then, false);
        if (o.then == "note_team_rest") {
            e.team_resting = true;
        } else if (o.then == "note_invitee") {
            e.invitee = ctx.invitee;
            e.facts.asked_at = ctx.tick;
            bool found = false;
            for (auto& kv : e.asked)
                if (kv.first == ctx.invitee) { kv.second = ctx.tick; found = true; }
            if (!found) e.asked.push_back({ctx.invitee, ctx.tick});
            while (e.asked.size() > 8) {
                size_t oldest = 0;
                for (size_t k = 1; k < e.asked.size(); ++k)
                    if (e.asked[k].second < e.asked[oldest].second) oldest = k;
                e.asked.erase(e.asked.begin() + long(oldest));
            }
        } else if (o.then == "book_merchant") {
            e.facts.errand = "merchant";
            e.booked = ctx.tick;
            e.has_task = true;
            e.task_name = "town_trip";
            e.task_at = 0;
            e.wait_until = 0;
        } else if (o.then == "set_loot_at") {
            e.loot_x = ctx.p.pile_x;
            e.loot_y = ctx.p.pile_y;
        }
    }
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

Context context_from(int64_t tick, const Value& dctx, const std::string& reactions) {
    Context c;
    c.tick = tick;
    if (const Value* g = dctx.find("g1")) c.g1 = g->i;
    if (const Value* g = dctx.find("g2")) c.g2 = g->i;
    if (const Value* g = dctx.find("invitee")) c.invitee = g->i;
    if (const Value* pj = dctx.find("percept")) {
        auto num = [](const Value* v) { return v != nullptr ? v->i : int64_t(0); };
        auto flag = [](const Value* v) { return v != nullptr && v->type == Value::Type::Bool && v->b; };
        for (const auto& q : pj->find("foes")->a) c.p.foes.push_back(q.i);
        c.p.ally_foe = num(pj->find("ally_foe"));
        c.p.prey = num(pj->find("prey"));
        c.p.pile_x = num(pj->find("pile_x"));
        c.p.pile_y = num(pj->find("pile_y"));
        c.p.allies = num(pj->find("allies"));
        c.p.hostiles = num(pj->find("hostiles"));
        c.p.banker = flag(pj->find("banker"));
        for (const auto& q : pj->find("enemies")->a) c.p.enemies.push_back({q.a[0].i, q.a[1].i, q.a[2].i, q.a[3].i, q.a[4].i != 0});
        const Value* tm = pj->find("team");
        if (tm != nullptr && tm->type == Value::Type::Object) {
            c.p.has_team = true;
            c.p.team.leader = num(tm->find("leader"));
            c.p.team.moved = num(tm->find("moved"));
            c.p.team.leader_found = flag(tm->find("leader_found"));
            c.p.team.leader_here = flag(tm->find("leader_here"));
            c.p.team.hold = flag(tm->find("hold"));
            c.p.team.guard_here = flag(tm->find("guard_here"));
            c.p.team.leader_safe = flag(tm->find("leader_safe"));
            c.p.team.intent = tm->find("intent")->s;
            c.p.team.role = tm->find("role")->s;
            const Value* lp = tm->find("leader_pos");
            c.p.team.leader_x = lp->a[0].i;
            c.p.team.leader_y = lp->a[1].i;
        }
    }
    size_t at = 0;
    while (at <= reactions.size()) {
        size_t semi = reactions.find(';', at);
        if (semi == std::string::npos) semi = reactions.size();
        const std::string re = reactions.substr(at, semi - at);
        at = semi + 1;
        if (re.empty()) continue;
        const size_t colon = re.find(':');
        const std::string kind = re.substr(0, colon);
        const std::string rest = re.substr(colon + 1);
        const size_t a1 = rest.find('@');
        const size_t a2 = rest.find('@', a1 + 1);
        Nested nn;
        nn.dice_after = std::strtoll(rest.substr(a2 + 1).c_str(), nullptr, 10);
        if (kind == "ask" || kind == "target") {
            const std::string head = rest.substr(0, a1);
            nn.value = std::strtoll(head.substr(head.rfind(',') + 1).c_str(), nullptr, 10);
        }
        c.nested.push_back(nn);
    }
    return c;
}

}  // namespace engine::decide
