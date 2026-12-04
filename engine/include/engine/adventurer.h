#pragma once
// An adventurer's mind over the rows (docs/ENGINE.md E7a e1b): the four bodies of the families (decide, act, task, reflex: `think::Chain`)
// made from a row and its saved record, refreshed from the row at each tick and written back to it after the phases. The mind that has no
// row (what it asked whom, its errand, the town trip's task, where it last saw its prey) lives in the chain, kept by the zone's runtime.
#include <cstdint>

#include "engine/think.h"
#include "engine/world.h"

namespace engine::adventurer {

// The chain of the adventurer on row `row`, from the row, the warm block and the record the save holds.
think::Chain make_chain(const World& w, const Zone& z, size_t row);
// What the world changed in the row since the last tick (health, mana, potions, threat, who it is, where): read into the chain.
void refresh(think::Chain& c, const World& w, const Zone& z, size_t row, int64_t ztick);
// What the phases changed: written to the row (the activity, the target, the team, the heading, the loot tile, the threat table).
// (The activity names are interned on first sight: the table of a world the step only reads.)
void write_back(const think::Chain& c, const World& w, Zone& z, size_t row);

}  // namespace engine::adventurer
