<p align="center"><img src="assets/icon/icon_128.png" width="128" alt="IridiumAO"></p>

# IridiumAO

A single-player, top-down, tile-based RPG for macOS (Apple Silicon), built with Godot 4.
Original game: its own name, world, creatures and art.

## Install (Mac, Apple Silicon)

1. Build it: `tools/build_client.sh` makes `export/IridiumAO.app` and
   `export/IridiumAO-<app>.<pack>.zip` (needs the Godot 4.7.2 export
   templates installed).
2. Unzip, drag `IridiumAO.app` to Applications.
3. The app is signed ad hoc, not notarised: for a zip that came through a
   browser, open it the first time with right-click, Open.

## Run

```bash
godot --path .
```

## Test

```bash
tools/test_all.sh                                                    # every rule test, in parallel (~35 s)
TESTS=ai godot --headless --path . --script res://tests/run_tests.gd # one group (ai, combat, items, world, factions, people, save)
TESTS=quick godot --headless --path . --script res://tests/run_tests.gd   # all but the three slow tests (~45 s)
```

## Controls

Every key can be changed in the settings (Esc in the game, or Settings on the title screen, then Keys); this table shows the defaults.

<!-- keys:start (made by tools/readme_keys.gd from view/bindings.gd; do not edit by hand) -->
| Key | Action |
|---|---|
| WASD / arrows | Move one tile, or turn to face a blocked tile (also down, left and right) |
| Space | Melee attack the tile you face (hold) |
| F | Gather from the tile you face (hold): chop a tree, mine a rock, fish in water, cut herbs from a patch (needs the tool: hatchet, pickaxe, rod, sickle) |
| H | Cast Mend on your picked friend if they are within 6 tiles and in sight, otherwise on yourself |
| 1-0 | Use a quick slot (1 and 2 start with the red and blue potion) |
| I | Show the Inventory tab of the side panel |
| U | Show the Spells tab of the side panel |
| F6 | Sit and recover mana faster (more with the Meditation skill); press again, move, or be hit to stand up. The aura changes every 10 levels |
| J | Mount or dismount your best horse (bought from a stable master; kept when you die): faster, a little more damage and armour, growing with Riding. Not in towns or dungeons |
| O | Try to hide (a chance that grows with the Hiding skill; keep pressing). Hidden, creatures lose track of you and your next blow hits harder; moving, acting or being hit gives you away |
| Tab | Open the bag as a keyboard menu: arrows move the highlight, Enter uses or equips, Esc closes |
| B | Open the bestiary: creatures you have killed, their rank, feats and drops |
| K | Show or hide your skills and attributes |
| T | Target the nearest creature; press again for the next one. With Shift: pick the nearest friend (a character of your side) for Mend, the cures and other friendly spells; press again for the next one. In safe mode a left click on a friend picks them too. Esc clears it |
| R | Shoot, throw (knives or axes from the bag, when you have no bow) or cast at the target (picks the nearest creature if there is none) |
| E | Talk to whoever you face: merchant (buy, sell), banker (vault), warden (quests), smith (forge), carpenter, tailor, alchemist, cook (each their own trade). Shops open as a keyboard menu: arrows move, Left/Right switch between their goods and your bag, Enter chooses, Esc closes. On an adventurer: ask them to team up (they answer by how sociable they are, your levels and what they remember of you); on a teammate: Wait here or Follow me, Part ways |
| Enter | Open the chat line: Enter sends, Esc closes. Plain text is said to those near you; /z the whole zone, /t your team, /w Name (or /w "Two Words") a whisper, /r a reply to the last whisper |
| V | Open or close the friends window (online): friends and where they are, requests, whisper, remove, mute |
| X | Open the trade window (online): ask a player within 3 tiles to trade, or leave a trade (that cancels it). /trade Name asks by name; both offer items and gold, both confirm, and the server swaps them only if both still have what was offered |
| Y | Accept an adventurer's invitation to team up (it shows above the quick slots for 10 seconds) |
| L | Open or close the team window (or the Team button): who is in your team with their health and mana, where they are; 1 Wait here / Follow me, 2 Leave the team, Esc or L closes |
| G | Pick up the loot on your tile |
| N | Open or close the map: Tab and Shift+Tab switch World / Area / Dungeon, arrows move the cursor or pick a floor, Enter opens the area under the cursor, Esc closes |
| M | Sound on or off (all music and effects; off by default, remembered between sessions) |
| P | Safe mode on or off: on (the default), you never strike your own faction; off, striking your own makes you Unsworn |
| F5 | Save the game now |
| F3 | Show or hide what each adventurer nearby is doing (debug) |
| F7 | Switch between the new and the older world art |
| F9 | Delete the save and create a new character (online: log out) |
| Left click | Shoot a creature with a bow in hand; otherwise cast your attack spell at it |
| Right click | Cast your attack spell, even with a bow in hand |
| Right click (as a ghost) | Stand beside a priest or healer and right-click them to live again |
| (walk into water) | With a rowboat in the bag (from a shipwright), walking into water boards it and you row; stepping onto land leaves it at the shore. Rowing trains Navigation |
| 1-9 / Esc | When someone asks you something (the harbour master, the Free Speaker, the Dawn Shrine): pick an answer, or close |
| Esc | Clear the picked friend; otherwise open the settings (Settings: volumes, window, scale, and Keys, where each action's keys can be changed) |
| (none) | The game saves itself: every 30 seconds, on changing zone, on losing focus and on closing. Time stops while it is closed |
<!-- keys:end -->

## Layout

- `sim/` is the whole game as plain scripts with no nodes: map, entities, combat, AI, saving.
  It advances in fixed 20 Hz ticks from a seeded RNG, so it is deterministic and runs headless.
- `view/` draws the simulation state and turns input into simulation calls. It holds no rules.
- `tests/` is a headless test runner over `sim/`.

## Play-test robot

`tools/playtest.gd` opens the real game and plays it through real input: it clicks the
creation screen, types a name, walks around town, buys and sells, banks, takes quests,
saves and reloads, hunts with a bow, mines, travels to the crypt and back; then starts a
second character with F9 and casts spells, fights in melee, earns the forge and crafts,
dies and wakes up in town; and finally closes the window. It checks the result of each step and saves screenshots. It needs a window,
uses its own save file, and exits with 0 only if every check passed:

```bash
godot --path . --script res://tools/playtest.gd
```

## Balance

`tools/balance.gd` plays every class against every hostile creature with a simple bot, at
three levels of character, and prints win rates and damage taken. Run it after changing
numbers in `sim/data.gd`:

```bash
godot --headless --path . --script res://tools/balance.gd
```

## Maps

The world is laid out in `sim/world_spec.gd`: areas on a grid (each with its level band,
biome, town and creatures) and dungeons with their floors. `tools/build_maps.gd` turns it
into `maps/`: one JSON file per area and per dungeon floor (one character per tile; legend
at the top of `sim/map_loader.gd`) and `maps/world.json`, the index the game loads.
Neighbouring areas are joined along most of their shared edge, as in ImperiumAO, with a
road through the middle. To change the world, edit the spec and rebuild:

```bash
godot --headless --path . --script res://tools/build_maps.gd
```

The full world design, including the parts not yet built, is `docs/WORLD.md`.

## Art

The art and sound effects in `assets/` are original to this project and are produced by a
script, so they can be changed and regenerated:

```bash
python3 tools/make_art.py
```

Every visual is requested by logical name (`tile_grass_0`, `actor_wolf_d_1`, `item_wood`, ...).
The view uses the PNG with that name in `assets/` and falls back to simple shapes drawn in code
when there is none, so art can be replaced file by file. Actors are 64x96 with four directions
(`d`, `u`, `l`, `r`) and three frames; tiles and item icons are 64x64. Only add art you have the
rights to use, and keep its licence next to it.
