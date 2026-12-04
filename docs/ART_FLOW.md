# Art flow: one way of working for all art, and a pilot with an image tool

Written 2026-12-04. The owner brought a proposal for an "art director"
agent with four specialists and a quality gate, built on outside image
tools. This file is what of it fits this game, in the order to build it.
It stands alone: section 1 is what we have, 2 what the proposal gets wrong
for us, 3 the rules, 4 the steps.

To run a step later, tell a session: **"Do step AF0 of docs/ART_FLOW.md"**
(or AF1, AF2...). Each step says what to read, what to make and when it is
done.

## Where it stands (2026-12-04)

**Done:** nothing. This is a plan.

**Next steps:**
1. AF0, the pilot: one boss made with an image tool, beside the scripted
   one. The owner chose to run this first. It needs the owner to add the
   tool (AF0, "Before it starts").
2. AF1 to AF4, in order: the art bible, one check for all art, the skills,
   a separate reviewer. They need no outside tool and do not wait for AF0.

**Open questions:**
1. After AF0: does the image tool earn a place, and for what? (AF0, "The
   owner decides".)
2. AF5, the missing animations (death, hit, creatures' attacks): wanted,
   and when?

This file is not yet linked from `docs/ART.md`, `docs/PARALLEL.md` or
`docs/DECISIONS.md`. Whoever starts the first step adds the links.

---

## 1. What we have

All art is drawn by scripts. Nothing is downloaded or generated.

| Job in the proposal | Here | What is missing |
|---|---|---|
| Art director, art bible | `docs/ART.md` 3, `docs/GEAR_ART.md` 2a, 3 and 4, `docs/world-art/README.md`; the owner's yes on every sample sheet | the rules are spread over about five files |
| Character artist | the `gear-art` skill, `tools/gear_recipes.py`, `tools/gear_sample.py`, `tools/gear_art.py`: 253 worn items, two bodies, four directions | the skill is out of date (AF3) |
| Environment artist | `tools/world_art.py`, `tools/world_props.py`: tiles, soft edges, trees, buildings, walls, props, creatures | no skill; the procedure is in `docs/PARALLEL.md` 3.B |
| Animation artist | gear: standing, four steps, two striking frames, one casting frame. Creatures: standing and two steps | no death, no hit, no attack for creatures (AF5) |
| Asset integrator | names through `view/art.gd`; `index.json` for props, edges and creatures; `tools/gear_preview.gd` | packed sheets (`docs/GEAR_ART.md` G8) not started: about 23,000 loose pictures, 220 MB |
| Quality control | `python3 tools/gear_art.py check`, the preview in the real game, the robot | world art has no check (AF2); whoever draws also judges the sheet (AF4) |

Sizes today, so nobody has to look them up:

- A character's frame is 56 by 80, shown at twice its size. 64 frames a
  look: 2 bodies, 4 directions, 8 poses.
- A creature has 12 frames in `assets/world/creatures/<id>/`
  (`d_0.png` ... `u_2.png`): 4 directions, standing and two steps. The
  feet end 7 rows above the frame's bottom. Bipeds are 56 by 80; bosses
  are larger (`gutter_king` is 88 by 120).
- A ground tile is 64 by 64 for its 32-unit square.

## 2. What the proposal gets wrong for this game

1. **It copies the reference.** It inspects the original game's sprites,
   keeps a library of them and "preserves the original identity". That
   breaks `docs/PLAN.md` ground rule 1 and `docs/ART.md` 4.0: we follow a
   style and take no image, shape or colour. Training a model on the
   reference's sprites is the same thing and is not done.
2. **An image tool cannot draw a character in parts.** Ours is a body, a
   head, a helmet, a shield and a weapon, each its own drawing, stacked by
   the view. A tool draws one whole figure, so the 253 items would stop
   combining. Worn gear stays with the recipes.
3. **Eight directions and a run** do not exist here: four directions, on
   tiles.
4. **Its main worry cannot happen with recipes.** A helmet that changes
   shape between frames, feet that slide, a palette that shifts: a recipe
   draws the same thing every time.
5. **Outside tools need the owner's yes** (`docs/PLAN.md` ground rule 8)
   and reopen `docs/DECISIONS.md` 4, "who draws the art".

What is worth taking: one short bible, one check for everything, a
reviewer who did not make the picture, and a fair trial of an image tool
on art that stands alone.

## 3. Rules for whoever builds this

Read `docs/PLAN.md` 2 and 3.3, `docs/ART.md` 3 and 4.0, `docs/GEAR_ART.md`
2a, 3 and 4. In addition:

- **Ours only.** Never open, copy, trace or sample the reference's
  images. An image tool is given only pictures this project drew.
- **No rule changes.** Nothing here touches `sim/`, `content/`, `maps/` or
  the server. AF1 to AF4 change no picture either.
- **Commit or push only when the owner says so.** The folder is shared:
  stage only your own files.
- **Show before you spread.** A sample sheet, the owner's yes, then the
  rest.
- **Keys and accounts are the owner's.** Never ask for a token in the
  conversation, never write one into a file.

---

## 4. Steps

| # | Step | What the owner sees | Needs |
|---|---|---|---|
| AF0 | The pilot | one boss, tool-made beside script-made, on one sheet | the owner adds the tool |
| AF1 | The art bible | one page with every standing rule | - |
| AF2 | One check for all art | pass or fail for every family of pictures | AF1 |
| AF3 | The skills | `gear-art` up to date; a new `world-art` | AF2 |
| AF4 | A separate reviewer | a second pair of eyes on every sheet | AF1, AF3 |
| AF5 | Missing animations | death, hit, creatures' attacks | its own plan; G8 first |

AF0 touches no shared file and may run beside AF1 to AF4.

### AF0. The pilot: one boss from an image tool

**The question it answers:** does an image tool, fed our own art as the
style, draw a boss that is better than the script's and still belongs in
the game?

**The tool:** PixelLab (pixellab.ai). On 2026-12-04 its site said it makes
characters in four directions at 32 to 64 pixels from a reference sprite,
animates an existing sprite, and can be driven through MCP. Scenario was
the proposal's first choice; its page says nothing about small sprites or
directions, so it is second. Check both claims again on the day.

**Before it starts (the owner):**

1. Read the tool's price and its terms: what we make with it must be ours
   to ship. Neither was confirmed on 2026-12-04.
2. Create the account and add the tool yourself, in a terminal, with your
   own token in place of `YOUR_SECRET`:

   ```bash
   claude mcp add pixellab https://api.pixellab.ai/mcp -t http -H "Authorization: Bearer YOUR_SECRET"
   ```

3. Know that our sample sheets are sent to that service as the style.

If the session finds no PixelLab tools, it stops and says so. It does not
look for another way in.

**The subject:** `gutter_king`, a boss on two legs, 88 by 120. Its
scripted frames are in `assets/world/creatures/gutter_king/` and on
`docs/world-art/creatures-new.png`.

**Read first:** `docs/world-art/README.md` (B2), the creature recipes in
`tools/world_art.py` (search `gutter_king`), `creatures_index()` there,
`docs/GEAR_ART.md` 3.

**Make, in `docs/art-flow/pilot/` only** (nothing in `assets/` changes):

1. **A brief**, `brief.md`: what the creature is in two sentences, its
   two main colours and one accent, the frame size, the twelve frames
   wanted, the rules of AF1 that apply (light from the upper left, no
   facial detail beyond plain eyes, hard pixels).
2. **Three or four first drawings** facing down, made from the brief with
   our own sheets as the style (`docs/world-art/creatures-new.png`,
   `docs/world-art/creatures.png`, a `docs/gear/client_*.png`). Put them
   on one sheet, `concepts.png`. Pick one and say why. Keep every prompt
   and setting in `log.md`.
3. **The twelve frames** of the chosen one: four directions, standing and
   two steps, named as the game names them.
4. **A snap script**, `tools/art_snap.py`, that makes a tool's picture
   legal here:
   - every pixel fully solid or fully clear;
   - every colour moved to the nearest one of an allowed list: the
     colours of the scripted `gutter_king` frames and the ramps of `MAT`
     in `tools/gear_sample.py`. A new ramp of seven tones may be added if
     the drawing needs one; say so;
   - the figure centred, its feet ending 7 rows above the bottom, nothing
     touching the frame's edge, the frame 88 by 120.
   It prints what it changed and fails on what it cannot mend.
5. **The comparison sheet**, `compare.png`: the scripted boss on top, the
   tool's below, all twelve frames each, on our grass at twice the size,
   with one of our characters beside each for scale. Then a strip of the
   two walking, as a GIF.

**Judge it yourself first**, by the list in the `gear-art` skill's step 4,
and add:

- Is it the same creature in all twelve frames (size, colours, crown,
  weapon)?
- Do the feet stay put between steps?
- Beside our character and on our ground, does it belong, or does it look
  pasted in?
- How many tries did it take, and what did it cost?

**Report:** the two pictures, the answers above, the cost, and what the
snap script had to change. Commit nothing.

**The owner decides**, from `compare.png`:

- **The tool wins:** it may be used for bosses, creature redraws and
  stand-alone pictures (portraits, title art), always through the snap
  script, AF2's check and the owner's yes. Record it in
  `docs/DECISIONS.md` 4. Never for worn gear.
- **The script wins:** remove the tool (`claude mcp remove pixellab`),
  keep `docs/art-flow/pilot/` as the record, and delete
  `tools/art_snap.py` unless AF2 wants its checks.

Done when: `compare.png` exists, the report is given, the owner has said
which.

### AF1. The art bible

**Read first:** `docs/ART.md` 3, `docs/GEAR_ART.md` 2, 2a, 3, 4 and 8.3,
`docs/world-art/README.md`, `docs/world-art/TILES.md`.

Write `docs/ART_BIBLE.md`, **one page**. It states each standing rule once
and names the file that holds the detail. It invents nothing: where two
files disagree, find which is newer, state that, and list the
disagreement at the end for the owner.

Its parts:

1. Ours only (ground rule 1), in three lines.
2. The view: four directions; left may be right mirrored; what stands on
   a tile and where its feet are.
3. Sizes: frames, tiles, icons, props (units and pixels a unit), bosses.
4. The line: light, seven-tone ramps by name, dither, outline, hard
   pixels, two colours and an accent, skin smooth, plain eyes.
5. Families: characters and gear, creatures, ground, props and buildings,
   icons, glows, interface. For each: the tool, the folder, the names of
   its files, its index file if it has one.
6. What must be true of every picture (this becomes AF2's list).
7. Who says yes: a sample first; the owner judges taste.

Then replace nothing, but add one line at the top of `docs/ART.md`,
`docs/GEAR_ART.md` and `docs/world-art/README.md` pointing at it.

Done when: a session that reads only the bible can name the frame size,
the file names and the palette rule for any family.

### AF2. One check for all art

**Read first:** `check()` in `tools/gear_art.py`, `creatures_index()` and
the prop and edge writers in `tools/world_art.py`, the three `index.json`
files under `assets/world/`.

Write `tools/art_check.py`. Move nothing out of `tools/gear_art.py`; call
its `check` for gear and add the rest:

| Family | Checks |
|---|---|
| gear | as today |
| creatures | 12 frames; one frame size; solid or clear pixels only; colours from the allowed ramps; nothing touching the edge; feet 7 rows above the bottom; the figure about as big in every step; its `index.json` entry matches the pictures |
| props | the picture's size and base point match `index.json`; a joining kind has all 16 pieces; an animated one has its frames |
| ground | each tile 64 by 64; it repeats without a seam (its left column continues its right, its top its bottom); the number of looks the view's table expects |
| edges | every overlay named by `assets/world/edges/index.json` exists; clear where it should be |
| icons | the size; one for every item that has a look |

`python3 tools/art_check.py` runs all; `python3 tools/art_check.py
creatures gutter_king` runs one. It prints `PASS` or the failures, as the
gear check does.

Run it over everything. **Do not fix what fails in this step:** list it in
`docs/art-flow/check-first-run.md` for the owner, sorted by family.

Add a line to `docs/TESTING.md`: a change under `tools/*art*`,
`tools/world_props.py` or `assets/` runs `tools/art_check.py` for that
family. (`tools/test_changed.sh` runs nothing for art today.)

Done when: every family prints a result and the first run is written
down.

### AF3. The skills

**Read first:** `.claude/skills/gear-art/SKILL.md`, `docs/PARALLEL.md`
3.B, `docs/world-art/README.md`.

1. **Bring `gear-art` up to date.** It says 40 frames; a look has 64. It
   says an item's `"gear"` key is in `sim/data.gd`; it is in
   `content/items.json`. It does not mention the striking and casting
   frames. Check every command and path in it by running it; change only
   what is wrong.
2. **Write `.claude/skills/world-art/SKILL.md`** in the same shape, for
   **one** creature, prop or set of tiles a run: pick it, see whether an
   existing recipe fits, write the recipe, draw the sheet, look at it,
   run AF2's check, see it in the game, report, stop. It names the files
   that may change and the ones that may not (`view/`, `sim/`,
   `tools/gear_sample.py`).
3. If no tool shows a creature or a prop in the real game the way
   `tools/gear_preview.gd` shows gear, say so and propose one; do not
   write it in this step.
4. Both skills name `docs/ART_BIBLE.md` as the first thing to read.

Done when: a fresh session draws one small creature from the `world-art`
skill alone, and one gear item from `gear-art`, without asking where
things are.

### AF4. A separate reviewer

Whoever draws a picture is a poor judge of it. Write
`.claude/agents/art-reviewer.md`: an agent that is given **only** the
sheet, the picture from the game, the bible and one sentence saying what
the piece is meant to be. It never sees the recipe or the drawer's notes.
It answers `PASS`, or a list of faults, each with the frame it is in.

Both skills call it after their own check and before their report, and
put its answer in the report word for word. At most two rounds; after
that the faults go to the owner as they are.

It does not replace the owner. The owner still says yes to samples and
judges taste.

Done when: both skills call it, and a deliberately broken sheet (a part
missing facing up) comes back with that fault named.

### AF5. Missing animations (not planned yet)

Death and hit for characters; an attack for creatures. It is the one step
here that players would see. It adds many frames (253 looks, 163 creature
folders), so packed sheets (`docs/GEAR_ART.md` G8) come first, and the
view's part is the Client line's. When the owner wants it: a sample sheet
of the new poses on one armour and two creatures, the owner's yes, then a
plan of its own.

---

## 5. What was left out of the proposal, and why

- **A score out of 100.** A check passes or fails; taste is the owner's.
- **Five standing sub-agents.** One reviewer is the part that helps.
- **3D tools, eight directions, a run.** Not this game.
- **A manifest and schema for every asset.** The three `index.json` files
  already hold what the view needs.
- **A copy of the reference's assets as a library.** Section 2, point 1.
