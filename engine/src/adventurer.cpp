#include "engine/adventurer.h"

#include <cstring>
#include <string>

namespace engine::adventurer {

namespace {

using json::Value;

int64_t bits(double d) {
    int64_t b;
    std::memcpy(&b, &d, sizeof b);
    return b;
}
double num(const Value* v, double fallback) {
    if (v == nullptr) return fallback;
    if (v->type == Value::Type::Int) return double(v->i);
    if (v->type == Value::Type::Double) return v->d;
    return fallback;
}
int64_t integer(const Value* v, int64_t fallback) {
    if (v == nullptr) return fallback;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    if (v->type == Value::Type::Bool) return v->b ? 1 : 0;
    return fallback;
}
std::string text(const Value* v) { return v != nullptr && v->type == Value::Type::String ? v->s : std::string(); }
const Value* at(const Value* v, const char* key) { return v != nullptr && v->type == Value::Type::Object ? v->find(key) : nullptr; }

std::string quoted(const std::string& s) {
    std::string out = "\"";
    for (char ch : s) {
        if (ch == '"' || ch == '\\') out += '\\';
        out += ch;
    }
    return out + "\"";
}
std::string pair(int64_t a, int64_t b) { return "[" + std::to_string(a) + "," + std::to_string(b) + "]"; }

int64_t held(const Cold& c, const char* item) {
    const int64_t* n = c.inventory.find(item);
    return n != nullptr ? *n : 0;
}

}  // namespace

think::Chain make_chain(const World& w, const Zone& z, size_t row) {
    const Hot& h = z.hot[row];
    const Warm& m = z.warm[row];
    const Cold& c = z.cold[row];
    const Value& saved = c.saved;
    const Value* character = saved.find("character");
    const Value* mind = saved.find("mind");
    const Value* state = at(mind, "state");
    std::string classes_role = "front";
    std::string class_spells = "[]";
    if (m.class_id >= 0) {
        if (const Value* cls = w.classes.find(w.names.classes.name(m.class_id))) {
            if (const Value* role = cls->find("role")) classes_role = text(role);
            if (const Value* sp = cls->find("spells")) {
                class_spells = "[";
                for (size_t i = 0; i < sp->a.size(); ++i) class_spells += (i ? "," : "") + quoted(sp->a[i].s);
                class_spells += "]";
            }
        }
    }
    std::string threat = "[";
    for (size_t i = 0; i < m.threat.size(); ++i) threat += (i ? "," : "") + pair(m.threat.at(i).first, m.threat.at(i).second);
    threat += "]";
    std::string learned = "[";
    if (const Value* l = at(character, "learned"))
        for (size_t i = 0; i < l->a.size(); ++i) learned += (i ? "," : "") + quoted(l->a[i].s);
    learned += "]";
    std::string spell_ready = "{";
    if (const Value* sr = at(character, "spell_ready")) {
        bool first = true;
        for (const auto& kv : sr->o) {
            spell_ready += (first ? "" : ",") + quoted(kv.first) + ":" + std::to_string(integer(&kv.second, 0));
            first = false;
        }
    }
    spell_ready += "}";
    std::string effects = "[";
    for (size_t i = 0; i < m.effects.size(); ++i) effects += (i ? "," : "") + quoted(w.names.effects.name(m.effects.at(i).first));
    effects += "]";
    auto state_pair = [&](const char* key) -> std::string {
        const Value* v = at(state, key);
        if (v == nullptr || v->type != Value::Type::Array || v->a.size() < 2) return "null";
        return pair(integer(&v->a[0], 0), integer(&v->a[1], 0));
    };
    std::string last_seen = "null";
    if (const Value* ls = at(state, "last_seen"))
        if (ls->type == Value::Type::Array && ls->a.size() >= 4)
            last_seen = "[" + std::to_string(integer(&ls->a[0], 0)) + "," + std::to_string(integer(&ls->a[1], 0)) + "," + std::to_string(integer(&ls->a[2], 0)) + "," + std::to_string(integer(&ls->a[3], 0)) + "]";
    std::string asked = "[";
    if (const Value* a = at(state, "asked")) {
        bool first = true;
        for (const auto& kv : a->o) {
            asked += (first ? "" : ",") + pair(std::strtoll(kv.first.c_str(), nullptr, 10), integer(&kv.second, 0));
            first = false;
        }
    }
    asked += "]";
    auto opt_int = [&](const char* key) -> std::string {
        const Value* v = at(state, key);
        return v != nullptr && v->type == Value::Type::Int ? std::to_string(v->i) : std::string("null");
    };
    std::string task = "null";
    if (const Value* t = at(state, "task")) task = "[" + quoted(text(at(t, "name"))) + "," + std::to_string(integer(at(t, "at"), 0)) + "]";
    const std::string activity = h.activity >= 0 ? w.activities.name(h.activity) : std::string();
    const std::string json = "{\"id\":" + std::to_string(h.id) + ",\"group\":" + std::to_string(h.group) + ",\"decisions\":" + std::to_string(h.decisions) +
        ",\"threat\":" + threat + ",\"why\":" + quoted(text(at(state, "why"))) + ",\"activity\":" + quoted(activity) + ",\"target_id\":" + std::to_string(h.target_id) +
        ",\"hp\":" + std::to_string(h.hp) + ",\"max_hp\":" + std::to_string(h.max_hp) + ",\"mana\":" + std::to_string(h.mana) + ",\"max_mana\":" + std::to_string(h.max_mana) +
        ",\"red\":" + std::to_string(held(c, "red_potion")) + ",\"blue\":" + std::to_string(held(c, "blue_potion")) +
        ",\"bold\":" + std::to_string(bits(num(at(mind, "bold"), 0.5))) + ",\"loyal\":" + std::to_string(bits(num(at(mind, "loyal"), 0.5))) +
        ",\"greedy\":" + std::to_string(bits(num(at(mind, "greedy"), 0.5))) + ",\"sociable\":" + std::to_string(bits(num(at(mind, "sociable"), 0.5))) +
        ",\"level\":" + std::to_string(h.level) + ",\"side\":" + quoted(h.side >= 0 ? w.sides.name(h.side) : std::string()) + ",\"errand\":" + quoted(text(saved.find("errand"))) +
        ",\"pos\":" + pair(h.x, h.y) + ",\"home\":" + pair(h.home_x, h.home_y) + ",\"gold\":" + std::to_string(integer(at(character, "gold"), 0)) +
        ",\"rich\":" + (h.rich ? "true" : "false") + ",\"meditating\":" + (h.meditating ? "true" : "false") + ",\"asked_at\":" + opt_int("asked_at") +
        ",\"short_since\":" + opt_int("short_since") + ",\"task\":" + task + ",\"booked\":" + std::to_string(integer(saved.find("booked"), -1)) +
        ",\"wait_until\":" + std::to_string(h.wait_until) + ",\"loot_at\":" + pair(h.loot_x, h.loot_y) + ",\"team_resting\":" + (at(state, "team_resting") != nullptr ? "true" : "false") +
        ",\"invitee\":" + opt_int("invitee") + ",\"asked\":" + asked + ",\"item_at\":" + std::to_string(h.item_at) + ",\"cast_at\":" + std::to_string(h.cast_at) +
        ",\"sta\":" + std::to_string(h.sta) + ",\"max_sta\":" + std::to_string(h.max_sta) + ",\"magic\":0,\"mender\":" + (classes_role == "mender" ? "true" : "false") +
        ",\"next_blow_empty\":" + (m.next_blow.what < 0 ? "true" : "false") + ",\"effects\":" + effects + ",\"class_spells\":" + class_spells + ",\"learned\":" + learned +
        ",\"grandfathered\":[],\"spell_ready\":" + spell_ready + ",\"heading\":" + pair(h.heading_x, h.heading_y) + ",\"errands_done\":" + std::to_string(integer(saved.find("errands_done"), 0)) +
        ",\"logout_at\":" + std::to_string(integer(at(mind, "logout_at"), -1)) + ",\"next\":" + quoted(text(at(state, "next"))) + ",\"move_at\":" + std::to_string(h.move_at) +
        ",\"path_fails\":" + std::to_string(integer(saved.find("path_fails"), 0)) + ",\"blocked_ticks\":" + std::to_string(h.blocked_ticks) +
        ",\"fight_seen\":" + (h.fight_seen ? "true" : "false") + ",\"fight_seen_id\":" + std::to_string(h.fight_seen_id) + ",\"last_seen\":" + last_seen +
        ",\"hold_at\":" + state_pair("hold_at") + ",\"goal\":" + pair(h.goal_x, h.goal_y) + ",\"has_task\":" + (task != "null" ? "true" : "false") + ",\"ztick\":0}";
    think::Chain chain;
    chain.parse(json::parse(json), true);
    // The skill `magic` of the character (from the warm block).
    {
        const Name id = w.names.skills.find("magic");
        if (id >= 0)
            if (const int64_t* v = m.skills.find(id)) chain.r.magic = *v;
    }
    return chain;
}

void refresh(think::Chain& c, const World& w, const Zone& z, size_t row, int64_t ztick) {
    const Hot& h = z.hot[row];
    const Warm& m = z.warm[row];
    const Cold& co = z.cold[row];
    const int64_t red = held(co, "red_potion"), blue = held(co, "blue_potion");
    reflex::Body& r = c.r;
    r.hp = h.hp; r.max_hp = h.max_hp; r.mana = h.mana; r.max_mana = h.max_mana; r.item_at = h.item_at; r.cast_at = h.cast_at;
    r.red = red; r.blue = blue; r.sta = h.sta; r.max_sta = h.max_sta; r.level = h.level; r.group = h.group; r.target_id = h.target_id;
    r.x = h.x; r.y = h.y;
    r.next_blow_empty = m.next_blow.what < 0;
    r.effects.clear();
    for (size_t i = 0; i < m.effects.size(); ++i) r.effects.push_back(w.names.effects.name(m.effects.at(i).first));
    decide::Facts& f = c.d.facts;
    f.hp = h.hp; f.max_hp = h.max_hp; f.mana = h.mana; f.max_mana = h.max_mana; f.red = red; f.level = h.level; f.x = h.x; f.y = h.y;
    f.home_x = h.home_x; f.home_y = h.home_y; f.meditating = h.meditating; f.rich = h.rich;
    c.d.group = h.group; c.d.target_id = h.target_id; c.d.decisions = h.decisions; c.d.wait_until = h.wait_until;
    c.d.threat.clear();
    for (size_t i = 0; i < m.threat.size(); ++i) c.d.threat.push_back({m.threat.at(i).first, m.threat.at(i).second});
    act::Body& a = c.a;
    a.x = h.x; a.y = h.y; a.heading_x = h.heading_x; a.heading_y = h.heading_y; a.move_at = h.move_at; a.mana = h.mana; a.target_id = h.target_id; a.group = h.group;
    a.home_x = h.home_x; a.home_y = h.home_y; a.blocked_ticks = h.blocked_ticks; a.fight_seen = h.fight_seen; a.fight_seen_id = h.fight_seen_id;
    a.wait_until = h.wait_until; a.goal_x = h.goal_x; a.goal_y = h.goal_y; a.loot_x = h.loot_x; a.loot_y = h.loot_y; a.ztick = ztick;
    tasks::Body& t = c.t;
    t.x = h.x; t.y = h.y; t.heading_x = h.heading_x; t.heading_y = h.heading_y; t.group = h.group; t.target_id = h.target_id; t.wait_until = h.wait_until;
    t.blocked_ticks = h.blocked_ticks;
}

void write_back(const think::Chain& c, const World& w, Zone& z, size_t row) {
    Hot& h = z.hot[row];
    Warm& m = z.warm[row];
    const std::string& activity = c.d.activity;
    h.activity = activity.empty() ? -1 : const_cast<World&>(w).activities.intern(activity);
    h.target_id = int64_t(c.d.target_id);
    h.group = c.d.group;
    h.decisions = c.d.decisions;
    h.wait_until = c.d.wait_until;
    h.loot_x = int32_t(c.d.loot_x);
    h.loot_y = int32_t(c.d.loot_y);
    h.heading_x = int32_t(c.a.heading_x);
    h.heading_y = int32_t(c.a.heading_y);
    h.blocked_ticks = c.a.blocked_ticks;
    h.goal_x = int32_t(c.a.goal_x);
    h.goal_y = int32_t(c.a.goal_y);
    h.fight_seen = c.a.fight_seen;
    h.fight_seen_id = c.a.fight_seen_id;
    m.threat = SmallMap<int64_t, int64_t>();
    for (const auto& kv : c.d.threat) m.threat.set(kv.first, kv.second);
}

}  // namespace engine::adventurer
