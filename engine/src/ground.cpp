#include "engine/ground.h"

#include <algorithm>

namespace engine::ground {

using json::Value;

namespace {
int64_t as_int(const Value* v, int64_t fallback) {
    if (v == nullptr) return fallback;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    return fallback;
}
}  // namespace

Pile* find(Zone& z, int32_t x, int32_t y) {
    for (auto& p : z.ground)
        if (p.x == x && p.y == y) return &p;
    return nullptr;
}

void drop(Zone& z, int64_t tick, int32_t x, int32_t y, const std::string& item, int64_t count, int64_t gold) {
    if ((item.empty() || count <= 0) && gold <= 0) return;
    Pile* p = find(z, x, y);
    if (p == nullptr) {
        Pile n;
        n.x = x;
        n.y = y;
        z.ground.push_back(n);
        p = &z.ground.back();
    }
    if (!item.empty() && count > 0) {
        const int64_t* have = p->items.find(item);
        p->items.set(item, (have != nullptr ? *have : 0) + count);
    }
    p->gold += std::max<int64_t>(gold, 0);
    p->expires = p->bag ? -1 : tick + LOOT_TICKS;
}

void apply_kill(Zone& z, int64_t tick, int32_t x, int32_t y, const kill::Result& r) {
    for (const auto& d : r.deposits) drop(z, tick, x, y, d.item, d.count, d.gold);
    if (r.owner >= 0) {
        if (Pile* p = find(z, x, y)) {
            p->owner = r.owner;
            p->owned_until = r.owned_until;
        }
    }
}

bool owned_by_other(const Pile& p, int64_t tick, int64_t id) { return p.owner >= 0 && p.owner != id && tick < p.owned_until; }

size_t sweep(Zone& z, int64_t tick) {
    const size_t before = z.ground.size();
    z.ground.erase(std::remove_if(z.ground.begin(), z.ground.end(), [&](const Pile& p) { return p.expires >= 0 && p.expires <= tick; }),
                   z.ground.end());
    return before - z.ground.size();
}

Pile pile_from_json(const Value& v) {
    Pile p;
    p.x = int32_t(as_int(v.find("x"), 0));
    p.y = int32_t(as_int(v.find("y"), 0));
    p.gold = as_int(v.find("gold"), 0);
    p.expires = as_int(v.find("expires"), -1);
    p.owner = as_int(v.find("owner"), -1);
    p.owned_until = as_int(v.find("owned_until"), 0);
    if (const Value* b = v.find("bag")) p.bag = b->type == Value::Type::Bool && b->b;
    if (const Value* it = v.find("items"))
        for (const auto& kv : it->o) p.items.set(kv.first, as_int(&kv.second, 0));
    return p;
}

bool same_pile(const Pile& a, const Pile& b) {
    auto items = [](const Pile& p) {
        std::map<std::string, int64_t> m;
        for (size_t i = 0; i < p.items.size(); ++i) m[p.items.at(i).first] = p.items.at(i).second;
        return m;
    };
    return a.x == b.x && a.y == b.y && a.gold == b.gold && a.expires == b.expires && a.owner == b.owner &&
           a.owned_until == b.owned_until && a.bag == b.bag && items(a) == items(b);
}

void rest_dead(std::vector<int64_t>& dead, std::set<int64_t>& asleep, int64_t& dead_next, int64_t id, int64_t respawn_at) {
    if (std::find(dead.begin(), dead.end(), id) == dead.end()) dead.push_back(id);
    asleep.insert(id);
    dead_next = std::min(dead_next, respawn_at);
}

void respawn_due(std::vector<int64_t>& dead, std::set<int64_t>& asleep, int64_t& dead_next, const std::map<int64_t, DueBody>& bodies) {
    int64_t next = int64_t(1) << 60;
    std::vector<int64_t> kept;
    for (int64_t id : dead) {
        auto it = bodies.find(id);
        const DueBody b = it == bodies.end() ? DueBody() : it->second;
        if (!b.exists || b.alive_before) {
            asleep.erase(id);
            continue;
        }
        if (b.alive_after) {
            asleep.erase(id);
        } else {
            next = std::min(next, b.respawn_at_after);
            kept.push_back(id);
        }
    }
    dead = kept;
    dead_next = next;
}

}  // namespace engine::ground

