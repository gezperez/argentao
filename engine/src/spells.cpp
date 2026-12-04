#include "engine/spells.h"

#include <algorithm>
#include <cmath>
#include <cstdio>

#include "engine/content.h"
#include "engine/kill.h"

namespace engine::spells {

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

std::string as_str(const Value* v, const std::string& fallback) {
    return v != nullptr && v->type == Value::Type::String ? v->s : fallback;
}

bool as_bool(const Value* v) { return v != nullptr && v->type == Value::Type::Bool && v->b; }

std::map<std::string, int64_t> int_map(const Value* v) {
    std::map<std::string, int64_t> out;
    if (v != nullptr && v->type == Value::Type::Object)
        for (const auto& kv : v->o) out[kv.first] = as_int(&kv.second, 0);
    return out;
}

std::vector<std::string> str_list(const Value* v) {
    std::vector<std::string> out;
    if (v != nullptr && v->type == Value::Type::Array)
        for (const auto& x : v->a) out.push_back(x.s);
    return out;
}

bool has(const std::vector<std::string>& v, const std::string& s) { return std::find(v.begin(), v.end(), s) != v.end(); }

// Combat.try_raise: a character's practice of a skill (certain, no dice).
bool raise(Body& e, const char* skill, bool effort = false) {
    if (!e.cb.is_char) return false;
    const int64_t v = e.cb.skills.count(skill) ? e.cb.skills[skill] : 0;
    const int64_t base = std::clamp<int64_t>(e.skill_base.count(skill) ? e.skill_base[skill] : 0, 0, kill::SKILL_CAP);
    const double reach = double(std::min(e.cb.level, kill::MAX_LEVEL)) / double(kill::MAX_LEVEL);
    const int64_t cap = base + int64_t(std::floor(double(kill::SKILL_CAP - base) * reach));
    if (v >= std::min(kill::SKILL_CAP, cap)) return false;
    const int64_t earned = (e.cb.practice.count(skill) ? e.cb.practice[skill] : 0) + (effort ? kill::PRACTICE_EFFORT : kill::PRACTICE_SUCCESS);
    const int64_t cost = int64_t(std::round(double(kill::PRACTICE_FIRST_POINT) * std::pow(kill::PRACTICE_GROWTH, double(v))));
    if (earned < cost) {
        e.cb.practice[skill] = earned;
        return false;
    }
    e.cb.practice[skill] = earned - cost;
    e.cb.skills[skill] = v + 1;
    return true;
}

// Combat.spell_range.
void spell_range(const combat::Tables& t, const Body& e, const Value& sp, const char* low, const char* high, int64_t& lo, int64_t& hi) {
    const double k = (1.0 + SPELL_SCALE_PER_LEVEL * double(e.cb.level)) * (1.0 + double(combat::bonus_of(t, e.cb, "spell_bonus")) / 100.0);
    lo = int64_t(double(as_int(sp.find(low), 0)) * k);
    hi = int64_t(double(as_int(sp.find(high), 0)) * k);
}

int64_t spell_cost(const Body& e, const Value& sp) {
    if (sp.find("mana_pct") != nullptr) return std::max<int64_t>(1, e.max_mana * as_int(sp.find("mana_pct"), 0) / 100);
    return as_int(sp.find("mana"), 0);
}

bool meets_gate(const Body& e, const std::string& id, const Value& sp) {
    const int64_t level = as_int(sp.find("level"), 1);
    if (sp.find("magic") != nullptr) {
        const int64_t magic = e.cb.skills.count("magic") ? e.cb.skills.at("magic") : 0;
        return has(e.grandfathered, id) || (magic >= as_int(sp.find("magic"), 0) && e.cb.level >= level);
    }
    return e.cb.level >= level;
}

// World._may_cast_held.
bool may_cast_held(const Table& table, const Body& e, const Value& sp) {
    const std::vector<std::string> cures = str_list(sp.find("cures"));
    for (const auto& kv : e.fx.effects) {
        if (!table.blocks_cast(kv.first)) continue;
        if (!as_bool(sp.find("through_hold")) || !has(cures, kv.first)) return false;
    }
    return true;
}

// World._pay_spell.
void pay(const Context& ctx, Body& e, const std::string& id, const Value& sp) {
    const int64_t cost = e.cb.is_char ? spell_cost(e, sp) : as_int(sp.find("mana"), 0);
    e.mana = std::max<int64_t>(0, e.mana - cost);
    if (as_bool(sp.find("own_cooldown"))) e.spell_ready[id] = ctx.tick + as_int(sp.find("cooldown"), 0);
    else e.cast_at = items::after(ctx.tick, ctx.zone_step, ctx.turns_open, e.fx, e.cast_at, as_int(sp.find("cooldown"), 0));
}

void note(std::vector<std::string>& out, const char* kind, const std::string& args, uint64_t before, uint64_t after) {
    char buf[64];
    std::snprintf(buf, sizeof buf, "@%lld@%lld", (long long)before, (long long)after);
    out.push_back(std::string(kind) + ":" + args + buf);
}

// A nested call of the world (_damage, apply_effect) that the recording proves on its own lines: its reaction
// carries the dice before it, and the dice after it are taken from the recording.
Nested nested(Dice& dice, Context& ctx, std::vector<std::string>& reactions, const char* kind, const std::string& args) {
    if (ctx.live) {
        const uint64_t before = dice.state();
        Nested done = ctx.live(kind, args);
        done.dice_after = dice.state();
        std::string full = args;
        if (std::string(kind) == "damage") full += std::string(",") + (done.alive ? "1" : "0");
        note(reactions, kind, full, before, done.dice_after);
        return done;
    }
    Nested n = ctx.next < ctx.nested.size() ? ctx.nested[ctx.next] : Nested{};
    ++ctx.next;
    const uint64_t before = dice.state();
    std::string full = args;
    if (std::string(kind) == "damage") full += std::string(",") + (n.alive ? "1" : "0");
    note(reactions, kind, full, before, n.dice_after);
    dice.set_state(n.dice_after);
    return n;
}

// World._mend.
void mend(Dice& dice, Body& e, Body& t, int64_t amount, std::vector<std::string>& reactions) {
    t.fx.hp = std::min(t.fx.max_hp, t.fx.hp + amount);
    if (&t == &e) return;
    const uint64_t d = dice.state();
    note(reactions, "memory_note", std::to_string(t.fx.id) + "," + std::to_string(e.fx.id) + "," + std::to_string(MEMORY_HEAL), d, d);
    note(reactions, "threat_drawn",
         std::to_string(e.fx.id) + "," + std::to_string(t.fx.id) + "," + std::to_string(amount * 100 * THREAT_HEAL_PCT / 100), d, d);
}

// Combat.resist: the Resistance skill removes a share of magic, then warded gear; being hit trains the skill.
int64_t resisted(const combat::Tables& ct, Body& target, int64_t raw) {
    raise(target, "resistance");
    const int64_t skill = std::min<int64_t>(target.cb.skills.count("resistance") ? target.cb.skills["resistance"] : 0, kill::SKILL_CAP);
    double share = double(skill) * RESIST_PER_SKILL + double(std::max<int64_t>(0, target.cb.level - 1)) * RESIST_PER_LEVEL;
    share = std::min(share, RESIST_CAP);
    const int64_t blessed = target.cb.has_effect("blessed") && target.cb.effect_power.count("blessed") ? target.cb.effect_power["blessed"] : 0;
    const double kept = (1.0 - share) * (1.0 - std::min(double(combat::bonus_of(ct, target.cb, "magic_resist") + blessed), 75.0) / 100.0);
    return std::max<int64_t>(1, int64_t(double(raw) * kept));
}

// World.cure: ends each effect the body has (paralysis leaves it steadied).
void cure_body(const Context& ctx, Body& t, const std::vector<std::string>& cures) {
    for (const auto& c : cures) {
        if (!t.fx.effects.count(c)) continue;
        t.fx.effects.erase(c);
        t.fx.power.erase(c);
        t.fx.source.erase(c);
        if (c == "paralysed") t.fx.effects["steadied"] = effects::due(ctx.tick, ctx.turns_open, t.fx, effects::STEADIED_TICKS);
    }
}

bool cast_bolt(const combat::Tables& ct, Dice& dice, Context& ctx, Body& e, Body* target, const std::string& id, const Value& sp,
               std::vector<std::string>& reactions) {
    if (ctx.aim != Aim::Other || target == nullptr) return false;
    pay(ctx, e, id, sp);
    effects::act_breaks_stillness(e.fx, ctx.tick);
    int64_t lo = 0, hi = 0;
    spell_range(ct, e, sp, "min", "max", lo, hi);
    const int64_t raw = dice.between(lo, hi);
    int64_t dmg = 0;
    if (as_bool(sp.find("physical"))) {
        const int64_t a = combat::absorb_of(ct, dice, target->cb);
        dmg = std::max<int64_t>(1, raw - a);
    } else if (target->cb.is_char) {
        dmg = resisted(ct, *target, raw);
    } else {
        const int64_t a = combat::absorb_of(ct, dice, target->cb);
        dmg = std::max<int64_t>(1, raw - a / 2 - target->ward);
    }
    raise(e, "magic");
    const Nested n = nested(dice, ctx, reactions, "damage", std::to_string(target->fx.id) + "," + std::to_string(dmg));
    if (sp.find("effect") != nullptr && n.alive) {
        const double roll = dice.unit();
        if (roll < as_double(sp.find("effect_chance"), 1.0))
            nested(dice, ctx, reactions, "effect",
                   std::to_string(target->fx.id) + "," + as_str(sp.find("effect"), "") + "," + std::to_string(as_int(sp.find("effect_ticks"), 0)) + "," +
                       std::to_string(as_int(sp.find("effect_power"), 0)));
    }
    return true;
}

bool cast_heal(const combat::Tables& ct, Dice& dice, Context& ctx, Body& e, Body* target, const std::string& id, const Value& sp,
               std::vector<std::string>& reactions) {
    if (ctx.aim == Aim::None) return false;
    Body& t = ctx.aim == Aim::Self ? e : *target;
    int64_t amount = 0;
    if (sp.find("heal_pct") != nullptr) {
        amount = std::max<int64_t>(1, t.fx.max_hp * as_int(sp.find("heal_pct"), 0) / 100);
    } else {
        int64_t lo = 0, hi = 0;
        spell_range(ct, e, sp, "heal_min", "heal_max", lo, hi);
        amount = dice.between(lo, hi);
    }
    pay(ctx, e, id, sp);
    effects::act_breaks_stillness(e.fx, ctx.tick);
    mend(dice, e, t, amount, reactions);
    raise(e, "magic");
    return true;
}

bool cast_cure(const combat::Tables& ct, Dice& dice, Context& ctx, Body& e, Body* target, const std::string& id, const Value& sp,
               std::vector<std::string>& reactions) {
    if (ctx.aim == Aim::None) return false;
    Body& t = ctx.aim == Aim::Self ? e : *target;
    const std::vector<std::string> cures = str_list(sp.find("cures"));
    bool ails = false;
    for (const auto& c : cures)
        if (t.fx.effects.count(c)) ails = true;
    if (!ails && (sp.find("heal_min") == nullptr || t.fx.hp >= t.fx.max_hp)) return false;
    pay(ctx, e, id, sp);
    effects::act_breaks_stillness(e.fx, ctx.tick);
    cure_body(ctx, t, cures);
    if (sp.find("heal_min") != nullptr) {
        int64_t lo = 0, hi = 0;
        spell_range(ct, e, sp, "heal_min", "heal_max", lo, hi);
        const int64_t amount = dice.between(lo, hi);
        mend(dice, e, t, amount, reactions);
    }
    raise(e, "magic");
    return true;
}

std::string effect_args(int64_t id, const std::string& name, int64_t ticks, int64_t power) {
    return std::to_string(id) + "," + name + "," + std::to_string(ticks) + "," + std::to_string(power);
}

// "hold": a control effect on one foe, then struck with no blow and some threat.
bool cast_hold(Dice& dice, Context& ctx, Body& e, Body* target, const std::string& id, const Value& sp, std::vector<std::string>& reactions) {
    if (ctx.aim != Aim::Other || target == nullptr) return false;
    pay(ctx, e, id, sp);
    effects::act_breaks_stillness(e.fx, ctx.tick);
    raise(e, "magic");
    nested(dice, ctx, reactions, "effect", effect_args(target->fx.id, as_str(sp.find("effect"), ""), as_int(sp.find("ticks"), 0), as_int(sp.find("power"), 0)));
    nested(dice, ctx, reactions, "damage", std::to_string(target->fx.id) + ",0");
    if (target->fx.kind == "npc" || (target->fx.kind == "adventurer" && e.cb.is_char)) {
        const uint64_t d = dice.state();
        note(reactions, "threat_add", std::to_string(target->fx.id) + "," + std::to_string(e.fx.id) + "," + std::to_string(as_int(sp.find("mana"), 0) * 100), d, d);
    }
    return true;
}

// "ward": helpful effects on a friend in reach, else the caster; the next blow readied.
bool cast_ward(Dice& dice, Context& ctx, Body& e, Body* target, const std::string& id, const Value& sp, std::vector<std::string>& reactions) {
    if (ctx.aim == Aim::None) return false;
    Body& t = ctx.aim == Aim::Self ? e : *target;
    pay(ctx, e, id, sp);
    effects::act_breaks_stillness(e.fx, ctx.tick);
    raise(e, "magic");
    if (sp.find("effect") != nullptr)
        nested(dice, ctx, reactions, "effect", effect_args(t.fx.id, as_str(sp.find("effect"), ""), as_int(sp.find("ticks"), 0), as_int(sp.find("power"), 0)));
    if (const Value* each = sp.find("effects"))
        for (const auto& x : each->a)
            nested(dice, ctx, reactions, "effect", effect_args(t.fx.id, x.a.at(0).s, as_int(&x.a.at(1), 0), as_int(&x.a.at(2), 0)));
    if (sp.find("next_blow") != nullptr) {
        const uint64_t d = dice.state();
        note(reactions, "next_blow",
             std::to_string(e.fx.id) + "," + as_str(sp.find("next_blow"), "") + "," + std::to_string(ctx.tick + as_int(sp.find("ticks"), 0)) + "," +
                 std::to_string(as_int(sp.find("blow_ticks"), 0)),
             d, d);
    }
    return true;
}

// "aura": the spell's effect on the caster and the teammates in reach.
bool cast_aura(Dice& dice, Context& ctx, Body& e, const std::string& id, const Value& sp, std::vector<std::string>& reactions) {
    pay(ctx, e, id, sp);
    effects::act_breaks_stillness(e.fx, ctx.tick);
    raise(e, "magic");
    for (int64_t t : ctx.touched)
        nested(dice, ctx, reactions, "effect", effect_args(t, as_str(sp.find("effect"), ""), as_int(sp.find("ticks"), 0), as_int(sp.find("power"), 0)));
    return true;
}

// "veil": hidden for the spell's time; the body's hidden flag is the world's reaction.
bool cast_veil(Dice& dice, Context& ctx, Body& e, const std::string& id, const Value& sp, std::vector<std::string>& reactions) {
    pay(ctx, e, id, sp);
    effects::act_breaks_stillness(e.fx, ctx.tick);
    raise(e, "magic");
    nested(dice, ctx, reactions, "effect", effect_args(e.fx.id, as_str(sp.find("effect"), ""), as_int(sp.find("ticks"), 0), 0));
    const uint64_t d = dice.state();
    note(reactions, "hide", std::to_string(e.fx.id), d, d);
    return true;
}

// "area": every body the world chose takes the spell as a bolt, each resisting on its own.
bool cast_area(const combat::Tables& ct, Dice& dice, Context& ctx, Body& e, const std::string& id, const Value& sp, std::vector<std::string>& reactions) {
    if (ctx.aim != Aim::Area) return false;
    pay(ctx, e, id, sp);
    effects::act_breaks_stillness(e.fx, ctx.tick);
    raise(e, "magic");
    for (Body* t : ctx.area) {
        int64_t lo = 0, hi = 0;
        spell_range(ct, e, sp, "min", "max", lo, hi);
        const int64_t raw = dice.between(lo, hi);
        int64_t dmg = 0;
        if (t->cb.is_char) {
            dmg = resisted(ct, *t, raw);
        } else {
            const int64_t a = combat::absorb_of(ct, dice, t->cb);
            dmg = std::max<int64_t>(1, raw - a / 2 - t->ward);
        }
        const Nested n = nested(dice, ctx, reactions, "damage", std::to_string(t->fx.id) + "," + std::to_string(dmg));
        if (sp.find("effect") != nullptr && n.alive) {
            const double roll = dice.unit();
            if (roll < as_double(sp.find("effect_chance"), 1.0))
                nested(dice, ctx, reactions, "effect",
                       effect_args(t->fx.id, as_str(sp.find("effect"), ""), as_int(sp.find("effect_ticks"), 0), as_int(sp.find("effect_power"), 0)));
        }
    }
    return true;
}

// "revive": the ghost the world found is raised by the priest's own code (a reaction of the world).
bool cast_revive(Dice& dice, Context& ctx, Body& e, Body* target, const std::string& id, const Value& sp, std::vector<std::string>& reactions) {
    if (ctx.aim != Aim::Other || target == nullptr) return false;
    pay(ctx, e, id, sp);
    effects::act_breaks_stillness(e.fx, ctx.tick);
    raise(e, "magic");
    char share[32];
    std::snprintf(share, sizeof share, "%g", as_double(sp.find("share"), 0.25));
    const uint64_t d = dice.state();
    note(reactions, "resurrect", std::to_string(target->fx.id) + "," + share, d, d);
    return true;
}

// "gate": after the spell's wait standing still, home. Only the player; not in a fight, not with the Relic.
bool cast_gate(Context& ctx, Body& e, const std::string& id, const Value& sp) {
    if (e.fx.kind != "player" || e.ghost || e.carries_relic) return false;
    if (ctx.tick - e.fx.last_fight < GATE_CALM_TICKS) return false;
    pay(ctx, e, id, sp);
    effects::act_breaks_stillness(e.fx, ctx.tick);
    raise(e, "magic");
    e.fx.gate_at = ctx.tick + as_int(sp.find("wait"), 0);
    return true;
}

// A warrior's technique, paid in health and stamina (no Magic practice, no dice of its own).
bool cast_technique(Dice& dice, Context& ctx, Body& e, Body* target, const std::string& id, const Value& sp, std::vector<std::string>& reactions) {
    const std::string kind = as_str(sp.find("kind"), "");
    const bool held = kind == "hold";
    if (held) {
        if (ctx.aim != Aim::Other || target == nullptr) return false;
        if (as_bool(sp.find("creatures_only")) && target->fx.kind != "npc") return false;
    }
    if (sp.find("heal_pct") != nullptr && e.fx.hp >= e.fx.max_hp) return false;
    const std::vector<std::string> cures = str_list(sp.find("cures"));
    if (sp.find("cures") != nullptr) {
        bool ails = false;
        for (const auto& c : cures)
            if (e.fx.effects.count(c)) ails = true;
        if (!ails) return false;
    }
    const std::string effect = as_str(sp.find("effect"), "");
    if (!held && sp.find("effect") != nullptr && e.fx.effects.count(effect)) return false;
    const int64_t hp_pct = as_int(sp.find("hp_pct"), 0);
    const int64_t hp_cost = hp_pct > 0 ? std::max<int64_t>(1, e.fx.max_hp * hp_pct / 100) : 0;
    if (hp_cost > 0 && e.fx.hp <= hp_cost) return false;
    if (e.sta < as_int(sp.find("sta"), 0)) return false;
    e.fx.hp -= hp_cost;
    e.sta -= as_int(sp.find("sta"), 0);
    raise(e, "survival", true);  // R8: effort trains it
    e.spell_ready[id] = ctx.tick + as_int(sp.find("cooldown"), 0);
    effects::act_breaks_stillness(e.fx, ctx.tick);
    cure_body(ctx, e, cures);
    if (held) {
        nested(dice, ctx, reactions, "effect", effect_args(target->fx.id, effect, as_int(sp.find("ticks"), 0), 0));
        nested(dice, ctx, reactions, "damage", std::to_string(target->fx.id) + ",0");
    } else if (sp.find("effect") != nullptr) {
        nested(dice, ctx, reactions, "effect", effect_args(e.fx.id, effect, as_int(sp.find("ticks"), 0), 0));
    }
    if (sp.find("heal_pct") != nullptr) mend(dice, e, e, std::max<int64_t>(1, e.fx.max_hp * as_int(sp.find("heal_pct"), 0) / 100), reactions);
    if (sp.find("next_blow") != nullptr) {
        const uint64_t d = dice.state();
        note(reactions, "next_blow", std::to_string(e.fx.id) + "," + as_str(sp.find("next_blow"), "") + "," + std::to_string(ctx.tick + as_int(sp.find("ticks"), 0)), d, d);
    }
    return true;
}

}  // namespace

