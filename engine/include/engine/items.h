#pragma once
// World.use_item (sim/world.gd): drinking and eating (heal, mana, stamina,
// cures, an effect) and reading a scroll that teaches a spell. docs/ENGINE.md E4b.
#include <cstdint>
#include <map>
#include <string>
#include <vector>

#include "engine/dice.h"
#include "engine/effects.h"
#include "engine/json.h"

namespace engine::items {

constexpr int64_t ITEM_DELAY = 12;

struct Item {
    bool has_slot = false, throw_weapon = false, has_teaches = false, has_heal = false, has_mana = false, has_stamina = false, has_effect = false;
    std::string teaches, effect;
    int64_t heal = 0, mana = 0, stamina = 0, effect_ticks = 600;
    std::vector<std::string> cures;
};
struct Spell {
    std::string who_group;           // "common", "casters", ... when `who` is a word
    std::vector<std::string> who;    // the classes when it is a list
    bool has_magic = false;
    int64_t magic = 0, level = 1;
};
struct ClassInfo {
    std::string id, magic_group;
    int64_t mana_gain = 0;
    std::vector<std::string> spells;
};

// content/items.json, spells.json and classes.json.
class Table {
public:
    explicit Table(const std::string& root);
    const Item* item(const std::string& id) const;
    const Spell* spell(const std::string& id) const;
    const ClassInfo* klass(const std::string& id) const;
    // Combat.spell_classes: the classes that may learn the spell, in the order of classes.json.
    std::vector<std::string> spell_classes(const std::string& spell_id) const;

private:
    std::map<std::string, Item> items_;
    std::map<std::string, Spell> spells_;
    std::map<std::string, ClassInfo> classes_;
    std::vector<std::string> class_order_;
};

// What use_item reads and writes of a body (sim/recorder.gd use_state).
struct UseBody {
    effects::FxBody fx;  // alive, hp, effects... (what apply_effect needs)
    std::string class_id;
    int64_t level = 1, magic = 0, mana = 0, max_mana = 0, sta = 0, max_sta = 0, item_at = 0;
    std::vector<std::string> learned, grandfathered;
    std::map<std::string, int64_t> inventory;
    bool operator==(const UseBody& o) const;
};
UseBody usebody_from_json(const json::Value& v);

// World._after: when a blow, spell or item held back by the zone's step is ready.
int64_t after(int64_t tick, int64_t zone_step, bool turns_open, const effects::FxBody& e, int64_t old_at, int64_t n);

// World.use_item. True when the item was used up.
bool use_item(const Table& table, const effects::Table& fx, Dice& dice, int64_t tick, bool turns_open, int64_t zone_step, UseBody& e,
              const std::string& item_id);

}  // namespace engine::items
