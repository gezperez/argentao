#include "engine/kill.h"

#include <algorithm>
#include <cmath>

#include "engine/content.h"

namespace engine::kill {

using json::Value;
using effects::Reaction;

namespace {

int64_t as_int(const Value* v, int64_t fallback) {
    if (v == nullptr) return fallback;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    return fallback;
}
std::string as_str(const Value* v) { return v != nullptr && v->type == Value::Type::String ? v->s : std::string(); }
bool as_flag(const Value* v) { return v != nullptr && v->type == Value::Type::Bool && v->b; }

int64_t xp_for_level(int64_t level) { return int64_t(std::round(60.0 * std::pow(double(level), 1.5))); }
int64_t level_cap(const Char& e) { return e.newcomer ? ISLE_LEVEL_CAP : MAX_LEVEL; }

}  // namespace

bool Char::operator==(const Char& o) const {
    return id == o.id && group == o.group && kind == o.kind && side == o.side && former_side == o.former_side && level == o.level &&
           xp == o.xp && hp == o.hp && max_hp == o.max_hp && hp_gain == o.hp_gain && mana == o.mana && max_mana == o.max_mana &&
           mana_gain == o.mana_gain && sta == o.sta && max_sta == o.max_sta && min_hit == o.min_hit && max_hit == o.max_hit &&
           luck == o.luck && luck_base == o.luck_base && luck_practice == o.luck_practice && speak_ready == o.speak_ready &&
           concord_kills == o.concord_kills && pardon_left == o.pardon_left && newcomer == o.newcomer;
}

Char char_from_json(const Value& v) {
    Char c;
    c.id = as_int(v.find("id"), 0);
    c.group = as_int(v.find("group"), -1);
    c.kind = as_str(v.find("kind"));
    c.side = as_str(v.find("side"));
    c.former_side = as_str(v.find("former_side"));
    c.level = as_int(v.find("level"), 1);
    c.xp = as_int(v.find("xp"), 0);
    c.hp = as_int(v.find("hp"), 0);
    c.max_hp = as_int(v.find("max_hp"), 0);
    c.hp_gain = as_int(v.find("hp_gain"), 10);
    c.mana = as_int(v.find("mana"), 0);
    c.max_mana = as_int(v.find("max_mana"), 0);
    c.mana_gain = as_int(v.find("mana_gain"), 5);
    c.sta = as_int(v.find("sta"), 0);
    c.max_sta = as_int(v.find("max_sta"), 0);
    c.min_hit = as_int(v.find("min_hit"), 1);
    c.max_hit = as_int(v.find("max_hit"), 1);
    c.luck = as_int(v.find("luck"), 0);
    c.luck_base = as_int(v.find("luck_base"), 0);
    c.luck_practice = as_int(v.find("luck_practice"), 0);
    c.speak_ready = as_int(v.find("speak_ready"), 0);
    c.concord_kills = as_int(v.find("concord_kills"), 0);
    c.pardon_left = as_int(v.find("pardon_left"), -1);
    c.newcomer = as_flag(v.find("newcomer"));
    return c;
}

Creature creature_from_json(const Value& v) {
    Creature c;
    c.respawn = as_int(v.find("respawn"), 0);
    c.gold_min = as_int(v.find("gold_min"), 0);
    c.gold_max = as_int(v.find("gold_max"), 0);
    c.xp = as_int(v.find("xp"), 0);
    c.pile_is_bag = as_flag(v.find("bag"));
    if (const Value* d = v.find("drops"))
        for (const auto& x : d->a) {
            Drop drop;
            drop.item = x.a.at(0).s;
            drop.chance = x.a.at(1).type == Value::Type::Int ? double(x.a.at(1).i) : x.a.at(1).d;
            drop.found = x.a.at(2).type == Value::Type::Int ? x.a.at(2).i != 0 : x.a.at(2).b;
            c.drops.push_back(drop);
        }
    return c;
}

Speech::Speech(const std::string& root) {
    Value v = content::load_table(root, "speech");
    for (const auto& kv : v.o) counts_[kv.first] = int64_t(kv.second.a.size());
}

int64_t Speech::lines(const std::string& situation) const {
    auto it = counts_.find(situation);
    return it == counts_.end() ? 0 : it->second;
}

int64_t grant_xp(Char& e, int64_t amount) {
    const int64_t cap = level_cap(e);
    if (e.level >= cap) {
        e.xp = 0;
        return 0;
    }
    e.xp += amount;
    int64_t gained = 0;
    while (e.level < cap && e.xp >= xp_for_level(e.level)) {
        e.xp -= xp_for_level(e.level);
        e.level += 1;
        e.max_hp += e.hp_gain;
        e.max_mana += e.mana_gain;
        e.max_sta += 3;
        e.min_hit += 1;
        e.max_hit += 1;
        e.hp = e.max_hp;
        e.mana = e.max_mana;
        e.sta = e.max_sta;
        gained += 1;
    }
    if (e.level >= cap) e.xp = 0;
    return gained;
}

bool try_raise_luck(Char& e, bool success) {
    if (!e.is_character()) return false;
    const int64_t v = e.luck;
    const int64_t base = std::clamp<int64_t>(e.luck_base, 0, SKILL_CAP);
    const double reach = double(std::min(e.level, MAX_LEVEL)) / double(MAX_LEVEL);
    const int64_t skill_cap = base + int64_t(std::floor(double(SKILL_CAP - base) * reach));
    if (v >= std::min(SKILL_CAP, skill_cap)) return false;
    const int64_t earned = e.luck_practice + (success ? PRACTICE_SUCCESS : PRACTICE_FAILURE);
    const int64_t cost = int64_t(std::round(double(PRACTICE_FIRST_POINT) * std::pow(PRACTICE_GROWTH, double(v))));
    if (earned < cost) {
        e.luck_practice = earned;
        return false;
    }
    e.luck_practice = earned - cost;
    e.luck = v + 1;
    return true;
}

bool speak(const Speech& speech, Dice& dice, int64_t tick, Char& e, const std::string& situation, std::vector<Reaction>& reactions) {
    const int64_t n = speech.lines(situation);
    if (e.kind != "adventurer" || tick < e.speak_ready || n == 0) return false;
    const int64_t line = dice.between(0, n - 1);
    e.speak_ready = tick + SPEAK_EVERY;
    reactions.push_back({"speak", {e.id, situation == "level" ? 0 : 1, line}});
    return true;
}

Result kill_creature(const Speech& speech, Dice& dice, int64_t tick, bool turns_open, effects::FxBody& target, const Creature& creature,
                     Char& killer, std::vector<Char>& team, const std::string& target_faction) {
    Result r;
    target.effects.clear();
    target.power.clear();
    target.source.clear();
    target.hp = 0;
    target.alive = false;
    r.respawn_at = effects::due(tick, turns_open, target, creature.respawn);
    target.asleep = true;  // _rest_dead; the zone's dead list and its next respawn are the ground and respawn slice
    int64_t gold = dice.between(creature.gold_min, creature.gold_max);
    const bool character = killer.is_character();
    const int64_t luck = character ? std::min(killer.luck, SKILL_CAP) : 0;
    gold = int64_t(std::round(double(gold) * (1.0 + double(luck) * LUCK_GOLD)));
    r.reactions.push_back({"remember_kill", {target.id, killer.id}});
    target.threat.clear();
    target.claimed_by = -1;
    int64_t earned = creature.xp;
    const int64_t sharers = 1 + int64_t(team.size());
    const int64_t share = earned / sharers;
    earned = share + earned % sharers;
    bool dropped = gold > 0;
    if (gold > 0) r.deposits.push_back({"", 0, gold});
    for (const auto& drop : creature.drops) {
        const double roll = dice.unit();
        if (roll < drop.chance * (1.0 + double(luck) * LUCK_DROPS)) {
            r.deposits.push_back({drop.item, 1, 0});
            dropped = true;
            if (drop.found) r.found.push_back(drop.item);
        }
    }
    if (character) try_raise_luck(killer, dropped);
    if (dropped && !creature.pile_is_bag) {
        r.owner = killer.id;
        r.owned_until = tick + LOOT_OWNED_TICKS;
    }
    if (killer.kind == "player") {
        r.reactions.push_back({"count_kill", {killer.id, target.id}});
        r.reactions.push_back({"record_kill", {killer.id, target.id}});
        if (!target_faction.empty()) {
            r.reactions.push_back({"faction_points", {killer.id, target.id}});
            if (effects::side_group(target_faction) == effects::side_group(killer.side)) r.reactions.push_back({"reputation", {killer.id, -25}});
            if (killer.side == "unsworn" && !killer.former_side.empty() &&
                effects::side_group(target_faction) == effects::side_group(killer.former_side)) {
                killer.concord_kills += 1;
                if (killer.pardon_left > 0) killer.pardon_left = std::min(PARDON_MAX_TICKS, killer.pardon_left + PARDON_PER_KILL);
            }
        }
    }
    if (!character) return r;
    int64_t levels = 0;
    if (killer.kind == "player") {
        r.reactions.push_back({"grant_xp", {killer.id, earned}});  // plus record_kill's bonus
    } else {
        levels = grant_xp(killer, earned);
    }
    for (auto& m : team) {
        const int64_t up = grant_xp(m, share);
        if (m.kind == "player") {
            r.reactions.push_back({"count_kill", {m.id, target.id}});
        } else if (up > 0) {
            speak(speech, dice, tick, m, "level", r.reactions);
        }
    }
    if (killer.kind == "adventurer") {
        if (levels > 0) {
            speak(speech, dice, tick, killer, "level", r.reactions);
        } else {
            const double roll = dice.unit();
            if (roll < 0.15) speak(speech, dice, tick, killer, "kill", r.reactions);
        }
    }
    return r;
}

}  // namespace engine::kill
