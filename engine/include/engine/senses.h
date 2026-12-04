#pragma once
// What an adventurer sees for one decision (sim/ai/senses.gd `look`, docs/ENGINE.md E7a e1a), and the rules of who may harm whom that it
// reads (World._can_harm, peaceful, _claimed_by_other, Rules.enemies), over the rows of a zone and its grid.
#include <cstdint>
#include <vector>

#include "engine/world.h"
#include "engine/zone_step.h"

namespace engine::senses {

// What Senses.look worked out, as body ids (-1: none).
struct Look {
    std::vector<int32_t> foes;     // nearest first: creatures targeting it within 8, characters with threat on it within 8
    std::vector<int32_t> enemies;  // nearest first: characters it could fight within 10
    int32_t ally_foe = -1, prey = -1;
    int64_t allies = 0, hostiles = 0;
    int32_t pile_x = -1, pile_y = -1;  // the tile to loot, or (-1, -1)
};

// The zone as the rules see it: the world (names, the other zones' bodies are not needed), the zone, its map facts and runtime.
struct Area {
    const World* w;
    const Zone* z;
    const zone_step::Env* env;
    const zone_step::Runtime* rt;
    bool beginner = false;  // GameMap.beginner(): the Isle and the grounds
};

bool is_character(const Hot& h);
// Rules.enemies: opposite sides.
bool enemies(const World& w, const Hot& a, const Hot& b);
// World._can_harm(a, b) (rows by index in the zone).
bool can_harm(const Area& ar, size_t a, size_t b);
// World.peaceful(a, b).
bool peaceful(const Area& ar, size_t a, size_t b);
// Senses.look for the character on row `row`.
Look look(const Area& ar, size_t row);
// Senses.foes_on: creatures and soldiers (and folk) fighting row `row` within 8 tiles, nearest first.
std::vector<int32_t> foes_on(const Area& ar, size_t row);

}  // namespace engine::senses
