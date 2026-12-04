#include "engine/reflex.h"

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>

#include "engine/content.h"

namespace engine::reflex {

using json::Value;

namespace {

int64_t as_int(const Value* v, int64_t fallback) {
    if (v == nullptr) return fallback;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    return fallback;
}

std::vector<std::string> strs(const Value* v) {
    std::vector<std::string> out;
    if (v != nullptr && v->type == Value::Type::Array)
        for (const auto& q : v->a) out.push_back(q.s);
    return out;
}

bool has(const std::vector<std::string>& v, const std::string& s) { return std::find(v.begin(), v.end(), s) != v.end(); }

std::vector<std::string> split(const std::string& s, char sep) {
    std::vector<std::string> out;
    size_t at = 0;
    while (true) {
        size_t k = s.find(sep, at);
        if (k == std::string::npos) {
            out.push_back(s.substr(at));
            return out;
        }
        out.push_back(s.substr(at, k - at));
        at = k + 1;
    }
}

// What the reflex does, one call at a time, against the recording.
struct Run {
    const Consts& k;
    const SpellTable* table;
    Dice& dice;
    Context& ctx;
    const Body& e;
    std::vector<std::string>& out;

    // One call of the world: the reaction with the dice around it, and what it answered.
    std::string call(const std::string& kind, const std::string& args) {
        std::string value;
        int64_t before = int64_t(dice.state()), after = before;
        if (ctx.world) {
            value = ctx.world(kind, args);
            after = int64_t(dice.state());
        } else if (ctx.next < ctx.nested.size()) {
            value = ctx.nested[ctx.next].value;
            after = ctx.nested[ctx.next].dice_after;
            ++ctx.next;
        } else {
            ctx.errors.push_back("the recording has no answer for " + kind + ":" + args);
        }
        out.push_back(kind + ":" + args + "=" + value + "@" + std::to_string(before) + "@" + std::to_string(after));
        dice.set_state(uint64_t(after));
        return value;
    }
    bool ask(const std::string& name, const std::string& args) { return call("ask", name + (args.empty() ? "" : "," + args)) == "1"; }
    std::string ask_text(const std::string& name, const std::string& args) { return call("ask", name + (args.empty() ? "" : "," + args)); }
    bool cast(const std::string& spell, int64_t x, int64_t y) {
        return call("cast", spell + "," + std::to_string(x) + "," + std::to_string(y)) == "1";
    }

    const Value* spell(const std::string& id) const { return table->find(id); }
    bool knows(const std::string& id) const { return has(e.class_spells, id) || has(e.learned, id); }
    bool meets_gate(const std::string& id) const {
        const Value* sp = spell(id);
        const int64_t level = as_int(sp->find("level"), 1);
        if (sp->find("magic") != nullptr) return has(e.grandfathered, id) || (e.magic >= as_int(sp->find("magic"), 0) && e.level >= level);
        return e.level >= level;
    }
    int64_t cost(const std::string& id) const {
        const Value* sp = spell(id);
        if (sp->find("mana_pct") != nullptr) return std::max<int64_t>(1, e.max_mana * as_int(sp->find("mana_pct"), 0) / 100);
        return as_int(sp->find("mana"), 0);
    }
    bool can(const std::string& id) const { return knows(id) && meets_gate(id) && e.mana >= cost(id); }
    bool ready(const std::string& id) const {
        auto it = e.spell_ready.find(id);
        return knows(id) && meets_gate(id) && ctx.tick >= (it == e.spell_ready.end() ? 0 : it->second);
    }
    bool effect(const std::string& n) const { return has(e.effects, n); }