Table::Table(const std::string& root) {
    spells_ = content::load_table(root, "spells");
    creature_ = content::load_table(root, "creature_spells");
    effects_ = content::load_table(root, "effects");
}

const Value* Table::find(bool character, const std::string& id) const { return (character ? spells_ : creature_).find(id.c_str()); }

bool Table::blocks_cast(const std::string& effect) const {
    const Value* e = effects_.find(effect.c_str());
    if (e == nullptr) return false;
    return has(str_list(e->find("blocks")), "cast");
}

bool Body::operator==(const Body& o) const {
    return fx == o.fx && cb.skills == o.cb.skills && cb.practice == o.cb.practice && class_id == o.class_id && mana == o.mana &&
           max_mana == o.max_mana && cast_at == o.cast_at && ward == o.ward && sta == o.sta && max_sta == o.max_sta && ghost == o.ghost &&
           carries_relic == o.carries_relic && spell_ready == o.spell_ready &&
           skill_base == o.skill_base && learned == o.learned && grandfathered == o.grandfathered;
}

std::string Body::diff(const Body& o) const {
    std::string d;
    auto add = [&](bool differs, const char* name) {
        if (differs) d += std::string(d.empty() ? "" : ",") + name;
    };
    add(!(fx == o.fx), "fx");
    add(cb.skills != o.cb.skills, "skills");
    add(cb.practice != o.cb.practice, "practice");
    add(mana != o.mana, "mana");
    add(sta != o.sta || max_sta != o.max_sta || ghost != o.ghost || carries_relic != o.carries_relic, "sta/ghost/relic");
    add(cast_at != o.cast_at, "cast_at");
    add(spell_ready != o.spell_ready, "spell_ready");
    add(ward != o.ward || max_mana != o.max_mana || class_id != o.class_id || skill_base != o.skill_base || learned != o.learned ||
            grandfathered != o.grandfathered,
        "other");
    return d;
}