namespace engine::respawn {

using json::Value;

namespace {
int64_t as_int(const Value* v, int64_t fallback) {
    if (v == nullptr) return fallback;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    return fallback;
}
bool as_flag(const Value* v) { return v != nullptr && v->type == Value::Type::Bool && v->b; }
std::map<std::string, int64_t> int_map(const Value* v) {
    std::map<std::string, int64_t> out;
    if (v != nullptr && v->type == Value::Type::Object)
        for (const auto& kv : v->o) out[kv.first] = as_int(&kv.second, 0);
    return out;
}
}  // namespace

bool Body::operator==(const Body& o) const {
    return id == o.id && hp == o.hp && max_hp == o.max_hp && mana == o.mana && max_mana == o.max_mana && sta == o.sta &&
           max_sta == o.max_sta && move_at == o.move_at && attack_at == o.attack_at && cast_at == o.cast_at &&
           first_blow_tick == o.first_blow_tick && respawn_at == o.respawn_at && x == o.x && y == o.y && px == o.px && py == o.py &&
           hx == o.hx && hy == o.hy && kind == o.kind && alive == o.alive && ghost == o.ghost && hurt_player == o.hurt_player &&
           effects == o.effects && ability_ready == o.ability_ready;
}

Body body_from_json(const Value& v) {
    Body b;
    b.id = as_int(v.find("id"), 0);
    b.hp = as_int(v.find("hp"), 0);
    b.max_hp = as_int(v.find("max_hp"), 0);
    b.mana = as_int(v.find("mana"), 0);
    b.max_mana = as_int(v.find("max_mana"), 0);
    b.sta = as_int(v.find("sta"), 0);
    b.max_sta = as_int(v.find("max_sta"), 0);
    b.move_at = as_int(v.find("move_at"), 0);
    b.attack_at = as_int(v.find("attack_at"), 0);
    b.cast_at = as_int(v.find("cast_at"), 0);
    b.first_blow_tick = as_int(v.find("first_blow_tick"), -1);
    b.respawn_at = as_int(v.find("respawn_at"), 0);
    b.x = int32_t(as_int(v.find("x"), 0));
    b.y = int32_t(as_int(v.find("y"), 0));
    b.px = int32_t(as_int(v.find("px"), 0));
    b.py = int32_t(as_int(v.find("py"), 0));
    b.hx = int32_t(as_int(v.find("hx"), 0));
    b.hy = int32_t(as_int(v.find("hy"), 0));
    if (const Value* k = v.find("kind")) b.kind = k->s;
    b.alive = as_flag(v.find("alive"));
    b.ghost = as_flag(v.find("ghost"));
    b.hurt_player = as_flag(v.find("hurt_player"));
    b.effects = int_map(v.find("effects"));
    b.ability_ready = int_map(v.find("ability_ready"));
    return b;
}

std::pair<int32_t, int32_t> free_near(const Context& c) {
    for (int r = 0; r <= 5; ++r)
        for (int y = c.origin_y - r; y <= c.origin_y + r; ++y)
            for (int x = c.origin_x - r; x <= c.origin_x + r; ++x) {
                if (std::max(std::abs(x - c.origin_x), std::abs(y - c.origin_y)) != r) continue;
                const int at = (y - c.origin_y + 5) * 11 + (x - c.origin_x + 5);
                if (at >= 0 && at < int(c.window.size()) && c.window[size_t(at)] == '1') return {x, y};
            }
    return {-1, -1};
}

bool tick_respawn(Dice& dice, int64_t tick, Body& e, const Context& c, std::vector<std::string>& reactions) {
    if (tick < e.respawn_at) return false;
    if (c.mode & 2) reactions.push_back("switch_zone:" + std::to_string(e.id));
    std::pair<int32_t, int32_t> at{-1, -1};
    bool random = false;
    if (c.mode & 1) {
        // World._random_spot: no spawn tiles, no draw; else up to 12 draws, the first free and far from players wins.
        if (c.tiles > 0) {
            for (int64_t i = 0; i < RANDOM_SPAWN_TRIES; ++i) {
                dice.between(0, c.tiles - 1);
                if (size_t(i) >= c.spots.size()) break;  // the recording holds one entry per draw
                const Spot& s = c.spots[size_t(i)];
                if (s.occupied) continue;
                if (!s.near_player) {
                    at = {s.x, s.y};
                    break;
                }
            }
        }
        random = true;
        if (at.first >= 0) {
            e.hx = at.first;
            e.hy = at.second;
        }
    }
    if (!random) at = free_near(c);
    if (at.first < 0) {
        e.respawn_at = tick + TICKS_PER_SECOND;
        return true;
    }
    e.alive = true;
    e.ghost = false;
    e.effects.clear();
    e.ability_ready.clear();
    e.first_blow_tick = -1;
    e.hurt_player = false;
    e.hp = e.max_hp;
    e.mana = e.max_mana;
    e.sta = e.max_sta;
    e.x = e.px = at.first;
    e.y = e.py = at.second;
    e.move_at = e.attack_at = e.cast_at = 0;
    reactions.push_back("senses_touch:" + std::to_string(e.id));
    if (e.kind == "adventurer") reactions.push_back("restock:" + std::to_string(e.id));
    return true;
}

}  // namespace engine::respawn
