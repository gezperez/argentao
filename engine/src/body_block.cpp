#include "engine/body_block.h"

#include <algorithm>
#include <cstring>

#include "engine/json.h"

namespace engine {
namespace {

using json::Value;

enum Tag : uint8_t { T_FALSE = 1, T_TRUE = 2, T_INT = 3, T_STRING = 5, T_DICT = 7, T_VEC2I = 8 };

void varint(std::vector<uint8_t>& o, uint64_t n) {
    while (true) {
        uint8_t low = n & 0x7F;
        n >>= 7;
        if (n == 0) {
            o.push_back(low);
            return;
        }
        o.push_back(low | 0x80);
    }
}
void zig(std::vector<uint8_t>& o, int64_t n) { varint(o, (uint64_t(n) << 1) ^ uint64_t(n >> 63)); }
void w_int(std::vector<uint8_t>& o, int64_t n) { o.push_back(T_INT); zig(o, n); }
void w_bool(std::vector<uint8_t>& o, bool b) { o.push_back(b ? T_TRUE : T_FALSE); }
void w_str(std::vector<uint8_t>& o, const std::string& s) {
    o.push_back(T_STRING);
    varint(o, s.size());
    o.insert(o.end(), s.begin(), s.end());
}
void w_vec(std::vector<uint8_t>& o, int64_t x, int64_t y) { o.push_back(T_VEC2I); zig(o, x); zig(o, y); }
void w_dict(std::vector<uint8_t>& o, size_t n) { o.push_back(T_DICT); varint(o, n); }

// Field numbers: Body's declaration order without the five relation fields (sim/link/wire2.gd fields()).
enum F : int {
    ID, KIND, TEMPLATE, CLASS_ID, RACE_ID, DISPLAY_NAME, GENDER, HEAD, SIDE, GROUP, ARMY, RANK, COLOR, TINT, POS, PREV_POS, HEADING, HP, MAX_HP,
    LEVEL, ALIVE, GHOST, HIDDEN, HOSTILE, SAILING, MOUNTED, MEDITATING, CARRYING, ACTIVITY, ERRAND, BOOKED, MOVED_TICK, MOVE_DELAY, TARGET_ID, ZONE,
    EQUIPMENT, COOLDOWN, EFFECTS, CAST_AT, NEXT_BLOW, GATE_AT, CLAIMED_BY, RICH, REPUTATION, THREAT, TOWNSFOLK, F_PUBLIC_END
};

const char* kind_str(Kind k) {
    switch (k) {
        case Kind::Npc: return "npc";
        case Kind::Adventurer: return "adventurer";
        case Kind::Player: return "player";
    }
    return "npc";
}

const Value* get(const Value& v, const char* key) { return v.type == Value::Type::Object ? v.find(key) : nullptr; }
std::string str_of(const Value* v, const std::string& def = "") { return v && v->type == Value::Type::String ? v->s : def; }
int64_t int_of(const Value* v, int64_t def = 0) {
    if (!v) return def;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    return def;
}

}  // namespace

Look look_of(const World& w, const Zone& z, size_t row) {
    Look l;
    const Hot& h = z.hot[row];
    const Value& rec = z.cold[row].saved;
    const Value* ch = get(rec, "character");
    const Value& who = ch && ch->type == Value::Type::Object ? *ch : rec;
    l.gender = str_of(get(who, "gender"), "male");
    l.head = int_of(get(who, "head"));
    l.army = str_of(get(who, "army"));
    l.rank = int_of(get(who, "rank"));
    l.carrying = str_of(get(who, "carrying"));
    l.mounted = str_of(get(who, "mounted"));
    l.errand = str_of(get(rec, "errand"));
    l.booked = int_of(get(rec, "booked"), -1);
    if (z.hot[row].kind != Kind::Npc) {
        if (const Value* cl = w.classes.find(str_of(get(who, "class_id")))) l.color = str_of(get(*cl, "color"), "ffffff");
    }
    if (h.template_id >= 0) {
        if (const Value* t = w.npcs.find(w.templates.name(h.template_id))) {
            l.color = str_of(get(*t, "color"), "ffffff");
            const Value* tf = get(*t, "townsfolk");
            l.townsfolk = tf && tf->type == Value::Type::Bool && tf->b;
        }
    }
    return l;
}

Fields body_fields(const World& w, const Zone& z, size_t row, const Look& look, int64_t tick) {
    const Hot& h = z.hot[row];
    const Warm& m = z.warm[row];
    const Cold& c = z.cold[row];
    const std::string tmpl = h.template_id >= 0 ? w.templates.name(h.template_id) : "";
    // A creature keeps the entity's defaults for these (sim/entity.gd): wanderer, human, concord.
    const bool npc = h.kind == Kind::Npc;
    const std::string cls = m.class_id >= 0 ? w.names.classes.name(m.class_id) : (npc ? "wanderer" : "");
    const std::string race = m.race_id >= 0 ? w.names.races.name(m.race_id) : (npc ? "human" : "");
    const std::string side = h.side >= 0 ? w.sides.name(h.side) : (npc ? "concord" : "");
    const std::string activity = h.activity >= 0 ? w.activities.name(h.activity) : "";
    const int64_t cd[4] = {std::max<int64_t>(0, h.move_at - tick), std::max<int64_t>(0, h.attack_at - tick),
                           std::max<int64_t>(0, h.cast_at - tick), std::max<int64_t>(0, h.item_at - tick)};

    // Which fields differ from the defaults (Body's), as indices ascending, with their values written in the same pass.
    Fields fl;
    std::vector<uint8_t>& vals = fl.vals;
    auto put = [&](int f) { fl.idx.push_back(f); fl.start.push_back(uint32_t(vals.size())); };
    put(ID); w_int(vals, h.id);
    if (std::strcmp(kind_str(h.kind), "npc") != 0) { put(KIND); w_str(vals, kind_str(h.kind)); }
    if (!tmpl.empty()) { put(TEMPLATE); w_str(vals, tmpl); }
    if (!cls.empty()) { put(CLASS_ID); w_str(vals, cls); }
    if (!race.empty()) { put(RACE_ID); w_str(vals, race); }
    if (!c.display_name.empty()) { put(DISPLAY_NAME); w_str(vals, c.display_name); }
    if (look.gender != "male") { put(GENDER); w_str(vals, look.gender); }
    if (look.head != 0) { put(HEAD); w_int(vals, look.head); }
    if (!side.empty()) { put(SIDE); w_str(vals, side); }
    if (h.group != -1) { put(GROUP); w_int(vals, h.group); }
    if (!look.army.empty()) { put(ARMY); w_str(vals, look.army); }
    if (look.rank != 0) { put(RANK); w_int(vals, look.rank); }
    if (look.color != "ffffff") { put(COLOR); w_str(vals, look.color); }
    if (!look.tint.empty()) { put(TINT); w_str(vals, look.tint); }
    if (h.x != 0 || h.y != 0) { put(POS); w_vec(vals, h.x, h.y); }
    if (h.prev_x != 0 || h.prev_y != 0) { put(PREV_POS); w_vec(vals, h.prev_x, h.prev_y); }
    if (h.heading_x != 0 || h.heading_y != 1) { put(HEADING); w_vec(vals, h.heading_x, h.heading_y); }
    if (h.hp != 1) { put(HP); w_int(vals, h.hp); }
    if (h.max_hp != 1) { put(MAX_HP); w_int(vals, h.max_hp); }
    if (h.level != 1) { put(LEVEL); w_int(vals, h.level); }
    if (!h.alive) { put(ALIVE); w_bool(vals, false); }
    if (h.ghost) { put(GHOST); w_bool(vals, true); }
    if (h.hidden) { put(HIDDEN); w_bool(vals, true); }
    if (h.hostile) { put(HOSTILE); w_bool(vals, true); }
    if (h.sailing) { put(SAILING); w_bool(vals, true); }
    if (!look.mounted.empty()) { put(MOUNTED); w_str(vals, look.mounted); }
    if (h.meditating) { put(MEDITATING); w_bool(vals, true); }
    if (!look.carrying.empty()) { put(CARRYING); w_str(vals, look.carrying); }
    if (!activity.empty()) { put(ACTIVITY); w_str(vals, activity); }
    if (!look.errand.empty()) { put(ERRAND); w_str(vals, look.errand); }
    if (look.booked != -1) { put(BOOKED); w_int(vals, look.booked); }
    if (h.moved_tick != -1000) { put(MOVED_TICK); w_int(vals, h.moved_tick); }
    if (h.move_delay != 6) { put(MOVE_DELAY); w_int(vals, h.move_delay); }
    if (h.target_id != -1) { put(TARGET_ID); w_int(vals, h.target_id); }
    if (!npc && !z.name.empty()) { put(ZONE); w_str(vals, z.name); }
    if (!m.equipment.empty()) {
        put(EQUIPMENT);
        w_dict(vals, m.equipment.size());
        for (size_t i = 0; i < m.equipment.size(); ++i) {
            w_str(vals, w.names.slots.name(m.equipment.at(i).first));
            w_str(vals, w.names.items.name(m.equipment.at(i).second));
        }
    }
    if (cd[0] || cd[1] || cd[2] || cd[3]) {
        put(COOLDOWN);
        w_dict(vals, 4);
        const char* names[4] = {"move", "attack", "cast", "item"};
        for (int i = 0; i < 4; ++i) { w_str(vals, names[i]); w_int(vals, cd[i]); }
    }
    if (!m.effects.empty()) {
        put(EFFECTS);
        w_dict(vals, m.effects.size());
        for (size_t i = 0; i < m.effects.size(); ++i) {
            w_str(vals, w.names.effects.name(m.effects.at(i).first));
            w_int(vals, std::max<int64_t>(0, m.effects.at(i).second - tick));
        }
    }
    if (h.cast_at != 0) { put(CAST_AT); w_int(vals, h.cast_at); }
    if (m.next_blow.what >= 0) {
        put(NEXT_BLOW);
        w_dict(vals, 4);
        w_str(vals, "what"); w_str(vals, w.names.blows.name(m.next_blow.what));
        w_str(vals, "left"); w_int(vals, m.next_blow.left);
        w_str(vals, "until"); w_int(vals, m.next_blow.until);
        w_str(vals, "ticks"); w_int(vals, m.next_blow.ticks);
    }
    if (m.gate_at != 0) { put(GATE_AT); w_int(vals, m.gate_at); }
    if (h.claimed_by != -1) { put(CLAIMED_BY); w_int(vals, h.claimed_by); }
    if (h.rich) { put(RICH); w_bool(vals, true); }
    if (!m.reputation.empty()) {
        put(REPUTATION);
        w_dict(vals, m.reputation.size());
        for (size_t i = 0; i < m.reputation.size(); ++i) {
            w_str(vals, w.sides.name(m.reputation.at(i).first));
            w_int(vals, m.reputation.at(i).second);
        }
    }
    if (!m.threat.empty()) {
        put(THREAT);
        w_dict(vals, m.threat.size());
        for (size_t i = 0; i < m.threat.size(); ++i) {
            w_int(vals, m.threat.at(i).first);
            w_bool(vals, true);
        }
    }
    if (look.townsfolk) { put(TOWNSFOLK); w_bool(vals, true); }

    return fl;
}

namespace {
bool read_varint(const std::vector<uint8_t>& b, size_t& pos, uint64_t& n) {
    n = 0;
    for (int i = 0; i < 10; ++i) {
        if (pos >= b.size()) return false;
        uint8_t x = b[pos++];
        n |= uint64_t(x & 0x7F) << (7 * i);
        if (!(x & 0x80)) return true;
    }
    return false;
}

// Steps over one Variant of Wire's encoding.
bool skip_value(const std::vector<uint8_t>& b, size_t& pos, int depth) {
    if (depth > 24 || pos >= b.size()) return false;
    uint64_t n = 0;
    switch (b[pos++]) {
        case 0: case 1: case 2: return true;
        case 3: return read_varint(b, pos, n);
        case 4: pos += 8; return pos <= b.size();
        case 5: case 9:
            if (!read_varint(b, pos, n) || n > b.size() - pos) return false;
            pos += n;
            return true;
        case 6:
            if (!read_varint(b, pos, n) || n > b.size()) return false;
            for (uint64_t i = 0; i < n; ++i)
                if (!skip_value(b, pos, depth + 1)) return false;
            return true;
        case 7:
            if (!read_varint(b, pos, n) || n > b.size()) return false;
            for (uint64_t i = 0; i < 2 * n; ++i)
                if (!skip_value(b, pos, depth + 1)) return false;
            return true;
        case 8: return read_varint(b, pos, n) && read_varint(b, pos, n);
        case 10:
            for (int i = 0; i < 4; ++i)
                if (!read_varint(b, pos, n)) return false;
            return true;
        case 11:
            if (!read_varint(b, pos, n) || n > b.size()) return false;
            for (uint64_t i = 0, m = n, v = 0; i < m; ++i)
                if (!read_varint(b, pos, v)) return false;
            return true;
    }
    return false;
}
}  // namespace

bool fields_from_block(const std::vector<uint8_t>& block, Fields& out) {
    out = Fields();
    size_t pos = 0;
    for (int k = 0; k < 32; ++k) {
        if (pos >= block.size()) return false;
        uint8_t x = block[pos++];
        for (int j = 0; j < 7; ++j)
            if (x & (1u << j)) out.idx.push_back(k * 7 + j);
        if (!(x & 0x80)) break;
    }
    for (size_t i = 0; i < out.idx.size(); ++i) {
        out.start.push_back(uint32_t(out.vals.size()));
        size_t from = pos;
        if (!skip_value(block, pos, 0)) return false;
        out.vals.insert(out.vals.end(), block.begin() + long(from), block.begin() + long(pos));
    }
    return pos == block.size();
}

void write_bitset(const std::vector<int>& idx, std::vector<uint8_t>& out) {
    if (idx.empty()) {
        out.push_back(0);
        return;
    }
    std::vector<uint8_t> bits(size_t(idx.back()) / 7 + 1, 0);
    for (int i : idx) bits[size_t(i) / 7] |= uint8_t(1u << (i % 7));
    for (size_t k = 0; k + 1 < bits.size(); ++k) bits[k] |= 0x80;
    out.insert(out.end(), bits.begin(), bits.end());
}

void block_of(const Fields& f, std::vector<uint8_t>& out) {
    write_bitset(f.idx, out);
    out.insert(out.end(), f.vals.begin(), f.vals.end());
}

void body_block(const World& w, const Zone& z, size_t row, const Look& look, int64_t tick, std::vector<uint8_t>& out) {
    block_of(body_fields(w, z, row, look, tick), out);
}

}  // namespace engine
