// Replays a recording of docs/ENGINE.md 4.4 (sim/recorder.gd) against the C++
// formulas: every melee, shot and shield line must give the same chance, the
// same result and leave the dice in the same state. Used by tools/native_test.sh
// (the small recording) and tools/record_e4.sh (the big one).
//   replay <repo root> <recording>
#include <cmath>
#include <map>
#include <set>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <sstream>
#include <unordered_map>

#include "engine/combat.h"
#include "engine/creature.h"
#include "engine/steer.h"
#include "engine/idle.h"
#include "engine/decide.h"
#include "engine/reflex.h"
#include "engine/tasks.h"
#include "engine/act.h"
#include "engine/think.h"
#include "engine/upkeep.h"
#include "engine/zoneclock.h"
#include "engine/content.h"
#include "engine/team.h"
#include "engine/effects.h"
#include "engine/ground.h"
#include "engine/items.h"
#include "engine/kill.h"
#include "engine/spells.h"
#include "engine/targeting.h"

using namespace engine;

static std::vector<std::string> split(const std::string& s, char sep, size_t max = 0) {
    std::vector<std::string> out;
    size_t start = 0;
    while (true) {
        size_t at = s.find(sep, start);
        if (at == std::string::npos || (max != 0 && out.size() + 1 == max)) {
            out.push_back(s.substr(start));
            return out;
        }
        out.push_back(s.substr(start, at - start));
        start = at + 1;
    }
}

