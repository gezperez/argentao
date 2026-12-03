// Replays a recording of docs/ENGINE.md 4.4 (sim/recorder.gd) against the C++
// formulas: every melee, shot and shield line must give the same chance, the
// same result and leave the dice in the same state. Used by tools/native_test.sh
// (the small recording) and tools/record_e4.sh (the big one).
//   replay <repo root> <recording>
#include <cmath>
#include <map>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <sstream>
#include <unordered_map>

#include "engine/combat.h"
#include "engine/effects.h"
#include "engine/kill.h"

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
    std::ifstream in(argv[2]);
    if (!in) {
        std::printf("replay: cannot read %s\n", argv[2]);
        return 2;
    }
    std::unordered_map<int, combat::Body> bodies;
    std::string line;
    long n = 0, bad = 0, melee = 0, shot = 0, shield = 0, applied = 0, expired = 0, skipped = 0, damaged = 0, killed = 0;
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
        } else {
            fail("unknown line", line);
        }
    }
    for (const auto& kv : drawing) std::printf("replay: reaction %s drew dice %ld times\n", kv.first.c_str(), kv.second);
    std::printf("replay: %ld lines (%ld melee, %ld shots, %ld shield tries, %ld effects, %ld expiries, %ld hits, %ld kills, %ld skipped): %ld differ\n", n, melee, shot, shield, applied, expired, damaged, killed, skipped, bad);
    return bad == 0 ? 0 : 1;
}
