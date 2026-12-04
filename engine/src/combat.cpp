#include "engine/combat.h"

#include <algorithm>
#include <cmath>

#include "engine/content.h"

namespace engine::combat {

namespace {

using json::Value;

int64_t as_int(const Value* v, int64_t fallback) {
    if (v == nullptr) return fallback;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    return fallback;
}

double as_double(const Value& v) { return v.type == Value::Type::Int ? double(v.i) : v.d; }

// GDScript's clampf.
double clampf(double v, double lo, double hi) { return v < lo ? lo : (v > hi ? hi : v); }

int64_t get(const std::map<std::string, int64_t>& m, const char* key, int64_t fallback = 0) {
    auto it = m.find(key);
    return it == m.end() ? fallback : it->second;
}

struct Range {
    int64_t x, y;
};

std::map<std::string, int64_t> int_map(const Value* v) {
    std::map<std::string, int64_t> out;
    if (v != nullptr && v->type == Value::Type::Object)
        for (const auto& kv : v->o) out[kv.first] = as_int(&kv.second, 0);
    return out;
}

int64_t bonus(const Tables& t, const Body& e, const char* key) {
    int64_t total = 0;
    for (const auto& slot : e.equipment) {
        const Value* item = t.item(slot.second);
        if (item != nullptr) total += as_int(item->find(key), 0);
    }
    return total;
}

double level_edge(const Body& e) { return LEVEL_POWER * double(std::max<int64_t>(e.level - 1, 0)); }

double level_gap(const Body& a, const Body& d) {
    int64_t gap = a.level - d.level;
    return clampf(double(gap) * LEVEL_GAP_PER_LEVEL, -LEVEL_GAP_CAP, LEVEL_GAP_CAP);
}

double skill_power(const Tables& t, const Body& e, const char* skill_key, double mod) {
    (void)t;
    int64_t skill = get(e.skills, skill_key);
    int64_t tier = skill < 31 ? 0 : (skill < 61 ? 1 : (skill < 91 ? 2 : 3));
    return double(skill + tier * attr(e, "agility")) * mod;
}

double sight(const Body& attacker) { return attacker.has_effect("blinded") ? 0.5 : 1.0; }

double unarmed_mod(const Tables& t, const Body& e) {
    const Value* k = t.klass(e.cls);
    const Value* mods = k != nullptr ? k->find("mods") : nullptr;
    const Value* v = mods != nullptr ? mods->find("unarmed") : nullptr;
    return v != nullptr ? as_double(*v) : UNARMED_MOD_DEFAULT;
}

Range fist_range(const Tables& t, const Body& e) {
    const Value* k = e.is_char ? t.klass(e.cls) : nullptr;
    const Value* f = k != nullptr ? k->find("fist") : nullptr;
    if (f == nullptr) return {FIST_MIN, FIST_MAX};
    const Value& a = f->a[0];
    const Value& b = f->a[1];
    const Value& c = f->a[2];
    const Value& d = f->a[3];
    auto one = [&](const Value& base, const Value& per) -> int64_t {
        if (base.type == Value::Type::Int && per.type == Value::Type::Int) return base.i + per.i * e.level;
        return int64_t(as_double(base) + as_double(per) * double(e.level));
    };
    return {one(a, c), one(b, d)};
}

Range weapon_range(const Tables& t, const Body& e) {
    if (is_unarmed(t, e)) {
        Range fists = fist_range(t, e);
        const std::string* w = e.worn_in("weapon");
        if (w != nullptr) {
            const Value* worn = t.item(*w);
            fists.x += as_int(worn->find("min_hit"), 0);
            fists.y += as_int(worn->find("max_hit"), 0);
        }
        return fists;
    }
    const std::string* w = e.worn_in("weapon");
    if (w == nullptr) return {FIST_MIN, FIST_MAX};
    const Value* item = t.item(*w);
    return {as_int(item->find("min_hit"), FIST_MIN), as_int(item->find("max_hit"), FIST_MAX)};
}

int64_t melee_damage(const Tables& t, const Body& e, int64_t weapon_roll, int64_t weapon_max, int64_t own_roll) {
    double might = (double(weapon_max) / 5.0) * double(std::max<int64_t>(0, attr(e, "strength") - 15));
    double mod = is_unarmed(t, e) ? unarmed_mod(t, e) : class_mod(t, e, "damage");
    if (e.has_effect("war_cry")) mod *= WAR_CRY_DAMAGE;
    return int64_t((double(3 * weapon_roll) + might + double(own_roll)) * mod);
}

int64_t mount_bonus(const Tables& t, const Body& e, const char* key) {
    if (!e.is_char || e.mounted.empty()) return 0;
    const Value* item = t.item(e.mounted);
    if (item == nullptr) return 0;
    int64_t riding = std::min(get(e.skills, "riding"), SKILL_CAP);
    double v = double(as_int(item->find(key), 0)) * (0.5 + double(riding) * 0.005);
    return int64_t(std::round(v));
}

Range slot_def(const Tables& t, const Body& e, const char* slot) {
    const std::string* w = e.worn_in(slot);
    if (w == nullptr) return {0, 0};
    const Value* item = t.item(*w);
    return {as_int(item->find("min_def"), 0), as_int(item->find("max_def"), 0)};
}

Range body_defense(const Tables& t, const Body& e) {
    if (!e.is_char) return {e.armor, e.armor};
    int64_t horse = mount_bonus(t, e, "def");
    Range a = slot_def(t, e, "armor");
    Range s = slot_def(t, e, "shield");
    return {a.x + s.x + horse, a.y + s.y + horse};
}

Range head_defense(const Tables& t, const Body& e) {
    if (!e.is_char) return {e.armor, e.armor};
    return slot_def(t, e, "helmet");
}

int64_t absorb(const Tables& t, Dice& dice, const Body& defender) {
    int64_t ward = defender.has_effect("warded") ? get(defender.effect_power, "warded") : 0;
    if (!defender.is_char) return defender.armor + ward;
    int64_t where = dice.between(1, 6);
    Range part = where == 1 ? head_defense(t, defender) : body_defense(t, defender);
    int64_t roll = dice.between(part.x, part.y);
    return roll + ward;
}

std::string bane(const Tables& t, const Body& e) {
    const std::string* w = e.worn_in("weapon");
    if (w == nullptr) return "";
    const Value* b = t.item(*w)->find("bane");
    return b != nullptr && b->type == Value::Type::String ? b->s : "";
}

int64_t roll_damage(const Tables& t, Dice& dice, const Body& e) {
    if (!e.is_char) return dice.between(e.min_hit, e.max_hit);
    Range w = weapon_range(t, e);
    int64_t weapon_roll = dice.between(w.x, w.y);
    int64_t own_roll = dice.between(e.min_hit, e.max_hit);
    return melee_damage(t, e, weapon_roll, w.y, own_roll) + mount_bonus(t, e, "hit");
}

}  // namespace

int64_t absorb_of(const Tables& t, Dice& dice, const Body& defender) { return absorb(t, dice, defender); }
int64_t bonus_of(const Tables& t, const Body& e, const char* key) { return bonus(t, e, key); }

bool Body::has_effect(const std::string& e) const {
    return std::find(effects.begin(), effects.end(), e) != effects.end();
}

const std::string* Body::worn_in(const std::string& slot) const {
    for (const auto& kv : equipment)
        if (kv.first == slot) return &kv.second;
    return nullptr;
}

Body body_from_json(const Value& v) {
    Body b;
    auto str = [&](const char* k) {
        const Value* x = v.find(k);
        return x != nullptr && x->type == Value::Type::String ? x->s : std::string();
    };
    std::string kind = str("kind");
    b.is_char = kind == "player" || kind == "adventurer";
    b.cls = str("class");
    b.race = str("race");
    b.family = str("family");
    b.mounted = str("mounted");
    b.level = as_int(v.find("level"), 1);
    b.min_hit = as_int(v.find("min_hit"), 0);
    b.max_hit = as_int(v.find("max_hit"), 0);
    b.armor = as_int(v.find("armor"), 0);
    b.skills = int_map(v.find("skills"));
    b.attrs = int_map(v.find("attrs"));
    b.worn = int_map(v.find("worn"));
    b.effect_power = int_map(v.find("power"));
    b.practice = int_map(v.find("practice"));
    if (const Value* eq = v.find("equipment"))
        for (const auto& kv : eq->o) b.equipment.emplace_back(kv.first, kv.second.s);
    if (const Value* ef = v.find("effects"))
        for (const auto& x : ef->a) b.effects.push_back(x.s);
    return b;
}

Tables::Tables(const std::string& root) {
    classes_ = content::load_table(root, "classes");
    items_ = content::load_table(root, "items");
    races_ = content::load_table(root, "races");
    for (const auto& kv : items_.o) item_[kv.first] = &kv.second;
    for (const auto& kv : classes_.o) class_[kv.first] = &kv.second;
    for (const auto& kv : races_.o) race_[kv.first] = &kv.second;
}

const Value* Tables::item(const std::string& id) const {
    auto it = item_.find(id);
    return it == item_.end() ? nullptr : it->second;
}

const Value* Tables::klass(const std::string& id) const {
    auto it = class_.find(id);
    return it == class_.end() ? nullptr : it->second;
}

double Tables::race_block(const std::string& id) const {
    auto it = race_.find(id);
    if (it == race_.end()) return 1.0;
    const Value* b = it->second->find("block");
    return b == nullptr ? 1.0 : as_double(*b);
}

int64_t attr(const Body& e, const char* key) { return get(e.attrs, key, BASE_ATTRIBUTE) + get(e.worn, key, 0); }

double class_mod(const Tables& t, const Body& e, const char* key) {
    if (!e.is_char) return 1.0;
    const Value* k = t.klass(e.cls);
    return as_double(*k->find("mods")->find(key));
}

bool is_unarmed(const Tables& t, const Body& e) {
    if (!e.is_char) return false;
    const std::string* w = e.worn_in("weapon");
    if (w == nullptr) return true;
    const Value* k = t.item(*w)->find("knuckles");
    return k != nullptr && k->type == Value::Type::Bool && k->b;
}

double attack_power(const Tables& t, const Body& e) {
    if (!e.is_char) return double(get(e.skills, "melee"));
    if (is_unarmed(t, e)) return skill_power(t, e, "brawling", unarmed_mod(t, e)) + level_edge(e) + double(bonus(t, e, "melee"));
    return skill_power(t, e, "melee", class_mod(t, e, "attack")) + level_edge(e) + double(bonus(t, e, "melee"));
}

double ranged_power(const Tables& t, const Body& e) {
    if (!e.is_char) return double(get(e.skills, "melee"));
    return skill_power(t, e, "archery", class_mod(t, e, "attack")) * class_mod(t, e, "ranged") + level_edge(e);
}

double evasion_power(const Tables& t, const Body& e) {
    int64_t tactics = get(e.skills, "evasion");
    if (!e.is_char) return double(tactics);
    double power = (double(tactics) + double(tactics) / 33.0 * double(attr(e, "agility"))) * class_mod(t, e, "evasion") + level_edge(e);
    return power + double(bonus(t, e, "evasion"));
}

double hit_chance(const Tables& t, const Body& a, const Body& d) {
    return clampf(0.5 + (attack_power(t, a) - evasion_power(t, d)) * 0.004 + level_gap(a, d), 0.1, 0.9) * sight(a);
}

double shot_chance(const Tables& t, const Body& a, const Body& d) {
    return clampf(0.5 + (ranged_power(t, a) - evasion_power(t, d)) * 0.004 + level_gap(a, d), 0.1, 0.9) * sight(a);
}

double block_chance(const Tables& t, const Body& d) {
    if (!d.is_char || d.worn_in("shield") == nullptr) return 0.0;
    int64_t skill = std::min(get(d.skills, "defense"), SKILL_CAP);
    double chance = BLOCK_BASE + double(skill) * BLOCK_PER_SKILL + double(std::max<int64_t>(0, d.level - 1)) * BLOCK_PER_LEVEL;
    double race = t.race_block(d.race);
    return std::min(chance * class_mod(t, d, "shield") * race, BLOCK_CAP);
}

int64_t roll_melee(const Tables& t, Dice& dice, const Body& a, const Body& d) {
    double chance = hit_chance(t, a, d);
    if (dice.unit() > chance) return -1;
    int64_t raw = roll_damage(t, dice, a);
    if (!d.family.empty() && bane(t, a) == d.family) raw = int64_t(double(raw) * BANE_MULTIPLIER);
    int64_t taken = absorb(t, dice, d);
    return std::max<int64_t>(1, raw - taken);
}

int64_t roll_shot(const Tables& t, Dice& dice, const Body& a, const Body& d, const std::string& ammo_id, bool pierce) {
    double chance = shot_chance(t, a, d);
    if (dice.unit() > chance) return -1;
    Range w = weapon_range(t, a);
    const Value* ammo = t.item(ammo_id);
    int64_t from_bow = dice.between(w.x, w.y);
    int64_t from_ammo = dice.between(as_int(ammo->find("min_hit"), 0), as_int(ammo->find("max_hit"), 0));
    int64_t roll = from_bow + from_ammo;
    int64_t own = dice.between(a.min_hit, a.max_hit);
    int64_t raw = melee_damage(t, a, roll, w.y, own);
    int64_t scaled = int64_t(double(raw) * class_mod(t, a, "ranged"));
    int64_t taken = pierce ? 0 : absorb(t, dice, d);
    return std::max<int64_t>(1, scaled - taken);
}

}  // namespace engine::combat
