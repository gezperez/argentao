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
                  POTIONS_SAY = 5 * 60 * 20;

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
        {"level_none", LEVEL_NONE}, {"gone_ticks", GONE_TICKS}, {"band_ticks", BAND_TICKS}, {"band_gap", BAND_GAP}, {"memory_leave", MEMORY_LEAVE},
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
    errors.push_back("unknown rule " + rule);
    return "";
}

}  // namespace engine::team
