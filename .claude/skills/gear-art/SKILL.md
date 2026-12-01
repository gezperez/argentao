---
name: gear-art
description: Draw the art for ONE worn item of Argentao (an armour, helmet, shield or weapon) from a recipe, check it, and show it in the real game. Use when asked to "draw", "make the art for" or "do the next" gear item. One item per run.
---

# Gear art: one item per run

You draw the art for **one** worn item, prove it works in the real game,
report, and stop. Do not start a second item in the same run.

Read `docs/GEAR_ART.md` sections 3 (the art line), 4 (materials) and 5 (the
catalogue) before your first item. They are the rules of taste. This file is
the procedure.

## What exists

| Thing | Where | What it does |
|---|---|---|
| Recipes | `tools/gear_recipes.py` | One function per look. You add yours here. |
| Forms, materials, poses | `tools/gear_sample.py` | The library. Read it, do not change it without saying so. |
| The item tool | `tools/gear_art.py` | Renders a look's 40 frames, makes its sheet, runs the checks, lists items. |
| The real-game preview | `tools/gear_preview.gd` | Opens the game, wears the item, saves a picture. Needs a window. |
| Frames | `assets/gear/<slot>/<look>/` | 40 PNGs a look, 56 by 80 pixels each. |
| Sheets and previews | `docs/gear/` | What you look at to judge your work. |
| The game's drawing | `view/main.gd`, `_draw_gear` | Stacks the frames of what a character wears. You do not change it. |

An **item** is an entry of `Data.ITEMS` in `sim/data.gd` (`plate_armor`). A
**look** is a name for a drawing (`plate_fine`). An item points at its look
with `"gear": "<look>"`. Several items may share a look only if they are
meant to look the same.

A character is drawn from gear frames only when **every** piece it wears has
a look with frames. Otherwise the game falls back to the older sprite.

## Rules that do not bend

1. **Everything is ours.** Never open, copy, trace or sample colours from
   another game's images. The reference is a style, described in
   `docs/GEAR_ART.md`. Names are ours too.
2. **One item per run.** Finish it or say exactly where it stands.
3. **Only these files change:** `tools/gear_recipes.py` (your recipe),
   `sim/data.gd` (the one `"gear"` key on your item, nothing else),
   `assets/gear/...` and `docs/gear/...` (made by the tools). If you think
   the library, the view or a test must change, stop and say why.
4. **Do not commit or push** unless the owner tells you to.
5. **Another session may be editing `sim/`.** Before touching
   `sim/data.gd` run `git status --short sim/data.gd`. If it is already
   modified by someone else's work, make your one-line edit anyway but say
   so in your report.
6. **Colours come from `MAT`** in `tools/gear_sample.py`, by name. If you
   need a material that is not there, add it to `MAT` with seven tones dark
   to light and say so in your report. Never write a loose colour.
7. **Look at your pictures.** Open each sheet and preview with the Read
   tool and judge it by the checklist below. A passing check is not a good
   drawing.

## The procedure

### 1. Pick the item

If the owner named an item, use it. Otherwise:

```bash
python3 tools/gear_art.py items
```

Take the first line marked `TO DO` in this order of slots: armor, helmet,
shield, weapon; lowest level first. Tell the owner which one you took.

Read the item's line in `sim/data.gd`: its name, slot, level, and any
`family`, `army`, `forbidden`, `bane`, `stab`, `ranged` keys. From the name
and level decide, and write down in your report:

- **Family** (`docs/GEAR_ART.md` 5.2 to 5.5): plate, mail, leather, robe,
  clothes; helm, cap, circlet; the shield's shape; the weapon's kind.
- **Line** (5.1): sold (plain), crafted (fine), dropped (signature), boss,
  army. Today most items are sold, crafted and dropped all at once (the
  split of `docs/ITEMS.md` is not built yet), so go by the item itself:
  - it has an `"army"` key: **army**;
  - its name is a plain material and a thing (Leather cap, Iron sword,
    Wooden shield, Chain mail, Steel sword): **sold**;
  - its name has an adjective of quality or a maker's word (Fine, Master,
    Engraved, Tempered, Gilded): **crafted**;
  - its name is a creature's or a place's (Drake, Bone, Spider, Frost) and
    it appears only in creatures' `"drops"`: **dropped**;
  - if you still cannot tell, treat it as sold and say so.
- **Two main colours and one accent**, as material names.
- **One sentence** describing it, in plain words.

### 2. Check whether a look already fits

```bash
python3 tools/gear_art.py list
```

If an existing look is exactly right (same shape, same colours), reuse it:
skip to step 6. If an existing recipe has the right shape but other
colours, add a new look that calls the same function with other materials
(see `helm_iron` and `helm_crested`). Only write a new recipe function when
the shape is new.

## The character design (owner's choice, 2026-12-01)

The owner chose a **soft, rounded figure**: see `docs/gear-compare2.png`.
Everything you draw sits on it.

- **A round head** about 15 pixels across, with **two plain dark eyes and
  a glint, and nothing else**: no nose, mouth, brows or whites of the eye.
  An earlier design with detailed eyes was rejected as creepy. Never add
  facial detail.
