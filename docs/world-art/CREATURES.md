# Creatures (B2)

Written by `python3 tools/world_art.py creatures` into `assets/world/creatures/<id>/`. Not used by the
game yet (step B3). Each creature has 12 frames: `<d>_<n>.png`, d = d l r u, n = 0 standing, 1 and 2
the two steps of the walk (the game's walk cycle is 1, 0, 2, 0).

A frame is bottom-anchored like a character's: the feet end 7 rows above its bottom, and it is placed
centred on its tile. Frames are at least 56 wide; larger creatures have larger frames.

| Creature | Shape | Size | Frame |
|---|---|---|---|
| rat | beast | 0.75 | 56x56 |
| giant_rat | beast | 0.9 | 56x56 |
| cellar_spider | crawler (spider) | 0.8 | 56x56 |
| rat_matron (boss) | beast | 1.3 | 80x80 |
| web_lurker | crawler (spider) | 1 | 56x56 |
| rootwarden (boss) | biped (plant) | 1.5 | 88x120 |
| stone_foreman (boss) | biped (golem) | 1.6 | 88x128 |
| sand_king (boss) | biped (skeleton) | 1.4 | 80x112 |
| obsidian_matriarch (boss) | drake | 1.6 | 128x120 |
| broodmother (boss) | crawler (spider) | 1.6 | 96x96 |
| beetle | crawler (beetle) | 0.85 | 56x56 |
| wolf | beast | 1 | 56x56 |
| bandit | biped (person) | 1 | 56x80 |
| skeleton | biped (skeleton) | 1 | 56x80 |
| boar | beast | 1 | 56x56 |
| spider | crawler (spider) | 1 | 56x56 |
| bandit_archer | biped (person) | 1 | 56x80 |
| hedge_mage | biped (person) | 1 | 56x80 |
| wraith | biped (spirit) | 1 | 56x80 |
| ghoul | biped (flesh) | 1 | 56x80 |
| bone_knight (boss) | biped (skeleton) | 1.2 | 72x104 |
| shore_crab | crawler (crab) | 0.85 | 56x56 |
| adder | serpent | 0.9 | 56x56 |
| greymane (boss) | beast | 1.3 | 80x80 |
| grey_wolf | beast | 1.1 | 64x64 |
| hermit_crab | crawler (crab) | 0.95 | 56x56 |
| smuggler | biped (person) | 1 | 56x80 |
| marsh_viper | serpent | 1 | 56x56 |
| bog_slime | blob (slime) | 1 | 56x56 |
| bone_rat | beast | 0.8 | 56x56 |
| sewer_rat | beast | 0.85 | 56x56 |
| vault_guard | biped (skeleton) | 1.1 | 72x96 |
| gutter_king (boss) | biped (ratman) | 1.4 | 88x120 |
| bog_hag | biped (person) | 0.95 | 56x80 |
| old_nettle (boss) | biped (person) | 1.4 | 80x112 |
| tide_crab | crawler (crab) | 1 | 56x56 |
| wreck_looter | biped (person) | 1 | 56x80 |
| drowned_sailor | biped (flesh) | 1 | 56x80 |
| lamplighter (boss) | biped (person) | 1.3 | 80x104 |
| shoal_crab | crawler (crab) | 1.1 | 72x72 |
| gull_harpy | biped (harpy) | 1 | 56x80 |
| coilkin | biped (naga) | 1.1 | 64x88 |
| coil_priestess | biped (naga) | 1.1 | 64x88 |
| coiled_queen (boss) | biped (naga) | 1.6 | 88x128 |
| highwayman | biped (person) | 1 | 56x80 |
| lynx | beast | 0.95 | 56x56 |
| carapace_beetle | crawler (beetle) | 1.1 | 64x64 |
| marsh_wisp | wisp | 1 | 56x56 |
| bull_toad | blob (toad) | 1 | 56x56 |
| brown_bear | beast | 1.3 | 80x80 |
| thornback | biped (plant) | 1.1 | 64x88 |
| cave_weaver | crawler (spider) | 1.1 | 64x64 |
| catacomb_warden (boss) | biped (skeleton) | 1.3 | 80x104 |
| mountain_goat | beast | 1 | 56x56 |
| rock_golem | biped (golem) | 1.2 | 72x104 |
| bone_guard | biped (skeleton) | 1.1 | 64x88 |
| barrow_wight | biped (spirit) | 1.1 | 64x88 |
| frost_wolf | beast | 1.1 | 64x64 |
| snow_troll | biped (flesh) | 1.4 | 80x112 |
| frost_slime | blob (slime) | 1 | 56x56 |
| frost_wisp | wisp | 1 | 56x56 |
| walrus | blob (walrus) | 1.2 | 72x72 |
| snow_leopard | beast | 1 | 56x56 |
| rime_skeleton | biped (skeleton) | 1 | 56x80 |
| snow_warg | beast | 1.2 | 72x72 |
| rime_crawler | crawler (spider) | 1.1 | 64x64 |
| polar_bear | beast | 1.4 | 80x80 |
| frost_giant | biped (flesh) | 1.5 | 88x120 |
| ice_golem | biped (golem) | 1.3 | 80x104 |
| winter_shaman | biped (person) | 1 | 56x80 |
| rime_hound | beast | 1.1 | 72x72 |
| ice_wyvern | drake | 1.1 | 88x80 |
| banshee | biped (spirit) | 1 | 56x80 |
| rime_wyrm (boss) | drake | 1.5 | 120x112 |
| war_hound | beast | 1.1 | 64x64 |
| deserter | biped (person) | 1 | 56x80 |
| sand_cobra | serpent | 1 | 56x56 |
| giant_scorpion | crawler (scorpion) | 1.1 | 64x64 |
| cinder_hound | beast | 1.1 | 64x64 |
| dune_stalker | beast | 1.1 | 64x64 |
| basilisk | serpent | 1.2 | 72x72 |
| dune_rhino | beast | 1.4 | 80x80 |
| tomb_mummy | biped (flesh) | 1 | 56x80 |
| salamander | serpent | 1 | 56x56 |
| fire_imp | biped (flesh) | 0.8 | 56x64 |
| magma_golem | biped (golem) | 1.3 | 80x104 |
| ash_giant | biped (flesh) | 1.5 | 88x120 |
| drake | drake | 1 | 80x72 |
| flame_wraith | biped (spirit) | 1.1 | 64x88 |
| elder_drake | drake | 1.2 | 104x96 |
| infernal | biped (flesh) | 1.4 | 80x112 |
| ashen_dragon (boss) | drake | 1.6 | 128x120 |
| cutthroat | biped (person) | 1 | 56x80 |
| reef_crab | crawler (crab) | 1.1 | 64x64 |
| powder_gunner | biped (person) | 1 | 56x80 |
| siren | biped (person) | 1 | 56x80 |
| sea_serpent | serpent | 1.4 | 80x80 |
| corsair_captain | biped (person) | 1 | 56x80 |
| drowned_one | biped (flesh) | 1 | 56x80 |
| leviathan (boss) | serpent | 1.9 | 112x112 |
| concord_guard | biped (person) | 1 | 56x80 |
| concord_patrol | biped (person) | 1 | 56x80 |
| ember_raider | biped (person) | 1 | 56x80 |
| concord_soldier | biped (person) | 1 | 56x80 |
| ember_soldier | biped (person) | 1 | 56x80 |
| warlord | biped (person) | 1.1 | 72x96 |
| concord_captain | biped (person) | 1 | 56x80 |
| ember_captain | biped (person) | 1 | 56x80 |
| concord_general | biped (person) | 1.1 | 64x88 |
| ember_general | biped (person) | 1.1 | 64x88 |
| host_guard | biped (person) | 1 | 56x80 |
| merchant | biped (person) | 1 | 56x80 |
| warden | biped (person) | 1 | 56x80 |
| smith | biped (person) | 1 | 56x80 |
| carpenter | biped (person) | 1 | 56x80 |
| tailor | biped (person) | 1 | 56x80 |
| alchemist | biped (person) | 1 | 56x80 |
| cook | biped (person) | 1 | 56x80 |
| ranger | biped (person) | 1 | 56x80 |
| steward | biped (person) | 1 | 56x80 |
| concord_quartermaster | biped (person) | 1 | 56x80 |
| host_quartermaster | biped (person) | 1 | 56x80 |
| stable_master | biped (person) | 1 | 56x80 |
| magician | biped (person) | 1 | 56x80 |
| shipwright | biped (person) | 1 | 56x80 |
| trainer | biped (person) | 1 | 56x80 |
| castaway_elder | biped (person) | 1 | 56x80 |
| marshal | biped (person) | 1 | 56x80 |
| north_smith | biped (person) | 1 | 56x80 |
| free_speaker | biped (person) | 1 | 56x80 |
| pardoner | biped (person) | 1 | 56x80 |
| ember_confessor | biped (person) | 1 | 56x80 |
| priest | biped (person) | 1 | 56x80 |
| healer | biped (person) | 1 | 56x80 |
| harbour_master | biped (person) | 1 | 56x80 |
| caravan | wagon | 1.4 | 80x80 |
| host_caravan | wagon | 1.4 | 80x80 |
| citizen | biped (person) | 1 | 56x80 |
| porter | biped (person) | 1 | 56x80 |
| fisher | biped (person) | 1 | 56x80 |
| child | biped (person) | 0.8 | 56x64 |
| banker | biped (person) | 1 | 56x80 |

## Region skins

A creature dressed for its region (`Data.REGION_SKINS`) has frames of its own, drawn from its
skin's colour (the tint's hue at the creature's own brightness) instead of a darkening tint:
`assets/world/creatures/<template>@<landmass>/`, the same 12 frames and the same size as the
plain creature, with its own entry in `index.json`.

| Folder | Skin | Colour |
|---|---|---|
| rat@grounds_saltmere | Dock Rat | 977944 |
| giant_rat@grounds_saltmere | Wharf Rat | 786036 |
| beetle@grounds_saltmere | Sand Beetle | 675319 |
| wolf@grounds_saltmere | Marsh Wolf | 82aa7a |
| greymane@grounds_saltmere | Brinefang | 9bc3ce |
| adder@grounds_saltmere | Mud Adder | 736543 |
| boar@grounds_saltmere | Bog Boar | 657148 |
| bandit@grounds_saltmere | Wrecker | 4d749b |
| bandit_archer@grounds_saltmere | Wrecker Archer | 446688 |
| spider@grounds_saltmere | Marsh Spider | 354c31 |
| rat@grounds_cinderfall | Ash Rat | 845454 |
| giant_rat@grounds_cinderfall | Soot Rat | 3a2525 |
| beetle@grounds_cinderfall | Coal Beetle | 221616 |
| wolf@grounds_cinderfall | Ember Wolf | d37c51 |
| greymane@grounds_cinderfall | Blackmane | 6f5046 |
| adder@grounds_cinderfall | Ash Adder | 844c35 |
| boar@grounds_cinderfall | Cinder Boar | 8c502f |
| bandit@grounds_cinderfall | Scavenger | ae6539 |
| bandit_archer@grounds_cinderfall | Scavenger Archer | 995932 |
| spider@grounds_cinderfall | Ash Spider | 4e342e |

142 creatures and 20 region skins, 1944 frames.
