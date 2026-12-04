#include "engine/targeting.h"

namespace engine::targeting {

using json::Value;

bool Creature::operator==(const Creature& o) const {
    return id == o.id && level == o.level && aggro_range == o.aggro_range && target_id == o.target_id && decisions == o.decisions &&
           faction == o.faction && boss == o.boss && threat == o.threat;
}

int64_t* Creature::find(int64_t key) {
    for (auto& kv : threat)
        if (kv.first == key) return &kv.second;
    return nullptr;
}

namespace {
int64_t as_int(const Value* v, int64_t fallback) {
    if (v == nullptr) return fallback;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    return fallback;
}
}  // namespace

Creature creature_from_json(const Value& v) {
    Creature c;
    c.id = as_int(v.find("id"), 0);
    c.level = as_int(v.find("level"), 1);
    c.aggro_range = as_int(v.find("aggro_range"), 0);
    c.target_id = as_int(v.find("target_id"), -1);
    c.decisions = as_int(v.find("decisions"), 0);
    if (const Value* f = v.find("faction")) c.faction = f->s;
    if (const Value* b = v.find("boss")) c.boss = b->type == Value::Type::Bool && b->b;
    if (const Value* t = v.find("threat"))
        for (const auto& p : t->a) c.threat.emplace_back(as_int(&p.a.at(0), 0), as_int(&p.a.at(1), 0));
    return c;
}

int64_t choose_target(Creature& e, const Context& ctx, std::vector<std::string>& reactions) {
    auto valid = [&](int64_t id) {
        auto it = ctx.valid.find(id);
        return it != ctx.valid.end() && it->second;
    };
    auto exists = [&](int64_t id) {
        auto it = ctx.exists.find(id);
        return it != ctx.exists.end() && it->second;
    };
    int64_t current = (e.target_id >= 0 && exists(e.target_id)) ? e.target_id : -1;
    if (current >= 0 && !valid(current)) current = -1;
    const bool deciding = (ctx.ztick + e.id) % ctx.steps == 0 || (current < 0 && !e.threat.empty());
    if (!deciding) return current;
    e.decisions += 1;
    std::vector<std::pair<int64_t, int64_t>> kept;
    for (const auto& kv : e.threat) {
        auto d = ctx.dist.find(kv.first);
        if (!exists(kv.first) || !valid(kv.first) || d == ctx.dist.end() || d->second > e.aggro_range + 6) continue;
        kept.emplace_back(kv.first, kv.second * THREAT_DECAY_PCT / 100);
    }
    e.threat = kept;
    for (const auto& n : ctx.near) {
        if (n.id == e.id || !valid(n.id)) continue;
        const bool ignores = e.faction.empty() && !e.boss && n.is_char && n.level >= e.level + AGGRO_LEVEL_GAP;
        if (ignores) continue;
        if (int64_t* t = e.find(n.id)) *t += THREAT_NEAR;
        else e.threat.emplace_back(n.id, THREAT_NEAR);
    }
    int64_t best = -1, best_threat = 0;
    for (const auto& kv : e.threat)
        if (kv.second > best_threat) {
            best = kv.first;
            best_threat = kv.second;
        }
    auto set_target = [&](int64_t id) {
        if (id == e.target_id) return;
        if (e.target_id >= 0 && exists(e.target_id)) reactions.push_back("token_release:" + std::to_string(e.target_id) + "," + std::to_string(e.id));
        e.target_id = id;
    };
    if (best < 0) {
        set_target(-1);
        return -1;
    }
    if (current >= 0 && best != current) {
        const int64_t margin = ctx.cur_dist <= 1 ? THREAT_SWITCH_MELEE_PCT : THREAT_SWITCH_RANGED_PCT;
        int64_t* cur = e.find(current);
        if (best_threat * 100 < (cur ? *cur : 0) * margin) best = current;
    }
    set_target(best);
    return best;
}

}  // namespace engine::targeting
