#include "engine/effects.h"

#include <algorithm>
#include <vector>

#include "engine/content.h"

namespace engine::effects {

using json::Value;

namespace {

int64_t as_int(const Value* v, int64_t fallback) {
    if (v == nullptr) return fallback;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    return fallback;
}

double as_double(const Value* v, double fallback) {
    if (v == nullptr) return fallback;
    if (v->type == Value::Type::Int) return double(v->i);
    if (v->type == Value::Type::Double) return v->d;
    return fallback;
}

std::map<std::string, int64_t> int_map(const Value* v) {
    std::map<std::string, int64_t> out;
    if (v != nullptr && v->type == Value::Type::Object)
        for (const auto& kv : v->o) out[kv.first] = as_int(&kv.second, 0);
    return out;
}

int64_t get(const std::map<std::string, int64_t>& m, const std::string& k, int64_t fallback) {
    auto it = m.find(k);
    return it == m.end() ? fallback : it->second;
}

}  // namespace

Table::Table(const std::string& root) {
    Value v = content::load_table(root, "effects");
    for (const auto& kv : v.o) {
        Info i;
        if (const Value* h = kv.second.find("harmful")) i.harmful = h->type == Value::Type::Bool && h->b;
        if (const Value* d = kv.second.find("dot")) i.dot = d->type == Value::Type::Bool && d->b;
        i.regen = as_int(kv.second.find("regen"), 0);
        infos_[kv.first] = i;
    }
}

const Info* Table::find(const std::string& name) const {
    auto it = infos_.find(name);
    return it == infos_.end() ? nullptr : &it->second;
}

bool FxBody::operator==(const FxBody& o) const {
    return id == o.id && hp == o.hp && max_hp == o.max_hp && hide_ready == o.hide_ready && last_turn == o.last_turn &&
           alive == o.alive && hidden == o.hidden && asleep == o.asleep && shrug == o.shrug && control == o.control &&
           effects == o.effects && power == o.power && source == o.source;
}

FxBody fxbody_from_json(const Value& v) {
    FxBody b;
    b.id = as_int(v.find("id"), 0);
    b.hp = as_int(v.find("hp"), 0);
    b.max_hp = as_int(v.find("max_hp"), 0);
    b.hide_ready = as_int(v.find("hide_ready"), 0);
    b.last_turn = as_int(v.find("last_turn"), -1);
    auto flag = [&](const char* k) {
        const Value* x = v.find(k);
        return x != nullptr && x->type == Value::Type::Bool && x->b;
    };
    b.alive = flag("alive");
    b.hidden = flag("hidden");
    b.asleep = flag("asleep");
    b.shrug = as_double(v.find("shrug"), 0.0);
    b.control = as_double(v.find("control"), 1.0);
    b.effects = int_map(v.find("effects"));
    b.power = int_map(v.find("power"));
    b.source = int_map(v.find("source"));
    return b;
}

int64_t due(int64_t tick, bool turns_open, const FxBody& e, int64_t n) {
    return tick + n - ((turns_open && e.last_turn < tick) ? 1 : 0);
}

bool apply_effect(const Table& table, Dice& dice, int64_t tick, bool turns_open, FxBody& e, const std::string& effect,
                  int64_t ticks, int64_t power, int64_t source, int64_t stacks) {
    const Info* info = table.find(effect);
    if (!e.alive || info == nullptr) return false;
    e.asleep = false;  // wake(e)
    if (effect == "paralysed" && e.effects.count("steadied")) return false;
    int64_t lasts = ticks;
    if (info->harmful) {
        if (e.shrug > 0.0) {
            double roll = dice.unit();
            if (roll < e.shrug) return false;
        }
        lasts = std::max<int64_t>(1, int64_t(double(ticks) * e.control));
    }
    if (info->dot) {
        int64_t current = e.effects.count(effect) ? get(e.power, effect, 0) : 0;
        e.power[effect] = stacks > 1 ? std::min(current + power, power * stacks) : std::max(current, power);
        if (source >= 0) e.source[effect] = source;
        e.effects[effect] = std::max(get(e.effects, effect, 0), due(tick, turns_open, e, lasts));
    } else {
        if (get(e.effects, effect, -1) >= due(tick, turns_open, e, lasts)) return false;
        e.effects[effect] = due(tick, turns_open, e, lasts);
        if (power > 0) e.power[effect] = std::max(get(e.power, effect, 0), power);
    }
    return true;
}

bool expire_effects(const Table& table, int64_t tick, bool turns_open, FxBody& e, int64_t seconds) {
    std::vector<std::string> keys;
    for (const auto& kv : e.effects) keys.push_back(kv.first);
    for (const auto& effect : keys) {
        if (!e.alive) return true;
        const Info* info = table.find(effect);
        if (info->regen > 0 && seconds > 0) e.hp = std::min(e.max_hp, e.hp + info->regen * seconds);
        if (info->dot && seconds > 0) return false;
        if (tick < e.effects[effect]) continue;
        e.effects.erase(effect);
        e.power.erase(effect);
        e.source.erase(effect);
        if (effect == "paralysed") e.effects["steadied"] = due(tick, turns_open, e, STEADIED_TICKS);
        if (effect == "veiled" && e.hidden) e.hidden = false;
        if (effect == "hidden" && e.hidden) {
            e.hidden = false;
            e.hide_ready = std::max(e.hide_ready, tick + HIDE_REST_TICKS);
        }
    }
    return true;
}

}  // namespace engine::effects