- **Skin is smooth** (`skin_soft`): no checker pattern on skin.
- **A short, rounded body.** Dwarves and gnomes are broad and shorter, and
  dwarves are bearded (`dwarf_m_0`).
- **Helmets should show well:** the head is kept small for that. A helmet
  leaves the eyes visible unless it is meant to close the face.
- **Gear must not crowd the figure.** The body is small: prefer a few bold
  shapes to many small ones, and keep shoulder plates, shields and weapons
  from covering the chest and face.
- The head's size is `s["hr"]` (its radius). Size anything worn on the
  head from it (`r = s["hr"]`), never from a fixed number, so it fits both
  bodies.

### 3. Write the recipe

In `tools/gear_recipes.py`, add a function and register it in `LOOKS` under
its slot. Start by copying the closest existing recipe:

| Slot | Copy from (in `tools/gear_sample.py`) |
|---|---|
| armor | `knight_body` and `knight_side` (plate); `bare` in `gear_recipes.py` for the simplest case |
| helmet | `helm_soft` (and `cap_leather` in `gear_recipes.py`) |
| shield | `shield2` |
| weapon | `sword2` |
| head | `head_soft` |

**When nothing is close** (a cap when only a steel helm exists, an axe when
only a sword exists): `tools/gear_sample.py` also holds front-view-only
shapes from the first sample sheets (`hood`, `hat_wizard`, `crown`,
`helm_great`, `helm_winged`, `shield_round`, `shield_tower`, `buckler`,
`book`, `axe`, `axe_double`, `halberd`, `spear`, `hammer`, `sabre`, `bow`,
`staff`, `knuckles`, `dagger`, and the bodies `body_mail_plain`,
`body_mail_fine`, `body_leather_fine`, `body_robe_fine`, `body_villager`).
Take the shape from the nearest one and write it again as a recipe that
handles the three facings, with the structure of the table above (where
its `if f == "up"`, `if f == "right"` branches are). Do not call those old
functions from your recipe: they ignore the pose's facing.

How a recipe works:

- It takes a pose `s` and returns a `Part`.
- `p.add(name, material, form, trim)` adds a form. **Later forms cover
  earlier ones.** `trim` is an optional function `(x, y, h) -> material or
  None` that recolours part of the form (an edge, a band, a buckle).
- Forms: `ell` (a rounded blob), `tube` (a limb or torso between two
  heights), `slab` (flat cloth, a cape, a tabard), `bar` (a straight piece
  between two points, `taper` for a point), `path` (a bent piece: a curved
  blade, a bow), `kite` (a shield), `cut(form, hole)` (a form with a piece
  removed).
- `p.px(x, y, material, tone)` sets one pixel by hand, tone 0 (darkest) to
  6 (lightest): rivets, gems, an emblem, eyes.

**Every position comes from the pose**, never a fixed number:

| In `s` | Meaning |
|---|---|
| `cx` | the centre line |
| `hr` | the head's radius: size helmets, hats and hair from it |
| `head`, `neck`, `sh`, `waist`, `hip`, `knee`, `foot` | heights of those joints |
| `sh_w`, `waist_w`, `hip_w` | half-widths of shoulders, waist, hips |
| `facing` | `"down"`, `"up"` or `"right"` (left is drawn as right and mirrored) |
| `sides` | `(-1, 1)` seen from front or back, `(0,)` from the side: loop over it for paired things (shoulder plates) |
| `legs`, `arms` | front and back views: where each leg and arm is this step |
| `side_legs`, `elbow`, `sway` | side view: bent legs, the near arm's elbow, the cape's swing |
| `main`, `off` | where the weapon hand and the shield hand are |
| `near_shield` | true when the shield is on the side toward us (facing left) |

Each recipe must handle **three facings**: `"down"`, `"up"`, `"right"`.

- **down:** the front, with the detail (emblem, buckle, face).
- **up:** the back. No face, no chest emblem. A cape hangs over the back.
  A shield shows its plain inside.
- **right:** the side. A body is narrower and deeper; one arm lies over
  it; legs bend (`side_legs`). Write a separate function for the side when
  the shape differs much, as `knight_side` does.

Per line, by `docs/GEAR_ART.md` 5.1:

- **Sold:** one material, plain shapes, iron or leather trim at most. No
  dye, no brass, no emblem.
- **Crafted:** two materials, trim on every edge (brass or silver), one
  emblem or pattern, one dye. One added feature (a crest, a collar, a
  cape).
- **Dropped:** its own outline (horns, spikes, frayed edges) and the
  creature's matter (`bone`, `drake`, ...).
- **Boss:** unlike anything else; a colour nothing else uses.

### 4. Render, look, improve

```bash
python3 tools/gear_art.py render <slot> <look>
```

It writes 40 frames and a sheet, `docs/gear/<slot>_<look>.png`. **Open the
sheet with the Read tool.** Rows are the tall body then the short body,
each facing down, left, right, up; columns are standing and the four steps
of the walk.

Judge it against this list. Fix and render again until each line holds, at
most **five** rounds; if it still fails after five, stop and report what is
wrong.

