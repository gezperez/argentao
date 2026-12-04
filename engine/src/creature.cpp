#include "engine/creature.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>

namespace engine::creature {

using json::Value;

namespace {

int64_t as_int(const Value* v, int64_t fallback) {
    if (v == nullptr) return fallback;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    return fallback;
}
bool as_bool(const Value* v) { return v != nullptr && v->type == Value::Type::Bool && v->b; }
std::string as_str(const Value* v) { return v != nullptr && v->type == Value::Type::String ? v->s : std::string(); }

int64_t sign(int64_t v) { return v > 0 ? 1 : (v < 0 ? -1 : 0); }
int64_t distance(int64_t ax, int64_t ay, int64_t bx, int64_t by) { return std::max(std::llabs(ax - bx), std::llabs(ay - by)); }

void note(std::vector<std::string>& out, const std::string& what, uint64_t before, uint64_t after) {
    char buf[64];
    std::snprintf(buf, sizeof buf, "@%lld@%lld", (long long)before, (long long)after);
    out.push_back(what + buf);
}

Nested nested(Dice& dice, Context& ctx, std::vector<std::string>& reactions, const std::string& what_head, bool with_ok, const std::string& tail = "") {
    Nested n = ctx.next < ctx.nested.size() ? ctx.nested[ctx.next] : Nested{};
    ++ctx.next;
    const uint64_t before = dice.state();
    note(reactions, what_head + (with_ok ? std::string(n.ok ? ",1" : ",0") : std::string()) + tail, before, uint64_t(n.dice_after));
    dice.set_state(uint64_t(n.dice_after));
    return n;
}

// World._take_token.
bool take_token(Context& ctx, Body& e, Target& t, const std::string& kind) {
    if (e.boss || !t.is_char) return true;
    for (auto it = t.tokens.begin(); it != t.tokens.end();) {
        auto h = ctx.holders.find(it->first);
        if (h == ctx.holders.end() || !h->second || it->second.until < ctx.tick) it = t.tokens.erase(it);
        else ++it;
    }
    auto mine = t.tokens.find(e.id);
    if (mine != t.tokens.end()) {
        mine->second.until = ctx.tick + TOKEN_TICKS;
        return true;
    }
    const int64_t limit = kind == "melee" ? MELEE_TOKENS : RANGED_TOKENS;
    int64_t used = 0;
    for (const auto& kv : t.tokens)
        if (kv.second.kind == kind) ++used;
    if (used >= limit) return false;
    t.tokens[e.id] = {kind, ctx.tick + TOKEN_TICKS};
    return true;
}

std::string ids(int64_t a, int64_t b, int64_t c, int64_t d) {
    return std::to_string(a) + "," + std::to_string(b) + "," + std::to_string(c) + "," + std::to_string(d);
}

bool los(Context& ctx) {
    const bool r = ctx.next_los < ctx.los.size() ? bool(ctx.los[ctx.next_los]) : false;
    ++ctx.next_los;
    return r;
}

int64_t spec_int(const Value* sp, const char* k) { return sp != nullptr ? as_int(sp->find(k), 0) : 0; }

// AbilityHold: a strike from the sky or a gaze being gathered. Always spends the turn.
void hold(const spells::Table& spells, Dice& dice, Context& ctx, Body& e, Target& t, std::vector<std::string>& reactions) {
    const std::string me = std::to_string(e.id);
    if (e.ab.has_rain) {
        if (ctx.tick < e.ab.rain_at) return;
        e.ab.has_rain = false;  // World._rain_falls clears it, then hits
        e.ab.rain_ability.clear();
        e.ab.rain_at = e.ab.rain_x = e.ab.rain_y = 0;
        nested(dice, ctx, reactions, "rain_falls:" + me, false);
        return;
    }
    if (ctx.tick < e.ab.gaze_at) return;
    const Value* sp = spells.find(false, e.ab.gaze_ability);
    e.ab.has_gaze = false;
    e.ab.gaze_ability.clear();
    e.ab.gaze_at = 0;
    if (t.alive && distance(e.x, e.y, t.x, t.y) <= spec_int(sp, "range") && los(ctx))
        nested(dice, ctx, reactions, "apply:" + std::to_string(t.id) + "," + as_str(sp->find("effect")) + "," + std::to_string(spec_int(sp, "ticks")) + ",0," + me, false);
}

// Abilities.tick: each ready kind by its own rule; true when one spent the turn.
bool use_abilities(const spells::Table& spells, Dice& dice, Context& ctx, Body& e, Target& t, std::vector<std::string>& reactions) {
    const std::string me = std::to_string(e.id);
    for (const auto& ability : e.abilities) {
        const Value* sp = spells.find(false, ability);
        auto due = e.ab.ready.find(ability);
        if (ctx.tick < (due == e.ab.ready.end() ? 0 : due->second)) continue;
        const std::string kind = as_str(sp != nullptr ? sp->find("kind") : nullptr);
        const int64_t far = distance(e.x, e.y, t.x, t.y);
        const int64_t cooldown = spec_int(sp, "cooldown");
        if (kind == "fury") {
            if (e.hp * 2 < e.max_hp && !e.fury) {
                nested(dice, ctx, reactions, "apply:" + me + ",fury," + std::to_string(spec_int(sp, "ticks")), false);
                e.ab.ready[ability] = int64_t(1) << 40;
            }
        } else if (kind == "gaze") {
            if (far <= spec_int(sp, "range") && los(ctx)) {
                e.ab.has_gaze = true;
                e.ab.gaze_ability = ability;
                e.ab.gaze_at = ctx.tick + spec_int(sp, "warn");
                e.ab.ready[ability] = ctx.tick + cooldown;
                return true;
            }
        } else if (kind == "charge" || kind == "pounce") {
            if (nested(dice, ctx, reactions, kind + ":" + me, true).ok) {
                e.ab.ready[ability] = ctx.tick + cooldown;
                return true;
            }
        } else if (kind == "rain") {
            if (far <= spec_int(sp, "range") && los(ctx)) {
                e.ab.has_rain = true;
                e.ab.rain_ability = ability;
                e.ab.rain_at = ctx.tick + spec_int(sp, "warn");
                e.ab.rain_x = t.x;
                e.ab.rain_y = t.y;
                e.ab.ready[ability] = ctx.tick + cooldown;
                return true;
            }
        } else if (kind == "rally") {
            for (int64_t ally : ctx.rally)
                nested(dice, ctx, reactions, "apply:" + std::to_string(ally) + "," + as_str(sp->find("effect")) + "," + std::to_string(spec_int(sp, "ticks")), false);
            if (!ctx.rally.empty()) e.ab.ready[ability] = ctx.tick + cooldown;
        } else if (kind == "pull") {
            if (far > 1 && far <= spec_int(sp, "range") && los(ctx)) {
                nested(dice, ctx, reactions, "pull:" + ids(t.id, e.x, e.y, spec_int(sp, "pull")), false);
                nested(dice, ctx, reactions, "apply:" + std::to_string(t.id) + "," + as_str(sp->find("effect")) + "," + std::to_string(spec_int(sp, "ticks")) + ",0," + me, false);
                e.ab.ready[ability] = ctx.tick + cooldown;
                return true;
            }
        }
    }
    return false;
}

}  // namespace

bool Body::operator==(const Body& o) const {
    return id == o.id && x == o.x && y == o.y && home_x == o.home_x && home_y == o.home_y && aggro_range == o.aggro_range && move_at == o.move_at &&
           move_delay == o.move_delay && flank_until == o.flank_until && heading_x == o.heading_x && heading_y == o.heading_y &&
           hostile == o.hostile && boss == o.boss && guard_post == o.guard_post && faction == o.faction && casts == o.casts;
}

Body body_from_json(const Value& v) {
    Body b;
    b.id = as_int(v.find("id"), 0);
    b.x = as_int(&v.find("pos")->a.at(0), 0);
    b.y = as_int(&v.find("pos")->a.at(1), 0);
    b.home_x = as_int(&v.find("home")->a.at(0), 0);
    b.home_y = as_int(&v.find("home")->a.at(1), 0);
    b.heading_x = as_int(&v.find("heading")->a.at(0), 0);
    b.heading_y = as_int(&v.find("heading")->a.at(1), 0);
    b.aggro_range = as_int(v.find("aggro_range"), 0);
    b.move_at = as_int(v.find("move_at"), 0);
    b.move_delay = as_int(v.find("move_delay"), 0);
    b.flank_until = as_int(v.find("flank_until"), -1);
    b.cast_at = as_int(v.find("cast_at"), 0);
    b.last_turn = as_int(v.find("last_turn"), -1);
    b.hostile = as_bool(v.find("hostile"));
    b.boss = as_bool(v.find("boss"));
    b.guard_post = as_bool(v.find("guard_post"));
    b.faction = as_str(v.find("faction"));
    b.casts = as_str(v.find("casts"));
    b.hp = as_int(v.find("hp"), 0);
    b.max_hp = as_int(v.find("max_hp"), 0);
    b.fury = as_bool(v.find("fury"));
    if (const Value* a = v.find("abilities"))
        for (const auto& q : a->a) b.abilities.push_back(q.s);
    if (const Value* ab = v.find("ab")) b.ab = abilities_from_json(*ab);
    return b;
}

Abilities abilities_from_json(const Value& v) {
    Abilities a;
    if (const Value* r = v.find("ready"))
        for (const auto& kv : r->o) a.ready[kv.first] = as_int(&kv.second, 0);
    const Value* g = v.find("gaze");
    if (g != nullptr && g->type == Value::Type::Object) {
        a.has_gaze = true;
        a.gaze_ability = as_str(g->find("ability"));
        a.gaze_at = as_int(g->find("at"), 0);
    }
    const Value* r = v.find("rain");
    if (r != nullptr && r->type == Value::Type::Object) {
        a.has_rain = true;
        a.rain_ability = as_str(r->find("ability"));
        a.rain_at = as_int(r->find("at"), 0);
        a.rain_x = as_int(&r->find("centre")->a.at(0), 0);
        a.rain_y = as_int(&r->find("centre")->a.at(1), 0);
    }
    return a;
}

Target target_from_json(const Value& v) {
    Target t;
    t.x = as_int(&v.find("pos")->a.at(0), 0);
    t.y = as_int(&v.find("pos")->a.at(1), 0);
    t.is_char = as_bool(v.find("is_char"));
    t.alive = as_bool(v.find("alive"));
    t.id = as_int(v.find("id"), 0);
    if (const Value* tk = v.find("tokens"))
        for (const auto& kv : tk->o) t.tokens[std::strtoll(kv.first.c_str(), nullptr, 10)] = {kv.second.a.at(0).s, as_int(&kv.second.a.at(1), 0)};
    return t;
}

void turn(const spells::Table& spells, Dice& dice, Context& ctx, Body& e, Target& t, std::vector<std::string>& reactions) {
    const std::string me = std::to_string(e.id);
    if (ctx.has_target) {
        const int64_t dx = t.x - e.x, dy = t.y - e.y;
        if (ctx.steer_fn)  // the on-hit abilities act on a blow (the world's try_attack); the others are the turn's own and not built
            for (const std::string& ability : e.abilities) {
                const Value* sp = spells.find(false, ability);
                const Value* kind = sp != nullptr ? sp->find("kind") : nullptr;
                if (kind == nullptr || kind->s != "on_hit") {
                    ctx.unbuilt = "the ability " + ability;
                    return;
                }
            }
        if (!e.abilities.empty() && (e.ab.has_rain || e.ab.has_gaze)) {
            hold(spells, dice, ctx, e, t, reactions);
            return;
        }
        if (!e.abilities.empty() && use_abilities(spells, dice, ctx, e, t, reactions)) return;
        if (std::llabs(dx) + std::llabs(dy) == 1) {  // CreatureMelee
            e.flank_until = -1;
            e.heading_x = dx;
            e.heading_y = dy;
            if (ctx.steer_fn) {
                if (t.is_char || !ctx.attack_fn) ctx.unbuilt = "tokens (a blow at a character)";
                else ctx.attack_fn();  // World._take_token is true for a target that is not a character
                return;
            }
            if (take_token(ctx, e, t, "melee")) nested(dice, ctx, reactions, "attack:" + me, false);
            return;
        }
        if (ctx.steer_fn && !e.casts.empty() && ctx.tick >= e.cast_at) {
            ctx.unbuilt = "casts";
            return;
        }
        if (!e.casts.empty() && ctx.tick >= e.cast_at) {  // CreatureInputs.can_cast
            const json::Value* sp = spells.find(false, e.casts);
            const int64_t range = sp != nullptr ? as_int(sp->find("range"), 0) : 0;
            if (distance(e.x, e.y, t.x, t.y) <= range && take_token(ctx, e, t, "ranged")) {  // CreatureCast
                const Nested n = nested(dice, ctx, reactions, "cast:" + me + "," + e.casts + "," + std::to_string(t.x) + "," + std::to_string(t.y), true);
                if (n.ok) {
                    if (std::llabs(dx) >= std::llabs(dy)) {
                        e.heading_x = sign(dx);
                        e.heading_y = 0;
                    } else {
                        e.heading_x = 0;
                        e.heading_y = sign(dy);
                    }
                    e.move_at = std::max(e.move_at, ctx.tick + e.move_delay - ((ctx.turns_open && e.last_turn < ctx.tick) ? 1 : 0));
                    return;
                }
            }
        }
        // CreatureChase
        if (ctx.tick < e.move_at) return;
        if (std::llabs(dx) == 1 && std::llabs(dy) == 1) {
            if (e.flank_until < 0) e.flank_until = ctx.tick + e.move_delay;
            if (ctx.tick < e.flank_until) return;
        }
        e.flank_until = -1;
        if (ctx.steer_fn) {
            ctx.steer_fn(t.x, t.y, e.aggro_range + 4, false);
            return;
        }
        nested(dice, ctx, reactions, "steer:" + ids(e.id, t.x, t.y, e.aggro_range + 4) + ",0", false);
        return;
    }
    if (e.guard_post && ctx.tick >= e.move_at && distance(e.x, e.y, e.home_x, e.home_y) > 2) {  // HoldPost
        if (ctx.steer_fn) {
            ctx.steer_fn(e.home_x, e.home_y, 20, true);
            return;
        }
        nested(dice, ctx, reactions, "steer:" + ids(e.id, e.home_x, e.home_y, 20) + ",1", false);
        return;
    }
    // CreatureWander
    if ((e.hostile || !e.faction.empty()) && ctx.tick >= e.move_at) {
        const double roll = dice.unit();
        const double p = ctx.zone_step <= 1 ? WANDER_CHANCE : 1.0 - std::pow(1.0 - WANDER_CHANCE, double(ctx.zone_step));
        if (roll < p) {
            static const int64_t DIRS[4][2] = {{0, -1}, {0, 1}, {-1, 0}, {1, 0}};
            const int64_t k = dice.between(0, 3);
            if (distance(e.x + DIRS[k][0], e.y + DIRS[k][1], e.home_x, e.home_y) <= WANDER_RADIUS) {
                if (ctx.move_fn) {
                    ctx.move_fn(DIRS[k][0], DIRS[k][1]);
                    return;
                }
                nested(dice, ctx, reactions, "move:" + me + "," + std::to_string(DIRS[k][0]) + "," + std::to_string(DIRS[k][1]), true);
            }
        }
    }
}

}  // namespace engine::creature
