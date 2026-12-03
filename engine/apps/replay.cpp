// Replays a recording of docs/ENGINE.md 4.4 (sim/recorder.gd) against the C++
// formulas: every melee, shot and shield line must give the same chance, the
// same result and leave the dice in the same state. Used by tools/native_test.sh
// (the small recording) and tools/record_e4.sh (the big one).
//   replay <repo root> <recording>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <sstream>
#include <unordered_map>

#include "engine/combat.h"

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
    std::ifstream in(argv[2]);
    if (!in) {
        std::printf("replay: cannot read %s\n", argv[2]);
        return 2;
    }
    std::unordered_map<int, combat::Body> bodies;
    std::string line;
    long n = 0, bad = 0, melee = 0, shot = 0, shield = 0;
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
        } else {
            fail("unknown line", line);
        }
    }
    std::printf("replay: %ld lines (%ld melee, %ld shots, %ld shield tries): %ld differ\n", n, melee, shot, shield, bad);
    return bad == 0 ? 0 : 1;
}