1. At a glance, is it clear what the item is?
2. Can you tell which line it belongs to (plain, fine, dropped, boss)?
3. Does it read in all four directions? The side and the back are the
   usual failures: a part missing, a detail that belongs only on the front.
4. Do the walking frames move sensibly? No part jumping, vanishing or
   detaching from the body.
5. Does it fit the short body? Nothing squashed into the head or hanging
   below the feet.
6. Is light coming from the upper left, with the brightest tone only on
   metal and gems?
7. Two main colours and one accent, no more?
8. Is it different enough from every other look in `docs/gear/`?
9. For a helmet, hat or hood: is the face still seen from the front and
   the side (eyes, nose), unless the piece is meant to close the face? Is
   the hair covered where the piece covers the head?
10. For a weapon or shield: is it in the hand in every frame, and on the
    correct side in every direction (facing right the weapon is toward us,
    facing left the shield is)?

### 5. Run the checks

```bash
python3 tools/gear_art.py check <slot> <look>
```

It must print `PASS`. What its failures mean:

| Failure | Cause | Fix |
|---|---|---|
| "touches the edge of the frame" | a part runs off the 56 by 80 canvas | shorten it, or clamp it as `sword2` clamps its length |
| "uses colours outside the palette" | a loose colour | use a `MAT` name |
| "step N has X pixels against Y standing" | a part appears or vanishes while walking | make the part follow the pose in every step |
| "the feet end at row ..." | the body floats or sinks | use `s["foot"]` for the feet |
| "is empty" | the recipe returned nothing for that facing | handle that `facing` |

### 6. Point the item at the look

In `sim/data.gd`, on the item's own line in `ITEMS` (not its recipe, not a
shop list), add `"gear": "<look>",` right after its `"slot": "...",`.
Change nothing else in that file.

```bash
python3 tools/gear_art.py items | grep <item>
```

must show `done (<look>)`.

### 7. See it in the real game

The preview takes off everything the character wears and puts on only the
items you name. Run it twice: your item alone, then with other pieces that
are already done (`items` shows which), to see it as part of an outfit.

```bash
GEAR_ITEMS=<your_item> GEAR_NAME=<your_item> godot --path . --script res://tools/gear_preview.gd
GEAR_ITEMS=<your_item>,<other done items> GEAR_NAME=<your_item>_outfit godot --path . --script res://tools/gear_preview.gd
```

- Every item named must already have a look with frames, or the game falls
  back to the old sprite and the preview fails.
- **One item per slot.** Do not name two helmets, two weapons and so on:
  the second replaces the first. For the outfit run, pick done items from
  the *other* slots than yours.
- Add `GEAR_RACE=dwarf` and another `GEAR_NAME` for a run on the short
  body.

A game window opens for a few seconds. It must end with `gear preview:
PASS`. Then **open `docs/gear/client_<name>.png` with the Read tool**: rows
are facing down, left, right, up; columns standing and two moments of the
walk. Check:

1. The item shows, in place, in every direction.
2. It sits right against the tiles and the other characters: not too big,
   not floating.
3. Nothing from the old sprite shows through.

If it prints `FAIL`, read the line: a missing `"gear"` key, a look with no
frames, or an item id that does not exist.

### 8. Make sure nothing else broke

```bash
TESTS=items,save godot --headless --path . --script res://tests/run_tests.gd
```

must end with `0 failures`.

Then, only if the file `tests/test_data.gd` exists (check with `ls
tests/test_data.gd`), also run:

```bash
TESTS=data godot --headless --path . --script res://tests/run_tests.gd
```

If the file does not exist, skip this; do not run `TESTS=data` (it would
report a failure for a group that is not there).

### 9. Report and stop

Tell the owner, in plain words:

- the item, its look, and the sentence that describes it;
- its family, line and colours;
- how many rounds it took and what you changed between them;
- anything in the checklist of step 4 that is still weak;
- anything you added to `MAT` or the library;
- the two pictures to look at: `docs/gear/<slot>_<look>.png` and
  `docs/gear/client_<name>.png`;
- that nothing is committed.

Then stop. Do not start the next item.

## When things go wrong

- **`godot` is not found, or no window can open:** do steps 1 to 6 and 8,
  say that step 7 was not done and why.
- **The recipe throws an error:** read the trace; it is almost always a
  key missing from `s` for one facing (`side_legs` exists only when
  `facing` is `"right"`; `legs` and `arms` hold both sides only in front
  and back views).
- **A form does not appear:** a later form covers it, or its height range
  is upside down (`tube` and `slab` need the first height above the
  second, that is, a smaller number first).
- **The side view is a thin sliver:** the pose narrows the body for the
  side; give the chest its own `ell` forward of the centre, as
  `knight_side` does.
- **The item needs something the tools cannot do** (a glow, an attack
  pose, a second body shape, a part that is neither armour, helmet, shield
  nor weapon): stop and say so. Glows are planned in `docs/GEAR_ART.md`
  section 6 and are not built.
- **You are unsure whether it looks good:** say so, and point at the
  frame. The owner judges taste; you make sure it works.
