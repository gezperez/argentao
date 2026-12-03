# Gear art: how every item looks, on the ground and on the body

Written 2026-12-01. The design for the art of all worn gear: armour,
helmets, shields, weapons, their icons and their glows. It replaces steps
R2 and R3 of `docs/ART.md` and follows the item lines of `docs/ITEMS.md`.

Built since: every worn item has its art (see "Where it stands"). Three
test pictures were made while working this out: `docs/art-test.png` (a
first try, too plain), `docs/art-test2.png` (the method this plan uses) and `docs/art-test3.png` (the three glows).

**The rule that does not change:** everything is drawn anew. The
reference is ImperiumAO's style; none of its images, shapes or colours
are copied or sampled (`docs/ART.md` 4.0).

## Where it stands (2026-12-03)

**Done:**
- G0, the sample sheets, and the owner's choice of the soft, round
  figure (f1e486d0, then 2a).
- G1 to G3: the tool and recipes (`tools/gear_art.py`,
  `tools/gear_recipes.py`), bodies and heads, and the view drawing a
  character from its parts (3f78ee93); heads for every race and gender
  (GEAR P, ef965f1e).
- G4 to G7: every worn item drawn by `docs/GEAR_BUILD.md`, batches A to
  Z (ff1b901e to ce282efc). `python3 tools/gear_art.py items`: 252 worn
  items, 0 still to do. Boss pieces (GEAR R, c492b0fe).
- Glows in the game (a6a860d1), more shapes (66ac141d), the owner's 27
  glows (2096ab00).
- Bag icons from the recipes (4a8f63f8 to f4a3ed1e), jewellery (2fc739fa),
  spell scrolls (86d16b5c, acd3e3d9); the item's line as a frame round its
  slot (3e24dc9a).
- Striking and casting frames (8.3) for every piece (63a0bf2f to
  e0b404a1), shown in the game (abf84da8).
- Props for line B and the Maps line in `tools/world_props.py`
  (dc0c9563, 3efd983d).