Body body_from_json(const Value& v) {
    Body b;
    if (const Value* snap = v.find("snap")) b.cb = combat::body_from_json(*snap);
    b.fx = effects::fxbody_from_json(v);
    b.class_id = as_str(v.find("class"), "");
    b.mana = as_int(v.find("mana"), 0);
    b.max_mana = as_int(v.find("max_mana"), 0);
    b.cast_at = as_int(v.find("cast_at"), 0);
    b.ward = as_int(v.find("ward"), 0);
    b.sta = as_int(v.find("sta"), 0);
    b.max_sta = as_int(v.find("max_sta"), 0);
    b.ghost = as_bool(v.find("ghost"));
    b.carries_relic = as_bool(v.find("carries_relic"));
    b.spell_ready = int_map(v.find("spell_ready"));
    b.skill_base = int_map(v.find("skill_base"));
    b.learned = str_list(v.find("learned"));
    b.grandfathered = str_list(v.find("grandfathered"));
    return b;
}

bool cast(const items::Table& items, const Table& table, const combat::Tables& combat, Dice& dice, Context& ctx, Body& caster,
          Body* target, const std::string& spell_id, std::vector<std::string>& reactions) {
    const bool character = caster.cb.is_char;
    const Value* sp = table.find(character, spell_id);
    if (!caster.fx.alive || sp == nullptr) return false;
    const std::string kind = as_str(sp->find("kind"), character ? "" : "bolt");
    if (!character) {
        if (ctx.tick < caster.cast_at || !may_cast_held(table, caster, *sp) || kind != "bolt") return false;
        return cast_bolt(combat, dice, ctx, caster, target, spell_id, *sp, reactions);
    }
    const items::ClassInfo* klass = items.klass(caster.class_id);
    const bool knows = (klass != nullptr && has(klass->spells, spell_id)) || has(caster.learned, spell_id);
    if (!knows) return false;
    if (!meets_gate(caster, spell_id, *sp)) return false;
    if (!may_cast_held(table, caster, *sp)) return false;
    if (as_bool(sp->find("own_cooldown"))) {
        const auto it = caster.spell_ready.find(spell_id);
        if (ctx.tick < (it == caster.spell_ready.end() ? 0 : it->second)) return false;
    } else if (ctx.tick < caster.cast_at) {
        return false;
    }
    if (sp->find("sta") != nullptr) return cast_technique(dice, ctx, caster, target, spell_id, *sp, reactions);
    if (caster.mana < spell_cost(caster, *sp)) return false;
    if (kind == "bolt") return cast_bolt(combat, dice, ctx, caster, target, spell_id, *sp, reactions);
    if (kind == "heal") return cast_heal(combat, dice, ctx, caster, target, spell_id, *sp, reactions);
    if (kind == "cure") return cast_cure(combat, dice, ctx, caster, target, spell_id, *sp, reactions);
    if (kind == "hold") return cast_hold(dice, ctx, caster, target, spell_id, *sp, reactions);
    if (kind == "ward") return cast_ward(dice, ctx, caster, target, spell_id, *sp, reactions);
    if (kind == "aura") return cast_aura(dice, ctx, caster, spell_id, *sp, reactions);
    if (kind == "area") return cast_area(combat, dice, ctx, caster, spell_id, *sp, reactions);
    if (kind == "revive") return cast_revive(dice, ctx, caster, target, spell_id, *sp, reactions);
    if (kind == "gate") return cast_gate(ctx, caster, spell_id, *sp);
    if (kind == "veil") return cast_veil(dice, ctx, caster, spell_id, *sp, reactions);
    return false;
}

}  // namespace engine::spells
