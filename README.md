# Argentao

A single-player, top-down, tile-based RPG for macOS (Apple Silicon), built with Godot 4.
Original game: its own name, world, creatures and art.

## Run

```bash
godot --path .
```

## Test

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

## Controls

| Key | Action |
|---|---|
| WASD / arrows | Move one tile, or turn to face a blocked tile |
| Space | Melee attack the tile you face |
| Left click | Cast Spark on a creature |
| H | Cast Mend on yourself |
| 1 / 2 | Drink a red / blue potion |
| I | Show or hide the bag; click an item to use or equip it, click a slot to remove it |
| E | Trade with the merchant you face; click to buy, click your items to sell |
| F5 | Save |

## Layout

- `sim/` is the whole game as plain scripts with no nodes: map, entities, combat, AI, saving.
  It advances in fixed 20 Hz ticks from a seeded RNG, so it is deterministic and runs headless.
- `view/` draws the simulation state and turns input into simulation calls. It holds no rules.
- `tests/` is a headless test runner over `sim/`.

## Art

All visuals are requested by logical name (`tile_grass`, `actor_wolf`, ...). A PNG with that
name in `assets/` replaces the built-in art drawn in code; nothing else changes. Only add art
you have the rights to use, and keep its licence next to it.