**Next steps:**
1. The owner looks at the mount samples (the mule to the destrier, the
   griffin, the orcs' three wargs) and the Shoal props: branch
   `gear-art-samples` (e2a74b98), sheets `docs/gear/mount_ladder_sample.png`,
   `docs/gear/mount_warg_sample.png`, `docs/world-art/props-shoals.png`.
   On a yes: render the frames into `assets/` with a 64 by 64 bag icon
   for each sold horse and each warg (`docs/MOUNTS.md` next step 1), land
   the branch, then line A puts mounts in the view. The Shoal props reach
   `assets/` only after the branch lands and line B runs
   `python3 tools/world_art.py props-extra wreckage lantern serpent_pillar nets`
   (the serpent pillar's kind is in main already, f4070909).
2. G8, packed sheets and clean-up. Not started. It also answers
   `docs/DECISIONS.md` 35 (`assets/` too large in git).
3. New items get their art as they are added (the build list's rule).

**Open questions:**
1. Mounts and the Shoal props: yes, or what to change?
2. Gnomes: keep the dwarf's body, or slimmer or smaller? (2a.)
3. Masks for the helmet slot: wanted later? (Question 7.)
4. Clothes for townsfolk and for adventurers with no armour (5.9): wanted?
   There are no such items yet.
5. G8 now, or after the next round's art?

---

## 1. What the owner's reference pictures showed

Five pictures of its showcase characters and three of its glows
(2026-12-01). What to take from them:

1. **The armour is the body.** Each armour is one whole drawing of the
   figure from the neck to the feet. It is not a thin piece laid over a
   bare body. That is where the detail comes from.
2. **Five separate parts:** the armoured body, the head, the helmet, the
   shield and the weapon. Heads of different races sit on the same body.
3. **Many tones per material**, six or seven from dark to light, mixed
   with a checker dither. Mail is a checker; plate has hard white
   highlights; cloth has soft folds.
4. **Ornament inside every surface:** trim on every edge, an emblem on
   every shield, a pattern down a robe's front, gems on a crown.
5. **A big head:** about a quarter of the figure, eyes two pixels wide
   with a white and an iris.
6. **Weapons are large** and drawn with their own shading, often held
   across the body.
7. **Glows are big, bright and behind the figure**, and they add light
   to whatever is under them. Three kinds were shown: a warm light at
   the head and chest, a burst of rays, and a tall coloured bubble.

`docs/ART.md` R2 planned thin layers on a bare body recoloured by
family. Point 1 says that cannot reach the reference. This file plans
whole-body armours instead.

---

## 2. How a character is put together

### 2.1 Parts and their order

Drawn back to front, for a figure facing the viewer:

| # | Part | What it is | Changes with |
|---|---|---|---|
| 1 | Glow | light behind the figure (section 6) | items that carry one |
| 2 | Cloak | the back of a cape, when the armour has one | the armour |
| 3 | Body | the whole figure from neck to feet, **in its armour** | the armour worn; bare when none |
| 4 | Head | face, ears, hair | race, gender, the face chosen |
| 5 | Helmet | over the head; hides the hair | the helmet worn |
| 6 | Shield | on the off arm | the shield carried |
| 7 | Weapon | in the main hand | the weapon held |

Facing away, the order of 3 to 7 is: weapon, shield, body, head,
helmet, cloak. Facing sideways, the near hand's item is in front and the
far hand's behind. The view holds the three orders in one table.

### 2.2 Sizes

To be confirmed on the sample sheet (step G0):

- One frame is **56 wide by 80 high**, true pixels, shown at twice its
  size (first planned as 48 by 72; widened on 2026-12-01 so crests and
  long weapons fit on every body and step). The figure stands on the bottom centre; its feet are on its
  tile and its head is over the tile above.
- The figure itself is about 26 wide and 60 high: a head of 14 by 16
  and a body of 26 by 44, with room around for the weapon, shield,
  crest and cape.
- A tile stays 32 by 32.
- An icon is 32 by 32.

### 2.3 Body shapes

Every armour is drawn once per body shape. Each shape multiplies all
the work, so start with two and add only what the owner asks for.

| Shape | Who | Planned |
|---|---|---|
| Tall | human, elf, drow, orc (men) | yes |
| Short | dwarf, gnome (men) | yes |
| Tall, woman | women of the tall races | not now: they share the tall body and get a woman's head (owner, 2026-12-01) |
| Short, woman | women of the short races | not now: the same, on the short body |

The reference lists each armour twice ("Altos", "Bajos"): tall and
short. It does the same.

### 2.4 Heads

A head is its own small drawing in four directions with no animation.
**Three faces per race and gender** (owner, 2026-12-01): thirty heads,
chosen at creation with the head arrows (the screen already stores
`head`). Adventurers get one of the three at random, so a town is not
full of the same face. Skin, hair and eye colour
come from ramps, so a face is drawn once and coloured many ways.

### 2.5 Hands and anchors

Each body frame carries three points, written by the tool beside the
picture: where the head sits, where the main hand is and where the off
hand is. Helmets, weapons and shields are placed on those points, so a
new armour never needs new weapon art, and a new weapon fits every
armour.

---

## 2a. The character design the owner chose (2026-12-01)

The first design drawn for this plan followed the reference's lean, tall
figure with a detailed face. The owner did not like it: "looks creepy on
the eyes", and the short bodies "look unfinished"; the game's older, rounder
sprites had more charm. After two rounds of comparison
(`docs/gear-compare.png`, `docs/gear-compare2.png`) the owner chose this:

- **A round head** about 15 pixels across (16 on the short body), with two
  plain dark eyes and a glint and **no other features**.
- **A short, rounded body:** a human about 49 pixels tall, a dwarf or gnome
  about 41 and broader. A dwarf has a full beard.
- **Smooth skin**, without the dither the armour uses.
- **The head kept small enough that a helmet reads as a helmet.**
- The gear keeps the method and the detail of this plan (materials in
  seven tones, dither, trim, the four lines), sized to this smaller figure:
  fewer, bolder shapes.

Where the rest of this file says the head is "a quarter of the height" or
gives the lean figure's sizes, this section wins. In the tools the design is
`STYLE = "soft"` in `tools/gear_sample.py`; the lean one is kept only so the
first sample sheets can still be drawn.

**Still open:** gnomes share the dwarf's body for now; whether they should
be slimmer or smaller is the owner's to say.

## 3. The art line

Everything drawn for a character follows these, so pieces made at
different times, or by different hands, belong together.

1. **Light from the upper left**, on every part.
2. **Seven tones per material**, named and fixed (section 4). A piece
   uses ramps, never a loose colour.
3. **Dither between neighbouring tones** with a regular 4 by 4 pattern.
   Mail and scale use a checker as their texture; plate dithers
   lightly; cloth dithers along its folds.
4. **Outline in the darkest tone of the piece's own material**, one
   pixel, round the outside and where one part passes over another.
   Never pure black.
5. **Highlights are earned.** The lightest tone appears only on metal
   and gems, in small hard spots toward the light.
6. **Read at true size first.** A piece must be recognisable at 48 by
   72 from its outline and its two main colours. Detail is for the
   second look.
7. **Two main colours and one accent** per piece. The accent is the
   trim metal or a gem.
8. **Colour is a budget.** Plain gear is greys and browns. Fine gear
   adds one dye and one trim metal. Dropped gear has a colour or matter
   nothing made by people has. Boss gear has a colour no other gear has
   at all.
9. **Proportions:** head a quarter of the height; shoulders about two
   heads wide in armour; hands and feet slightly large so they read.

---

## 4. Materials

One list in the tool. Each is seven tones, dark to light, plus how shiny
it is and its texture.

| Group | Materials | Texture |
|---|---|---|
| Metals | iron, steel, dark steel, bronze, brass, silver, gold, mithril (pale blue-white) | smooth, hard highlights |
| Linked and scaled | mail, scale | checker; rows of half-circles |
| Leather and hide | raw leather, dark leather, studded leather, fur | grain; short strokes for fur |
| Cloth | undyed, and dyes: crimson, deep blue, forest, violet, black, white, ochre | folds |
| From creatures | bone, chitin, drake scale, web silk, frost, ash, moss-wood, coral, shadow | each its own |
| Gems | ruby, sapphire, emerald, amber, pearl | two pixels: a light and a dark |

---

## 5. The catalogue

What gets drawn. Counts come from `docs/ITEMS.md` (tiers 1 to 6, the
family table of its 3.3) and are approximate until its steps I4 and I5
name every piece.

### 5.1 How the lines differ, for every family

| Line | Shape | Surfaces | Colour | Glow |
|---|---|---|---|---|
| **Plain** (sold) | the family's basic shape | one material, plain rivets and seams | greys, browns, undyed | never |
| **Fine** (crafted) | the basic shape with one added feature (a crest, a collar, longer tassets) | two materials; trim on every edge; an emblem or engraving | one dye and one trim metal | only the top tier's weapon or shield (6.2) |
| **Signature** (dropped) | **its own outline**: spikes, horns, teeth, frayed edges | the creature's matter worked into the piece | the creature's colour | on its weapon or shield (6.2) |
| **Boss** | unlike anything else | the richest: three materials, gems, patterns | a colour no other gear has | on its weapon or shield (6.2) |
| **Army** | the side's shape (exists) | the side's crest | the side's colours | by rank, later |

Within a line, a higher tier is richer: more bands, more trim, a deeper
dye, a gem at tiers 4 and 5.

### 5.2 Body armour

Four families. Each has a basic shape; tiers and lines build on it.

| Family | Basic shape | Plain, tiers 1 to 5 | Fine, tiers 2 to 5 | For |
|---|---|---|---|---|
| **Plate** | cuirass, pauldrons, tassets, greaves | iron, then steel; plainer to fuller coverage | dark steel or bronze with brass or silver trim, a cape from tier 4 | warrior, paladin, mercenary |
| **Mail** | mail shirt to the knee, belt, bracers, boots | short hauberk to long, with a plain surcoat at tier 4 | mail under a dyed, trimmed surcoat with an emblem; plate shoulders at tier 5 | most fighters, cleric |
| **Leather** | jerkin, bracers, trousers, boots | raw leather, then studded | dark leather with buckles and a hood or half-cape; dyed panels | hunter, assassin, gladiator, druid, monk, bard |
| **Robe** | long robe, sash, sleeves | undyed, then dyed in one colour | patterned front panel, trimmed hems and collar, a mantle at tier 4 | mage, priest, cleric, necromancer, druid, bard, monk |

About 4 plain and 4 fine per family: 32 body armours, plus signatures
and boss pieces below.

### 5.3 Helmets

| Family | Basic shape | Plain | Fine |
|---|---|---|---|
| **Helm** | steel cap to full helm | skullcap, kettle hat, nasal helm, barbute, great helm | the same with a crest, cheek guards, brass brow band, a plume |
| **Cap** | soft head covering | leather cap, coif, hood | a hood with trim, a feathered cap, a hunter's hat |
| **Circlet** | a band, or a caster's hat | plain band, cloth cap, pointed hat | a jewelled circlet, a wide-brimmed hat with a band and feather, a mitre |

A helmet hides hair but leaves the face, unless it is a great helm (eye
slot only).

### 5.4 Shields

Shields are built from four choices, so a few shapes give many shields
and each line has its own:

- **Shape:** buckler, round, heater, kite, tower; a book or orb for
  casters' off-hand pieces.
- **Rim:** none, iron, brass, silver.
- **Field:** one or two colours, split plain, down the middle, across,
  or quartered.
- **Charge** (the emblem): none, bar, cross, chevron, star, sun, tower,
  tree, stag, wolf, raven, flame, wave. Ours, drawn new.

Plain shields have no charge and an iron rim. Fine shields have a
charge and a brass or silver rim. Signature shields are made of the
creature (a shell, a hide stretched on bone, a drake's scale). Boss
shields have their own shape.

### 5.5 Weapons

Each is drawn large, with its own shading, for four directions and an
attack swing.

| Family | Plain | Fine | Signature examples |
|---|---|---|---|
| Sword | short sword to greatsword, iron then steel, plain guard | fuller down the blade, brass guard, wrapped grip, a gem in the pommel | a blade of bone; a frosted edge |
| Axe | hatchet to great axe | bearded or double head, engraved, langets | a drake's claw on a haft |
| Mace | club, flanged mace, morning star | brass flanges, a ringed haft | a troll's knuckle bone |
| Dagger | knife to long dagger | a wavy or leaf blade, a ring pommel | a serpent's fang |
| Knuckles | wraps, iron, spiked, cestus | brass plates, studs | chitin claws |
| Staff | plain staff to iron-shod | a carved head holding a stone or crystal, bands | living wood with moss; a wisp caught in a cage |
| Bow | short bow to war bow | recurved, horn tips, wrapped grip | a bow of sinew and horn |
| Thrown | knife, axe | balanced, marked | - |
| Instrument | pipe, drum, horn, lute (`docs/ITEMS.md` 3.10) | inlaid | a horn from a boss |

### 5.6 Signature pieces, by creature family

One piece per creature family (`docs/ITEMS.md` 3.5), about twenty. Which
slot each fills is for ITEMS I5 to decide; the look comes from this
table.

| Creature family | Matter | Look |
|---|---|---|
| Beast, feline, vermin | fur, hide, claws, teeth | pelts over the shoulders, a fang necklace, claw trim |
| Arachnid, insect | chitin, web silk | glossy dark plates with pale silk bindings |
| Serpent, reptile, amphibian | small scale, fangs | green or ochre scale, a fang blade |
| Crustacean, sea folk | shell, coral, pearl | ridged pale shell, coral spikes, a pearl |
| Drake | large scale, horn, claw | overlapping coloured scales, horned shoulders |
| Undead | bone, grave cloth | rib-like plates, a skull on the helm, tattered hems |
| Spirit, wisp | shadow, pale light | dark cloth with a thin pale edge; faint glow |
| Golem | rough stone, rivets | slab plates, cracks with a dull light in them |
| Plant, slime | moss-wood, sap | bark plates, leaves, an amber bead |
| Giant, troll | huge bone, raw iron | oversized, crude, lashed with hide |
| Demon | ash, ember | blackened metal with ember-red cracks |
| Humanoid, pirate | stolen and patched gear | mismatched plates, a sash, a notched blade |

### 5.7 Boss gear

**Full sets (owner, 2026-12-01).** The best gear comes as whole sets:
weapon, armour, helmet and shield (or the caster's off-hand piece) that
belong together by colour and theme. The glow is carried by the set's
**weapon or shield only**; it shows whenever that piece is equipped, with
or without the rest. `docs/ITEMS.md` today gives each boss two or three
pieces; its step I5 is to be reworked so those pieces form sets (which
boss drops which piece of which set is decided there).

Each boss's pieces are level 45, each
with its own outline and a colour used nowhere else. One line
of description per boss is written and approved by the owner before any
is drawn (ITEMS I5 asks the same for names). Starting points:

| Boss | Colour | Theme |
|---|---|---|
| Ashen Dragon | ember orange on black | scorched scale, a horned helm |
| Rime Wyrm | ice blue-white | frost plates, icicle spikes |
| Obsidian Matriarch | glass black with violet | faceted, sharp-edged |
| Sand King | bleached gold and bone | a buried king's regalia |
| Bone Knight | grey bone and rust | a full harness of ribs and plates |
| Catacomb Warden | grave green | a warden's lantern and keys |
| Rootwarden | deep moss and amber | living wood |
| Stone Foreman | granite and iron | a mason's slab armour |
| Leviathan, Kraken (`docs/MOUNTS.md`) | deep sea teal | shell, coral, pearl |

### 5.9 The reference's item lists, and what we draw for each kind

Read from its archived wiki on 2026-12-01 (the pages for defensive
gear, weapons and thrown weapons). The counts show the range a full game
has; the right-hand columns say what our tool draws for that kind today
(`docs/gear-sample.png`, `docs/gear-sample2.png`) and what is still to
make. Every shape and name of ours is our own.

| Its list | How many | What varies in it | Ours, drawn in the samples | Still to draw |
|---|---|---|---|---|
| Armours | 31 | light armour, breastplate, full plate in five colours, banded mail, mithril, dark and "night" armours, one per class set; several repeated for women | plate, mail (plain and with a surcoat), leather, drake scale, ember plate | banded mail; a light half-armour; colour variants (free: a recipe takes its colours as inputs) |
| Robes | 18 | plain, infernal, celestial, druid, bard, necromancer, golden, one per caster set | a trimmed robe with a mantle | a plain robe; a druid's (leaf and fur), a bard's costume, a necromancer's (bone trim) |
| Helmets | 24 | leather cap, sallet, great helm, crested, golden, forked, horned, winged, crowns, a stalker's hood | nasal helm (plain and crested), great helm, winged helm, horned helm, crown, hood, mail coif | sallet, leather cap, a forked or plumed helm |
| Hats | 14 | pointed hats in colours, "magic" and "astral" hats, a coif, a hood | pointed hat, hood | a skullcap, a wide soft hat, a mitre |
| Shields | 33 | wood, shell, iron, round, heart-shaped leather, crusader, lion, mirror-bright "reflection" shields, tower, buckler, one per set; a book for the mage | round, kite with a cross or chevron, tower, buckler, shell, a caster's book | heart-shaped; more charges (lion, skull, tree, flower); a mirror-bright finish |
| Daggers | 11 | plain to silver, a corsair's, fiery, ancestral | dagger | a wavy blade, a curved one |
| Swords | 26 | short sword, greatsword, sabre, scimitar, kodachi, katana, spatha, viking, curved "sica", cursed, quartz, fire | sword, greatsword, sabre, bone blade, ember blade | katana, short broad blade, crystal blade |
| Axes | 10 | barbarian, stone, double, orc, **halberd**, heavy | axe, double axe, halberd | a stone axe, a crude orc axe |
| Hammers | 3 | stone, war, reinforced | war hammer | a stone maul; maces with flanges and spikes (our `mace` family) |
| Staves | 14 | sapphire, quartz, bone, malachite, oak, dark; DM+10 to DM+20 | staff with a held stone, in two colourings | bone staff, living-wood staff, a staff with a cage or rings |
| Bows | 12 | bow, composite, reinforced, **crossbow**, elven, ebony | bow | recurved bow, crossbow |
| Knuckles | 12 | bronze to gold, double, a chakram, gauntlets, a fang | knuckles | cestus (wrapped forearm), clawed knuckles |
| Thrown | 13 | knives, axes, shuriken, harpoons, spears | spear (held) | throwing knife and axe as icons; they fly as small sprites |
| Clothes | about 65 | plain clothes, tribal, dresses, "refined" outfits (villager, citizen, innkeeper, beggar, burgher, count, duke, noble) for men, women and short bodies; no defence | villager, noble, dress | innkeeper, beggar, burgher, robes of office: these also dress the townsfolk |
| Masks | about 45 | eye-masks and full masks, cosmetic, some give off light | - | later, if wanted (question 7) |
| Faction armours | its own page | per army and rank | ours exist as army gear | redrawn in step G4 with the rest |

Three things its lists show that change this plan:

1. **Clothes are a family of their own.** About a fifth of its worn
   looks are clothes with no defence. We need them anyway, to dress
   townsfolk and adventurers in town. Add a `clothes` family to the
   armour slot: sold by tailors, cheap, no defence, many colours.
2. **Colour variants are a large share of the count.** "Blue plate", "red
   plate", "green plate" are one drawing in three colours. Our recipes
   take their materials as inputs, so a variant costs nothing to draw;
   the work is in the distinct shapes, about a third of the list.
3. **Polearms and two-handed swords exist.** Owner (2026-12-01): a big
   weapon goes with a **small** shield only, as in the reference, and the
   same holds for bows (`docs/ITEMS.md` 3.3). So a light shield is drawn
   small and high on the forearm, where it fits beside a greatsword, a
   halberd or a drawn bow; a great shield is never drawn with one.

### 5.8 Rings and amulets

Icons only. Nothing is drawn on the body.

---

## 6. Glows

### 6.1 What a glow is

A picture of light drawn **behind** the figure, added to the ground
under it (so the ground shows through, brightened). Large: wider and
taller than the figure. It moves.

Three shapes to start (`docs/art-test3.png`):

| Shape | Looks like | Moves |
|---|---|---|
| **Light** | a soft glow round the head and chest; it also brightens the figure a little | a slow pulse |
| **Burst** | a bright centre with many thin rays reaching past the figure | the rays turn slowly |
| **Bubble** | a tall oval of colour round the whole figure, cloudy inside | the clouds drift |

More shapes can be added later (falling sparks, a ring on the ground,
rising embers) without changing anything else.

### 6.2 Which items glow

- **Who glows (owner, 2026-12-01):** dropped gear, and some of the top
  crafted gear. Nothing sold glows.
- **Only weapons and shields carry a glow** (and a caster's off-hand
  piece, which stands in for a shield). Armour and helmets never do. No
  need to wear a whole set: the piece glows by itself.
- **Still rare.** Boss weapons and shields always; a signature weapon or
  shield from tier 3 up; crafted weapons and shields of tier 5 only
  (the ones that need a material only a creature drops). Low-level
  dropped pieces do not glow, so a glow keeps meaning something.
- **Shape tells what the item does; colour tells where it came from.**
  First guess, to be corrected by the owner (question 1):
  - Bubble: the piece protects against magic.
  - Burst: the piece adds to spell power.
  - Light: any other glowing piece.
- **Two at most.** A character with a glowing weapon and a glowing
  shield shows both, the larger behind the smaller.
- **Options.** A setting turns other characters' glows down in crowded
  places if they prove tiring.

### 6.3 Data and drawing

- On the item: `"aura": {"shape": "bubble", "colour": "3c6eff"}`.
- The view draws each equipped item's aura behind the figure with
  additive blending, before the figure's parts. Three small grey
  pictures per shape, tinted by the item's colour and animated by the
  view (turn, pulse, drift). No per-item art.
- Glows are art only. They change no rule.

---

## 7. Icons

- 32 by 32, the piece alone, seen from the front, on a clear ground: an
  armour as a torso, a helmet as itself, a weapon on a diagonal.
- Made from the same recipe as the worn piece (section 8), so the icon
  and the body always agree.
- **The line shows on the slot, not on the picture:** a thin frame
  round the inventory slot. None for plain, brass for fine, the
  creature's colour for signature, the boss's colour with a faint glow
  for boss gear.

---

## 8. How the pictures are made

### 8.1 A recipe per piece

`docs/art-test2.png` was made this way and the plan keeps it:

1. A piece is a **recipe**: a list of rounded forms (the chest, each
   shoulder, each limb, the skirt, a cape), each with a material; where
   the trim goes; and a short list of pixels set by hand (eyes, rivets,
   an emblem).
2. The tool lights the forms from the upper left, shrinks the result to
   true pixels, and snaps each pixel to the material's seven tones with
   the dither.
3. It draws the outline, then the hand-set pixels.

Why a recipe and not a painting: the same recipe gives the four
directions, the walk and the attack, the short body, and the icon. A
hundred armours drawn by hand in every frame is thousands of drawings;
a hundred recipes is a hundred.

### 8.2 Where hands still matter

- **An override.** If a file with a frame's name exists in
  `art/overrides/`, the tool uses it and draws nothing for that frame.
  So the owner, an artist, or an image tool can replace any single
  picture, and the rest stays generated. The art line (section 3) and
  the palette (section 4) are what such a picture must follow.
- **Faces, emblems and boss pieces** are where overrides are most
  likely to be wanted. Decide after the sample sheet.

### 8.3 Frames

Per body and armour, per direction (down, up, right; left is the right
mirrored, with the hands' items swapped):

| Pose | Frames |
|---|---|
| Standing | 1 |
| Walking | 4 |
| Striking | 2 |
| Casting | 1 |

Eight frames in three directions is 24 pictures per armour per body
shape. With two body shapes and about 70 armours (32 plain and fine, 20
signature, 18 boss): about 3,400 body frames. Weapons, shields and
helmets add about 12 each. All are packed into a few large sheets, not
kept as loose files (today's `assets/` already has about 1,900 loose
files; known problem 7).

### 8.4 What changes in the game

- `view/art.gd` reads frames from the packed sheets by name.
- The view's `_draw_actor` draws the parts of 2.1 on the anchors of
  2.5, then the glows of section 6 behind them.
- Items gain `"look"` (the recipe's name) and, for a few, `"aura"`.
- A character with no armour shows the bare body in underclothes.
- Adventurers, townsfolk and soldiers are drawn the same way from what
  they wear.
- No rule changes. The rule tests pass untouched; the robot's pixel
  checks are updated and listed.

---

## 9. Build orders

Rules: `docs/ART.md` 4.0 in full. Each step shows a sample to the owner
before it is spread over the whole game.

| # | Step | What the owner sees | Needs |
|---|---|---|---|
| G0 | The sample sheet | one page to judge the whole direction | - |
| G1 | The tool and the art line | the palette and the recipe tool, checked in | G0 approved |
| G2 | Bodies and heads | bare bodies (tall, short), ten heads, four directions, walking | G1 |
| G3 | The view draws parts | the game shows layered characters, still in starting gear | G2 |
| G4 | The plain line | every sold piece on the body and as an icon | G3; ITEMS I1 |
| G5 | The fine line | every crafted piece | G4; ITEMS I4 |
| G6 | Signature pieces | every dropped piece | G4; ITEMS I5 |
| G7 | Boss gear and glows | the boss pieces, the three glows | G6 |
| G8 | Packed sheets and clean-up | loose files gone; load time and memory measured | G4 |

*Status (2026-12-03): G0 to G7 built (see "Where it stands"); G8 not
started.*

### G0. The sample sheet

`docs/gear-sample.png`, drawn by a tool in `tools/` that touches nothing
in the game. Facing down unless said, at twice true size:

- **Bodies:** a tall and a short bare body; three heads.
- **One family through the lines:** mail as plain tier 2, plain tier 4,
  fine tier 4, a signature (drake), and a boss piece.
- **The other families once each:** a plate, a leather and a robe, all
  fine tier 4.
- **Helmets:** one helm, one cap, one caster's hat.
- **Shields:** plain round, fine kite with a charge, a signature shell.
- **Weapons:** a sword in the four lines; one staff, one axe, one bow.
- **One figure in all four directions** and its four walking frames.
- **The three glows** on the boss piece.
- **Icons** for six of the pieces above, in their slot frames.
- **The palette**, labelled.

The owner says what to change; repeat until yes. Nothing after this
starts without it.

### G1 to G8

Each follows the table above. For each: the tool or view change, a
sample for the step, the owner's yes, then the full set. G3 and G8 are
the two with code in the game; they need the robot's full run and the
frame measurements of `docs/VIEW.md` (step V0) before and after.

---

## 10. Questions for the owner

1. **Which shape goes with what?** Answered in part (2026-12-01): glows
   go on dropped gear and some top crafted gear, on the weapon or shield.
   Which *shape* means what is still the plan's guess: bubble for magic
   resistance, burst for spell power, light for the rest.
   *Answered (2096ab00): the owner's list of 27 glows, each its own shape
   and colour.*
2. **Sets: answered (2026-12-01).** Full sets, yes; the glow sits on the
   set's weapon or shield and needs no other piece (5.7, 6.2).
3. **Women's bodies: answered (2026-12-01).** They share the body for
   now, with a woman's head. Dwarves and gnomes get the short body and
   every armour is drawn for it.
4. **Faces: answered (2026-12-01).** Three per race and gender, thirty
   heads in all, with hair, skin and eye colours on top.
5. **Weapon size: answered (2026-12-01).** Large, as in the reference,
   adjusted by eye on the sample sheet.
7. **Masks:** cosmetic masks for the helmet slot, some with a light, as
   the reference has about forty-five of. Wanted later?
8. **Two-handed weapons: answered (2026-12-01).** They allow small
   shields only, bows included (`docs/ITEMS.md` 3.3).
6. **Who draws the pieces that matter most** (faces, boss gear) is
   decided after G0: the tool alone, the owner or an artist by
   override, or an image tool by override.
