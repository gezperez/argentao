#include "engine/senses.h"

#include <algorithm>
#include <cstdlib>
#include <set>

#include "engine/space.h"

namespace engine::senses {

namespace {

constexpr int kHuntRadius = 12, kRoamRadius = 22, kTeamXpRange = 15, kPlayerFloor = 10;
constexpr int64_t kDiedTicks = 10 * 60 * 20;  // Memory.DIED_TICKS

int dist(const Hot& a, const Hot& b) { return std::max(std::abs(a.x - b.x), std::abs(a.y - b.y)); }
int dist_at(const Hot& a, int x, int y) { return std::max(std::abs(a.x - x), std::abs(a.y - y)); }

std::string side_group(const std::string& s) {
    if (s == "concord" || s == "host") return s;
    return s == "unsworn" ? "renegade" : "";
}
std::string group_of(const World& w, const Hot& h) {
    if (h.kind != Kind::Npc) return side_group(h.side >= 0 ? w.sides.name(h.side) : std::string());
    return side_group(h.faction >= 0 ? w.factions.name(h.faction) : std::string());
}
bool mates(const Hot& a, const Hot& b) { return a.group >= 0 && a.group == b.group; }

const Hot* row_of(const Area& ar, int64_t id) {
    auto it = ar.z->slot.find(int32_t(id));
    if (it == ar.z->slot.end() || !ar.z->hot[size_t(it->second)].live) return nullptr;
    return &ar.z->hot[size_t(it->second)];
}
bool safe_at(const Area& ar, int x, int y) {
    if (x < 0 || y < 0 || x >= ar.env->width || y >= ar.env->height) return false;
    return (ar.env->flags[size_t(y) * size_t(ar.env->width) + size_t(x)] & kSafe) != 0;
}

// World._claimed_by_other(creature, pc)
bool claimed_by_other(const Area& ar, const Hot& creature, const Hot& pc) {
    if (creature.claimed_by < 0 || creature.claimed_by == pc.id) return false;
    const Hot* owner = row_of(ar, creature.claimed_by);
    if (owner == nullptr || !owner->alive || dist(*owner, creature) > 12) return false;
    if (enemies(*ar.w, *owner, pc) || mates(*owner, pc)) return false;
    return owner->hp * 2 >= owner->max_hp;
}


}  // namespace

bool is_character(const Hot& h) { return h.kind != Kind::Npc; }

bool enemies(const World& w, const Hot& a, const Hot& b) {
    const std::string ga = group_of(w, a), gb = group_of(w, b);
    return !ga.empty() && !gb.empty() && ga != gb;
}

bool can_harm(const Area& ar, size_t ia, size_t ib) {
    const Hot& a = ar.z->hot[ia];
    const Hot& b = ar.z->hot[ib];
    if (a.id == b.id) return false;
    const bool ca = is_character(a), cb = is_character(b);
    if (ca && cb) {
        if (a.ghost || b.ghost || ar.beginner) return false;
        if (b.kind == Kind::Player && b.level < kPlayerFloor) return false;
        if (a.kind == Kind::Player && !a.safe_mode) return true;
        if (mates(a, b)) return false;
        const std::string ga = group_of(*ar.w, a), gb = group_of(*ar.w, b);
        if (ga == "renegade") return true;
        if (ga == "host" && a.kind == Kind::Adventurer) return !gb.empty();
        return !gb.empty() && gb != ga;
    }
    if (!ca && !cb) return a.faction >= 0 && b.faction >= 0 && enemies(*ar.w, a, b);
    const Hot& npc = ca ? b : a;
    const Hot& pc = ca ? a : b;
    if (ca && npc.faction < 0 && claimed_by_other(ar, npc, pc)) return false;
    if (npc.faction >= 0) return enemies(*ar.w, npc, pc) || (ca && pc.kind == Kind::Player && !pc.safe_mode);
    return npc.hostile;
}

bool peaceful(const Area& ar, size_t ia, size_t ib) {
    const Hot& a = ar.z->hot[ia];
    const Hot& b = ar.z->hot[ib];
    if (!(safe_at(ar, a.x, a.y) || safe_at(ar, b.x, b.y))) return false;
    if (is_character(a) && is_character(b)) return true;
    if (ar.env->side == "concord" || ar.env->side == "host") return !enemies(*ar.w, a, b);
    return true;
}

namespace {

// Senses.insert_nearest: sorted by distance from (x, y), then by id.
void insert_nearest(const Area& ar, std::vector<int32_t>& list, const Hot& c, int x, int y, int d) {
    size_t i = list.size();
    while (i > 0) {
        const Hot& o = *row_of(ar, list[i - 1]);
        const int od = dist_at(o, x, y);
        if (od < d || (od == d && o.id < c.id)) break;
        --i;
    }
    list.insert(list.begin() + std::ptrdiff_t(i), c.id);
}

}  // namespace

std::vector<int32_t> foes_on(const Area& ar, size_t row) {
    const Hot& e = ar.z->hot[row];
    std::vector<int32_t> seen, found;
    ar.rt->grid.near(ar.rt->grid_id, e.x, e.y, 8, 2 | 4 | 8, seen);  // SOLDIERS | CREATURES | FOLK
    for (int32_t id : seen)
        if (const Hot* c = row_of(ar, id))
            if (c->target_id == e.id) insert_nearest(ar, found, *c, e.x, e.y, dist(*c, e));
    return found;
}

Look look(const Area& ar, size_t row) {
    const Zone& z = *ar.z;
    const Hot& e = z.hot[row];
    const Warm& em = z.warm[row];
    Look out;
    int ally_foe_d = 0, prey_d = 0;
    std::vector<int32_t> cands;
    std::set<int64_t> taken;
    // Memory.level_cap: where it died lately, nothing as strong as what killed it (F5).
    int64_t cap = int64_t(1) << 30;
    if (const json::Value* mind = z.cold[row].saved.find("mind"))
        if (const json::Value* state = mind->find("state"))
            if (const json::Value* died = state->find("died_at"))
            if (died->type == json::Value::Type::Object) {
                const json::Value* dz = died->find("zone");
                const json::Value* dt = died->find("tick");
                const json::Value* dl = died->find("level");
                const bool here = dz != nullptr && dz->type == json::Value::Type::String && dz->s == z.name;
                const int64_t at = dt != nullptr && dt->type == json::Value::Type::Int ? dt->i : 0;
                if (here && ar.env->tick - at < kDiedTicks) cap = (dl != nullptr && dl->type == json::Value::Type::Int ? dl->i : 0) - 1;
            }
    const int64_t top = std::min<int64_t>(e.level + 2, cap);
    double greedy = 0.5;
    if (const json::Value* mind = z.cold[row].saved.find("mind"))
        if (const json::Value* g = mind->find("greedy"))
            greedy = g->type == json::Value::Type::Int ? double(g->i) : g->d;
    std::vector<int32_t> seen;
    ar.rt->grid.near(ar.rt->grid_id, e.x, e.y, kHuntRadius, 15, seen);
    for (int32_t id : seen) {
        const Hot* cp = row_of(ar, id);
        if (cp == nullptr || cp->id == e.id) continue;
        const Hot& c = *cp;
        const size_t ci = size_t(z.slot.at(c.id));
        const int d = dist(c, e);
        if (is_character(c)) {
            if (c.ghost || c.hidden || d > 10) continue;
            if (c.target_id >= 0 && c.alive && !mates(c, e) && !enemies(*ar.w, c, e)) taken.insert(c.target_id);
            if (mates(c, e)) {
                ++out.allies;
                continue;
            }
            const bool harms = can_harm(ar, row, ci) && !peaceful(ar, row, ci);
            const int64_t* th = em.threat.find(c.id);
            if (harms && th != nullptr && *th > 0 && d <= 8) insert_nearest(ar, out.foes, c, e.x, e.y, d);
            else if (harms) insert_nearest(ar, out.enemies, c, e.x, e.y, d);
            if (can_harm(ar, ci, row)) ++out.hostiles;
            else if (!enemies(*ar.w, c, e)) ++out.allies;
            continue;
        }
        if (c.target_id == e.id) {
            if (d <= 8) insert_nearest(ar, out.foes, c, e.x, e.y, d);
            continue;
        }
        if (c.target_id >= 0 && d <= 8) {
            const Hot* ally = out.ally_foe >= 0 ? row_of(ar, out.ally_foe) : nullptr;
            if (ally == nullptr || d < ally_foe_d || (d == ally_foe_d && c.id < ally->id)) {
                const Hot* victim = row_of(ar, c.target_id);
                if (victim != nullptr && victim->id != e.id && is_character(*victim) && (!enemies(*ar.w, *victim, e) || mates(*victim, e)) &&
                    can_harm(ar, row, ci)) {
                    out.ally_foe = c.id;
                    ally_foe_d = d;
                }
            }
        }
        if (c.hostile && c.faction < 0 && c.level <= top && c.level >= e.level - 8)
            if (std::max(std::abs(c.x - e.home_x), std::abs(c.y - e.home_y)) <= kRoamRadius && !safe_at(ar, c.x, c.y) && can_harm(ar, row, ci)) cands.push_back(c.id);
    }
    // The nearest fitting creature nobody friendly is going for.
    for (int32_t id : cands) {
        if (id != e.target_id && taken.count(id)) continue;
        const Hot& c = *row_of(ar, id);
        const int d = dist(c, e);
        const Hot* best = out.prey >= 0 ? row_of(ar, out.prey) : nullptr;
        if (best == nullptr || d < prey_d || (d == prey_d && c.id < best->id)) {
            out.prey = c.id;
            prey_d = d;
        }
    }
    // Senses.pile_for: any pile within 5 tiles; a death bag within 8 only for the greedy; one still someone else's kill, never.
    int best_d = 999;
    for (const Pile& p : z.ground) {
        const int d = std::max(std::abs(p.x - e.x), std::abs(p.y - e.y));
        if (d > 8) continue;
        if (p.bag && greedy <= 0.5) continue;
        if (p.owner >= 0 && p.owner != e.id && ar.env->tick < p.owned_until) continue;  // World.loot_owned_by_other
        if (const Hot* owner = row_of(ar, p.owner))
            if (mates(*owner, e) && std::max(std::abs(owner->x - p.x), std::abs(owner->y - p.y)) <= kTeamXpRange) continue;
        if (d > (p.bag ? 8 : 5)) continue;
        if (d < best_d || (d == best_d && (p.y < out.pile_y || (p.y == out.pile_y && p.x < out.pile_x)))) {
            out.pile_x = p.x;
            out.pile_y = p.y;
            best_d = d;
        }
    }
    return out;
}

}  // namespace engine::senses
