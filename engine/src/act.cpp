#include "engine/act.h"

#include <algorithm>
#include <cstdlib>
#include <cstring>

namespace engine::act {

using calls::split;
using json::Value;

namespace {

int64_t I(const Value* v, int64_t def) {
    if (v == nullptr) return def;
    if (v->type == Value::Type::Int) return v->i;
    if (v->type == Value::Type::Double) return int64_t(v->d);
    return def;
}
bool B(const Value* v, bool def) { return v != nullptr && v->type == Value::Type::Bool ? v->b : def; }
std::string S(const Value* v) { return v != nullptr && v->type == Value::Type::String ? v->s : std::string(); }
int64_t num(const std::string& s) { return std::strtoll(s.c_str(), nullptr, 10); }
int64_t dist(int64_t ax, int64_t ay, int64_t bx, int64_t by) { return std::max(std::llabs(ax - bx), std::llabs(ay - by)); }
std::string str(int64_t v) { return std::to_string(v); }

constexpr int64_t DIRS[4][2] = {{0, -1}, {0, 1}, {-1, 0}, {1, 0}};

struct Ctx {
    calls::Log& log;
    const Consts& k;
    const Errands& errands;
    int64_t tick;
    Body& e;
};

// A walk's answer `ok/x/y/hx/hy/path_fails/blocked_ticks`.
bool take_walk(Body& e, const std::string& value) {
    auto v = split(value, '/');
    if (v.size() != 7) return false;
    e.x = num(v[1]);
    e.y = num(v[2]);
    e.heading_x = num(v[3]);
    e.heading_y = num(v[4]);
    e.path_fails = num(v[5]);
    e.blocked_ticks = num(v[6]);
    return v[0] == "1";
}

bool toward(Ctx& c, int64_t gx, int64_t gy, int64_t radius, bool onto) {
    return take_walk(c.e, c.log.call("steer", "toward," + str(gx) + "," + str(gy) + "," + str(radius) + "," + (onto ? "1" : "0")));
}
bool away(Ctx& c, int64_t fx, int64_t fy) { return take_walk(c.e, c.log.call("steer", "away," + str(fx) + "," + str(fy))); }

// Act.step_toward.
void step_toward(Ctx& c, int64_t gx, int64_t gy, bool onto) {
    toward(c, gx, gy, std::min(c.k.hunt + 6, dist(c.e.x, c.e.y, gx, gy) + 6), onto);
}

// Steer.keep_range.
bool keep_range(Ctx& c, int64_t ax, int64_t ay, int64_t lo, int64_t hi) {
    const int64_t d = dist(c.e.x, c.e.y, ax, ay);
    if (d < lo) return away(c, ax, ay);
    if (d > hi) return toward(c, ax, ay, d + 6, false);
    return false;
}

std::string ask(Ctx& c, const std::string& name, const std::string& args = "") { return c.log.call("ask", args.empty() ? name : name + "," + args); }

int flee(Ctx& c) {
    const std::string foe = ask(c, "foe");
    if (foe == "-" || foe.empty()) {
        c.e.next = "rest";
        return HANDOVER;
    }
    auto p = split(foe, '/');
    away(c, num(p[0]), num(p[1]));
    return RUNNING;
}

int loot(Ctx& c) {
    const std::string ground = ask(c, "loot_ground");
    if (ground == "-" || ground.empty()) return DONE;
    if (c.e.x == c.e.loot_x && c.e.y == c.e.loot_y) {
        const bool was_bag = ground == "b";
        const bool got = c.log.call("pickup", "") == "1";
        if (got && was_bag) c.log.call("say", "loot_bag");
        return DONE;
    }
    step_toward(c, c.e.loot_x, c.e.loot_y, true);
    return RUNNING;
}

int roam(Ctx& c) {
    if (c.tick < c.e.move_at) return RUNNING;
    const double roll = c.log.dice.unit();
    const int64_t bits = num(ask(c, "per_step"));
    double step;
    std::memcpy(&step, &bits, sizeof step);
    if (roll > step) return RUNNING;
    const int k = int(c.log.dice.between(0, 3));
    if (dist(c.e.x + DIRS[k][0], c.e.y + DIRS[k][1], c.e.home_x, c.e.home_y) <= c.k.roam) {
        auto v = split(c.log.call("move", str(c.e.id) + "," + str(DIRS[k][0]) + "," + str(DIRS[k][1])), '/');
        if (v.size() == 5) {
            c.e.x = num(v[1]);
            c.e.y = num(v[2]);
            c.e.heading_x = num(v[3]);
            c.e.heading_y = num(v[4]);
        }
    }
    return RUNNING;
}

// `x/y/moved_tick` of the leader, or "-" (none, or in another zone).
int follow_slot(Ctx& c) {
    const std::string l = ask(c, "leader");
    if (l == "-" || l.empty()) return DONE;
    auto p = split(l, '/');
    if (dist(c.e.x, c.e.y, num(p[0]), num(p[1])) > 2) {
        toward(c, num(p[0]), num(p[1]), 20, false);
        return RUNNING;
    }
    return c.tick - num(p[2]) < 10 ? RUNNING : DONE;
}

int stay(Ctx& c) {
    const std::string l = ask(c, "leader");
    if (l == "-" || l.empty()) return DONE;
    auto p = split(l, '/');
    return dist(c.e.x, c.e.y, num(p[0]), num(p[1])) >= 3 ? DONE : RUNNING;
}

int follow_out(Ctx& c) {
    const std::string lz = ask(c, "leader_zone");
    if (lz == "-" || lz.empty()) return DONE;
    const size_t plus = lz.rfind('+');
    const std::string there = lz.substr(0, plus), here = lz.substr(plus + 1);
    if (there.empty() || there == here) return DONE;
    int64_t ex = -1, ey = -1;
    const std::string listed = ask(c, "exits_to", there);
    if (listed != "-" && !listed.empty()) {
        for (const auto& item : split(listed, '+')) {
            auto p = split(item, '/');
            const int64_t ax = num(p[0]), ay = num(p[1]);
            if (ex < 0) {
                ex = ax;
                ey = ay;
                continue;
            }
            const int64_t da = dist(c.e.x, c.e.y, ax, ay), db = dist(c.e.x, c.e.y, ex, ey);
            if (da < db || (da == db && (ay < ey || (ay == ey && ax < ex)))) {
                ex = ax;
                ey = ay;
            }
        }
    }
    if (ex < 0) {
        auto w = split(ask(c, "way_toward", there), '/');
        if (w.size() != 3 || w[2] != "1") return FAILED;
        ex = num(w[0]);
        ey = num(w[1]);
    }
    // Beside the exit, across; exit tiles themselves are never stepped on.
    if (dist(c.e.x, c.e.y, ex, ey) <= 1) {
        auto p = split(c.log.call("move_zone", str(ex) + "," + str(ey)), '/');
        if (p.size() == 2) {
            c.e.x = num(p[0]);
            c.e.y = num(p[1]);
            c.e.home_x = c.e.x;  // World.move_to_zone: it makes its home where it lands
            c.e.home_y = c.e.y;
        }
        return DONE;
    }
    toward(c, ex, ey, std::min(dist(c.e.x, c.e.y, ex, ey) + 6, int64_t(60)), false);
    return RUNNING;
}

int invite(Ctx& c) {
    Body& e = c.e;
    const int64_t them_id = e.has_invitee ? e.invitee : -1;
    e.has_invitee = false;
    const std::string info = ask(c, "invitee");
    if (info == "-" || info.empty()) return FAILED;
    auto p = split(info, '/');  // kind/alive/last_fight/question/invite/group/gsize
    const bool alive = p[1] == "1";
    const int64_t last_fight = num(p[2]), group = num(p[5]), gsize = num(p[6]);
    if (!alive || e.group >= 0) return FAILED;
    auto try_soon = [&]() {
        e.has_asked_at = true;
        e.asked_at = c.tick - c.k.ask_every + 400;
        const int64_t at = c.tick - c.k.ask_again + 400;
        for (auto& kv : e.asked)
            if (kv.first == them_id) {
                kv.second = at;
                return FAILED;
            }
        e.asked.push_back({them_id, at});
        return FAILED;
    };
    auto say = [&](int64_t who, const std::string& situation) { c.log.call("say", str(who) + "," + situation); };
    if (p[0] == "player") {
        if (p[3] == "1" || c.tick - last_fight < c.k.invite_calm || p[4] == "1") return try_soon();
        if (gsize >= 4) return try_soon();  // Data.TEAM_MAX
        say(e.id, "team_ask");
        c.log.call("set_invite", str(them_id) + "," + str(e.id) + "," + str(c.tick + c.k.invite_ticks));
        return DONE;
    }
    say(e.id, "team_ask");
    auto w = split(ask(c, "willing"), '/');  // score bits / reason
    const int64_t bits = num(w[0]);
    double score;
    std::memcpy(&score, &bits, sizeof score);
    if (score < 0.35) {  // Data.TEAM_ACCEPT
        say(them_id, "team_no_" + (w.size() > 1 ? w[1] : std::string()));
        return DONE;
    }
    if (group >= 0) {
        c.log.call("join", str(group) + "," + str(e.id));
        e.group = group;
    } else {
        e.group = num(c.log.call("form", str(e.id) + "," + str(them_id)));  // Group.form's new team
    }
    say(them_id, "team_yes");
    return DONE;
}

int guard(Ctx& c) {
    const std::string g = ask(c, "guard");
    if (g == "-" || g.empty()) return DONE;
    auto p = split(g, '/');  // at.x/at.y/until/safe.x/safe.y
    int64_t sx = num(p[0]), sy = num(p[1]);
    if (c.tick >= num(p[2])) {
        sx = num(p[3]);
        sy = num(p[4]);
    }
    if (dist(c.e.x, c.e.y, sx, sy) > 2) toward(c, sx, sy, std::min(dist(c.e.x, c.e.y, sx, sy) + 6, int64_t(40)), false);
    return RUNNING;
}

int hold_here(Ctx& c) {
    if (!c.e.has_hold) return DONE;
    if (dist(c.e.x, c.e.y, c.e.hold_x, c.e.hold_y) > 1) toward(c, c.e.hold_x, c.e.hold_y, 20, true);
    return RUNNING;
}

int return_home(Ctx& c) {
    Body& e = c.e;
    // Home out of reach: it makes camp where it is. Three failed searches in a row make it give up.
    if (dist(e.x, e.y, e.home_x, e.home_y) <= c.k.roam / 2 || e.path_fails >= 3) {
        if (e.path_fails >= 3) {
            e.home_x = e.x;
            e.home_y = e.y;
        }
        e.path_fails = 0;
        e.blocked_ticks = 0;
        return DONE;
    }
    step_toward(c, e.home_x, e.home_y, true);
    return RUNNING;
}

int event(Ctx& c) {
    Body& e = c.e;
    const std::string t = ask(c, "event_target");
    if (t != "-" && !t.empty()) {
        auto p = split(t, '/');
        if (dist(e.x, e.y, num(p[1]), num(p[2])) <= c.k.hunt) {
            e.target_id = num(p[0]);
            e.next = "fight";
            return HANDOVER;
        }
    }
    auto s = split(ask(c, "event_spot"), '/');
    if (s[0] == "border") {
        const int64_t rx = num(s[1]), ry = num(s[2]), rw = num(s[3]), rh = num(s[4]);
        const bool inside = e.x >= rx && e.y >= ry && e.x < rx + rw && e.y < ry + rh;
        if (!inside) step_toward(c, rx + rw / 2, ry + rh / 2, true);
        return RUNNING;
    }
    const int64_t gx = num(s[1]), gy = num(s[2]);
    if (gx >= 0 && dist(e.x, e.y, gx, gy) > 2) step_toward(c, gx, gy, false);
    return RUNNING;
}

int town_trip(Ctx& c) {
    Body& e = c.e;
    if (e.errand.empty()) {
        e.has_task = false;
        e.next = "return_home";
        return HANDOVER;
    }
    if (!e.has_task) {  // Tasks.start
        e.has_task = true;
        e.wait_until = 0;
    }
    return SEE_TASK_LINE;
}

// Fight.tick.
// The answer of a blow, a shot or a cast: `ok/heading.x/heading.y` (it turns toward the target).
bool turned(Body& e, const std::string& value) {
    auto v = split(value, '/');
    if (v.size() != 3) return false;
    e.heading_x = num(v[1]);
    e.heading_y = num(v[2]);
    return v[0] == "1";
}

int fight(Ctx& c) {
    Body& e = c.e;
    const std::string tt = ask(c, "fight_target");
    if (tt == "-" || tt.empty()) {
        e.has_last_seen = false;
        return DONE;
    }
    auto tp = split(tt, '/');
    const int64_t tid = num(tp[0]), tx = num(tp[1]), ty = num(tp[2]);
    const int64_t dx = tx - e.x, dy = ty - e.y;
    const int64_t far = dist(e.x, e.y, tx, ty);
    const bool beside = std::llabs(dx) + std::llabs(dy) == 1;
    bool seen = beside, looked = beside;
    if (!beside) {
        if ((e.ztick + e.id) % c.k.sight_every == 0 || e.fight_seen_id != tid) {
            e.fight_seen = ask(c, "los") == "1";
            e.fight_seen_id = tid;
            looked = true;
        }
        seen = e.fight_seen;
    }
    if (seen && looked) {
        e.has_last_seen = true;
        e.last_seen[0] = tx;
        e.last_seen[1] = ty;
        e.last_seen[2] = c.tick;
        e.last_seen[3] = tid;
    } else if (e.has_last_seen && e.last_seen[3] == tid) {
        const int64_t sx = e.last_seen[0], sy = e.last_seen[1];
        if ((e.x == sx && e.y == sy) || c.tick - e.last_seen[2] > c.k.search_ticks) {
            e.has_last_seen = false;
            e.target_id = -1;
            return FAILED;
        }
        step_toward(c, sx, sy, true);
        return RUNNING;
    }
    const int64_t front_d = num(ask(c, "front_d"));
    const bool ranged = ask(c, "ranged") == "1";
    if (ranged) {
        if (front_d >= 0 && far <= front_d && c.tick >= e.move_at && keep_range(c, tx, ty, front_d + 1, 7)) return RUNNING;
        if (far < 2 && c.tick >= e.move_at && away(c, tx, ty)) return RUNNING;
        if (far <= 7 && seen) turned(e, c.log.call("shoot", str(tx) + "," + str(ty)));
        else step_toward(c, tx, ty, false);
        return RUNNING;
    }
    const std::string sp = ask(c, "spell");
    std::string spell;
    int64_t cost = 0, range = 0, reach = 0;
    if (sp != "-" && !sp.empty()) {
        auto p = split(sp, '/');
        spell = p[0];
        cost = num(p[1]);
        range = num(p[2]);
        reach = num(p[3]);
    }
    if (!spell.empty() && e.mana >= cost) {
        if (front_d >= 0 && far <= front_d && c.tick >= e.move_at && keep_range(c, tx, ty, front_d + 1, range)) return RUNNING;
        if (far < c.k.keep_away - 1 && c.tick >= e.move_at && away(c, tx, ty)) return RUNNING;
        if (far <= reach && seen) {
            const std::string opener = ask(c, "opener");
            bool ok = false;
            if (opener != "-" && !opener.empty()) ok = turned(e, c.log.call("cast", opener + "," + str(tx) + "," + str(ty)));
            if (opener == "-" || opener.empty() || !ok) turned(e, c.log.call("cast", spell + "," + str(tx) + "," + str(ty)));
        } else {
            step_toward(c, tx, ty, false);
        }
        return RUNNING;
    }
    if (beside) {
        e.heading_x = dx;
        e.heading_y = dy;
        turned(e, c.log.call("attack", ""));
    } else if (front_d > 1 && far - 1 <= front_d) {
        // Not ahead of the front: it waits for a front teammate to close.
    } else {
        step_toward(c, tx, ty, false);
    }
    return RUNNING;
}

// Errand.tick.
int errand(Ctx& c) {
    Body& e = c.e;
    if (e.errand.empty()) {
        // _pick: the next errand, by weight among the town's spots, dice and all.
        const std::string listed = ask(c, "town_spots");
        if (listed == "-" || listed.empty()) return RUNNING;
        struct Spot {
            std::string kind;
            char type;
            std::vector<std::pair<int64_t, int64_t>> tiles;
        };
        std::vector<Spot> spots;
        int64_t total = 0;
        for (const auto& item : split(listed, '+')) {
            auto p = split(item, '/');
            Spot s;
            s.kind = p[0];
            s.type = p[1][0];
            if (s.type == 'A') {
                const int64_t n = num(p[2]);
                for (int64_t i = 0; i < n; ++i) s.tiles.push_back({num(p[3 + 2 * i]), num(p[4 + 2 * i])});
            } else {
                s.tiles.push_back({num(p[2]), num(p[3])});
            }
            auto it = c.errands.find(s.kind);
            total += it == c.errands.end() ? 0 : it->second.weight;
            spots.push_back(s);
        }
        int64_t roll = c.log.dice.between(1, total);
        const Spot* pick = nullptr;
        for (const auto& s : spots) {
            roll -= c.errands.at(s.kind).weight;
            if (roll <= 0) {
                pick = &s;
                break;
            }
        }
        if (pick == nullptr) return RUNNING;  // (the rule would carry on with kind ""; the recording shows if it ever does)
        e.activity = "walk";
        e.blocked_ticks = 0;
        if (pick->type == 'D') {
            e.errand = pick->kind;  // Towns.book
            e.booked = c.tick;
            c.log.call("book", pick->kind);
            e.goal_x = pick->tiles[0].first;
            e.goal_y = pick->tiles[0].second;
        } else if (pick->type == 'A') {
            e.errand = pick->kind;
            const auto& t = pick->tiles[size_t(c.log.dice.between(0, int64_t(pick->tiles.size()) - 1))];
            e.goal_x = t.first;
            e.goal_y = t.second;
        } else {
            e.errand = pick->kind;
            const int k = int(c.log.dice.between(0, 3));
            const int64_t n = c.log.dice.between(1, 2);
            const int64_t gx = pick->tiles[0].first + DIRS[k][0] * n, gy = pick->tiles[0].second + DIRS[k][1] * n;
            e.goal_x = gx;
            e.goal_y = gy;
            if (!c.log.ask("goal_ok", str(gx) + "," + str(gy))) {
                e.goal_x = pick->tiles[0].first;
                e.goal_y = pick->tiles[0].second;
            }
        }
        return RUNNING;
    }
    if (e.wait_until > 0) {
        if (c.tick >= e.wait_until) {
            e.booked = -1;  // Towns.unbook
            c.log.call("unbook", "");
            e.wait_until = 0;
            e.errand.clear();
            e.errands_done += 1;
        }
        return RUNNING;
    }
    bool arrived = false;
    auto take = [&](const std::string& value) {
        auto v = split(value, '/');
        if (v.size() != 6) return false;
        e.x = num(v[1]);
        e.y = num(v[2]);
        e.heading_x = num(v[3]);
        e.heading_y = num(v[4]);
        e.blocked_ticks = num(v[5]);
        return v[0] == "1";
    };
    if (e.booked >= 0) {
        arrived = take(c.log.call("qwalk", ""));
    } else {
        take(c.log.call("swalk", str(e.goal_x) + "," + str(e.goal_y)));
        // A bench or the fountain taken by someone else: next to it will do.
        arrived = e.x == e.goal_x && e.y == e.goal_y;
        if (!arrived && dist(e.x, e.y, e.goal_x, e.goal_y) <= 1) arrived = c.log.ask("occupied", str(e.goal_x) + "," + str(e.goal_y));
    }
    if (arrived) {
        const Errand& er = c.errands.at(e.errand);
        e.wait_until = c.tick + c.log.dice.between(er.lo, er.hi) * 20;
        e.activity = "wait";
        if (c.log.dice.unit() < 0.15) c.log.call("say", "town");
    } else if (e.blocked_ticks > c.k.give_up) {
        e.booked = -1;  // Towns.unbook
        c.log.call("unbook", "");
        e.errand.clear();
        e.blocked_ticks = 0;
    }
    return RUNNING;
}

// What Reasoner.ACTIONS[next].ACTIVITY is.
std::string activity_of(const std::string& action) {
    static const std::map<std::string, std::string> names = {{"return_home", "return"}, {"follow_slot", "follow"}, {"follow_out", "cross"},
                                                              {"hold_here", "hold"},     {"town_trip", "town"}};
    auto it = names.find(action);
    return it == names.end() ? action : it->second;
}

}  // namespace

std::string Body::diff(const Body& o) const {
    std::string d;
    auto chk = [&](bool same, const char* name) {
        if (!same) d += std::string(d.empty() ? "" : ",") + name;
    };
    chk(id == o.id, "id");
    chk(x == o.x && y == o.y, "pos");
    chk(heading_x == o.heading_x && heading_y == o.heading_y, "heading");
    chk(activity == o.activity, "activity");
    chk(target_id == o.target_id, "target_id");
    chk(group == o.group, "group");
    chk(loot_x == o.loot_x && loot_y == o.loot_y, "loot_at");
    chk(home_x == o.home_x && home_y == o.home_y, "home");
    chk(path_fails == o.path_fails, "path_fails");
    chk(blocked_ticks == o.blocked_ticks, "blocked_ticks");
    chk(fight_seen == o.fight_seen, "fight_seen");
    chk(fight_seen_id == o.fight_seen_id, "fight_seen_id");
    chk(has_last_seen == o.has_last_seen && (!has_last_seen || std::equal(last_seen, last_seen + 4, o.last_seen)), "last_seen");
    chk(next == o.next, "next");
    chk(has_hold == o.has_hold && (!has_hold || (hold_x == o.hold_x && hold_y == o.hold_y)), "hold_at");
    chk(has_invitee == o.has_invitee && (!has_invitee || invitee == o.invitee), "invitee");
    chk(has_asked_at == o.has_asked_at && (!has_asked_at || asked_at == o.asked_at), "asked_at");
    chk(asked == o.asked, "asked");
    chk(errand == o.errand, "errand");
    chk(wait_until == o.wait_until, "wait_until");
    chk(booked == o.booked, "booked");
    chk(errands_done == o.errands_done, "errands_done");
    chk(goal_x == o.goal_x && goal_y == o.goal_y, "goal");
    chk(has_task == o.has_task, "has_task");
    return d;
}

Body body_from_json(const Value& v) {
    Body b;
    auto pair = [&](const char* key, int64_t& x, int64_t& y) {
        const Value* a = v.find(key);
        if (a != nullptr && a->type == Value::Type::Array && a->a.size() == 2) {
            x = I(&a->a[0], 0);
            y = I(&a->a[1], 0);
            return true;
        }
        return false;
    };
    b.id = I(v.find("id"), 0);
    pair("pos", b.x, b.y);
    pair("heading", b.heading_x, b.heading_y);
    b.move_at = I(v.find("move_at"), 0);
    b.activity = S(v.find("activity"));
    b.target_id = I(v.find("target_id"), -1);
    b.group = I(v.find("group"), -1);
    pair("loot_at", b.loot_x, b.loot_y);
    pair("home", b.home_x, b.home_y);
    b.path_fails = I(v.find("path_fails"), 0);
    b.blocked_ticks = I(v.find("blocked_ticks"), 0);
    b.fight_seen = B(v.find("fight_seen"), true);
    b.fight_seen_id = I(v.find("fight_seen_id"), -1);
    b.mana = I(v.find("mana"), 0);
    if (const Value* ls = v.find("last_seen"); ls != nullptr && ls->type == Value::Type::Array && ls->a.size() == 4) {
        b.has_last_seen = true;
        for (int i = 0; i < 4; ++i) b.last_seen[i] = I(&ls->a[size_t(i)], 0);
    }
    b.next = S(v.find("next"));
    b.has_hold = pair("hold_at", b.hold_x, b.hold_y);
    if (const Value* i = v.find("invitee"); i != nullptr && i->type == Value::Type::Int) {
        b.has_invitee = true;
        b.invitee = i->i;
    }
    if (const Value* i = v.find("asked_at"); i != nullptr && i->type == Value::Type::Int) {
        b.has_asked_at = true;
        b.asked_at = i->i;
    }
    if (const Value* a = v.find("asked"); a != nullptr && a->type == Value::Type::Array)
        for (const auto& p : a->a) b.asked.push_back({I(&p.a[0], 0), I(&p.a[1], 0)});
    b.errand = S(v.find("errand"));
    b.wait_until = I(v.find("wait_until"), 0);
    b.booked = I(v.find("booked"), -1);
    b.errands_done = I(v.find("errands_done"), 0);
    pair("goal", b.goal_x, b.goal_y);
    b.has_task = B(v.find("has_task"), false);
    b.ztick = I(v.find("ztick"), 0);
    return b;
}

std::string check_consts(const Consts& c, const Value& k) {
    const std::vector<std::pair<const char*, int64_t>> want = {
        {"hunt", c.hunt}, {"roam", c.roam}, {"keep_away", c.keep_away}, {"search_ticks", c.search_ticks}, {"sight_every", c.sight_every},
        {"invite_ticks", c.invite_ticks}, {"ask_every", c.ask_every}, {"ask_again", c.ask_again}, {"invite_calm", c.invite_calm},
        {"keep_steps", c.keep_steps}, {"give_up", c.give_up}};
    for (const auto& w : want)
        if (I(k.find(w.first), -999999) != w.second) return w.first;
    return "";
}

Errands errands_from(const Value& table) {
    Errands out;
    for (const auto& kv : table.o) {
        Errand e;
        e.weight = I(kv.second.find("weight"), 0);
        if (const Value* s = kv.second.find("stay"); s != nullptr && s->a.size() == 2) {
            e.lo = I(&s->a[0], 0);
            e.hi = I(&s->a[1], 0);
        }
        out[kv.first] = e;
    }
    return out;
}

int run(const std::string& action, calls::Log& log, const Consts& k, const Errands& errands, int64_t tick, Body& e) {
    Ctx c{log, k, errands, tick, e};
    int result = RUNNING;
    if (action == "fight") result = fight(c);
    else if (action == "flee") result = flee(c);
    else if (action == "loot") result = loot(c);
    else if (action == "town_trip") result = town_trip(c);
    else if (action == "return_home") result = return_home(c);
    else if (action == "rest" || action == "idle") result = RUNNING;
    else if (action == "event") result = event(c);
    else if (action == "follow_slot") result = follow_slot(c);
    else if (action == "follow_out") result = follow_out(c);
    else if (action == "invite") result = invite(c);
    else if (action == "guard") result = guard(c);
    else if (action == "stay") result = stay(c);
    else if (action == "hold_here") result = hold_here(c);
    else if (action == "errand") return errand(c);  // the townsperson's: no dispatch
    else result = roam(c);
    finish(e, result);
    return result;
}

void finish(Body& e, int result) {
    if (result == DONE || result == FAILED) {
        e.activity.clear();
    } else if (result == HANDOVER) {
        e.activity = activity_of(e.next);
        e.next.clear();
    }
}

std::string action_name(const std::string& activity) {
    static const std::map<std::string, std::string> names = {{"town", "town_trip"}, {"return", "return_home"}, {"follow", "follow_slot"},
                                                              {"cross", "follow_out"}, {"hold", "hold_here"}};
    if (activity == "fight" || activity == "flee" || activity == "loot" || activity == "rest" || activity == "event" || activity == "invite" ||
        activity == "guard" || activity == "stay")
        return activity;
    auto it = names.find(activity);
    return it == names.end() ? "roam" : it->second;
}

}  // namespace engine::act
