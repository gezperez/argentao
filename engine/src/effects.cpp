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
        if (const Value* sl = kv.second.find("slow")) i.slow = sl->type == Value::Type::Int ? double(sl->i) : sl->d;
        if (const Value* ha = kv.second.find("haste")) i.haste = ha->type == Value::Type::Int ? double(ha->i) : ha->d;
        if (const Value* bl = kv.second.find("blocks"))
            for (const Value& x : bl->a) i.blocks.push_back(x.s);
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
           effects == o.effects && power == o.power && source == o.source && kind == o.kind && faction == o.faction &&
           side == o.side && group == o.group && last_fight == o.last_fight && gate_at == o.gate_at &&
           first_blow_tick == o.first_blow_tick && last_hit == o.last_hit && last_hit_tick == o.last_hit_tick &&
           claimed_by == o.claimed_by && ambush == o.ambush && meditating == o.meditating &&
           hurt_player == o.hurt_player && threat == o.threat;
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
    auto str = [&](const char* k) {
        const Value* x = v.find(k);
        return x != nullptr && x->type == Value::Type::String ? x->s : std::string();
    };
    b.kind = str("kind");
    b.faction = str("faction");
    b.side = str("side");
    b.group = as_int(v.find("group"), -1);
    b.last_fight = as_int(v.find("last_fight"), 0);
    b.gate_at = as_int(v.find("gate_at"), 0);
    b.first_blow_tick = as_int(v.find("first_blow_tick"), -1);
    b.last_hit = as_int(v.find("last_hit"), -1);
    b.last_hit_tick = as_int(v.find("last_hit_tick"), -100000);
    b.claimed_by = as_int(v.find("claimed_by"), -1);
    b.ambush = flag("ambush");
    b.meditating = flag("meditating");
    b.hurt_player = flag("hurt_player");
    if (const Value* t = v.find("threat"))
        for (const auto& kv : t->o) b.threat[std::stoll(kv.first)] = as_int(&kv.second, 0);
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

// Rules.side_group (sim/link/rules.gd).
std::string side_group(const std::string& side) {
    if (side == "concord") return "concord";
    if (side == "host") return "host";
    if (side == "unsworn") return "renegade";
    return "";
}

namespace {

// Crafts.end_hide, for a body that was hit.
void end_hide(FxBody& e, int64_t tick) {
    if (!e.hidden) return;
    e.hidden = false;
    if (e.effects.count("hidden")) {
        e.effects.erase("hidden");
        e.hide_ready = std::max(e.hide_ready, tick + HIDE_REST_TICKS);
    }
}

// Armies._turn_renegade, the part a body's state shows (army drop, pardon and safe mode belong to the reaction's port).
void turn_renegade(FxBody& e) {
    if (e.side == "concord" || e.side == "host") e.side = "unsworn";
}

}  // namespace

void act_breaks_stillness(FxBody& e, int64_t tick) {
    if (e.meditating) e.meditating = false;
    if (e.hidden) {
        e.ambush = true;
        e.effects.erase("veiled");
        end_hide(e, tick);
    }
    if (e.gate_at > 0) e.gate_at = 0;
}

bool damage(int64_t tick, FxBody& target, FxBody& source, int64_t dmg, bool owner_alive, std::vector<Reaction>& reactions) {
    target.asleep = false;  // wake
    const bool other = &source != &target;
    if (other) {
        if (source.ambush && dmg > 0) dmg = int64_t(double(dmg) * 1.5);
        source.ambush = false;
        source.last_fight = tick;
        target.last_fight = tick;
        if (target.meditating || (target.hidden && !target.effects.count("veiled")) || target.gate_at > 0) {
            // Crafts._still_broken(target, "hit")
            if (target.gate_at > 0) target.gate_at = 0;
            if (target.meditating) target.meditating = false;
            if (target.hidden && !target.effects.count("veiled")) end_hide(target, tick);
        }
    }
    if (source.kind == "player" && target.kind == "npc" && target.first_blow_tick < 0) target.first_blow_tick = tick;
    if (target.kind == "player" && source.kind == "npc") source.hurt_player = true;
    if (other) {
        if (source.is_character() && !target.faction.empty() && side_group(target.faction) == side_group(source.side)) {
            reactions.push_back({"reputation", {source.id, -5}});
            reactions.push_back({"renegade", {source.id}});
            turn_renegade(source);
        } else if (source.is_character() && target.is_character() && (source.side == "concord" || source.side == "host") &&
                   target.side == source.side) {
            reactions.push_back({"renegade", {source.id}});
            turn_renegade(source);
        }
        if (source.is_character() && source.group >= 0 && source.group == target.group) {
            reactions.push_back({"betrayal", {source.id, target.id}});
            source.group = -1;  // Group.leave; the team's other members and the notes to them are the reaction's port
        }
        if (source.is_character()) {
            source.last_hit = target.id;
            source.last_hit_tick = tick;
        }
        if (target.kind == "npc" || (target.kind == "adventurer" && source.is_character())) target.threat[source.id] += dmg * 100;
        if (target.kind == "adventurer" && source.is_character()) reactions.push_back({"memory_note", {target.id, source.id, -60}});
        if (source.is_character() && target.kind == "npc" && target.faction.empty()) {
            if (!owner_alive) target.claimed_by = source.id;
        }
    }
    target.hp -= dmg;
    return target.hp <= 0;
}

bool tick_effects(const Table& table, int64_t tick, bool turns_open, FxBody& e, int64_t seconds,
                  std::map<int64_t, FxBody>& sources) {
    std::vector<std::string> keys;
    for (const auto& kv : e.effects) keys.push_back(kv.first);
    for (const auto& effect : keys) {
        if (!e.alive) return true;
        const Info* info = table.find(effect);
        if (info->regen > 0 && seconds > 0) e.hp = std::min(e.max_hp, e.hp + info->regen * seconds);
        if (info->dot) {
            for (int64_t k = 0; k < seconds; ++k) {
                int64_t id = get(e.source, effect, -1);
                FxBody* from = &e;
                auto it = sources.find(id);
                if (id >= 0 && it != sources.end()) from = &it->second;
                std::vector<Reaction> ignored;
                auto claimant = sources.find(e.claimed_by);
                bool owner_alive = e.claimed_by >= 0 && claimant != sources.end() && claimant->second.alive;
                if (damage(tick, e, *from, std::max<int64_t>(1, get(e.power, effect, 1)), owner_alive, ignored)) return false;
            }
        }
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
