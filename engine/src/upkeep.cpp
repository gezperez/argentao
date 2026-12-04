#include "engine/upkeep.h"

#include <algorithm>
#include <cmath>
#include <cstring>

namespace engine::upkeep {

using json::Value;

namespace {

int64_t I(const Value* v, int64_t d) {
    if (v == nullptr) return d;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    return d;
}
bool B(const Value* v) { return v != nullptr && v->type == Value::Type::Bool && v->b; }
double bits(int64_t b) {
    double d;
    std::memcpy(&d, &b, sizeof d);
    return d;
}
// GDScript's floor division on non-negative operands is C++'s; ticks never go below zero.
int64_t div(int64_t a, int64_t b) { return a / b; }
// GDScript round(): halves away from zero.
int64_t rounded(double x) { return int64_t(std::round(x)); }

int64_t survival_gain(const Consts& k, const Body& e, int64_t most) {
    const int64_t skill = std::min(e.survival, k.skill_cap);
    return rounded(double(most) * (k.survival_base + double(skill) * k.survival_per_skill));
}

int64_t meditation_gain(const Consts& k, const Body& e) {
    const int64_t skill = std::min(e.meditation, k.skill_cap);
    return std::max<int64_t>(1, rounded(double(e.max_mana) * (k.meditate_base + double(skill) * k.meditate_per_skill)));
}

// Combat.skill_cap for a character.
int64_t skill_cap(const Consts& k, const Body& e, const std::string& skill) {
    auto it = e.skill_base.find(skill);
    const int64_t base = std::clamp<int64_t>(it == e.skill_base.end() ? 0 : it->second, 0, k.skill_cap);
    const double reach = double(std::min(e.level, k.max_level)) / double(k.max_level);
    return base + int64_t(std::floor(double(k.skill_cap - base) * reach));
}

// Combat.try_raise for a skill kept in `survival` or `meditation`.
void try_raise_impl(const Consts& k, Body& e, const std::string& skill, int64_t& value, bool success, bool effort) {
    if (!e.is_char) return;
    if (value >= std::min(k.skill_cap, skill_cap(k, e, skill))) return;
    auto it = e.practice.find(skill);
    const int64_t earned = (it == e.practice.end() ? 0 : it->second) + (effort ? k.practice_effort : success ? k.practice_success : k.practice_failure);
    const int64_t cost = rounded(double(k.practice_first) * std::pow(k.practice_growth, double(value)));
    if (earned < cost) {
        e.practice[skill] = earned;
        return;
    }
    e.practice[skill] = earned - cost;
    value += 1;
}

}  // namespace

void try_raise(const Consts& k, Body& e, const std::string& skill, int64_t& value, bool success, bool effort) { try_raise_impl(k, e, skill, value, success, effort); }

std::string check_consts(const Consts& c, const Value& k) {
    const std::pair<const char*, int64_t> ints[] = {{"regen_interval", c.regen_interval}, {"ticks_per_second", c.ticks_per_second},
        {"calm_ticks", c.calm_ticks}, {"skill_cap", c.skill_cap}, {"max_level", c.max_level}, {"practice_success", c.practice_success},
        {"practice_failure", c.practice_failure}, {"practice_first", c.practice_first}, {"practice_effort", c.practice_effort}, {"sta_regen_pct", c.sta_regen_pct}};
    for (const auto& p : ints)
        if (I(k.find(p.first), -999999) != p.second) return p.first;
    const std::pair<const char*, double> floats[] = {{"practice_growth", c.practice_growth}, {"survival_base", c.survival_base},
        {"survival_per_skill", c.survival_per_skill}, {"meditate_base", c.meditate_base}, {"meditate_per_skill", c.meditate_per_skill}};
    for (const auto& p : floats)
        if (bits(I(k.find(p.first), 0)) != p.second) return p.first;
    return "";
}

bool Body::operator==(const Body& o) const {
    return id == o.id && hp == o.hp && max_hp == o.max_hp && mana == o.mana && max_mana == o.max_mana && sta == o.sta && max_sta == o.max_sta &&
           regen == o.regen && level == o.level && last_fight == o.last_fight && meditating == o.meditating && is_char == o.is_char &&
           well_fed == o.well_fed && sta_carry == o.sta_carry && survival == o.survival && meditation == o.meditation && practice == o.practice && skill_base == o.skill_base;
}

Body body_from_json(const Value& v) {
    Body b;
    b.id = I(v.find("id"), 0);
    b.hp = I(v.find("hp"), 0);
    b.max_hp = I(v.find("max_hp"), 0);
    b.mana = I(v.find("mana"), 0);
    b.max_mana = I(v.find("max_mana"), 0);
    b.sta = I(v.find("sta"), 0);
    b.max_sta = I(v.find("max_sta"), 0);
    b.regen = I(v.find("regen"), 0);
    b.level = I(v.find("level"), 1);
    b.last_fight = I(v.find("last_fight"), 0);
    b.meditating = B(v.find("meditating"));
    b.is_char = B(v.find("char"));
    b.well_fed = B(v.find("well_fed"));
    b.sta_carry = I(v.find("sta_carry"), 0);
    if (const Value* s = v.find("skills")) {
        b.survival = I(s->find("survival"), 0);
        b.meditation = I(s->find("meditation"), 0);
    }
    if (const Value* p = v.find("practice"))
        for (const auto& kv : p->o) b.practice[kv.first] = I(&kv.second, 0);
    if (const Value* p = v.find("skill_base"))
        for (const auto& kv : p->o) b.skill_base[kv.first] = I(&kv.second, 0);
    return b;
}

void run(const Consts& k, int64_t tick, int64_t last, Body& e) {
    const int64_t sta_n = div(tick, k.regen_interval / 4) - div(last, k.regen_interval / 4);
    const int64_t regen_n = div(tick, k.regen_interval) - div(last, k.regen_interval);
    const int64_t seconds = div(tick, k.ticks_per_second) - div(last, k.ticks_per_second);
    for (int64_t i = 0; i < sta_n; ++i) {
        int64_t back = e.well_fed ? 4 : 2;
        if (e.is_char) {  // Survival speeds it (R8): the base amount times (100 + Survival) percent, the hundredths kept in the carry
            e.sta_carry += back * (100 + std::min(e.survival, k.skill_cap) * k.sta_regen_pct);
            back = e.sta_carry / 100;
            e.sta_carry -= back * 100;
        }
        e.sta = std::min(e.max_sta, e.sta + back);
    }
    for (int64_t i = 0; i < regen_n; ++i) {
        e.hp = std::min(e.max_hp, e.hp + 1);
        e.mana = std::min(e.max_mana, e.mana + 2);
        if (e.is_char && tick - e.last_fight >= k.calm_ticks && (e.hp < e.max_hp || e.sta < e.max_sta)) {
            e.hp = std::min(e.max_hp, e.hp + survival_gain(k, e, e.max_hp));
            e.sta = std::min(e.max_sta, e.sta + survival_gain(k, e, e.max_sta));
        }
    }
    if (e.meditating) {
        for (int64_t i = 0; i < seconds; ++i) {
            if (!e.meditating) break;
            e.mana = std::min(e.max_mana, e.mana + meditation_gain(k, e));
            try_raise_impl(k, e, "meditation", e.meditation, true, false);
            if (e.mana >= e.max_mana) e.meditating = false;
        }
    }
    if (e.regen > 0 && seconds > 0) e.hp = std::min(e.max_hp, e.hp + e.regen * seconds);
}

}  // namespace engine::upkeep
