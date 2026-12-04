#include "engine/items.h"

#include <algorithm>

#include "engine/content.h"

namespace engine::items {

using json::Value;

namespace {

int64_t as_int(const Value* v, int64_t fallback) {
    if (v == nullptr) return fallback;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    return fallback;
}
std::vector<std::string> strings(const Value* v) {
    std::vector<std::string> out;
    if (v != nullptr && v->type == Value::Type::Array)
        for (const auto& x : v->a) out.push_back(x.s);
    return out;
}
bool has(const std::vector<std::string>& v, const std::string& s) { return std::find(v.begin(), v.end(), s) != v.end(); }

}  // namespace

Table::Table(const std::string& root) {
    for (const auto& kv : content::load_table(root, "items").o) {
        Item i;
        const Value& v = kv.second;
        i.has_slot = v.find("slot") != nullptr;
        if (const Value* t = v.find("throw")) i.throw_weapon = t->type == Value::Type::Bool && t->b;
        if (const Value* t = v.find("teaches")) {
            i.has_teaches = true;
            i.teaches = t->s;
        }
        if (const Value* x = v.find("heal")) { i.has_heal = true; i.heal = as_int(x, 0); }
        if (const Value* x = v.find("mana")) { i.has_mana = true; i.mana = as_int(x, 0); }
        if (const Value* x = v.find("stamina")) { i.has_stamina = true; i.stamina = as_int(x, 0); }
        i.cures = strings(v.find("cures"));
        if (const Value* x = v.find("effect")) { i.has_effect = true; i.effect = x->s; }
        i.effect_ticks = as_int(v.find("effect_ticks"), 600);
        items_[kv.first] = i;
    }
    for (const auto& kv : content::load_table(root, "spells").o) {
        Spell s;
        if (const Value* w = kv.second.find("who")) {
            if (w->type == Value::Type::Array) s.who = strings(w);
            else s.who_group = w->s;
        }
        if (const Value* m = kv.second.find("magic")) { s.has_magic = true; s.magic = as_int(m, 0); }
        s.level = as_int(kv.second.find("level"), 1);
        spells_[kv.first] = s;
    }
    for (const auto& kv : content::load_table(root, "classes").o) {
        ClassInfo c;
        c.id = kv.first;
        if (const Value* g = kv.second.find("magic_group")) c.magic_group = g->s;
        c.mana_gain = as_int(kv.second.find("mana_gain"), 0);
        c.spells = strings(kv.second.find("spells"));
        classes_[kv.first] = c;
        class_order_.push_back(kv.first);
    }
}

const Item* Table::item(const std::string& id) const {
    auto it = items_.find(id);
    return it == items_.end() ? nullptr : &it->second;
}
const Spell* Table::spell(const std::string& id) const {
    auto it = spells_.find(id);
    return it == spells_.end() ? nullptr : &it->second;
}
const ClassInfo* Table::klass(const std::string& id) const {
    auto it = classes_.find(id);
    return it == classes_.end() ? nullptr : &it->second;
}

std::vector<std::string> Table::spell_classes(const std::string& spell_id) const {
    const Spell* s = spell(spell_id);
    if (s == nullptr) return {};
    if (!s->who.empty()) return s->who;
    std::vector<std::string> groups;
    if (s->who_group == "common") groups = {"half_fighter", "half_caster", "caster"};
    else if (s->who_group == "half_fighters") groups = {"half_fighter"};
    else if (s->who_group == "half_casters") groups = {"half_caster", "caster"};
    else if (s->who_group == "casters") groups = {"caster"};
    std::vector<std::string> out;
    for (const auto& c : class_order_)
        if (has(groups, classes_.at(c).magic_group)) out.push_back(c);
    return out;
}

bool UseBody::operator==(const UseBody& o) const {
    return fx == o.fx && class_id == o.class_id && level == o.level && magic == o.magic && mana == o.mana && max_mana == o.max_mana &&
           sta == o.sta && max_sta == o.max_sta && item_at == o.item_at && learned == o.learned && grandfathered == o.grandfathered &&
           inventory == o.inventory;
}

UseBody usebody_from_json(const Value& v) {
    UseBody b;
    b.fx = effects::fxbody_from_json(v);
    if (const Value* c = v.find("class")) b.class_id = c->s;
    b.level = as_int(v.find("level"), 1);
    b.magic = as_int(v.find("magic"), 0);
    b.mana = as_int(v.find("mana"), 0);
    b.max_mana = as_int(v.find("max_mana"), 0);
    b.sta = as_int(v.find("sta"), 0);
    b.max_sta = as_int(v.find("max_sta"), 0);
    b.item_at = as_int(v.find("item_at"), 0);
    b.learned = strings(v.find("learned"));
    b.grandfathered = strings(v.find("grandfathered"));
    if (const Value* inv = v.find("inventory"))
        for (const auto& kv : inv->o) b.inventory[kv.first] = as_int(&kv.second, 0);
    return b;
}

int64_t after(int64_t tick, int64_t zone_step, bool turns_open, const effects::FxBody& e, int64_t old_at, int64_t n) {
    if (zone_step <= 1) return effects::due(tick, turns_open, e, n);
    if (old_at > tick - zone_step) return old_at + n;
    return tick - zone_step + 1 + n;
}

namespace {
void take(UseBody& e, const std::string& id) {
    const int64_t left = e.inventory[id] - 1;
    if (left > 0) e.inventory[id] = left;
    else e.inventory.erase(id);
}
}  // namespace

bool use_item(const Table& table, const effects::Table& fx, Dice& dice, int64_t tick, bool turns_open, int64_t zone_step, UseBody& e,
              const std::string& item_id) {
    const Item* item = table.item(item_id);
    auto have = e.inventory.find(item_id);
    if (!e.fx.alive || have == e.inventory.end() || have->second <= 0 || item == nullptr) return false;
    if (item->has_slot || item->throw_weapon || tick < e.item_at) return false;
    if (item->has_teaches) {
        const auto classes = table.spell_classes(item->teaches);
        if (!has(classes, e.class_id)) return false;
        const ClassInfo* c = table.klass(e.class_id);
        if (c == nullptr || c->mana_gain == 0) return false;
        const Spell* spell = table.spell(item->teaches);
        const bool met = spell->has_magic ? (has(e.grandfathered, item->teaches) || (e.magic >= spell->magic && e.level >= spell->level))
                                          : e.level >= spell->level;
        if (!met) return false;
        if (has(c->spells, item->teaches) || has(e.learned, item->teaches)) return false;
        e.item_at = after(tick, zone_step, turns_open, e.fx, e.item_at, ITEM_DELAY);
        e.learned.push_back(item->teaches);
        take(e, item_id);
        return true;
    }
    e.item_at = after(tick, zone_step, turns_open, e.fx, e.item_at, ITEM_DELAY);
    take(e, item_id);
    if (item->has_heal) e.fx.hp = std::min(e.fx.max_hp, e.fx.hp + item->heal);
    if (item->has_mana) e.mana = std::min(e.max_mana, e.mana + item->mana);
    if (item->has_stamina) e.sta = std::min(e.max_sta, e.sta + item->stamina);
    for (const auto& cured : item->cures)
        if (e.fx.effects.count(cured)) {
            e.fx.effects.erase(cured);
            e.fx.power.erase(cured);
        }
    if (item->has_effect) effects::apply_effect(fx, dice, tick, turns_open, e.fx, item->effect, item->effect_ticks, 0, -1, 1);
    return true;
}

}  // namespace engine::items
