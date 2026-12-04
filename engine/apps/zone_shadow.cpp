// The C++ half of tools/zone_shadow.gd (docs/ENGINE.md E7a): loads the save, steps the creature zone over its rows on the ticks the
// spec lists, prints the dump of that zone (its zone line and its bodies).
//   zone_shadow <repo root> <folder with save.json and spec.txt>
#include <cstdint>
#include <algorithm>
#include <cstdio>
#include <set>
#include <cstdlib>
#include <fstream>
#include <sstream>

#include "engine/content.h"
#include "engine/kill.h"
#include "engine/adventurer.h"
#include "engine/think.h"
#include "engine/world.h"
#include "engine/zone_step.h"

using namespace engine;

static int64_t jint_of(const json::Value& saved, const char* key) {
    const json::Value* ch = saved.find("character");
    const json::Value* v = ch != nullptr ? ch->find(key) : nullptr;
    return v != nullptr && v->type == json::Value::Type::Int ? v->i : 0;
}

static std::string people_of(const json::Value& saved) {
    const json::Value* top = saved.find("mind");
    const json::Value* mind = top != nullptr ? top->find("state") : nullptr;
    const json::Value* people = mind != nullptr ? mind->find("people") : nullptr;
    std::vector<std::pair<int64_t, int64_t>> list;
    if (people != nullptr)
        for (const auto& kv : people->o) list.push_back({std::strtoll(kv.first.c_str(), nullptr, 10), kv.second.i});
    std::sort(list.begin(), list.end());
    std::string out;
    for (const auto& p : list) out += (out.empty() ? "" : ",") + std::to_string(p.first) + ":" + std::to_string(p.second);
    return out.empty() ? "-" : out;
}

static std::string died_of(const json::Value& saved) {
    const json::Value* top = saved.find("mind");
    const json::Value* mind = top != nullptr ? top->find("state") : nullptr;
    const json::Value* d = mind != nullptr ? mind->find("died_at") : nullptr;
    if (d == nullptr || d->type != json::Value::Type::Object) return "-";
    return d->find("zone")->s + "/" + std::to_string(d->find("level")->i) + "/" + std::to_string(d->find("tick")->i);
}

static std::string read(const std::string& path) {
    std::ifstream in(path, std::ios::binary);
    std::stringstream ss;
    ss << in.rdbuf();
    return ss.str();
}