    std::string best_heal() const {
        std::string best;
        std::vector<std::string> all = e.class_spells;
        all.insert(all.end(), e.learned.begin(), e.learned.end());
        for (const auto& id : all) {
            const Value* sp = spell(id);
            if (sp->find("heal_min") != nullptr && sp->find("cures") == nullptr && meets_gate(id) && e.mana >= cost(id)) {
                if (best.empty() || as_int(sp->find("heal_max"), 0) > as_int(spell(best)->find("heal_max"), 0)) best = id;
            }
        }
        return best;
    }
};

// One needy friend as the world listed it: `id/dist/hp/max_hp/in_world/friend/los/x/y/effects` (effects joined by ~, or -).
struct Needy {
    int64_t id = 0, dist = 0, hp = 0, max_hp = 0, x = 0, y = 0;
    bool in_world = false, friend_ = false, los = false;
    std::vector<std::string> effects;
    bool has_effect(const std::string& n) const { return has(effects, n); }
};

std::vector<Needy> parse_needy(const std::string& v) {
    std::vector<Needy> out;
    if (v.empty() || v == "-") return out;
    for (const auto& part : split(v, '+')) {
        auto f = split(part, '/');
        if (f.size() < 10) continue;
        Needy n;
        n.id = std::strtoll(f[0].c_str(), nullptr, 10);
        n.dist = std::strtoll(f[1].c_str(), nullptr, 10);
        n.hp = std::strtoll(f[2].c_str(), nullptr, 10);
        n.max_hp = std::strtoll(f[3].c_str(), nullptr, 10);
        n.in_world = f[4] == "1";
        n.friend_ = f[5] == "1";
        n.los = f[6] == "1";
        n.x = std::strtoll(f[7].c_str(), nullptr, 10);
        n.y = std::strtoll(f[8].c_str(), nullptr, 10);
        if (f[9] != "-") n.effects = split(f[9], '~');
        out.push_back(n);
    }
    return out;
}

// Reflexes._cure_for for the body `t` (hp and effects as given); `foes` asks the world for the foes on t.
template <typename Foes>
std::string cure_for(const Run& r, int64_t hp, int64_t max_hp, const std::vector<std::string>& effects, Foes foes) {
    const double share = double(hp) / double(std::max<int64_t>(1, max_hp));
    auto fx = [&](const char* n) { return has(effects, n); };
    if ((fx("paralysed") || fx("rooted")) && r.can("release") && foes()) return "release";
    if ((fx("bleeding") || fx("burning")) && share < 0.6 && r.can("purify")) return "purify";
    if (fx("poisoned") && share < 0.7) {
        if (r.can("cure_poison")) return "cure_poison";
        if (r.can("purify")) return "purify";
    }
    return "";
}

bool revive_reflex(Run& r) {
    const Body& e = r.e;
    if (e.group < 0 || !r.can("revive")) return false;
    if (r.ask("npc_on_me", "")) return false;
    const int64_t reach = as_int(r.spell("revive")->find("reach"), 6);
    const std::string g = r.ask_text("ghost_mate", std::to_string(reach));
    if (g.empty() || g == "-") return false;
    auto xy = split(g, '/');
    return r.cast("revive", std::strtoll(xy[0].c_str(), nullptr, 10), std::strtoll(xy[1].c_str(), nullptr, 10));
}

bool mana_self(Run& r) {
    const Body& e = r.e;
    if (double(e.hp) >= double(e.max_hp) * r.k.rest_below && e.effects.empty()) return false;
    if (double(e.hp) < double(e.max_hp) * r.k.rest_below) {
        const std::string heal = r.best_heal();
        if (!heal.empty() && r.cast(heal, e.x, e.y)) return true;
    }
    const std::string cure = cure_for(r, e.hp, e.max_hp, e.effects, [&] { return r.ask("foes_on", std::to_string(e.id)); });
    return !cure.empty() && r.cast(cure, e.x, e.y);
}

void mana_friend(Run& r) {
    const Body& e = r.e;
    if (e.group >= 0 && e.mender) {
        const std::string heal_t = r.best_heal();
        if (!heal_t.empty()) {
            const std::string w = r.ask_text("ward", "6");
            if (!w.empty() && w != "-") {
                auto xy = split(w, '/');
                if (r.cast(heal_t, std::strtoll(xy[0].c_str(), nullptr, 10), std::strtoll(xy[1].c_str(), nullptr, 10))) return;
            }
        }
    }
    const std::vector<Needy> needy = parse_needy(r.ask_text("needy", "6"));
    if (needy.empty()) return;
    const std::string heal = r.best_heal();
    if (heal.empty() && !(r.can("release") || r.can("purify") || r.can("cure_poison"))) return;
    const Needy* best = nullptr;
    std::string spell;
    for (const auto& f : needy) {
        if (!f.in_world || !f.friend_ || (best != nullptr && !(f.dist < best->dist || (f.dist == best->dist && f.id < best->id)))) continue;
        std::string want;
        if (!heal.empty() && f.hp < f.max_hp / 2) want = heal;
        else want = cure_for(r, f.hp, f.max_hp, f.effects, [&] { return r.ask("foes_on", std::to_string(f.id)); });
        if (!want.empty() && f.los) {
            best = &f;
            spell = want;
        }
    }
    if (best != nullptr) {
        const double roll = r.dice.unit();
        if (roll < 0.3 + 0.7 * e.loyal) r.cast(spell, best->x, best->y);
    }
}

// What the world says of the creature or body `id`: `alive/npc/flee/hp/max_hp/x/y`, or `-` when it is not there.
struct Foe {
    bool there = false, alive = false, npc = false, flee = false;
    int64_t hp = 0, max_hp = 0, x = 0, y = 0;
};
Foe look(Run& r, int64_t id) {
    Foe f;
    const std::string v = r.ask_text("entity", std::to_string(id));
    if (v.empty() || v == "-") return f;
    auto p = split(v, '/');
    f.there = true;
    f.alive = p[0] == "1";
    f.npc = p[1] == "1";
    f.flee = p[2] == "1";
    f.hp = std::strtoll(p[3].c_str(), nullptr, 10);
    f.max_hp = std::strtoll(p[4].c_str(), nullptr, 10);
    f.x = std::strtoll(p[5].c_str(), nullptr, 10);
    f.y = std::strtoll(p[6].c_str(), nullptr, 10);
    return f;
}

void technique(Run& r) {
    const Body& e = r.e;
    if (e.effects.empty() && e.activity != "fight") return;
    if (!e.effects.empty() && r.ready("break_free")) {
        const bool held = r.effect("paralysed") || r.effect("rooted");
        const bool hurt = r.effect("poisoned") || r.effect("bleeding") || r.effect("burning");
        const int64_t price = std::max<int64_t>(1, e.max_hp * as_int(r.spell("break_free")->find("hp_pct"), 0) / 100);
        if ((held && r.ask("foes_on", std::to_string(e.id))) || (hurt && e.hp < e.max_hp / 2 && e.hp > price * 2)) {
            if (r.cast("break_free", e.x, e.y)) return;
        }
    }
    if (e.hp * 2 < e.max_hp && r.ready("second_wind") && e.sta >= as_int(r.spell("second_wind")->find("sta"), 0)) {
        if (r.cast("second_wind", e.x, e.y)) return;
    }
    if (e.activity == "fight") {
        if (e.target_id >= 0) {
            const Foe foe = look(r, e.target_id);
            if (foe.there && foe.alive && foe.npc && foe.flee && r.ready("pin")) {
                if (r.cast("pin", foe.x, foe.y)) return;
            }
        }
        for (const char* id : {"war_cry", "eclipse_fist", "piercing_shot"}) {
            if (r.ready(id) && !r.effect("war_cry") && e.next_blow_empty && e.hp * 10 > e.max_hp * 6) {
                if (r.cast(id, e.x, e.y)) return;
            }
        }
    }
    if (e.activity == "fight" && r.ready("frenzy") && !r.effect("frenzy") && e.hp * 10 > e.max_hp * 7 && e.sta * 10 > e.max_sta * 6) {
        if (e.target_id >= 0) {
            const Foe t = look(r, e.target_id);
            if (t.there && t.alive && t.hp * 2 > t.max_hp) r.cast("frenzy", e.x, e.y);
        }
    }
}

}  // namespace

Body body_from_json(const Value& v) {
    Body b;
    b.id = as_int(v.find("id"), 0);
    b.hp = as_int(v.find("hp"), 0);
    b.max_hp = as_int(v.find("max_hp"), 0);
    b.mana = as_int(v.find("mana"), 0);
    b.max_mana = as_int(v.find("max_mana"), 0);
    b.item_at = as_int(v.find("item_at"), 0);
    b.cast_at = as_int(v.find("cast_at"), 0);
    b.red = as_int(v.find("red"), 0);
    b.blue = as_int(v.find("blue"), 0);
    b.sta = as_int(v.find("sta"), 0);
    b.max_sta = as_int(v.find("max_sta"), 0);
    b.level = as_int(v.find("level"), 1);
    b.magic = as_int(v.find("magic"), 0);
    b.group = as_int(v.find("group"), -1);
    b.target_id = as_int(v.find("target_id"), -1);
    if (const Value* p = v.find("pos")) {
        b.x = p->a[0].i;
        b.y = p->a[1].i;
    }
    if (const Value* m = v.find("mender")) b.mender = m->type == Value::Type::Bool && m->b;
    if (const Value* m = v.find("next_blow_empty")) b.next_blow_empty = m->type == Value::Type::Bool && m->b;
    if (const Value* l = v.find("loyal")) {
        int64_t bits = l->i;
        std::memcpy(&b.loyal, &bits, sizeof(double));
    }
    if (const Value* a = v.find("activity")) b.activity = a->s;
    b.effects = strs(v.find("effects"));
    b.class_spells = strs(v.find("class_spells"));
    b.learned = strs(v.find("learned"));
    b.grandfathered = strs(v.find("grandfathered"));
    if (const Value* r = v.find("spell_ready"))
        if (r->type == Value::Type::Object)
            for (const auto& kv : r->o) b.spell_ready[kv.first] = as_int(&kv.second, 0);
    return b;
}

SpellTable::SpellTable(const std::string& root) : spells_(content::load_table(root, "spells")) {}

const Value* SpellTable::find(const std::string& id) const { return spells_.find(id); }

void drink(const Consts& k, Dice& dice, Context& ctx, const Body& e, std::vector<std::string>& reactions) {
    Run r{k, nullptr, dice, ctx, e, reactions};
    if (ctx.tick < e.item_at) return;
    if (double(e.hp) < double(e.max_hp) * k.drink_at && e.red > 0) {
        const std::string left = r.call("use", "red_potion");
        if (left == "0") r.call("say", "out_of_potions");
    } else if (e.max_mana > 0 && double(e.mana) < double(e.max_mana) * k.mana_drink_at && e.blue > 0) {
        r.call("use", "blue_potion");
    }
}

void spells(const Consts& k, const SpellTable& table, Dice& dice, Context& ctx, const Body& e, std::vector<std::string>& reactions) {
    Run r{k, &table, dice, ctx, e, reactions};
    if (e.max_mana > 0) {
        if (ctx.tick < e.cast_at) return;
        if (mana_self(r)) return;
        if (revive_reflex(r)) return;
        if ((ctx.ztick + e.id) % 4 == 0) mana_friend(r);
    } else if (!e.class_spells.empty()) {
        technique(r);
    }
}

Context context_from(int64_t tick, int64_t ztick, const std::string& reactions) {
    Context c;
    c.tick = tick;
    c.ztick = ztick;
    size_t at = 0;
    while (at <= reactions.size()) {
        size_t semi = reactions.find(';', at);
        if (semi == std::string::npos) semi = reactions.size();
        const std::string re = reactions.substr(at, semi - at);
        at = semi + 1;
        if (re.empty()) continue;
        const std::string rest = re.substr(re.find(':') + 1);
        const size_t a1 = rest.find('@');
        const size_t a2 = rest.find('@', a1 + 1);
        Nested nn;
        nn.dice_after = std::strtoll(rest.substr(a2 + 1).c_str(), nullptr, 10);
        const std::string head = rest.substr(0, a1);
        const size_t eq = head.find('=');
        nn.value = eq == std::string::npos ? std::string() : head.substr(eq + 1);
        c.nested.push_back(nn);
    }
    return c;
}

}  // namespace engine::reflex