int main(int argc, char** argv) {
    if (argc < 3) return 2;
    combat::Tables tables(argv[1]);
    effects::Table fx_table(argv[1]);
    kill::Speech speech(argv[1]);
    items::Table item_table(argv[1]);
    spells::Table spell_table(argv[1]);
    decide::Table decide_table(argv[1]);
    reflex::SpellTable reflex_spells(argv[1]);
    act::Consts act_k;
    {
        const json::Value profiles = content::load_table(argv[1], "profiles");
        const json::Value* constants = profiles.find("constants");
        if (constants != nullptr) {
            if (const json::Value* h = constants->find("hunt_radius")) act_k.hunt = h->i;
            if (const json::Value* r = constants->find("roam_radius")) act_k.roam = r->i;
            if (const json::Value* a = constants->find("keep_away")) act_k.keep_away = a->i;
        }
    }
    const think::Tables think_tables(argv[1]);
    think::Counts think_counts;
    long thinks = 0, upkeeps = 0;
    upkeep::Consts upkeep_k;
    zoneclock::Consts zc_k;
    long zclocks = 0, zorders = 0, zorder_ran = 0;
    const act::Errands act_errands = act::errands_from(content::load_table(argv[1], "errands"));
    // A recording is plain text or gzip (`.gz`, read through `gzip -dc`: tests/data keeps them compressed).
    std::string path = argv[2];
    std::ifstream plain;
    std::istringstream unzipped;
    std::istream* in_ptr = &plain;
    if (path.size() > 3 && path.compare(path.size() - 3, 3, ".gz") == 0) {
        FILE* p = popen(("gzip -dc '" + path + "'").c_str(), "r");
        std::string text;
        if (p != nullptr) {
            char buf[1 << 16];
            size_t got;
            while ((got = fread(buf, 1, sizeof buf, p)) > 0) text.append(buf, got);
            pclose(p);
        }
        unzipped.str(text);
        in_ptr = &unzipped;
    } else {
        plain.open(path);
    }
    std::istream& in = *in_ptr;
    if (!in || in.peek() == std::char_traits<char>::eof()) {
        std::printf("replay: cannot read %s\n", argv[2]);
        return 2;
    }
    std::unordered_map<int, combat::Body> bodies;
    std::string line;
    long n = 0, bad = 0, melee = 0, shot = 0, shield = 0, applied = 0, expired = 0, skipped = 0, damaged = 0, killed = 0, respawned = 0, used = 0, due_lines = 0, swept = 0, owned_checks = 0, casts = 0, targets = 0, turns = 0, steers = 0, idles = 0, decides = 0, memories = 0, reflexes = 0, tasks_n = 0, logouts = 0, groups_n = 0, acts = 0;
    std::map<std::string, long> drawing;  // reactions that moved the dice
    auto fail = [&](const std::string& what, const std::string& l) {
        if (++bad <= 5) std::printf("replay: %s: %s\n", what.c_str(), l.c_str());
    };
    while (std::getline(in, line)) {
        if (line.empty()) continue;
        ++n;
        if (line.rfind("S|", 0) == 0) {
            auto f = split(line, '|', 3);
            bodies[std::atoi(f[1].c_str())] = combat::body_from_json(json::parse(f[2]));
            continue;
        }
        auto f = split(line, '|');
        Dice dice;
        dice.set_state(uint64_t(std::strtoll(f[1].c_str(), nullptr, 10)));
        if (f[0] == "melee" || f[0] == "shot") {
            const auto& a = bodies.at(std::atoi(f[2].c_str()));
            const auto& d = bodies.at(std::atoi(f[3].c_str()));
            double chance_rec = std::atof(f[4].c_str());
            int64_t result_rec = std::strtoll(f[5].c_str(), nullptr, 10);
            int64_t after_rec = std::strtoll(f[6].c_str(), nullptr, 10);
            double chance;
            int64_t result;
            if (f[0] == "melee") {
                ++melee;
                chance = combat::hit_chance(tables, a, d);
                result = combat::roll_melee(tables, dice, a, d);
            } else {
                ++shot;
                chance = combat::shot_chance(tables, a, d);
                result = combat::roll_shot(tables, dice, a, d, f[7], f[8] == "1");
            }
            if (std::fabs(chance - chance_rec) > 1.5e-6) fail("chance", line);
            else if (result != result_rec) fail("result", line);
            else if (int64_t(dice.state()) != after_rec) fail("dice after", line);
        } else if (f[0] == "shield") {
            ++shield;
            const auto& d = bodies.at(std::atoi(f[2].c_str()));
            double chance = combat::block_chance(tables, d);
            bool stopped = dice.unit() < chance;
            if (std::fabs(chance - std::atof(f[3].c_str())) > 1.5e-6) fail("block chance", line);
            else if (stopped != (f[4] == "1")) fail("stopped", line);
            else if (int64_t(dice.state()) != std::strtoll(f[5].c_str(), nullptr, 10)) fail("dice after", line);
        } else if (f[0] == "effect" || f[0] == "expire") {
            // effect|dice before|tick|turns open|dice after|args|result|before|after|sources before|sources after
            int64_t tick = std::strtoll(f[2].c_str(), nullptr, 10);
            bool turns_open = f[3] == "1";
            effects::FxBody e = effects::fxbody_from_json(json::parse(f[7]));
            effects::FxBody want = effects::fxbody_from_json(json::parse(f[8]));
            int64_t after_rec = std::strtoll(f[4].c_str(), nullptr, 10);
            if (f[0] == "effect") {
                ++applied;
                auto a = split(f[5], ',');
                bool ok = effects::apply_effect(fx_table, dice, tick, turns_open, e, a[0], std::strtoll(a[1].c_str(), nullptr, 10),
                                                std::strtoll(a[2].c_str(), nullptr, 10), std::strtoll(a[3].c_str(), nullptr, 10),
                                                std::strtoll(a[4].c_str(), nullptr, 10));
                if (ok != (f[6] == "1")) fail("effect result", line);
                else if (!(e == want)) fail("effect state", line);
                else if (int64_t(dice.state()) != after_rec) fail("effect dice after", line);
            } else {
                std::map<int64_t, effects::FxBody> srcs, srcs_want;
                for (const auto& kv : json::parse(f[9]).o) srcs[std::stoll(kv.first)] = effects::fxbody_from_json(kv.second);
                for (const auto& kv : json::parse(f[10]).o) srcs_want[std::stoll(kv.first)] = effects::fxbody_from_json(kv.second);
                if (!effects::tick_effects(fx_table, tick, turns_open, e, std::strtoll(f[5].c_str(), nullptr, 10), srcs)) {
                    ++skipped;  // a bite kills: _kill is the next slice
                    continue;
                }
                ++expired;
                // "sources after" lists only the bodies still named by the target (its effect sources and claimant).
                bool same = true;
                for (const auto& kv : srcs_want) same = same && srcs.count(kv.first) && srcs[kv.first] == kv.second;
                if (!(e == want)) fail("expire state", line);
                else if (!same) fail("expire sources", line);
                else if (int64_t(dice.state()) != after_rec) fail("expire dice after", line);
            }
        } else if (f[0] == "damage") {
            // damage|dice before|tick|turns open|dmg|owner alive|target before|source before or -|dice after|target after|source after or -|reactions
            ++damaged;
            int64_t tick = std::strtoll(f[2].c_str(), nullptr, 10);
            effects::FxBody t = effects::fxbody_from_json(json::parse(f[6]));
            effects::FxBody t_want = effects::fxbody_from_json(json::parse(f[9]));
            bool self = f[7] == "-";
            effects::FxBody s_body = self ? effects::FxBody() : effects::fxbody_from_json(json::parse(f[7]));
            effects::FxBody s_want = self ? effects::FxBody() : effects::fxbody_from_json(json::parse(f[10]));
            std::vector<effects::Reaction> reactions;
            effects::FxBody& from = self ? t : s_body;
            effects::damage(tick, t, from, std::strtoll(f[4].c_str(), nullptr, 10), f[5] == "1", reactions);
            std::string got;
            for (const auto& r : reactions) {
                if (!got.empty()) got += ";";
                got += r.kind + ":";
                for (size_t i = 0; i < r.args.size(); ++i) got += (i ? "," : "") + std::to_string(r.args[i]);
            }
            // The recorded reactions carry their dice before and after (@b@a): compare without them.
            std::string want;
            for (const auto& part : split(f[11], ';')) {
                if (part.empty()) continue;
                if (!want.empty()) want += ";";
                want += split(part, '@')[0];
                auto d = split(part, '@');
                if (d.size() == 3 && d[1] != d[2]) ++drawing[d[0].substr(0, d[0].find(':'))];
            }
            t.group = t_want.group;  // a team dissolving around the target is the betrayal reaction's port
            if (!(t == t_want)) fail("damage target", line);
            else if (!self && !(s_body == s_want)) fail("damage source", line);
            else if (got != want) fail("damage reactions " + got + " vs " + want, line);
        } else if (f[0] == "kill") {
            // kill|dice before|tick|turns open|creature|target before|killer before or -|team before|dice after|
            //   respawn,owner,owned until,found+found|target after|killer after or -|team after|deposits|reactions
            ++killed;
            int64_t tick = std::strtoll(f[2].c_str(), nullptr, 10);
            json::Value cj = json::parse(f[4]);
            kill::Creature creature = kill::creature_from_json(cj);
            std::string faction = cj.find("faction") != nullptr ? cj.find("faction")->s : "";
            effects::FxBody t = effects::fxbody_from_json(json::parse(f[5]));
            effects::FxBody t_want = effects::fxbody_from_json(json::parse(f[10]));
            bool self = f[6] == "-";
            kill::Char k, k_want;
            if (self) {
                k.id = t.id;
                k.kind = t.kind;
            } else {
                k = kill::char_from_json(json::parse(f[6]));
                k_want = kill::char_from_json(json::parse(f[11]));
            }
            std::vector<kill::Char> team, team_want;
            for (const auto& m : json::parse(f[7]).a) team.push_back(kill::char_from_json(m));
            for (const auto& m : json::parse(f[12]).a) team_want.push_back(kill::char_from_json(m));
            kill::Result r = kill::kill_creature(speech, dice, tick, f[3] == "1", t, creature, k, team, faction);
            if (!self && k.kind == "player") {
                // a player's own experience waits for the quest bonus (the grant_xp reaction)
                k.level = k_want.level; k.xp = k_want.xp; k.hp = k_want.hp; k.max_hp = k_want.max_hp; k.mana = k_want.mana;
                k.max_mana = k_want.max_mana; k.sta = k_want.sta; k.max_sta = k_want.max_sta; k.min_hit = k_want.min_hit;
                k.max_hit = k_want.max_hit;
            }
            std::string result = std::to_string(r.respawn_at) + "," + std::to_string(r.owner) + "," + std::to_string(r.owned_until) + ",";
            for (size_t i = 0; i < r.found.size(); ++i) result += (i ? "+" : "") + r.found[i];
            std::string deposits;
            for (const auto& d : r.deposits) {
                if (!deposits.empty()) deposits += ";";
                deposits += d.item + "," + std::to_string(d.count) + "," + std::to_string(d.gold);
            }
            std::string got;
            for (const auto& re : r.reactions) {
                if (!got.empty()) got += ";";
                got += re.kind + ":";
                for (size_t i = 0; i < re.args.size(); ++i) got += (i ? "," : "") + std::to_string(re.args[i]);
            }
            std::string want;
            bool moved_wrong = false;
            for (const auto& part : split(f[14], ';')) {
                if (part.empty()) continue;
                if (!want.empty()) want += ";";
                auto d = split(part, '@');
                want += d[0];
                std::string kind = d[0].substr(0, d[0].find(':'));
                if (d.size() == 3 && d[1] != d[2]) ++drawing[kind];
                if (d.size() == 3 && kind != "speak" && d[1] != d[2]) moved_wrong = true;
            }
            bool team_same = team.size() == team_want.size();
            for (size_t i = 0; team_same && i < team.size(); ++i) team_same = team[i] == team_want[i];
            if (!(t == t_want)) fail("kill target", line);
            else if (!self && !(k == k_want)) fail("kill killer", line);
            else if (!team_same) fail("kill team", line);
            else if (result != f[9]) fail("kill result " + result, line);
            else if (deposits != f[13]) fail("kill deposits " + deposits, line);
            else if (got != want) fail("kill reactions " + got + " vs " + want, line);
            else if (moved_wrong) fail("kill reaction moved the dice", line);
            else if (int64_t(dice.state()) != std::strtoll(f[8].c_str(), nullptr, 10)) fail("kill dice after", line);
            else {
                // The ground: the pile at the creature's tile before and after, and the dead list.
                Zone z;
                if (f[15] != "-") z.ground.push_back(ground::pile_from_json(json::parse(f[15])));
                ground::apply_kill(z, tick, 0, 0, r);
                bool pile_ok = f[16] == "-" ? z.ground.empty() : (z.ground.size() == 1 && ground::same_pile(z.ground[0], ground::pile_from_json(json::parse(f[16]))));
                auto before = split(f[17], ','), after = split(f[18], ',');
                std::vector<int64_t> dead;
                for (int64_t i = 0; i < std::strtoll(before[0].c_str(), nullptr, 10); ++i) dead.push_back(-1 - i);
                std::set<int64_t> asleep;
                int64_t dead_next = std::strtoll(before[1].c_str(), nullptr, 10);
                ground::rest_dead(dead, asleep, dead_next, t.id, r.respawn_at);
                if (!pile_ok) fail("kill pile", line);
                else if (int64_t(dead.size()) != std::strtoll(after[0].c_str(), nullptr, 10) || dead_next != std::strtoll(after[1].c_str(), nullptr, 10))
                    fail("kill dead list", line);
            }
        } else if (f[0] == "sweep") {
            // sweep|tick|piles before|piles after
            ++swept;
            Zone z;
            for (const auto& p : json::parse(f[2]).a) z.ground.push_back(ground::pile_from_json(p));
            ground::sweep(z, std::strtoll(f[1].c_str(), nullptr, 10));
            auto want = json::parse(f[3]).a;
            bool ok = z.ground.size() == want.size();
            for (size_t i = 0; ok && i < want.size(); ++i) ok = ground::same_pile(z.ground[i], ground::pile_from_json(want[i]));
            if (!ok) fail("sweep", line);
        } else if (f[0] == "owned") {
            // owned|tick|id|pile|result
            ++owned_checks;
            Pile p = ground::pile_from_json(json::parse(f[3]));
            if (ground::owned_by_other(p, std::strtoll(f[1].c_str(), nullptr, 10), std::strtoll(f[2].c_str(), nullptr, 10)) != (f[4] == "1"))
                fail("owned by other", line);
        } else if (f[0] == "use") {
            // use|dice before|tick|turns open|zone step|item|state before|dice after|result|state after
            ++used;
            items::UseBody e = items::usebody_from_json(json::parse(f[6]));
            items::UseBody want = items::usebody_from_json(json::parse(f[9]));
            bool ok = items::use_item(item_table, fx_table, dice, std::strtoll(f[2].c_str(), nullptr, 10), f[3] == "1",
                                      std::strtoll(f[4].c_str(), nullptr, 10), e, f[5]);
            if (ok != (f[8] == "1")) fail("use result", line);
            else if (!(e == want)) fail("use state", line);
            else if (int64_t(dice.state()) != std::strtoll(f[7].c_str(), nullptr, 10)) fail("use dice after", line);
        } else if (f[0] == "respawn") {
            // respawn|dice before|tick|mode|origin x|origin y|window|state before|dice after|state after|tiles:spots|reactions
            ++respawned;
            respawn::Body e = respawn::body_from_json(json::parse(f[7]));
            respawn::Body want = respawn::body_from_json(json::parse(f[9]));
            respawn::Context c;
            c.mode = std::strtoll(f[3].c_str(), nullptr, 10);
            c.origin_x = int32_t(std::atoi(f[4].c_str()));
            c.origin_y = int32_t(std::atoi(f[5].c_str()));
            c.window = f[6];
            auto ts = split(f[10], ':', 2);
            c.tiles = std::strtoll(ts[0].c_str(), nullptr, 10);
            for (const auto& sp : split(ts[1], ';')) {
                if (sp.empty()) continue;
                auto q = split(sp, ',');
                respawn::Spot spot;
                spot.x = int32_t(std::atoi(q[0].c_str()));
                spot.y = int32_t(std::atoi(q[1].c_str()));
                spot.occupied = q[2] == "1";
                spot.near_player = q[3] == "1";
                c.spots.push_back(spot);
            }
            std::vector<std::string> reactions;
            respawn::tick_respawn(dice, std::strtoll(f[2].c_str(), nullptr, 10), e, c, reactions);
            std::string got;
            for (const auto& re : reactions) got += (got.empty() ? "" : ";") + re;
            if (!(e == want)) fail("respawn state", line);
            else if (got != f[11]) fail("respawn reactions " + got, line);
            else if (int64_t(dice.state()) != std::strtoll(f[8].c_str(), nullptr, 10)) fail("respawn dice after", line);
        } else if (f[0] == "cast") {
            // cast|dice before|tick|turns open|zone step|spell|aim|caster before|target before|dice after|result|caster after|target after|reactions
            ++casts;
            spells::Body e = spells::body_from_json(json::parse(f[7]));
            spells::Body want = spells::body_from_json(json::parse(f[11]));
            spells::Context c;
            c.tick = std::strtoll(f[2].c_str(), nullptr, 10);
            c.turns_open = f[3] == "1";
            c.zone_step = std::strtoll(f[4].c_str(), nullptr, 10);
            c.aim = f[6] == "other" ? spells::Aim::Other : (f[6] == "self" ? spells::Aim::Self : (f[6] == "area" ? spells::Aim::Area : spells::Aim::None));
            for (const auto& re : split(f[13], ';')) {
                if (re.empty()) continue;
                auto kind_rest = split(re, ':', 2);
                if (kind_rest[0] != "damage" && kind_rest[0] != "effect") continue;
                auto at = split(kind_rest[1], '@');
                spells::Nested nn;
                nn.dice_after = uint64_t(std::strtoll(at[2].c_str(), nullptr, 10));
                if (kind_rest[0] == "damage") nn.alive = split(at[0], ',').at(2) == "1";
                c.nested.push_back(nn);
                if (kind_rest[0] == "effect") c.touched.push_back(std::strtoll(split(at[0], ',').at(0).c_str(), nullptr, 10));
            }
            spells::Body other, other_want;
            const bool has_other = f[6] == "other";
            if (has_other) {
                other = spells::body_from_json(json::parse(f[8]));
                other_want = spells::body_from_json(json::parse(f[12]));
            }
            std::vector<spells::Body> area, area_want;
            if (f[6] == "area") {
                for (const auto& b : json::parse(f[8]).a) area.push_back(spells::body_from_json(b));
                for (const auto& b : json::parse(f[12]).a) area_want.push_back(spells::body_from_json(b));
                for (auto& b : area) c.area.push_back(&b);
            }
            std::vector<std::string> reactions;
            bool ok = spells::cast(item_table, spell_table, tables, dice, c, e, has_other ? &other : nullptr, f[5], reactions);
            std::string got;
            for (const auto& re : reactions) got += (got.empty() ? "" : ";") + re;
            if (ok != (f[10] == "1")) fail("cast result", line);
            else if (!(e == want)) fail("cast caster " + e.diff(want) + " // " + line.substr(0, 60), "");
            else if (has_other && !(other == other_want)) fail("cast target " + other.diff(other_want), line.substr(0, 80));
            else if (area.size() != area_want.size()) fail("cast area size", line.substr(0, 80));
            else if ([&] { for (size_t i = 0; i < area.size(); ++i) if (!(area[i] == area_want[i])) return true; return false; }()) fail("cast area body", line.substr(0, 80));
            else if (got != f[13]) fail("cast reactions " + got, line);
            else if (int64_t(dice.state()) != std::strtoll(f[9].c_str(), nullptr, 10)) fail("cast dice after", line);
        } else if (f[0] == "target") {
            // target|tick|ztick|steps|creature before|context|result id|creature after|reactions
            ++targets;
            targeting::Creature e = targeting::creature_from_json(json::parse(f[4]));
            targeting::Creature want = targeting::creature_from_json(json::parse(f[7]));
            json::Value cj = json::parse(f[5]);
            targeting::Context c;
            c.ztick = std::strtoll(f[2].c_str(), nullptr, 10);
            c.steps = std::strtoll(f[3].c_str(), nullptr, 10);
            for (const auto& kv : cj.find("exists")->o) c.exists[std::strtoll(kv.first.c_str(), nullptr, 10)] = kv.second.b;
            for (const auto& kv : cj.find("valid")->o) c.valid[std::strtoll(kv.first.c_str(), nullptr, 10)] = kv.second.b;
            for (const auto& kv : cj.find("dist")->o) c.dist[std::strtoll(kv.first.c_str(), nullptr, 10)] = kv.second.i;
            for (const auto& nr : cj.find("near")->a) {
                targeting::Near nn;
                nn.id = nr.a.at(0).i;
                nn.level = nr.a.at(1).i;
                nn.is_char = nr.a.at(2).b;
                c.near.push_back(nn);
            }
            c.cur_dist = cj.find("cur_dist")->i;
            std::vector<std::string> reactions;
            int64_t got = targeting::choose_target(e, c, reactions);
            std::string rs;
            for (const auto& re : reactions) rs += (rs.empty() ? "" : ";") + re;
            if (got != std::strtoll(f[6].c_str(), nullptr, 10)) fail("target result", line.substr(0, 100));
            else if (!(e == want)) fail("target state", line.substr(0, 100));
            else if (rs != f[8]) fail("target reactions " + rs, line.substr(0, 100));
        } else if (f[0] == "turn") {
            // turn|dice before|tick|zone step|turns open|has target|creature before|target before|context|dice after|creature after|target after|reactions
            ++turns;
            creature::Body e = creature::body_from_json(json::parse(f[6]));
            creature::Body want = creature::body_from_json(json::parse(f[10]));
            creature::Target t, t_want;
            if (f[7] != "-") {
                t = creature::target_from_json(json::parse(f[7]));
                t_want = creature::target_from_json(json::parse(f[11]));
            }
            creature::Context c;
            c.tick = std::strtoll(f[2].c_str(), nullptr, 10);
            c.zone_step = std::strtoll(f[3].c_str(), nullptr, 10);
            c.turns_open = f[4] == "1";
            c.has_target = f[5] == "1";
            const json::Value turn_ctx = json::parse(f[8]);
            for (const auto& kv : turn_ctx.find("holders")->o) c.holders[std::strtoll(kv.first.c_str(), nullptr, 10)] = kv.second.b;
            if (const json::Value* lo = turn_ctx.find("los"))
                for (const auto& q : lo->a) c.los.push_back(q.i != 0);
            if (const json::Value* ra = turn_ctx.find("rally"))
                for (const auto& q : ra->a) c.rally.push_back(q.i);
            for (const auto& re : split(f[12], ';')) {
                if (re.empty()) continue;
                auto kind_rest = split(re, ':', 2);
                auto at = split(kind_rest[1], '@');
                creature::Nested nn;
                nn.dice_after = std::strtoll(at[2].c_str(), nullptr, 10);
                auto args = split(at[0], ',');
                if (kind_rest[0] == "cast" || kind_rest[0] == "move" || kind_rest[0] == "charge" || kind_rest[0] == "pounce") nn.ok = args.back() == "1";
                c.nested.push_back(nn);
            }
            std::vector<std::string> reactions;
            creature::turn(spell_table, dice, c, e, t, reactions);
            std::string got;
            for (const auto& re : reactions) got += (got.empty() ? "" : ";") + re;
            if (!(e == want)) fail("turn creature", line.substr(0, 100));
            else if (!(e.ab == creature::abilities_from_json(json::parse(f[13])))) fail("turn abilities", line.substr(0, 100));
            else if (c.has_target && !(t == t_want)) { std::string tk; for (const auto& kv : t.tokens) tk += std::to_string(kv.first) + ":" + kv.second.kind + std::to_string(kv.second.until) + " "; fail("turn target got " + tk + " pos " + std::to_string(t.x) + "," + std::to_string(t.y), f[11] + " tick " + f[2] + " " + f[8]); }
            else if (got != f[12]) fail("turn reactions " + got, line.substr(0, 100));
            else if (int64_t(dice.state()) != std::strtoll(f[9].c_str(), nullptr, 10)) fail("turn dice after", line.substr(0, 100));
        } else if (f[0] == "steer") {
            // steer|dice before|tick|searches before|searches after|mode|goal or from|radius|onto|walker before|context|result|walker after|reactions
            ++steers;
            steer::Walker e = steer::walker_from_json(json::parse(f[9]));
            steer::Walker want = steer::walker_from_json(json::parse(f[12]));
            steer::Context c;
            c.tick = std::strtoll(f[2].c_str(), nullptr, 10);
            c.searches_left = std::strtoll(f[3].c_str(), nullptr, 10);
            c.dice = std::strtoll(f[1].c_str(), nullptr, 10);
            const json::Value ctx = json::parse(f[10]);
            if (const json::Value* cl = ctx.find("clear"))
                for (const auto& q : cl->a) c.clear.push_back(q.i != 0);
            if (const json::Value* fr = ctx.find("free"))
                for (size_t k = 0; k < fr->a.size() && k < 4; ++k) c.free_tile[k] = fr->a[k].i != 0;
            if (const json::Value* rt = ctx.find("route"))
                if (rt->type == json::Value::Type::Array) {
                    c.has_route = true;
                    for (const auto& q : rt->a) c.route.push_back({q.a[0].i, q.a[1].i});
                }
            for (const auto& re : split(f[13], ';')) {
                if (re.empty()) continue;
                auto kind_rest = split(re, ':', 2);
                auto at = split(kind_rest[1], '@');
                steer::Move m;
                m.dice_after = std::strtoll(at[2].c_str(), nullptr, 10);
                m.ok = split(at[0], ',').back() == "1";
                c.moves.push_back(m);
            }
            auto xy = split(f[6], ',');
            steer::Vec g{std::strtoll(xy[0].c_str(), nullptr, 10), std::strtoll(xy[1].c_str(), nullptr, 10)};
            std::vector<std::string> reactions;
            bool got_ok = f[5] == "toward" ? steer::toward(c, e, g, std::strtoll(f[7].c_str(), nullptr, 10), f[8] == "1", reactions)
                                           : steer::away(c, e, g, reactions);
            std::string got;
            for (const auto& re : reactions) got += (got.empty() ? "" : ";") + re;
            if (got_ok != (f[11] == "1")) fail("steer result", line.substr(0, 100));
            else if (!(e == want)) fail("steer walker", line.substr(0, 100));
            else if (c.searches_left != std::strtoll(f[4].c_str(), nullptr, 10)) fail("steer searches", line.substr(0, 100));
            else if (got != f[13]) fail("steer reactions " + got, line.substr(0, 100));
        } else if (f[0] == "idle") {
            // idle|dice before|tick|ztick|zone step|decision steps|ticks per second|quiet|sleeping|creature|near answers|outcome|dice after|reactions
            ++idles;
            idle::Body e = idle::body_from_json(json::parse(f[9]));
            idle::Context c;
            c.tick = std::strtoll(f[2].c_str(), nullptr, 10);
            c.ztick = std::strtoll(f[3].c_str(), nullptr, 10);
            c.zone_step = std::strtoll(f[4].c_str(), nullptr, 10);
            c.decision_steps = std::strtoll(f[5].c_str(), nullptr, 10);
            c.ticks_per_second = std::strtoll(f[6].c_str(), nullptr, 10);
            c.quiet = f[7] == "1";
            c.sleeping = f[8] == "1";
            const json::Value nr = json::parse(f[10]);
            for (const auto& q : nr.a) c.near.push_back(q.i != 0);
            for (const auto& re : split(f[13], ';')) {
                if (re.empty()) continue;
                auto at = split(split(re, ':', 2)[1], '@');
                c.dice_after_move = std::strtoll(at[2].c_str(), nullptr, 10);
                c.move_ok = split(at[0], ',').back() == "1";
            }
            std::vector<std::string> reactions;
            std::string out = idle::dispatch(dice, c, e, reactions);
            std::string got;
            for (const auto& re : reactions) got += (got.empty() ? "" : ";") + re;
            if (out != f[11]) fail("idle outcome " + out, line.substr(0, 100));
            else if (got != f[13]) fail("idle reactions " + got, line.substr(0, 100));
            else if (int64_t(dice.state()) != std::strtoll(f[12].c_str(), nullptr, 10)) fail("idle dice after", line.substr(0, 100));
        } else if (f[0] == "decide") {
            // decide|dice before|tick|profile|creature before|context|dice after|creature after|reactions
            ++decides;
            decide::Body e = decide::body_from_json(json::parse(f[4]));
            decide::Body want = decide::body_from_json(json::parse(f[7]));
            decide::Context c;
            c.tick = std::strtoll(f[2].c_str(), nullptr, 10);
            const json::Value dctx = json::parse(f[5]);
            if (const json::Value* g = dctx.find("g1")) c.g1 = g->i;
            if (const json::Value* g = dctx.find("g2")) c.g2 = g->i;
            if (const json::Value* g = dctx.find("invitee")) c.invitee = g->i;
            if (const json::Value* pj = dctx.find("percept")) {
                auto num = [](const json::Value* v) { return v != nullptr ? v->i : int64_t(0); };
                auto flag = [](const json::Value* v) { return v != nullptr && v->type == json::Value::Type::Bool && v->b; };
                for (const auto& q : pj->find("foes")->a) c.p.foes.push_back(q.i);
                c.p.ally_foe = num(pj->find("ally_foe"));
                c.p.prey = num(pj->find("prey"));
                c.p.pile_x = num(pj->find("pile_x"));
                c.p.pile_y = num(pj->find("pile_y"));
                c.p.allies = num(pj->find("allies"));
                c.p.hostiles = num(pj->find("hostiles"));
                c.p.banker = flag(pj->find("banker"));
                for (const auto& q : pj->find("enemies")->a) c.p.enemies.push_back({q.a[0].i, q.a[1].i, q.a[2].i, q.a[3].i, q.a[4].i != 0});
                const json::Value* tm = pj->find("team");
                if (tm != nullptr && tm->type == json::Value::Type::Object) {
                    c.p.has_team = true;
                    c.p.team.leader = num(tm->find("leader"));
                    c.p.team.moved = num(tm->find("moved"));
                    c.p.team.leader_found = flag(tm->find("leader_found"));
                    c.p.team.leader_here = flag(tm->find("leader_here"));
                    c.p.team.hold = flag(tm->find("hold"));
                    c.p.team.guard_here = flag(tm->find("guard_here"));
                    c.p.team.leader_safe = flag(tm->find("leader_safe"));
                    c.p.team.intent = tm->find("intent")->s;
                    c.p.team.role = tm->find("role")->s;
                    const json::Value* lp = tm->find("leader_pos");
                    c.p.team.leader_x = lp->a[0].i;
                    c.p.team.leader_y = lp->a[1].i;
                }
            }
            for (const auto& re : split(f[8], ';')) {
                if (re.empty()) continue;
                auto kind_rest = split(re, ':', 2);
                auto at = split(kind_rest[1], '@');
                decide::Nested nn;
                nn.dice_after = std::strtoll(at[2].c_str(), nullptr, 10);
                if (kind_rest[0] == "ask" || kind_rest[0] == "target") nn.value = std::strtoll(split(at[0], ',').back().c_str(), nullptr, 10);
                c.nested.push_back(nn);
            }
            std::vector<std::string> reactions;
            decide::decide(decide_table, dice, c, f[3], e, reactions);
            std::string got;
            for (const auto& re : reactions) got += (got.empty() ? "" : ";") + re;
            if (!c.errors.empty()) fail("decide " + c.errors[0], line.substr(0, 100));
            else if (!(e == want)) fail("decide body", line.substr(0, 100));
            else if (got != f[8]) fail("decide reactions " + got.substr(0, 200), f[8].substr(0, 200));
            else if (int64_t(dice.state()) != std::strtoll(f[6].c_str(), nullptr, 10)) fail("decide dice after", line.substr(0, 100));
        } else if (f[0] == "reflex") {
            // reflex|part|dice before|tick|ztick|body|dice after|reactions
            ++reflexes;
            reflex::Body e = reflex::body_from_json(json::parse(f[5]));
            reflex::Consts k;
            k.drink_at = decide_table.constant("drink_at");
            k.mana_drink_at = decide_table.constant("mana_drink_at");
            k.rest_below = decide_table.constant("rest_below");
            reflex::Context c;
            c.tick = std::strtoll(f[3].c_str(), nullptr, 10);
            c.ztick = std::strtoll(f[4].c_str(), nullptr, 10);
            for (const auto& re : split(f[7], ';')) {
                if (re.empty()) continue;
                auto kind_rest = split(re, ':', 2);
                auto at = split(kind_rest[1], '@');
                reflex::Nested nn;
                nn.dice_after = std::strtoll(at[2].c_str(), nullptr, 10);
                const size_t eq = at[0].find('=');
                nn.value = eq == std::string::npos ? std::string() : at[0].substr(eq + 1);
                c.nested.push_back(nn);
            }
            dice.set_state(uint64_t(std::strtoll(f[2].c_str(), nullptr, 10)));
            std::vector<std::string> reactions;
            if (f[1] == "drink") reflex::drink(k, dice, c, e, reactions);
            else reflex::spells(k, reflex_spells, dice, c, e, reactions);
            std::string got;
            for (const auto& re : reactions) got += (got.empty() ? "" : ";") + re;
            if (!c.errors.empty()) fail("reflex " + c.errors[0], line.substr(0, 100));
            else if (c.next != c.nested.size()) fail("reflex left answers unused", line.substr(0, 100));
            else if (got != f[7]) fail("reflex reactions " + got.substr(0, 200), f[7].substr(0, 200));
            else if (int64_t(dice.state()) != std::strtoll(f[6].c_str(), nullptr, 10)) fail("reflex dice after", line.substr(0, 100));
        } else if (f[0] == "task" || f[0] == "logout") {
            // task|dice before|tick|body before|body after|result|dice after|reactions (and the same for logout)
            const bool is_task = f[0] == "task";
            (is_task ? tasks_n : logouts) += 1;
            tasks::Body e = tasks::body_from_json(json::parse(f[3]));
            tasks::Body want = tasks::body_from_json(json::parse(f[4]));
            calls::Log log(dice, calls::parse(f[7]));
            const int64_t tick = std::strtoll(f[2].c_str(), nullptr, 10);
            const int result = is_task ? tasks::tick(log, tick, e) : (tasks::logout(log, tick, e) ? 1 : 0);
            if (!log.errors.empty()) fail(f[0] + " " + log.errors[0], line.substr(0, 1500));
            else if (log.next != log.answers.size()) fail(f[0] + " left answers unused", line.substr(0, 1500));
            else if (!(e == want)) fail(f[0] + " body", line.substr(0, 1500));
            else if (result != std::atoi(f[5].c_str())) fail(f[0] + " result", line.substr(0, 1500));
            else if (log.joined() != f[7]) fail(f[0] + " reactions " + log.joined().substr(0, 200), f[7].substr(0, 200));
            else if (int64_t(dice.state()) != std::strtoll(f[6].c_str(), nullptr, 10)) fail(f[0] + " dice after", line.substr(0, 1500));
        } else if (f[0] == "act") {
            if (f[1] == "k") {
                const std::string bad_k = act::check_consts(act_k, json::parse(f[2]));
                if (!bad_k.empty()) fail("act constant " + bad_k + " differs", line.substr(0, 300));
            } else {
            // act|action|dice before|tick|body before|body after|result|dice after|reactions
            ++acts;
            act::Body e = act::body_from_json(json::parse(f[4]));
            act::Body want = act::body_from_json(json::parse(f[5]));
            dice.set_state(uint64_t(std::strtoll(f[2].c_str(), nullptr, 10)));
            calls::Log log(dice, calls::parse(f[8]));
            const int64_t tick = std::strtoll(f[3].c_str(), nullptr, 10);
            const int result = act::run(f[1], log, act_k, act_errands, tick, e);
            if (!log.errors.empty()) fail("act " + f[1] + " " + log.errors[0], line.substr(0, 1500));
            else if (log.next != log.answers.size()) fail("act " + f[1] + " left answers unused", line.substr(0, 1500));
            else if (!e.diff(want).empty()) fail("act " + f[1] + " body differs in " + e.diff(want), line.substr(0, 1500));
            else if (result != std::atoi(f[6].c_str())) fail("act " + f[1] + " result " + std::to_string(result), line.substr(0, 1500));
            else if (log.joined() != f[8]) fail("act " + f[1] + " reactions " + log.joined().substr(0, 300), f[8].substr(0, 300));
            else if (int64_t(dice.state()) != std::strtoll(f[7].c_str(), nullptr, 10)) fail("act " + f[1] + " dice after", line.substr(0, 1500));
            }
        } else if (f[0] == "upkeep") {
            if (f[1] == "k") {
                const std::string bad_k = upkeep::check_consts(upkeep_k, json::parse(f[2]));
                if (!bad_k.empty()) fail("upkeep constant " + bad_k + " differs", line.substr(0, 300));
            } else {
                // upkeep|tick|last|body before|body after
                ++upkeeps;
                upkeep::Body e = upkeep::body_from_json(json::parse(f[3]));
                const upkeep::Body want = upkeep::body_from_json(json::parse(f[4]));
                upkeep::run(upkeep_k, std::strtoll(f[1].c_str(), nullptr, 10), std::strtoll(f[2].c_str(), nullptr, 10), e);
                if (!(e == want)) fail("upkeep body", line.substr(0, 400));
            }
        } else if (f[0] == "zclock") {
            if (f[1] == "k") {
                const std::string bad_k = zoneclock::check_consts(zc_k, json::parse(f[2]));
                if (!bad_k.empty()) fail("zclock constant " + bad_k + " differs", line.substr(0, 300));
            } else {
                // zclock|tick|inputs|outputs
                ++zclocks;
                const zoneclock::StepOut got = zoneclock::step(zc_k, zoneclock::step_in_from_json(json::parse(f[2])));
                if (!(got == zoneclock::step_out_from_json(json::parse(f[3])))) fail("zclock step", line.substr(0, 600));
            }
        } else if (f[0] == "ladder") {
            // ladder|k|{table} once, then ladder|tick|level when it changes: an input (the zclock lines carry its effect)
            if (f[1] == "k") {
                const std::string bad_k = zoneclock::check_ladder_consts(zc_k, json::parse(f[2]));
                if (!bad_k.empty()) fail("ladder constant " + bad_k + " differs", line.substr(0, 300));
            }
        } else if (f[0] == "zorder") {
            // zorder|tick|inputs|outputs
            ++zorders;
            const zoneclock::OrderOut got = zoneclock::order(zc_k, zoneclock::order_in_from_json(json::parse(f[2])));
            if (got.ran) ++zorder_ran;
            if (!(got == zoneclock::order_out_from_json(json::parse(f[3])))) fail("zorder", line.substr(0, 1200));
        } else if (f[0] == "think") {
            ++thinks;
            const std::string err = think::check(think_tables, line, think_counts);
            if (!err.empty()) fail("think " + err, line.substr(0, 400));
        } else if (f[0] == "group") {
            // group|rule|dice before|tick|input|output|dice after|reactions
            ++groups_n;
            const json::Value gin = json::parse(f[4]);
            dice.set_state(uint64_t(std::strtoll(f[2].c_str(), nullptr, 10)));
            calls::Log log(dice, calls::parse(f[7]));
            std::vector<std::string> errs;
            const std::string got = team::run(f[1], gin, log, errs);
            errs.insert(errs.end(), log.errors.begin(), log.errors.end());
            if (!errs.empty()) fail("group " + f[1] + " " + errs[0], line.substr(0, 1500));
            else if (got != f[5]) fail("group " + f[1] + " answered " + got, line.substr(0, 1500));
            else if (log.next != log.answers.size()) fail("group " + f[1] + " left answers unused", line.substr(0, 1500));
            else if (log.joined() != f[7]) fail("group " + f[1] + " reactions " + log.joined(), f[7]);
            else if (int64_t(dice.state()) != std::strtoll(f[6].c_str(), nullptr, 10)) fail("group " + f[1] + " dice after", line.substr(0, 300));
        } else if (f[0] == "memory") {
            // memory|id|kind|other|amount|people before|people after
            ++memories;
            std::map<int64_t, int64_t> people, want;
            const json::Value pb = json::parse(f[5]);
            const json::Value pa = json::parse(f[6]);
            for (const auto& kv : pb.o) people[std::strtoll(kv.first.c_str(), nullptr, 10)] = kv.second.i;
            for (const auto& kv : pa.o) want[std::strtoll(kv.first.c_str(), nullptr, 10)] = kv.second.i;
            decide::note(people, std::strtoll(f[1].c_str(), nullptr, 10), std::strtoll(f[3].c_str(), nullptr, 10), std::strtoll(f[4].c_str(), nullptr, 10));
            if (people != want) fail("memory note", line.substr(0, 100));
        } else if (f[0] == "cap") {
            // cap|died_at or -|zone|tick|result
            ++memories;
            bool has = f[1] != "-";
            std::string dz;
            int64_t dl = 0, dt = 0;
            if (has) {
                const json::Value d = json::parse(f[1]);
                dz = d.find("zone") != nullptr ? d.find("zone")->s : std::string();
                if (const json::Value* v = d.find("level")) dl = v->i;
                if (const json::Value* v = d.find("tick")) dt = v->i;
            }
            if (decide::level_cap(has, dz, dl, dt, f[2], std::strtoll(f[3].c_str(), nullptr, 10)) != std::strtoll(f[4].c_str(), nullptr, 10)) fail("level cap", line.substr(0, 100));
        } else if (f[0] == "due") {
            // due|tick|id,state,asleep;...|dead_next before|id,in dead,asleep,respawn_at,alive;...|dead_next after
            ++due_lines;
            std::vector<int64_t> dead;
            std::set<int64_t> asleep;
            std::map<int64_t, ground::DueBody> bodies;
            auto after = split(f[4], ';');
            size_t k = 0;
            for (const auto& en : split(f[2], ';')) {
                if (en.empty()) continue;
                auto q = split(en, ',');
                auto a = split(after[k++], ',');
                int64_t id = std::strtoll(q[0].c_str(), nullptr, 10);
                dead.push_back(id);
                if (q[2] == "1") asleep.insert(id);
                ground::DueBody b;
                b.exists = q[1] != "0";
                b.alive_before = q[1] == "2";
                b.alive_after = a[4] == "1";
                b.respawn_at_after = std::strtoll(a[3].c_str(), nullptr, 10);
                bodies[id] = b;
            }
            int64_t dead_next = std::strtoll(f[3].c_str(), nullptr, 10);
            ground::respawn_due(dead, asleep, dead_next, bodies);
            std::vector<int64_t> want_dead;
            std::set<int64_t> want_asleep;
            for (const auto& en : after) {
                if (en.empty()) continue;
                auto a = split(en, ',');
                int64_t id = std::strtoll(a[0].c_str(), nullptr, 10);
                if (a[1] == "1") want_dead.push_back(id);
                if (a[2] == "1") want_asleep.insert(id);
            }
            if (dead != want_dead) fail("due dead list", line);
            else if (asleep != want_asleep) fail("due asleep", line);
            else if (dead_next != std::strtoll(f[5].c_str(), nullptr, 10)) fail("due next", line);
        } else {
            fail("unknown line", line);
        }
    }
    if (upkeeps > 0) std::printf("replay: %ld upkeeps\n", upkeeps);
    if (zclocks > 0 || zorders > 0) std::printf("replay: %ld zone steps, %ld zone orders (%ld worked the tiers out again)\n", zclocks, zorders, zorder_ran);
    if (thinks > 0) {
        std::printf("replay: %ld whole ticks of an adventurer:\n", thinks);
        for (const auto& kv : think_counts) std::printf("replay:   %s %lld\n", kv.first.c_str(), (long long)kv.second);
    }
    for (const auto& kv : drawing) std::printf("replay: reaction %s drew dice %ld times\n", kv.first.c_str(), kv.second);
    std::printf("replay: %ld lines (%ld melee, %ld shots, %ld shield tries, %ld effects, %ld expiries, %ld hits, %ld kills, %ld sweeps, %ld owner checks, %ld respawns, %ld uses, %ld casts, %ld targets, %ld turns, %ld steers, %ld idles, %ld decisions, %ld memories, %ld reflexes, %ld tasks, %ld logouts, %ld actions, %ld team rules, %ld due, %ld skipped): %ld differ\n", n, melee, shot, shield, applied, expired, damaged, killed, swept, owned_checks, respawned, used, casts, targets, turns, steers, idles, decides, memories, reflexes, tasks_n, logouts, acts, groups_n, due_lines, skipped, bad);
    return bad == 0 ? 0 : 1;
}
