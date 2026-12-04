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
    return b;
}

Target target_from_json(const Value& v) {
    Target t;
    t.x = as_int(&v.find("pos")->a.at(0), 0);
    t.y = as_int(&v.find("pos")->a.at(1), 0);
    t.is_char = as_bool(v.find("is_char"));
    if (const Value* tk = v.find("tokens"))
        for (const auto& kv : tk->o) t.tokens[std::strtoll(kv.first.c_str(), nullptr, 10)] = {kv.second.a.at(0).s, as_int(&kv.second.a.at(1), 0)};
    return t;
}

void turn(const spells::Table& spells, Dice& dice, Context& ctx, Body& e, Target& t, std::vector<std::string>& reactions) {
    const std::string me = std::to_string(e.id);
    if (ctx.has_target) {
        const int64_t dx = t.x - e.x, dy = t.y - e.y;
        if (std::llabs(dx) + std::llabs(dy) == 1) {  // CreatureMelee
            e.flank_until = -1;
            e.heading_x = dx;
            e.heading_y = dy;
            if (take_token(ctx, e, t, "melee")) nested(dice, ctx, reactions, "attack:" + me, false);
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
        nested(dice, ctx, reactions, "steer:" + ids(e.id, t.x, t.y, e.aggro_range + 4) + ",0", false);
        return;
    }
    if (e.guard_post && ctx.tick >= e.move_at && distance(e.x, e.y, e.home_x, e.home_y) > 2) {  // HoldPost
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
            if (distance(e.x + DIRS[k][0], e.y + DIRS[k][1], e.home_x, e.home_y) <= WANDER_RADIUS)
                nested(dice, ctx, reactions, "move:" + me + "," + std::to_string(DIRS[k][0]) + "," + std::to_string(DIRS[k][1]), true);
        }
    }
}

}  // namespace engine::creature