int main(int argc, char** argv) {
    if (argc < 3) return 2;
    try {
        const std::string dir = argv[2];
        World w = load_save(argv[1], read(dir + "/save.json"));
        const int64_t saved_tick = w.tick;
        zone_step::Env env;
        std::string zone;
        std::vector<int64_t> run;
        std::vector<std::pair<int64_t, int32_t>> kills;  // (after tick, id)
        std::istringstream spec(read(dir + "/spec.txt"));
        std::string line;
        int64_t tier = 0;
        std::string side;
        while (std::getline(spec, line)) {
            std::istringstream ls(line);
            std::string key;
            ls >> key;
            if (key == "zone") ls >> zone;
            else if (key == "size") ls >> env.width >> env.height;
            else if (key == "flags") {
                std::string hex;
                ls >> hex;
                for (size_t i = 0; i + 1 < hex.size(); i += 2) env.flags.push_back(uint8_t(std::stoi(hex.substr(i, 2), nullptr, 16)));
            } else if (key == "tier") ls >> tier;
            else if (key == "levels") ls >> env.level_lo >> env.level_hi;
            else if (key == "quiet") { int q; ls >> q; env.quiet = q != 0; }
            else if (key == "player") { int q; ls >> q; env.has_player = q != 0; }
            else if (key == "random") { int q; ls >> q; env.random_spawns = q != 0; }
            else if (key == "sleeping") { int q; ls >> q; env.sleeping = q != 0; }
            else if (key == "kill") { int64_t t; int32_t id; ls >> t >> id; kills.push_back({t, id}); }
            else if (key == "ladder") ls >> env.ladder_level;
            else if (key == "run") { int64_t t; while (ls >> t) run.push_back(t); }
        }
        Zone& z = w.zones.at(zone);
        z.tier = tier;
        if (!z.dead.empty()) z.dead_next = 0;  // a saved list has no next respawn: the first pass works it out
        json::Value items = content::load_table(argv[1], "items");
        kill::Speech speech(argv[1]);
        json::Value stab = content::load_table(argv[1], "stab_aptitude");
        env.stab_aptitude = &stab;
        env.items = &items;
        env.speech = &speech;
        spells::Table spell_table(argv[1]);
        env.spells = &spell_table;
        items::Table item_table(argv[1]);
        env.item_table = &item_table;
        combat::Tables combat_tables(argv[1]);
        env.combat = &combat_tables;
        effects::Table fx_table(argv[1]);
        env.fx = &fx_table;
        think::Tables think_tables(argv[1]);
        env.think = &think_tables;
        env.side = side;
        env.side_faction = side.empty() ? -1 : w.factions.find(side);
        zone_step::Runtime rt = zone_step::make_runtime(z, env.width, env.height);
        size_t next_kill = 0;
        auto do_kills = [&](int64_t before_tick) {
            for (; next_kill < kills.size() && kills[next_kill].first < before_tick; ++next_kill) {
                env.tick = kills[next_kill].first;
                env.turns_open = false;
                const std::string why = zone_step::kill_creature(z, rt, env, w, kills[next_kill].second);
                if (!why.empty()) {
                    std::fprintf(stderr, "zone_shadow: cannot kill yet after tick %lld: %s\n", (long long)env.tick, why.c_str());
                    std::exit(3);
                }
            }
            env.turns_open = true;
        };
        for (int64_t t : run) {
            do_kills(t);
            env.tick = t;
            const std::string why = zone_step::step(z, rt, env, w);
            if (!why.empty()) {
                std::fprintf(stderr, "zone_shadow: cannot do yet at tick %lld: %s\n", (long long)t, why.c_str());
                return 3;
            }
            w.tick = t;
        }
        do_kills(INT64_MAX);
        if (!rt.cast_kinds.empty()) {
            std::string ck;
            for (const auto& kv : rt.cast_kinds) ck += " " + kv.first + "=" + std::to_string(kv.second);
            std::fprintf(stderr, "casts:%s\n", ck.c_str());
        }
        const std::string all = dump(w);
        std::istringstream in(all);
        while (std::getline(in, line))
            if (line.rfind("zone " + zone + " ", 0) == 0 || (line.rfind("body ", 0) == 0 && line.find(" " + zone + " ") != std::string::npos))
                std::puts(line.c_str());
        std::istringstream ex(dump_extra(w));
        while (std::getline(ex, line))
            if (line.rfind("pile " + zone + " ", 0) == 0) std::puts(line.c_str());
        // What the dump does not hold: see tools/zone_shadow.gd.
        std::vector<const Hot*> rows;
        for (const Hot& h : z.hot) if (h.live) rows.push_back(&h);
        std::sort(rows.begin(), rows.end(), [](const Hot* a, const Hot* b) { return a->id < b->id; });
        const std::set<int32_t> rested(z.asleep.begin(), z.asleep.end());
        for (const Hot* h : rows) {
            char buf[256];
            const bool moved = h->moved_tick > saved_tick;
            if (moved) std::snprintf(buf, sizeof buf, "%d,%d@%lld", h->prev_x, h->prev_y, (long long)h->moved_tick);
            std::string mv = moved ? buf : "-";
            std::snprintf(buf, sizeof buf, "row %d heading %d,%d home %s respawn %s claim %lld rest %d moved ", h->id, h->heading_x, h->heading_y,
                          h->kind == Kind::Npc ? (std::to_string(h->home_x) + "," + std::to_string(h->home_y)).c_str() : "-", h->alive ? "-" : std::to_string(h->respawn_at).c_str(), (long long)h->claimed_by, rested.count(h->id) ? 1 : 0);
            const size_t at = size_t(h - z.hot.data());
            std::string threat;
            for (size_t k = 0; k < z.warm[at].threat.size(); ++k)
                threat += (k ? "," : "") + std::to_string(z.warm[at].threat.at(k).first) + ":" + std::to_string(z.warm[at].threat.at(k).second);
            auto wk = rt.walkers.find(h->id);
            const steer::Walker walker = wk != rt.walkers.end() ? wk->second : steer::walker_from_json(z.cold[at].saved);
            std::string path;
            for (size_t k = 0; k < walker.path.size(); ++k) path += (k ? ";" : "") + std::to_string(walker.path[k].x) + "," + std::to_string(walker.path[k].y);
            std::string extra = " faction " + (h->faction >= 0 ? w.factions.name(h->faction) : std::string("-")) + " decisions " + std::to_string(h->decisions) + " flank " +
                                std::to_string(h->flank_until) + " blocked " + std::to_string(h->blocked_ticks) + " threat " + (threat.empty() ? "-" : threat) + " steer " +
                                std::to_string(walker.path_wait) + "/" + std::to_string(walker.path_fails) + "/" + std::to_string(walker.path_goal.x) + "," +
                                std::to_string(walker.path_goal.y) + "/" + (path.empty() ? "-" : path);
            std::string fx;
            for (size_t k = 0; k < z.warm[at].effects.size(); ++k) {
                const Name key = z.warm[at].effects.at(k).first;
                const std::string& name = w.names.effects.name(key);
                const int64_t* pw = z.warm[at].effect_power.find(key);
                const int64_t* src = z.warm[at].effect_source.find(key);
                fx += (k ? "," : "") + name + ":" + std::to_string(z.warm[at].effects.at(k).second) + ":" + std::to_string(pw ? *pw : 0) + ":" + std::to_string(src ? *src : -1);
            }
            extra += " fx " + (fx.empty() ? std::string("-") : fx);
            if (h->kind == Kind::Npc) {
                extra += std::string(" hurt ") + (zone_step::hurt_player_of(z, rt, at) ? "1" : "0");
            } else {
                const zone_step::CharState& cs = zone_step::char_state(z, rt, env, w, at);
                auto pairs = [](const std::map<std::string, int64_t>& m) {
                    std::string out;
                    for (const auto& kv : m) out += (out.empty() ? "" : ",") + kv.first + ":" + std::to_string(kv.second);
                    return out.empty() ? std::string("-") : out;
                };
                std::map<std::string, int64_t> skills;
                for (size_t k = 0; k < z.warm[at].skills.size(); ++k) skills[w.names.skills.name(z.warm[at].skills.at(k).first)] = z.warm[at].skills.at(k).second;
                std::string tokens;
                for (const auto& kv : cs.tokens) tokens += (tokens.empty() ? "" : ",") + std::to_string(kv.first) + ":" + kv.second.kind + ":" + std::to_string(kv.second.until);
                extra += " skills " + pairs(skills) + " practice " + pairs(cs.ub.practice) + " last_fight " + std::to_string(cs.ub.last_fight) + (h->kind == Kind::Adventurer ? " speak " + std::to_string(cs.speak_ready) + " xp " + std::to_string(cs.xp) + " gold " + std::to_string(jint_of(z.cold[at].saved, "gold")) + " hit " + std::to_string(cs.last_hit) + "@" + std::to_string(h->last_hit_tick) + " people " + people_of(z.cold[at].saved) + " died " + died_of(z.cold[at].saved) : std::string()) + " tokens " + (tokens.empty() ? "-" : tokens);
            }
            if (h->kind == Kind::Adventurer) {  // the team it is in and the notes of its mind that the team rules keep (see tools/zone_shadow.gd)
                const json::Value* top = z.cold[at].saved.find("mind");
                const json::Value* state = top != nullptr ? top->find("state") : nullptr;
                auto note = [&](const char* key) {
                    const json::Value* v = state != nullptr ? state->find(key) : nullptr;
                    return v != nullptr && v->type == json::Value::Type::Int ? std::to_string(v->i) : std::string("-");
                };
                think::Chain tmp;
                const think::Chain* ch = nullptr;
                auto mk = rt.minds.find(h->id);
                if (mk != rt.minds.end()) ch = &mk->second;
                else {
                    tmp = adventurer::make_chain(w, z, at);
                    ch = &tmp;
                }
                std::string asked;
                for (const auto& kv : ch->d.asked) asked += (asked.empty() ? "" : ",") + std::to_string(kv.first) + ":" + std::to_string(kv.second);
                extra += " group " + std::to_string(h->group) + " tm " + note("gone_since") + "/" + note("band_since") + "/" + (ch->d.team_resting ? "1" : "0") + "/" +
                         (ch->d.facts.has_short_since ? std::to_string(ch->d.facts.short_since) : std::string("-")) + "/" + note("potions_said") + " asked " + (asked.empty() ? "-" : asked) +
                         " asked_at " + (ch->a.has_asked_at ? std::to_string(ch->a.asked_at) : std::string("-"));
                const json::Value* chr = z.cold[at].saved.find("character");
                auto cint = [&](const char* key, int64_t def) { const json::Value* f = chr != nullptr ? chr->find(key) : nullptr; return f != nullptr && f->type == json::Value::Type::Int ? f->i : def; };
                auto cstr = [&](const char* key) -> std::string { const json::Value* f = chr != nullptr ? chr->find(key) : nullptr; return f != nullptr && f->type == json::Value::Type::String && !f->s.empty() ? f->s : std::string("-"); };
                std::map<int64_t, int64_t> wars;
                if (const json::Value* wk = chr != nullptr ? chr->find("war_kills") : nullptr)
                    for (const auto& kv : wk->o) wars[std::strtoll(kv.first.c_str(), nullptr, 10)] = kv.second.i;
                std::string war;
                for (const auto& kv : wars) war += (war.empty() ? "" : ",") + std::to_string(kv.first) + ":" + std::to_string(kv.second);
                extra += " carry " + std::to_string(zone_step::char_state(z, rt, env, w, at).ub.sta_carry) + " side " + (h->side >= 0 ? w.sides.name(h->side) : std::string("-")) + " army " + cstr("army") + " former " + cstr("former_side") + " pardon " + std::to_string(cint("pardon_left", -1)) + " safe " + std::to_string(chr != nullptr && chr->find("safe_mode") != nullptr && chr->find("safe_mode")->b ? 1 : 0) + " rank " + std::to_string(cint("rank", 0)) + " war " + std::to_string(cint("army_kills", 0)) + "/" + std::to_string(cint("ember_kills", 0)) + "/" + std::to_string(cint("concord_kills", 0)) + "/" + (war.empty() ? "-" : war);
                std::map<std::string, int64_t> srm;
                if (const json::Value* sr = chr != nullptr ? chr->find("spell_ready") : nullptr)
                    for (const auto& kv : sr->o) srm[kv.first] = kv.second.i;
                std::string srs;
                for (const auto& kv : srm) srs += (srs.empty() ? "" : ",") + kv.first + ":" + std::to_string(kv.second);
                const Warm::NextBlow& nbw = z.warm[at].next_blow;
                extra += " sr " + (srs.empty() ? std::string("-") : srs) + " nb " +
                         (nbw.what >= 0 ? w.names.blows.name(nbw.what) + "/" + std::to_string(nbw.left) + "/" + std::to_string(nbw.until) + "/" + std::to_string(nbw.ticks) : std::string("-"));
            }
            std::puts((std::string(buf) + mv + extra).c_str());
        }
        for (const auto& kv : rt.teams) {
            const zone_step::Team& t = kv.second;
            std::string ms;
            for (int32_t m : t.members) ms += (ms.empty() ? "" : ",") + std::to_string(m);
            char tb[512];
            std::snprintf(tb, sizeof tb, "team %d leader %d members %s intent %s focus %d anchor %d,%d zone %s hold %d formed %lld guard ", t.id, t.leader, ms.c_str(), t.intent.c_str(), t.focus,
                          t.ax, t.ay, t.anchor_zone.c_str(), t.hold ? 1 : 0, (long long)t.formed);
            std::string line = tb;
            if (t.has_guard) line += std::to_string(t.guard_at_x) + "," + std::to_string(t.guard_at_y) + "," + std::to_string(t.guard_safe_x) + "," + std::to_string(t.guard_safe_y) + "," + std::to_string(t.guard_until) + "," + t.guard_zone;
            else line += "-";
            std::puts(line.c_str());
        }
        std::string dead = "dead ";
        for (size_t k = 0; k < z.dead.size(); ++k) dead += (k ? "," : "") + std::to_string(z.dead[k]);
        std::puts(dead.c_str());
    } catch (const std::exception& e) {
        std::fprintf(stderr, "%s\n", e.what());
        return 1;
    }
    return 0;
}
