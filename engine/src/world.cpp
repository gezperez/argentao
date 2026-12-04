#include "engine/world.h"

#include <algorithm>
#include <cstdio>

#include "engine/content.h"

namespace engine {

int32_t Interner::intern(const std::string& s) {
    auto it = ids_.find(s);
    if (it != ids_.end()) return it->second;
    int32_t i = int32_t(names_.size());
    names_.push_back(s);
    ids_.emplace(s, i);
    return i;
}

int32_t Interner::find(const std::string& s) const {
    auto it = ids_.find(s);
    return it == ids_.end() ? -1 : it->second;
}

const char* kind_name(Kind k) {
    switch (k) {
        case Kind::Npc: return "npc";
        case Kind::Adventurer: return "adventurer";
        case Kind::Player: return "player";
    }
    return "npc";
}

namespace {

using json::Value;

const Value* get(const Value& v, const char* key) {
    return v.type == Value::Type::Object ? v.find(key) : nullptr;
}
int64_t as_int(const Value* v, int64_t def = 0) {
    if (!v) return def;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    if (v->type == Value::Type::Bool) return v->b ? 1 : 0;
    return def;
}
bool as_bool(const Value* v, bool def) { return v && v->type == Value::Type::Bool ? v->b : def; }
std::string as_str(const Value* v, const std::string& def = "") { return v && v->type == Value::Type::String ? v->s : def; }
int64_t int_at(const Value* v, size_t i, int64_t def) {
    return v && v->type == Value::Type::Array && i < v->a.size() ? as_int(&v->a[i], def) : def;
}
int64_t int_key(const std::string& s) { return std::stoll(s); }

void read_ints(SmallMap<std::string, int64_t>& out, const Value* obj, int64_t add = 0) {
    out.clear();
    if (!obj || obj->type != Value::Type::Object) return;
    for (const auto& kv : obj->o) out.set(kv.first, as_int(&kv.second) + add);
}
void read_named(SmallMap<Name, int64_t>& out, Interner& names, const Value* obj, int64_t add = 0) {
    out.clear();
    if (!obj || obj->type != Value::Type::Object) return;
    for (const auto& kv : obj->o) out.set(names.intern(kv.first), as_int(&kv.second) + add);
}

void read_pos(const Value* arr, int32_t& x, int32_t& y) {
    x = int32_t(int_at(arr, 0, x));
    y = int32_t(int_at(arr, 1, y));
}

// Sets the fields to_dict saved for a character (the player's record, and the
// "character" of an adventurer).
void read_character(World& w, const Value& ch, Hot& h, Warm& m, Cold& c, int64_t base) {
    if (const Value* cls = w.classes.find(as_str(get(ch, "class_id")))) {
        h.move_delay = as_int(get(*cls, "move_delay"));
        h.attack_delay = as_int(get(*cls, "attack_delay"), ATTACK_DELAY);
    }
    h.level = as_int(get(ch, "level"), 1);
    h.max_hp = as_int(get(ch, "max_hp"));
    h.hp = as_int(get(ch, "hp"));
    h.max_mana = as_int(get(ch, "max_mana"));
    h.mana = as_int(get(ch, "mana"));
    h.max_sta = as_int(get(ch, "max_sta"));
    h.sta = as_int(get(ch, "sta"));
    h.min_hit = as_int(get(ch, "min_hit"));
    h.max_hit = as_int(get(ch, "max_hit"));
    h.armor = as_int(get(ch, "armor"));
    h.hp_gain = as_int(get(ch, "hp_gain"));
    h.mana_gain = as_int(get(ch, "mana_gain"));
    h.group = as_int(get(ch, "group"), -1);
    h.last_hit_tick = as_int(get(ch, "last_hit_tick"));
    h.ghost = as_bool(get(ch, "ghost"), false);
    h.hidden = as_bool(get(ch, "hidden"), false);
    h.meditating = as_bool(get(ch, "meditating"), false);
    h.mounted = as_bool(get(ch, "mounted"), false);
    h.sailing = as_bool(get(ch, "sailing"), false);
    h.safe_mode = as_bool(get(ch, "safe_mode"), false);
    h.side = w.sides.intern(as_str(get(ch, "side")));
    read_pos(get(ch, "pos"), h.x, h.y);
    h.prev_x = h.x;
    h.prev_y = h.y;
    m.class_id = w.names.classes.find(as_str(get(ch, "class_id")));
    m.race_id = w.names.races.find(as_str(get(ch, "race_id")));
    m.gate_at = as_int(get(ch, "gate_in")) > 0 ? base + as_int(get(ch, "gate_in")) : 0;
    m.next_blow = Warm::NextBlow();
    if (const Value* nb = get(ch, "next_blow"))
        if (nb->type == Value::Type::Object && nb->find("what")) {
            m.next_blow.what = w.names.blows.intern(as_str(nb->find("what")));
            m.next_blow.left = as_int(nb->find("left"), 1);
            m.next_blow.until = base + as_int(nb->find("in"));
            m.next_blow.ticks = as_int(nb->find("ticks"));
        }
    m.reputation.clear();
    if (const Value* rp = get(ch, "reputation"))
        if (rp->type == Value::Type::Object)
            for (const auto& kv : rp->o) m.reputation.set(w.sides.intern(kv.first), as_int(&kv.second));
    read_named(m.skills, w.names.skills, get(ch, "skills"));
    read_named(m.attrs, w.names.attrs, get(ch, "attrs"));
    read_named(m.effects, w.names.effects, get(ch, "effects"), base);
    read_named(m.effect_power, w.names.effects, get(ch, "effect_power"));
    m.equipment.clear();
    if (const Value* eq = get(ch, "equipment"))
        for (const auto& kv : eq->o) m.equipment.set(w.names.slots.intern(kv.first), w.names.items.intern(as_str(&kv.second)));
    read_ints(c.inventory, get(ch, "inventory"));
    c.display_name = as_str(get(ch, "display_name"));
}

// from_npc_dict: what a creature, a person or an adventurer saves of itself.
void read_npc_dict(World& w, const Value& d, Hot& h, Warm& m, int64_t base) {
    read_pos(get(d, "pos"), h.x, h.y);
    h.prev_x = h.x;
    h.prev_y = h.y;
    read_pos(get(d, "home"), h.home_x, h.home_y);
    read_pos(get(d, "heading"), h.heading_x, h.heading_y);
    h.hp = as_int(get(d, "hp"), h.hp);
    h.alive = as_bool(get(d, "alive"), true);
    h.respawn_at = base + as_int(get(d, "respawn_in"));
    h.move_at = base + as_int(get(d, "move_cd"));
    h.attack_at = base + as_int(get(d, "attack_cd"));
    h.cast_at = base + as_int(get(d, "cast_cd"));
    h.item_at = base + as_int(get(d, "item_cd"));
    h.mana = as_int(get(d, "mana"), h.mana);
    h.sta = as_int(get(d, "sta"), h.sta);
    read_named(m.effects, w.names.effects, get(d, "effects"), base);
    read_named(m.effect_power, w.names.effects, get(d, "effect_power"));
    read_named(m.effect_source, w.names.effects, get(d, "effect_source"));
    read_named(m.ability_ready, w.names.abilities, get(d, "ability_ready"));
    h.flank_until = as_int(get(d, "flank_until"), -1);
    h.guard_post = as_bool(get(d, "guard_post"), false);
    h.goal_x = int32_t(int_at(get(d, "goal"), 0, -1));
    h.goal_y = int32_t(int_at(get(d, "goal"), 1, -1));
    h.wait_until = as_int(get(d, "wait_until"));
    h.blocked_ticks = as_int(get(d, "blocked_ticks"));
    h.fight_seen = as_bool(get(d, "fight_seen"), true);
    h.fight_seen_id = as_int(get(d, "fight_seen_id"), -1);
    if (const Value* a = get(d, "activity")) h.activity = w.activities.intern(as_str(a));
    m.threat.clear();
    if (const Value* t = get(d, "threat"))
        for (const auto& kv : t->o) m.threat.set(int_key(kv.first), as_int(&kv.second));
    h.target_id = as_int(get(d, "target_id"), -1);
    h.claimed_by = as_int(get(d, "claimed_by"), -1);
}

// spawn_npc: what a template gives a creature (the part held in content/).
bool read_template(World& w, const std::string& name, Hot& h, Warm& m, Cold& c) {
    const Value* t = w.npcs.find(name);
    if (!t) return false;
    h.template_id = w.templates.find(name);
    h.kind = Kind::Npc;
    c.display_name = as_str(get(*t, "name"));
    h.max_hp = as_int(get(*t, "hp"));
    h.hp = h.max_hp;
    h.min_hit = as_int(get(*t, "min_hit"));
    h.max_hit = as_int(get(*t, "max_hit"));
    h.armor = as_int(get(*t, "armor"));
    h.aggro_range = as_int(get(*t, "aggro"));
    {
        int64_t md = as_int(get(*t, "move_delay"));
        h.move_delay = md > 0 ? std::max<int64_t>(md, CREATURE_MIN_MOVE_DELAY) : 0;
        h.attack_delay = as_int(get(*t, "attack_delay"), CREATURE_ATTACK_NORMAL);
    }
    h.hostile = as_bool(get(*t, "hostile"), false);
    h.vendor = as_bool(get(*t, "vendor"), false);
    h.banker = as_bool(get(*t, "banker"), false);
    h.crafter = as_bool(get(*t, "crafter"), false);
    h.level = as_int(get(*t, "level"), 1);
    h.boss = as_bool(get(*t, "boss"), false);
    h.regen = as_int(get(*t, "regen"));
    h.family = w.families.intern(as_str(get(*t, "family")));
    {
        const std::string side = as_str(get(*t, "side"));
        h.faction = side.empty() ? -1 : w.factions.intern(side);  // -1: none (rows.h)
    }
    m.skills.set(w.names.skills.intern("melee"), as_int(get(*t, "melee")));  // World.spawn_npc: what a creature's blows read
    m.skills.set(w.names.skills.intern("evasion"), as_int(get(*t, "evasion")));
    m.skills.set(w.names.skills.intern("magic"), 0);
    m.xp_reward = as_int(get(*t, "xp"));
    m.gold_min = int_at(get(*t, "gold"), 0, 0);
    m.gold_max = int_at(get(*t, "gold"), 1, 0);
    return true;
}

struct Pending {
    int32_t id;
    Hot hot;
    Warm warm;
    Cold cold;
};

void append(Zone& z, Pending&& p) {
    p.hot.id = p.id;
    p.hot.live = true;
    z.slot[p.id] = int32_t(z.hot.size());
    z.hot.push_back(std::move(p.hot));
    z.warm.push_back(std::move(p.warm));
    z.cold.push_back(std::move(p.cold));
}

}  // namespace

World load_save(const std::string& root, const std::string& save_json) {
    World w;
    w.npcs = content::load_table(root, "npcs");
    for (const auto& kv : w.npcs.o) w.templates.intern(kv.first);
    // The numbers of the warm block's names (WARM_VERSION): the order of the content files.
    for (const auto& x : content::load_table(root, "skill_labels").a) w.names.skills.intern(x.s);
    for (const auto& x : content::load_table(root, "attributes").a) w.names.attrs.intern(x.s);
    for (const auto& kv : content::load_table(root, "effects").o) w.names.effects.intern(kv.first);
    for (const auto& x : content::load_table(root, "slots").a) w.names.slots.intern(x.s);
    for (const auto& kv : content::load_table(root, "items").o) w.names.items.intern(kv.first);
    for (const auto& kv : content::load_table(root, "spells").o)
        if (const Value* nb = get(kv.second, "next_blow")) w.names.blows.intern(as_str(nb));
    for (const auto& kv : content::load_table(root, "classes").o) w.names.classes.intern(kv.first);
    for (const auto& kv : content::load_table(root, "races").o) w.names.races.intern(kv.first);
    for (const auto& kv : w.npcs.o)
        if (const Value* ab = get(kv.second, "abilities"))
            if (ab->type == Value::Type::Array)
                for (const auto& a : ab->a) w.names.abilities.intern(a.s);
    w.classes = content::load_table(root, "classes");
    Value state = json::normalize(json::parse(save_json), false);
    w.tick = as_int(get(state, "tick"));
    w.rng = std::stoll(as_str(get(state, "rng"), "0"));
    w.next_id = as_int(get(state, "next_id"));
    w.next_group = as_int(get(state, "next_group"), 1);
    w.player_id = as_int(get(state, "player_id"), -1);
    if (const Value* r = get(state, "roster")) w.roster = *r;
    if (const Value* r = get(state, "event")) w.event = *r;
    if (const Value* r = get(state, "groups")) w.groups = *r;

    const Value* player = get(state, "player");
    std::string player_zone = player ? as_str(get(*player, "zone")) : "";
    const Value* zones = get(state, "zones");
    if (zones)
        for (const auto& kv : zones->o) {
            const Value& part = kv.second;
            Zone& z = w.zones[kv.first];
            z.name = kv.first;
            z.saved_at = as_int(get(part, "saved_at"), w.tick);
            z.steps = as_int(get(part, "steps"), -1);
            z.last = as_int(get(part, "last"), -1);
            z.env_last = as_int(get(part, "env_last"), -1);
            z.as_of = as_int(get(part, "as_of"), -1);
            z.due = as_int(get(part, "due"), -1);
            std::string rng = as_str(get(part, "rng"));
            if (!rng.empty()) {
                z.has_rng = true;
                z.rng = std::stoll(rng);
            }
            w.zone_order.push_back(kv.first);
            if (const Value* g = get(part, "ground"))
                for (const Value& pd : g->a) {
                    Pile p;
                    read_pos(get(pd, "pos"), p.x, p.y);
                    p.gold = as_int(get(pd, "gold"));
                    p.expires = as_int(get(pd, "expires"), -1);
                    p.owner = as_int(get(pd, "owner"), -1);
                    p.owned_until = as_int(get(pd, "owned_until"));
                    p.bag = as_bool(get(pd, "bag"), false);
                    if (const Value* it = get(pd, "items"))
                        for (const auto& ikv : it->o) p.items.set(ikv.first, as_int(&ikv.second));
                    z.ground.push_back(std::move(p));
                }
            if (const Value* g = get(part, "worked"))
                for (const Value& wd : g->a) z.worked.push_back({int32_t(int_at(&wd, 0, 0)), int32_t(int_at(&wd, 1, 0)), int_at(&wd, 2, 0)});
            // The bodies of the part, as _load_zone_part makes them.
            std::vector<Pending> made;
            if (const Value* list = get(part, "entities"))
                for (const Value& d : list->a) {
                    if (d.type != Value::Type::Object) continue;
                    Pending p;
                    const Value* ch = get(d, "character");
                    if (ch && ch->type == Value::Type::Object) {
                        p.hot.kind = Kind::Adventurer;
                        read_character(w, *ch, p.hot, p.warm, p.cold, z.saved_at);
                        if (const Value* mind = get(d, "mind")) {
                            p.hot.rich = as_bool(get(*mind, "rich"), false);
                            p.hot.loot_x = int32_t(int_at(get(*mind, "loot_at"), 0, -1));
                            p.hot.loot_y = int32_t(int_at(get(*mind, "loot_at"), 1, -1));
                            p.hot.activity = w.activities.intern(as_str(get(*mind, "activity")));
                        }
                    } else if (!read_template(w, as_str(get(d, "template")), p.hot, p.warm, p.cold)) {
                        continue;
                    }
                    read_npc_dict(w, d, p.hot, p.warm, z.saved_at);
                    p.id = int32_t(as_int(get(d, "id")));
                    p.cold.saved = d;
                    made.push_back(std::move(p));
                }
            if (player && kv.first == player_zone) {
                Pending p;
                p.hot.kind = Kind::Player;
                read_character(w, *player, p.hot, p.warm, p.cold, w.tick);
                p.hot.alive = p.hot.hp > 0 && !p.hot.ghost;
                p.id = int32_t(w.player_id);
                p.cold.saved = *player;
                made.push_back(std::move(p));
            }
            // Act in the saved order (the player's place in it included),
            // then whoever the order does not name, in the order made.
            std::vector<bool> used(made.size(), false);
            if (const Value* order = get(part, "order"))
                for (const Value& raw : order->a) {
                    int64_t id = as_int(&raw);
                    for (size_t i = 0; i < made.size(); ++i)
                        if (!used[i] && made[i].id == id) {
                            used[i] = true;
                            append(z, std::move(made[i]));
                            break;
                        }
                }
            for (size_t i = 0; i < made.size(); ++i)
                if (!used[i]) append(z, std::move(made[i]));
            if (const Value* a = get(part, "asleep"))
                for (const Value& v : a->a) z.asleep.push_back(int32_t(as_int(&v)));
            if (const Value* a = get(part, "dead"))
                for (const Value& v : a->a) z.dead.push_back(int32_t(as_int(&v)));
        }
    return w;
}

uint32_t godot_hash(const std::string& s) {
    // String::hash(): djb2 over the UTF-32 characters.
    uint32_t h = 5381;
    size_t i = 0;
    while (i < s.size()) {
        unsigned char c = static_cast<unsigned char>(s[i]);
        uint32_t cp;
        int n;
        if (c < 0x80) { cp = c; n = 1; }
        else if ((c >> 5) == 6) { cp = c & 0x1F; n = 2; }
        else if ((c >> 4) == 14) { cp = c & 0x0F; n = 3; }
        else { cp = c & 0x07; n = 4; }
        for (int k = 1; k < n && i + size_t(k) < s.size(); ++k) cp = (cp << 6) | (static_cast<unsigned char>(s[i + size_t(k)]) & 0x3F);
        i += size_t(n);
        h = (h << 5) + h + cp;
    }
    return h;
}

namespace {

uint32_t bag_hash(const World& w, const Warm& m, const Cold& c) {
    std::vector<std::pair<std::string, int64_t>> inv;
    for (size_t i = 0; i < c.inventory.size(); ++i) inv.push_back(c.inventory.at(i));
    std::sort(inv.begin(), inv.end());
    std::vector<std::pair<std::string, std::string>> worn;
    for (size_t i = 0; i < m.equipment.size(); ++i) worn.emplace_back(w.names.slots.name(m.equipment.at(i).first), w.names.items.name(m.equipment.at(i).second));
    std::sort(worn.begin(), worn.end());
    std::string text;
    bool first = true;
    for (const auto& kv : inv) {
        if (!first) text += ",";
        first = false;
        text += kv.first + ":" + std::to_string(kv.second);
    }
    for (const auto& kv : worn) {
        if (!first) text += ",";
        first = false;
        text += "@" + kv.first + ":" + kv.second;
    }
    return godot_hash(text);
}

}  // namespace

std::string dump(const World& w) {
    std::string out;
    char buf[512];
    std::snprintf(buf, sizeof buf, "tick %lld rng %lld\n", (long long)w.tick, (long long)w.rng);
    out += buf;
    struct Row {
        int32_t id;
        std::string line;
    };
    std::vector<Row> rows;
    for (const auto& kv : w.zones) {
        const Zone& z = kv.second;
        if (z.has_rng) std::snprintf(buf, sizeof buf, "zone %s steps %lld rng %lld\n", z.name.c_str(), (long long)z.steps, (long long)z.rng);
        else std::snprintf(buf, sizeof buf, "zone %s steps %lld rng -\n", z.name.c_str(), (long long)z.steps);
        out += buf;
        for (size_t i = 0; i < z.hot.size(); ++i) {
            const Hot& h = z.hot[i];
            if (!h.live) continue;
            const std::string act = h.activity >= 0 ? w.activities.name(h.activity) : "";
            std::snprintf(buf, sizeof buf, "body %d %s %s %d,%d hp %lld mana %lld alive %d tgt %lld t %lld,%lld,%lld,%lld,%lld act %s bag %u\n", h.id,
                          kind_name(h.kind), z.name.c_str(), h.x, h.y, (long long)h.hp, (long long)h.mana, h.alive ? 1 : 0, (long long)h.target_id,
                          (long long)h.move_at, (long long)h.attack_at, (long long)h.cast_at, (long long)h.item_at, (long long)h.wait_until, act.c_str(),
                          bag_hash(w, z.warm[i], z.cold[i]));
            rows.push_back({h.id, buf});
        }
    }
    std::stable_sort(rows.begin(), rows.end(), [](const Row& a, const Row& b) { return a.id < b.id; });
    for (const auto& r : rows) out += r.line;
    return out;
}

std::string dump_extra(const World& w) {
    std::string out;
    char buf[256];
    struct Row {
        int32_t id;
        std::string line;
    };
    std::vector<Row> rows;
    for (const std::string& name : w.zone_order) {
        const Zone& z = w.zones.at(name);
        for (size_t i = 0; i < z.hot.size(); ++i) {
            const Hot& h = z.hot[i];
            if (!h.live) continue;
            std::snprintf(buf, sizeof buf, "delay %d move %lld attack %lld\n", h.id, (long long)h.move_delay, (long long)h.attack_delay);
            rows.push_back({h.id, buf});
            // The warm block (WARM_VERSION), by name: what the numbers stand for.
            const Warm& m = z.warm[i];
            auto pairs = [&](const SmallMap<Name, int64_t>& map, const Interner& names) {
                std::string text;
                for (size_t k = 0; k < map.size(); ++k) text += (k ? "," : "") + names.name(map.at(k).first) + ":" + std::to_string(map.at(k).second);
                return text.empty() ? std::string("-") : text;
            };
            std::string eq;
            for (size_t k = 0; k < m.equipment.size(); ++k) eq += (k ? "," : "") + w.names.slots.name(m.equipment.at(k).first) + ":" + w.names.items.name(m.equipment.at(k).second);
            std::string blow = "-";
            if (m.next_blow.what >= 0)
                blow = w.names.blows.name(m.next_blow.what) + ":" + std::to_string(m.next_blow.left) + ":" + std::to_string(m.next_blow.until) + ":" + std::to_string(m.next_blow.ticks);
            std::string rep;
            for (size_t k = 0; k < m.reputation.size(); ++k) rep += (k ? "," : "") + w.sides.name(m.reputation.at(k).first) + ":" + std::to_string(m.reputation.at(k).second);
            std::string line = "warm " + std::to_string(h.id) + " class " + (m.class_id >= 0 ? w.names.classes.name(m.class_id) : std::string("-")) + " race " +
                               (m.race_id >= 0 ? w.names.races.name(m.race_id) : std::string("-")) + " gate " + std::to_string(m.gate_at) + " blow " + blow + " rep " +
                               (rep.empty() ? "-" : rep) + " skills " + pairs(m.skills, w.names.skills) + " attrs " + pairs(m.attrs, w.names.attrs) + " eq " +
                               (eq.empty() ? "-" : eq) + " fx " + pairs(m.effects, w.names.effects) + " power " + pairs(m.effect_power, w.names.effects) + " source " +
                               pairs(m.effect_source, w.names.effects) + " ready " + pairs(m.ability_ready, w.names.abilities) + "\n";
            rows.push_back({h.id, line});
        }
    }
    std::stable_sort(rows.begin(), rows.end(), [](const Row& a, const Row& b) { return a.id < b.id; });
    for (const auto& r : rows) out += r.line;
    for (const std::string& name : w.zone_order) {
        const Zone& z = w.zones.at(name);
        for (const Pile& p : z.ground) {
            std::snprintf(buf, sizeof buf, "pile %s %d,%d gold %lld expires %lld bag %d owner %lld until %lld items", name.c_str(), p.x, p.y,
                          (long long)p.gold, (long long)p.expires, p.bag ? 1 : 0, (long long)p.owner, (long long)p.owned_until);
            out += buf;
            for (size_t i = 0; i < p.items.size(); ++i) out += " " + p.items.at(i).first + ":" + std::to_string(p.items.at(i).second);
            out += "\n";
        }
        for (const Worked& k : z.worked) {
            std::snprintf(buf, sizeof buf, "worked %s %d,%d %lld\n", name.c_str(), k.x, k.y, (long long)k.value);
            out += buf;
        }
    }
    return out;
}

}  // namespace engine
