#include "engine/team.h"

#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <map>
#include <optional>

namespace engine::team {

using json::Value;

namespace {

constexpr int64_t TEAM_MAX = 4;
constexpr double TEAM_ACCEPT = 0.35, ASK_ANYONE = 0.85;
constexpr int64_t LEVEL_FULL = 3, LEVEL_NONE = 10, GONE_TICKS = 5 * 60 * 20, BAND_TICKS = 60 * 20, BAND_GAP = 8, MEMORY_LEAVE = -40,
                  LEAVING_TICKS = 10 * 60 * 20, ASK_CALM = 100, ASK_LEVELS = 5, ASK_LIKED = 10, ASK_AGAIN = 10 * 60 * 20, FOCUS_HIT = 100,
                  POTIONS_SAY = 5 * 60 * 20, GUARD_TICKS = 60 * 20;

const Value NONE;

const Value& at(const Value& v, const char* key) {
    const Value* x = v.find(key);
    return x != nullptr ? *x : NONE;
}
int64_t I(const Value& v, const char* key, int64_t def = 0) {
    const Value& x = at(v, key);
    return x.type == Value::Type::Int ? x.i : (x.type == Value::Type::Double ? int64_t(x.d) : def);
}
bool B(const Value& v, const char* key) {
    const Value& x = at(v, key);
    return x.type == Value::Type::Bool && x.b;
}
std::string S(const Value& v, const char* key) {
    const Value& x = at(v, key);
    return x.type == Value::Type::String ? x.s : std::string();
}
bool is_null(const Value& v) { return v.type == Value::Type::Null; }
double bits(int64_t b) {
    double d;
    std::memcpy(&d, &b, sizeof d);
    return d;
}
int64_t to_bits(double d) {
    int64_t b;
    std::memcpy(&b, &d, sizeof b);
    return b;
}
double F(const Value& v, const char* key) { return bits(I(v, key)); }
double clampf(double x, double lo, double hi) { return x < lo ? lo : (x > hi ? hi : x); }
int64_t dist(int64_t ax, int64_t ay, int64_t bx, int64_t by) { return std::max(std::llabs(ax - bx), std::llabs(ay - by)); }

// [[id, value], ...] of a body's people or asked.
std::optional<int64_t> pair_of(const Value& list, int64_t id) {
    for (const auto& p : list.a)
        if (p.a.at(0).i == id) return p.a.at(1).i;
    return std::nullopt;
}
int64_t memory_value(const Value& body, int64_t other) { return pair_of(at(body, "people"), other).value_or(0); }

bool is_character(const Value& b) { return S(b, "kind") == "player" || S(b, "kind") == "adventurer"; }
std::string team_side(const std::string& side) { return side == "concord" ? "concord" : "ash"; }
bool can_team(const Value& a, const Value& b) {
    return I(a, "id") != I(b, "id") && is_character(a) && is_character(b) && team_side(S(a, "side")) == team_side(S(b, "side"));
}

void check_k(const Value& in, std::vector<std::string>& errors) {
    const Value& k = at(in, "k");
    if (is_null(k)) return;
    const std::map<std::string, int64_t> want = {{"team_max", TEAM_MAX}, {"team_accept", to_bits(TEAM_ACCEPT)}, {"level_full", LEVEL_FULL},
        {"guard_ticks", GUARD_TICKS}, {"level_none", LEVEL_NONE}, {"gone_ticks", GONE_TICKS}, {"band_ticks", BAND_TICKS}, {"band_gap", BAND_GAP}, {"memory_leave", MEMORY_LEAVE},
        {"leaving_ticks", LEAVING_TICKS}, {"ask_calm", ASK_CALM}, {"ask_levels", ASK_LEVELS}, {"ask_liked", ASK_LIKED}, {"ask_again", ASK_AGAIN},
        {"ask_anyone", to_bits(ASK_ANYONE)}, {"focus_hit", FOCUS_HIT}, {"potions_say", POTIONS_SAY}};
    for (const auto& kv : want)
        if (I(k, kv.first.c_str(), INT64_MIN) != kv.second) errors.push_back("constant " + kv.first + " differs from group.gd");
}

std::string opt(const std::optional<int64_t>& v) { return v ? std::to_string(*v) : "-"; }
std::optional<int64_t> opt_of(const Value& v, const char* key) {
    const Value& x = at(v, key);
    if (x.type == Value::Type::Int) return x.i;
    return std::nullopt;
}

std::string willing(const Value& in) {
    const Value& asker = at(in, "asker");
    const Value& them = at(in, "them");
    auto out = [](double score, const char* reason) { return std::to_string(to_bits(score)) + "," + reason; };
    if (!can_team(asker, them)) return out(0.0, "side");
    if (I(them, "group", -1) >= 0) return out(0.0, "taken");
    if (I(in, "asker_team", -1) >= TEAM_MAX) return out(0.0, "full");
    const std::string act = S(them, "activity");
    if (act == "flee" || act == "town") return out(0.0, "busy");
    const int64_t se = I(them, "session_end", -1);
    if (se >= 0 && se - I(in, "tick") < LEAVING_TICKS) return out(0.0, "leaving");
    const int64_t gap = std::llabs(I(asker, "level") - I(them, "level"));
    const double level_term = clampf(double(LEVEL_NONE - gap) / double(LEVEL_NONE - LEVEL_FULL), 0.0, 1.0);
    const double memory_term = clampf(1.0 + double(memory_value(them, I(asker, "id"))) / 100.0, 0.0, 2.0);
    const double sociable = F(them, "sociable");
    const char* reason = "sociable";
    double low = sociable;
    if (level_term < low) {
        reason = "level";
        low = level_term;
    }
    if (memory_term < low) reason = "memory";
    return out(sociable * level_term * memory_term, reason);
}

std::string invitee(const Value& in) {
    const Value& e = at(in, "e");
    const int64_t tick = I(in, "tick");
    const Value* best = nullptr;
    int64_t best_d = 0;
    for (const auto& c : at(in, "near").a) {
        if (I(c, "id") == I(e, "id") || !B(c, "alive") || B(c, "ghost") || !can_team(e, c)) continue;
        const std::string act = S(c, "activity");
        if (std::llabs(I(c, "level") - I(e, "level")) > ASK_LEVELS || act == "fight" || act == "flee" || act == "town") continue;
        if (tick - I(c, "last_fight") < ASK_CALM) continue;
        if (I(c, "group", -1) >= 0) {
            const Value& t = at(c, "team");
            if (!B(t, "exists") || I(t, "leader") != I(c, "id") || I(t, "size") >= TEAM_MAX) continue;
        }
        if (memory_value(e, I(c, "id")) < ASK_LIKED && F(e, "sociable") < ASK_ANYONE) continue;
        auto asked = pair_of(at(e, "asked"), I(c, "id"));
        if (asked && tick - *asked < ASK_AGAIN) continue;
        const int64_t d = dist(I(c, "x"), I(c, "y"), I(e, "x"), I(e, "y"));
        if (best == nullptr || d < best_d || (d == best_d && I(c, "id") < I(*best, "id"))) {
            best = &c;
            best_d = d;
        }
    }
    return std::to_string(best != nullptr ? I(*best, "id") : -1);
}

std::string intent_of(const Value& in) {
    if (S(in, "leader_kind") == "player") return "hunt";
    const double rest_below = F(in, "rest_below");
    bool hurt = false, fighting = false;
    int64_t needy = 0, here = 0;
    for (const auto& m : at(in, "members").a) {
        if (!B(m, "here") || !B(m, "alive")) continue;
        ++here;
        if (S(m, "activity") == "fight") fighting = true;
        if (double(I(m, "hp")) < double(I(m, "max_hp")) * rest_below) hurt = true;
        if (B(m, "needs_town")) ++needy;
    }
    if (hurt && !fighting) return "rest";
    if (here > 0 && needy * 2 >= here) return "resupply";
    return "hunt";
}

std::string member_notes(const Value& in, calls::Log& log) {
    const int64_t tick = I(in, "tick");
    bool resting = B(in, "team_resting");
    std::optional<int64_t> short_since = opt_of(in, "short_since"), said = opt_of(in, "potions_said");
    if (resting && double(I(in, "hp")) >= double(I(in, "max_hp")) * F(in, "rest_until")) {
        resting = false;
        log.call("tell", "team_ready");
    }
    const bool short_of = I(in, "red") < std::max<int64_t>(2, I(in, "kit_red") / 3);
    if (short_of && !B(in, "safe")) {
        if (!short_since) short_since = tick;
        if (tick - said.value_or(-POTIONS_SAY) >= POTIONS_SAY) {
            said = tick;
            log.call("tell", "team_potions");
        }
    } else if (!short_of) {
        short_since.reset();
    }
    return std::string(resting ? "1" : "0") + "," + opt(short_since) + "," + opt(said);
}

std::string check_leave(const Value& in, calls::Log& log) {
    const Value& e = at(in, "e");
    const int64_t tick = I(in, "tick");
    int64_t group = I(e, "group", -1);
    std::optional<int64_t> gone = opt_of(in, "gone_since"), band_since = opt_of(in, "band_since");
    auto fmt = [&](bool left) { return std::string(left ? "1" : "0") + "," + std::to_string(group) + "," + opt(gone) + "," + opt(band_since); };
    auto left_for = [&](const char* why) {
        log.call("leave", why);
        group = -1;
        gone.reset();
        band_since.reset();
        return fmt(true);
    };
    const Value& team = at(in, "team");
    if (is_null(team)) {
        group = -1;
        return fmt(true);
    }
    if (I(team, "leader") == I(e, "id")) return fmt(false);
    const Value& leader = at(in, "leader");
    if (is_null(leader) || !B(leader, "alive")) {
        const int64_t since = gone.value_or(tick);
        gone = since;
        if (tick - since >= GONE_TICKS) return left_for("gone");
        return fmt(false);
    }
    gone.reset();
    if (!can_team(leader, e)) return left_for("side");
    if (memory_value(e, I(leader, "id")) < MEMORY_LEAVE) return left_for("memory");
    const Value& band = at(in, "band");
    const int64_t lo = is_null(band) ? 0 : band.a.at(0).i, hi = is_null(band) ? 0 : band.a.at(1).i;
    const int64_t level = I(e, "level");
    if ((lo != 0 || hi != 0) && (level < lo - BAND_GAP || level > hi + BAND_GAP)) {
        const int64_t since = band_since.value_or(tick);
        band_since = since;
        if (tick - since >= BAND_TICKS) return left_for("band");
    } else {
        band_since.reset();
    }
    return fmt(false);
}

std::string leave(const Value& in, calls::Log& log) {
    const Value& e = at(in, "e");
    const int64_t tick = I(in, "tick");
    int64_t session_end = I(e, "session_end", -1);
    bool go_home = B(in, "go_home");
    int64_t group = -1;
    auto fmt = [&](const std::string& team) {
        return team + "/" + std::to_string(group) + "," + std::to_string(session_end) + "," + std::to_string(go_home ? 1 : 0);
    };
    const Value& team = at(in, "team");
    if (is_null(team)) return fmt("-");
    std::vector<int64_t> members, players;
    for (const auto& m : at(team, "members").a) members.push_back(m.i);
    for (const auto& p : at(in, "players").a) players.push_back(p.i);
    const int64_t id = I(e, "id");
    auto it = std::find(members.begin(), members.end(), id);
    if (it != members.end()) members.erase(it);
    const std::string why = S(in, "why");
    const bool adventurer = S(e, "kind") == "adventurer";
    if (!players.empty() && adventurer && B(in, "has_line"))
        for (int64_t pl : players) log.call("emit_leave", std::to_string(pl) + "," + why);
    const Value& from = at(in, "from_zone");
    if (adventurer && !is_null(from) && why != "session" && from.s != S(in, "zone_now")) {
        session_end = tick;
        go_home = true;
    }
    int64_t leader = I(team, "leader");
    if (members.size() <= 1) return fmt("-");
    if (leader == id) {
        int64_t next = members[0];
        std::vector<int64_t> left_players;
        for (int64_t pl : players)
            if (pl != id) left_players.push_back(pl);
        if (!left_players.empty()) next = left_players[0];
        leader = next;
    }
    std::string list;
    for (int64_t m : members) list += (list.empty() ? "" : ",") + std::to_string(m);
    return fmt(std::to_string(leader) + ":" + list);
}

std::string update(const Value& in) {
    const Value& leader = at(in, "leader");
    if (is_null(leader)) return "-";
    const Value& team = at(in, "team");
    const int64_t tick = I(in, "tick");
    const std::string intent = intent_of(at(in, "intent"));
    bool guard = B(team, "guard");
    if (guard && B(leader, "alive") && !B(leader, "ghost")) guard = false;
    int64_t focus = -1;
    if (I(leader, "target", -1) >= 0) focus = I(leader, "target");
    if (focus < 0 && I(leader, "last_hit", -1) >= 0 && tick - I(leader, "last_hit_tick") <= FOCUS_HIT && I(leader, "hit", -1) >= 0) focus = I(leader, "hit");
    if (focus < 0) {
        const Value* best = nullptr;
        int64_t best_d = 0;
        for (const auto& c : at(in, "creatures").a) {
            const int64_t d = dist(I(c, "x"), I(c, "y"), I(leader, "x"), I(leader, "y"));
            if (best == nullptr || d < best_d || (d == best_d && I(c, "id") < I(*best, "id"))) {
                best = &c;
                best_d = d;
            }
        }
        if (best != nullptr) focus = I(*best, "id");
    }
    return std::to_string(I(leader, "x")) + "," + std::to_string(I(leader, "y")) + "," + S(in, "zone") + "," + intent + "," + (guard ? "1" : "0") + "," + std::to_string(focus);
}

std::string focus_now(const Value& in) {
    const Value& leader = at(in, "leader");
    if (!is_null(leader) && B(leader, "here")) {
        if (I(leader, "target", -1) >= 0) return std::to_string(I(leader, "target"));
        if (I(leader, "last_hit", -1) >= 0 && I(in, "tick") - I(leader, "last_hit_tick") <= FOCUS_HIT && I(leader, "hit", -1) >= 0) return std::to_string(I(leader, "hit"));
    }
    return std::to_string(I(in, "focus"));
}

std::string ward_of(const Value& in) {
    if (!B(in, "team")) return "-1";
    const int64_t reach = I(in, "reach");
    const double below = F(in, "ward_below");
    const Value* best = nullptr;
    double best_share = 2.0;
    for (const auto& m : at(in, "members").a) {
        if (is_null(m) || I(m, "id") == I(in, "id") || !B(m, "alive") || B(m, "ghost") || I(m, "dist") > reach) continue;
        const double share = double(I(m, "hp")) / double(std::max<int64_t>(1, I(m, "max_hp")));
        if (share >= below || !B(m, "los")) continue;
        if (best == nullptr || share < best_share ||
            (share == best_share && (I(m, "dist") < I(*best, "dist") || (I(m, "dist") == I(*best, "dist") && I(m, "id") < I(*best, "id"))))) {
            best = &m;
            best_share = share;
        }
    }
    return std::to_string(best != nullptr ? I(*best, "id") : -1);
}

// --- the player's side of the teams (E6e2) -----------------------------------------------------------------------

using calls::split;

struct Team {
    int64_t id = 0, leader = 0, focus = -1, ax = 0, ay = 0, formed = 0;
    std::vector<int64_t> members;
    std::string intent = "hunt", zone;
    int hold = 0;
};

// `id:leader:members:intent:focus:ax,ay:zone:hold:formed` (sim/recorder.gd grp_team), false for "-".
bool parse_team(const std::string& t, Team& out) {
    if (t == "-" || t.empty()) return false;
    auto p = split(t, ':');
    out.id = std::strtoll(p[0].c_str(), nullptr, 10);
    out.leader = std::strtoll(p[1].c_str(), nullptr, 10);
    out.members.clear();
    for (const auto& m : split(p[2], ',')) out.members.push_back(std::strtoll(m.c_str(), nullptr, 10));
    out.intent = p[3];
    out.focus = std::strtoll(p[4].c_str(), nullptr, 10);
    auto a = split(p[5], ',');
    out.ax = std::strtoll(a[0].c_str(), nullptr, 10);
    out.ay = std::strtoll(a[1].c_str(), nullptr, 10);
    out.zone = p[6];
    out.hold = int(std::strtoll(p[7].c_str(), nullptr, 10));
    out.formed = std::strtoll(p[8].c_str(), nullptr, 10);
    return true;
}
std::string fmt_team(const Team& t) {
    std::string m;
    for (int64_t id : t.members) m += (m.empty() ? "" : ",") + std::to_string(id);
    return std::to_string(t.id) + ":" + std::to_string(t.leader) + ":" + m + ":" + t.intent + ":" + std::to_string(t.focus) + ":" + std::to_string(t.ax) + "," +
           std::to_string(t.ay) + ":" + t.zone + ":" + std::to_string(t.hold) + ":" + std::to_string(t.formed);
}
std::vector<int64_t> ids_of(const Value& list) {
    std::vector<int64_t> out;
    for (const auto& v : list.a) out.push_back(v.i);
    return out;
}

std::string form(const Value& in, calls::Log& log) {
    const Value& leader = at(in, "leader");
    const Value& member = at(in, "member");
    Team t;
    t.id = I(in, "next");
    t.leader = I(leader, "id");
    t.members = {I(leader, "id"), I(member, "id")};
    t.ax = I(leader, "x");
    t.ay = I(leader, "y");
    t.zone = S(in, "zone");
    t.formed = I(in, "tick");
    for (int64_t pl : ids_of(at(in, "players")))
        if (pl != I(member, "id")) log.call("emit_join", std::to_string(pl) + "," + std::to_string(I(member, "id")));
    return "gid=" + std::to_string(t.id) + ";team=" + fmt_team(t) + ";groups=" + std::to_string(t.id) + "," + std::to_string(t.id) + ";next=" + std::to_string(t.id + 1);
}

std::string join(const Value& in, calls::Log& log) {
    Team t;
    const bool has = parse_team(S(in, "team"), t);
    const Value& e = at(in, "e");
    const Value& leader = at(in, "leader");
    const bool can = has && !is_null(leader) && can_team(leader, e);
    if (!has || int64_t(t.members.size()) >= TEAM_MAX || I(e, "group", -1) >= 0 || !can)
        return std::string("ok=0;team=") + (has ? fmt_team(t) : "-") + ";group=" + std::to_string(I(e, "group", -1));
    t.members.push_back(I(e, "id"));
    for (int64_t pl : ids_of(at(in, "players")))
        if (pl != I(e, "id")) log.call("emit_join", std::to_string(pl) + "," + std::to_string(I(e, "id")));
    return "ok=1;team=" + fmt_team(t) + ";group=" + std::to_string(t.id);
}

std::string say(const Value& in, calls::Log& log) {
    if (!B(in, "has_lines")) return "";
    const std::string tail = "," + std::to_string(I(in, "e")) + "," + S(in, "situation");
    const auto players = ids_of(at(in, "players"));
    if (players.empty()) log.call("emit_say", "-1" + tail);
    for (int64_t pl : players) log.call("emit_say", std::to_string(pl) + tail);
    return "";
}

std::string ask(const Value& in, calls::Log& log) {
    const int64_t asker = I(in, "asker"), them = I(in, "them"), group = I(in, "asker_group", -1);
    auto answer = split(log.call("answer", ""), ',');
    const double score = bits(std::strtoll(answer[0].c_str(), nullptr, 10));
    if (score < TEAM_ACCEPT) {
        log.call("say", std::to_string(them) + ",team_no_" + (answer.size() > 1 ? answer[1] : std::string()));
        return "0";
    }
    bool ok;
    if (group >= 0) ok = log.call("join", std::to_string(group) + "," + std::to_string(them)) == "1";
    else {
        log.call("form", std::to_string(asker) + "," + std::to_string(them));
        ok = true;
    }
    if (ok) log.call("say", std::to_string(them) + ",team_yes");
    return ok ? "1" : "0";
}

std::string leader_died(const Value& in, calls::Log& log) {
    if (!B(in, "team")) return "-";
    const int64_t x = I(in, "x"), y = I(in, "y");
    int64_t sx = x, sy = y;
    const auto& r = at(in, "rect").a;
    if (r.size() == 4 && r[2].i > 0 && r[3].i > 0) {
        const int64_t nx = std::clamp(x, r[0].i, r[0].i + r[2].i - 1), ny = std::clamp(y, r[1].i, r[1].i + r[3].i - 1);
        auto f = split(log.call("free_near", std::to_string(nx) + "," + std::to_string(ny)), '/');
        const int64_t fx = std::strtoll(f[0].c_str(), nullptr, 10), fy = std::strtoll(f.size() > 1 ? f[1].c_str() : "-1", nullptr, 10);
        sx = fx >= 0 ? fx : nx;
        sy = fx >= 0 ? fy : ny;
    }
    return std::to_string(x) + "," + std::to_string(y) + "," + std::to_string(sx) + "," + std::to_string(sy) + "," + std::to_string(I(in, "tick") + GUARD_TICKS) + "," +
           S(in, "zone");
}

std::string set_team_hold(const Value& in, calls::Log& log) {
    if (!B(in, "team")) return "0;;0";
    const bool on = B(in, "on");
    const int64_t pl = I(in, "pl");
    std::string marks;
    for (const auto& m : at(in, "members").a) {
        if (!m.a.at(1).b || m.a.at(0).i == pl) continue;
        marks += (marks.empty() ? "" : ",") + std::to_string(m.a[0].i) + "=" + (on ? std::to_string(m.a[3].i) + "," + std::to_string(m.a[4].i) : std::string("-"));
    }
    for (const auto& m : at(in, "members").a) {
        if (!m.a.at(2).b || m.a.at(0).i == pl) continue;
        log.call("say", std::to_string(m.a[0].i) + "," + (on ? "team_hold" : "team_follow"));
        break;
    }
    return "1;" + marks + ";" + (on ? "1" : "0");
}

std::string leave_team(const Value& in, calls::Log& log) {
    if (I(in, "group", -1) < 0) return "0";
    log.call("leave", std::to_string(I(in, "pl")) + ",dismissed");
    log.call("emit_you_leave", std::to_string(I(in, "pl")));
    return "1";
}

std::string team_rows(const Value& in) {
    Team t;
    const Value& team = at(in, "team");
    if (is_null(team)) return "";
    std::vector<int64_t> ids = {I(team, "leader")};
    for (int64_t m : ids_of(at(team, "members")))
        if (m != I(team, "leader")) ids.push_back(m);
    std::string out;
    for (int64_t id : ids) {
        const Value& b = at(at(in, "bodies"), std::to_string(id).c_str());
        if (is_null(b)) continue;
        std::string row = std::to_string(id);
        for (size_t i = 0; i < 9; ++i) {
            const Value& f = b.a.at(i);
            row += "/" + (f.type == Value::Type::String ? f.s : std::to_string(f.i));
        }
        row += std::string("/") + (id == I(team, "leader") ? "1" : "0") + "/" + (id == I(in, "pl") ? "1" : "0");
        out += (out.empty() ? "" : ";") + row;
    }
    return out;
}

std::string accept_invite(const Value& in, calls::Log& log) {
    const Value& inv = at(in, "invite");
    if (is_null(inv) || I(in, "tick") >= inv.a.at(1).i) return "0";
    const Value& pl = at(in, "pl");
    const Value& them = at(in, "them");
    if (is_null(them) || !B(them, "alive") || I(them, "group", -1) >= 0 || !can_team(pl, them)) {
        log.call("emit_too_late", std::to_string(I(pl, "id")));
        return "0";
    }
    bool ok;
    if (I(pl, "group", -1) >= 0) ok = log.call("join", std::to_string(I(pl, "group")) + "," + std::to_string(I(them, "id"))) == "1";
    else {
        log.call("form", std::to_string(I(pl, "id")) + "," + std::to_string(I(them, "id")));
        ok = true;
    }
    if (ok) log.call("say", std::to_string(I(them, "id")) + ",team_yes");
    return ok ? "1" : "0";
}

}  // namespace

std::string run(const std::string& rule, const Value& in, calls::Log& log, std::vector<std::string>& errors) {
    check_k(in, errors);
    if (rule == "willing") return willing(in);
    if (rule == "invitee") return invitee(in);
    if (rule == "team_intent") return intent_of(in);
    if (rule == "member_notes") return member_notes(in, log);
    if (rule == "check_leave") return check_leave(in, log);
    if (rule == "leave") return leave(in, log);
    if (rule == "update") return update(in);
    if (rule == "focus_now") return focus_now(in);
    if (rule == "ward_of") return ward_of(in);
    if (rule == "form") return form(in, log);
    if (rule == "join") return join(in, log);
    if (rule == "say") return say(in, log);
    if (rule == "ask") return ask(in, log);
    if (rule == "leader_died") return leader_died(in, log);
    if (rule == "set_team_hold") return set_team_hold(in, log);
    if (rule == "leave_team") return leave_team(in, log);
    if (rule == "team_rows") return team_rows(in);
    if (rule == "accept_invite") return accept_invite(in, log);
    errors.push_back("unknown rule " + rule);
    return "";
}

}  // namespace engine::team
