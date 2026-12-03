# Gear art: the build list

Written 2026-12-01, at commit `3f78ee9`. This is the file to hand a model
with the words: **"Build the gear art by `docs/GEAR_BUILD.md`."**

It lists every worn item of the game in batches, in order, with the look
each one gets. The procedure for a single item is the skill
`.claude/skills/gear-art/SKILL.md`; the taste is `docs/GEAR_ART.md`
(section 2a first: the character design the owner chose). This file only
says *what* to draw, *in what order*, and *when to stop*.

When written, 6 of 105 worn items had art. The list grew with the new
items of `docs/ITEMS.md` (batches Q to Z) and is now done.

## Where it stands (2026-12-03)

**Done:** every batch, A to Z. `python3 tools/gear_art.py items` prints
"252 worn items, 0 still to do".
- Weapons and shields: A (ff1b901e), B (b3aab1fd), C (9d53bb5f),
  D (31abe339), E (85911bc2), F (0fd2df7b), G (95e357b8), H (90aaed24).
- Helmets and armour: I (0fc66bce), J (be1c4070), K (759c3a3e),
  L (53977645), M (dc6dd3b6).
- The armies and heads: N (9053a404), O (86d3833b), P (ef965f1e),
  Q (d7e9cb17).
- Dropped and crafted: R (c492b0fe), S (5ceddd5e), T (df189bf7),
  U (991fe0c3, its lost keys 61bcdb86), V (efc646d8), W (fd426998),
  X (69350dc5), Y (706cf1a0), Z (ce282efc).
- Beyond the list: bag icons for every look (GEAR A2, last f4a3ed1e),
  glows (a6a860d1, 2096ab00), striking and casting frames (63a0bf2f to
  e0b404a1).

**Next steps:**
1. Mounts (with the orcs' wargs) and the Shoal props: drawn on branch
   `gear-art-samples` (e2a74b98), samples only, no frames in `assets/`.
   Waits for the owner's yes; then render, land, and line A shows mounts.
2. New worn items join this list as their batch when a rule step adds
   them. None waits today.
3. Packed sheets (`docs/GEAR_ART.md` G8). Not started.

**Open questions:**
1. The mount and Shoal samples: yes, or what to change?
2. The cast pose: keep the raised hand as drawn, or change it? (Raised by
   Gear art; see `docs/GEAR_ART.md` "Where it stands".)
3. Clothes for townsfolk and armourless adventurers, and masks: wanted
   as items, so they get a batch here?

## How to work through it

1. Run `python3 tools/gear_art.py items`. It is the truth about what is
   done; this file is the plan. If they disagree, trust the tool and say
   so.
2. Take the **first batch below that is not finished**. Do the whole
   batch, then stop and report. One batch per run.
3. In a batch, the **first item** is done by the full skill (all nine
   steps): it writes the shape's recipe.
4. Each **further item** of the batch is a variant of that shape. For it,
   do the short path:
   - add a look to `LOOKS` in `tools/gear_recipes.py` that calls the same
     recipe with other materials or a rank (see `helm_iron` and
     `helm_crested`, two looks of `helm_soft`);
   - `python3 tools/gear_art.py render <slot> <look>`, open the sheet,
     judge it by the skill's checklist (step 4);
   - `python3 tools/gear_art.py check <slot> <look>` must print `PASS`;
   - add `"gear": "<look>"` to the item's line in `sim/data.gd`.
5. At the end of the batch:
   - one real-game preview of the batch's most detailed item, alone and in
     an outfit (skill step 7), and one with `GEAR_RACE=dwarf`;
   - `TESTS=items,save godot --headless --path . --script res://tests/run_tests.gd`
     must end with `0 failures`;
   - `python3 tools/gear_art.py outfit <batch name> ...` with the batch's
     best pieces worn together, when the batch has pieces of several slots.
6. Report: the batch, each item and its look, what is weak, the pictures
   to open. Then stop.

**Variants must be told apart.** Two items may share a look only when this
file says so. A higher rank or tier is the same shape made richer: more
trim, a second metal, a gem, a deeper colour. Never just a brighter tint.

**Commits.** Do not commit unless the owner said so when starting you. If
they did: one commit per batch, only the files the skill allows, with the
project's usual message style.

**If a batch needs something the tools lack** (a two-handed pose, a second
weapon in the off hand, a glow), do what the batch's note says. If it says
nothing, stop and report.

## Rules for every batch

- All of `.claude/skills/gear-art/SKILL.md`, "Rules that do not bend".
- The figure is small. A few bold shapes; nothing that hides the eyes or
  covers the chest.
- Names of looks: lower case, `shape_variant` (`staff_oak`, `axe_war`).
- Materials come from `MAT`. This list needs a few that do not exist yet;
  add each when its batch comes, seven tones dark to light, and say so:
  `silk` (pale, shiny cloth), `shadow` (near-black leather with a violet
  cast), `dawn` (a warm white-gold metal for the Dawn Guard), `rune` (a
  cold blue light for runes, like `crystal` but used as single pixels).
  `ember` and `ashplate` exist for the Ember Host.

## The batches

Order: weapons and shields first (small, quick, and they show on every
character), then helmets, then armours (the hardest), then the two armies'
sets, then heads.

### A. One-handed blades

Shape exists (`sword2`). Variants only.

| Item | Look | What it is |
|---|---|---|
| `rusty_sword` | `sword_rusty` | a short, notched iron blade, `iron` blade with `leather` grip, darker and shorter than `sword_iron` |
| `knight_sword` | `sword_knight` | `steel` blade, `brass` guard, a `gem_red` pommel, longer than `sword_fine` |
| `runed_sword` | `sword_runed` | `dsteel` blade with three `rune` pixels along it, `silver` guard |

### B. Daggers and paired blades

New shape: a short blade (start from `sword2`, about a third of the
length). The paired ones hold a second blade in the off hand: draw it at
`s["off"]` in the same Part; these items take no shield.

| Item | Look | What it is |
|---|---|---|
| `dagger` | `dagger_iron` | a plain short blade |
| `twin_blades` | `blades_twin` | two short curved blades, one in each hand |
| `assassin_blades` | `blades_assassin` | the same, `dsteel` with `brass` guards |
| `shadow_blades` | `blades_shadow` | the same, `shadow` grips, a `rune` pixel on each blade |

### C. Axes

New shape: a haft held upright with a blade on the side toward the front
(start from `axe` and `axe_double` in `tools/gear_sample.py`; blades are
flat, low height).

| Item | Look | What it is |
|---|---|---|
| `war_axe` | `axe_war` | one bearded `iron` blade on a `wood` haft |
| `battle_axe` | `axe_battle` | a `steel` blade with a back spike, `brass` band |
| `great_axe` | `axe_great` | two blades, a longer haft; two-handed (it is drawn in the main hand; a light shield may still show) |

### D. Maces

New shape: a short haft with a heavy head (start from `hammer`).

| Item | Look | What it is |
|---|---|---|
| `blessed_mace` | `mace_blessed` | a round `iron` head with four flanges |
| `holy_mace` | `mace_holy` | `steel` flanges, a `brass` collar |
| `sanctified_mace` | `mace_sanctified` | `silver` head, `brass` flanges, a `gem_red` at the top |

### E. Staves

New shape: a tall staff from the ground to above the head, with a head
piece (start from `staff`).

| Item | Look | What it is |
|---|---|---|
| `oak_staff` | `staff_oak` | bare `wood` with a knot at the top |
| `ash_staff` | `staff_ash` | pale wood, `brass` bands, a `crystal` in a claw |
| `runed_staff` | `staff_runed` | dark wood, `silver` claw, `rune` pixels down the shaft |

### F. Bows

New shape: a bow held upright in the main hand with its string (start from
`bow`). Bows are two-handed.

| Item | Look | What it is |
|---|---|---|
| `short_bow` | `bow_short` | a small plain `wood` bow |
| `long_bow` | `bow_long` | taller, with a `leather` grip |
| `composite_bow` | `bow_composite` | recurved tips, `bone` and `leather` bands |
| `war_bow` | `bow_war` | the tallest, `dsteel` tips, `brass` bands |

### G. Fist weapons

New shape: something worn on **both** hands (start from `knuckles`; draw
at `s["main"]` and `s["off"]`). These items take no shield.

| Item | Look | What it is |
|---|---|---|
| `leather_wraps` | `fists_wraps` | `leather` bands round the hands |
| `iron_knuckles` | `fists_iron` | an `iron` bar over each fist |
| `spiked_knuckles` | `fists_spiked` | the same with three `silver` points |
| `steel_cestus` | `fists_cestus` | `steel` plates up the forearm |
| `studded_cestus` | `fists_studded` | `dleather` with `brass` studs up the forearm |
| `dragonbone_cestus` | `fists_dragonbone` | `bone` plates with a claw over each fist |

### H. Shields

New shapes (start from `shield_round` and `shield_tower`): each needs the
front, the plain inside for the back view, and the near and far side
views, as `shield2` does.

| Item | Look | What it is |
|---|---|---|
| `wooden_shield` | `round_wood` | a round `wood` shield with an `iron` rim and boss; small (a light shield) |
| `tower_shield` | `tower_iron` | a tall `iron`-bound board with a cross-band; it must not hide the face |

### I. Helmets

| Item | Look | What it is | Shape |
|---|---|---|---|
| `great_helm` | `helm_great` | a closed `steel` helm with an eye slot and a `brass` cross; the only helm that hides the eyes | new (start from `helm_great`) |
| `warded_circlet` | `circlet_warded` | a thin `brass` band with one `crystal`; hair shows | new (a band, not a dome) |
| `runed_circlet` | `circlet_runed` | a `silver` band with three points and `rune` pixels | variant |

### J. Leather armours

New shape (start from `knight_body` and `knight_side` for structure, and
`body_leather_fine` for the idea): a jerkin, bracers, trousers, boots.

| Item | Look | What it is |
|---|---|---|
| `leather_armor` | `leather_plain` | a plain `leather` jerkin and trousers, a belt |
| `studded_leather` | `leather_studded` | `dleather` with rows of `brass` studs and a `fur` collar |
| `shadow_leather` | `leather_shadow` | `shadow` leather, a hood-collar, a half-cape, `silver` buckles |

### K. Mail armours

New shape: a mail shirt to the knee, belt, boots.

| Item | Look | What it is |
|---|---|---|
| `chain_mail` | `mail_plain` | a plain `mail` shirt, `leather` belt and boots |
| `scale_mail` | `mail_scale` | the same in scales (use the `scale` texture: add a material if needed), `brass` trim at collar and hem |

### L. Robes

New shape: a long robe to the feet with wide sleeves; no separate legs
(start from `body_robe_fine`). The walk shows as the hem swinging and the
feet peeking, not as legs.

| Item | Look | What it is |
|---|---|---|
| `mage_robe` | `robe_plain` | an `undyed` robe with a rope belt |
| `silk_robe` | `robe_silk` | `silk` with a `blue` sash and trimmed hems |
| `archmage_robe` | `robe_archmage` | `violet` with a `pale` front panel, a `blue` mantle, `brass` trim and a `gem_red` clasp |

### M. Plate armours

Shape exists (`knight_body`, `knight_side`). First **simplify
`plate_fine`**: it crowds the small figure. Remove the tabard and one of
the trim lines, shrink the shoulder plates, and check the chest is not
hidden by the shield. Show the owner before going on.

| Item | Look | What it is |
|---|---|---|
| `plate_armor` | `plate_fine` (exists) | simplified as above |
| `full_plate` | `plate_full` | `steel` with fuller leg and arm plates, no cape, `iron` trim |
| `runed_plate` | `plate_runed` | `dsteel`, `silver` trim, `rune` pixels on chest and shoulders, a cape |

### N. The Dawn Guard's set (army gear, the Concord)

One colour story: `dawn` metal, `blue` cloth, `brass` trim, a sun as the
emblem. Ranks 1 to 5 are **one recipe with a `rank` argument**: rank 1 is
plain `dawn` metal; each rank adds one thing in this order: a `brass`
edge, a `blue` wrap or band, a `gem` (`crystal`), a second `brass` detail,
the sun emblem or a `rune` pixel.

| Items | Looks | Recipe |
|---|---|---|
| `dawn_sword_1` to `_5` | `sword_dawn_1` to `_5` | `sword2` with `rank` |
| `dawn_dagger_1` to `_5` | `dagger_dawn_1` to `_5` | batch B's dagger with `rank` |
| `dawn_staff_1` to `_5` | `staff_dawn_1` to `_5` | batch E's staff with `rank` |
| `dawn_bow_1` to `_5` | `bow_dawn_1` to `_5` | batch F's bow with `rank` |
| `dawn_knuckles_1` to `_5` | `fists_dawn_1` to `_5` | batch G's fists with `rank` |
| `dawn_plate_1`, `_2` | `plate_dawn_1`, `_2` | batch M's plate in `dawn` metal with a `blue` cape; rank 2 adds the sun and gold trim |
| `dawn_robe_1`, `_2` | `robe_dawn_1`, `_2` | batch L's robe, `pale` with `blue` and `brass`; rank 2 adds a mantle and the sun |

Render the five ranks of one weapon first and put them side by side
(`gear_art.py outfit` once per rank, or one sheet): the owner must be able
to tell rank 1 from rank 5 at a glance. Then the rest.

### O. The Ember Host's set (army gear, the Host)

The same structure as N with the other colour story: `ashplate` metal with
`ember` in its cracks, `crimson` cloth, `bone` trim, a flame as the
emblem. Ranks add: an `ember` edge, a `bone` spike or band, a `gem_red`, a
second `ember` detail, the flame.

| Items | Looks |
|---|---|
| `ember_sword_1` to `_5` | `sword_ember_1` to `_5` |
| `ember_dagger_1` to `_5` | `dagger_ember_1` to `_5` |
| `ember_staff_1` to `_5` | `staff_ember_1` to `_5` |
| `ember_bow_1` to `_5` | `bow_ember_1` to `_5` |
| `ember_knuckles_1` to `_5` | `fists_ember_1` to `_5` |
| `ember_plate_1`, `_2` | `plate_ember_1`, `_2` |
| `ember_robe_1`, `_2` | `robe_ember_1`, `_2` |

### P. Heads

Not items, but nothing looks right without them. The game picks a head by
race, gender and the face number chosen at creation, and falls back to
`<race>_m_0`, then `human_m_0`. The owner asked for three faces per race
and gender. Faces differ by **hair and beard only** (the eyes never
change): for example short hair, long hair, bald or bearded.

Drawn today: `human_m_0`, `human_m_1`, `dwarf_m_0`, `orc_m_0`.

| Race | To draw |
|---|---|
| human | `human_m_2`; `human_f_0` to `_2` |
| elf | `elf_m_0` to `_2`, `elf_f_0` to `_2`: pointed ears, lighter hair |
| dwarf | `dwarf_m_1`, `_2` (other beards); `dwarf_f_0` to `_2` (braids, no beard) |
| halfling | `halfling_m_0` to `_2`, `halfling_f_0` to `_2`: curly hair; uses the short body |
| orc | `orc_m_1`, `_2`; `orc_f_0` to `_2`: small tusks as two `bone` pixels |

`head_soft` takes the hair and a beard today; extend it with a `style`
argument (hair shape, ears, tusks) instead of writing a function per head.

### Q. The armies' mail and leathers (army gear, added by ITEMS)

Added with `docs/ITEMS.md` (commit `c5d3664`): the army armour of the
classes that wear neither plate nor robes (`Data.ARMY_ARMOUR`): mail for
wanderer, hunter and gladiator, leather for rogue and assassin. Two ranks
each, as N and O's plate and robes: `_1` at rank 1, `_2` at rank 15.

Shapes exist: batch K's mail (`mail_soft`) and batch J's leather
(`leather_soft`), dressed in each army's colour story as N and O dressed
the plate and robes. One recipe per kind with a `side` and a `rank`
(`army_mail`, `army_leather`). Rank 2 is the same shape made richer, in
this order: a trim on every edge, a cloth piece in the army's colour (a
tabard on the mail, a half-cape on the leathers), the emblem.

New materials, registered in `tools/gear_recipes.py`: `dawnmail` and
`ashmail` (the `dawn` and `ashplate` metals as rings), `dawnhide` (a pale,
gold-tanned leather) and `ashhide` (a charred leather with `ember` in its
cracks).

| Items | Looks | What it is |
|---|---|---|
| `dawn_mail_1`, `_2` | `mail_dawn_1`, `_2` | a `dawnmail` shirt over `blue` trousers; rank 2 adds `brass` trim, a `blue` tabard and the sun |
| `dawn_leather_1`, `_2` | `leather_dawn_1`, `_2` | a `dawnhide` jerkin over `blue` trousers, a `dawn` buckle; rank 2 adds `brass` studs, a `blue` collar and half-cape, and the sun |
| `ember_mail_1`, `_2` | `mail_ember_1`, `_2` | an `ashmail` shirt with `ember` in its links over `crimson` trousers; rank 2 adds `bone` trim, a `crimson` tabard and the flame |
| `ember_leather_1`, `_2` | `leather_ember_1`, `_2` | an `ashhide` jerkin over `crimson` trousers, a `bone` buckle; rank 2 adds `bone` studs and collar, a `crimson` half-cape and the flame |

Rank 1 must not read as batch J or K's sold pieces: the army's two colours
show from the first rank. Rank 2 must be told from rank 1 at a glance, by
its cloth piece, not by a brighter tint.

### R. The bosses' pieces (tier 6, added by ITEMS I5)

Sixteen pieces, two from each of the eight bosses, all level 45 and found
only on their boss (`"line": "boss"`, 4% each). They are the rarest gear
and the ones that will glow; draw **no glow** into the frames (glows are
line A's, `docs/GEAR_ART.md` 6). Until ITEMS I3+I5 is in main, read the
items with `git show claude/items-i1-i3-edfaae:sim/data.gd`, and add the
`"gear"` keys only once they are in main.

The boss line (`docs/GEAR_ART.md` 5.1): unlike anything else, the richest
surfaces (three materials, a gem, a pattern), and a colour no other gear
has. Each piece is made **of its boss**, in its colours and its matter,
not a recoloured shop piece: start from the family's shape (the batch
named) and give it the boss's outline.

New materials, registered in `tools/gear_recipes.py`: `sand` (pale sun-
bleached ochre), `turquoise` (a green-blue gem), `obsidian` (black volcanic
glass with a violet shine), `amethyst` (a violet gem), `rime` (pale ice,
shining), `wyrmscale` (ice-blue scales), `ashscale` (the ash dragon's
grey-brown scales), `abyss` (the leviathan's deep-sea blue, scaled),
`seafoam` (its pale bands), `pearl` (white with a violet sheen), `char`
(burnt black cloth) and `wine` (the corsair's dark red).

| Boss | Item | Look | Shape from | What it is |
|---|---|---|---|---|
| Sand King | `sand_king_crown` | `crown_sand_king` | I (circlet), new | a tall `brass` crown of five points, a `turquoise` in each, a `sand` band of cloth under it |
| Sand King | `sceptre_of_dunes` | `staff_dunes` | E | a `brass` sceptre with `turquoise` bands, crowned by a `brass` sun-disc held in two `bone` horns |
| Obsidian Matriarch | `obsidian_fang` | `dagger_obsidian` | B | a broad, hooked `obsidian` blade like a fang, a `violet` grip, an `amethyst` pommel |
| Obsidian Matriarch | `obsidian_aegis` | `aegis_obsidian` | H (tower), new | a tall pointed great shield of `obsidian` facets, a `silver` rim, an `amethyst` drake's eye |
| Rime Wyrm | `wyrmbone_bow` | `bow_wyrmbone` | F | a `bone` recurve with `rime` horn tips and spurs, a `wyrmscale` grip |
| Rime Wyrm | `wyrmscale_hauberk` | `mail_wyrmscale` | K | a `wyrmscale` shirt with `bone` trim and icicles of `rime` along the hem, `rime` shoulders with `bone` horns, a `rime` clasp |
| Ashen Dragon | `ashen_dragonplate` | `plate_ashen_dragon` | M | `ashscale` plate with `bone` trim and horned shoulders, a `gem_red` heart, a cape like a folded wing: `bone` fingers fanning to a pointed hem |
| Ashen Dragon | `cinderwing_axe` | `axe_cinderwing` | C | a double axe whose blades are scalloped like wings, `ashscale` with `ember` smouldering round their rim, a `bone` haft |
| Leviathan | `leviathan_hide` | `leather_leviathan` | J | an `abyss` jerkin wound in `seafoam` bands like the serpent's, `pearl` buttons and buckle, a `seafoam` collar |
| Leviathan | `abyssal_cowl` | `cowl_abyssal` | new (cap) | an `abyss` hood leaving the face bare, a `seafoam` fin from brow to nape, a `pearl` on the brow |
| Concord general | `lightbringer_maul` | `maul_lightbringer` | D, new head | a long `silver` maul with a square head, `brass` bands, a `dawn` sun-disc with a `crystal` heart, a `blue` grip |
| Concord general | `marshal_greathelm` | `helm_marshal` | I (great helm) | a `silver` great helm with a `brass` cross and crown-rim, the sun on the brow, a tall `blue` plume |
| Ember general | `pyre_vestments` | `robe_pyre` | L | a `char` robe with `ember` flames licking up from the hem, a `crimson` panel, an `ashplate` mantle, a `gem_red` clasp |
| Ember general | `cinderfists` | `fists_cinder` | G | `ashplate` gauntlets to the elbow with `ember` bands and flame-claws, a `gem_red` on each fist |
| Corsair captain | `captain_sabre` | `sabre_captain` | A, new blade | a curved `steel` sabre with a `brass` basket guard, a `wine` grip and tassel |
| Corsair captain | `corsair_buckler` | `buckler_corsair` | H (round), new | a small `darkwood` buckler in a `wine` ring, a `brass` rim and compass star, a `steel` spike boss |

The two generals are the armies' leaders, so their pieces keep their side's
colours (N and O), but in boss form: richer than rank 5 or rank 2, with a
shape no army piece has (the maul's head, the plume, the flames, the
gauntlets).

### S to U. The creatures' signatures (added by ITEMS I5)

Twenty-two pieces found only on their creatures (`"line": "signature"`),
levels 5 to 40. The signature line (`docs/GEAR_ART.md` 5.1): **its own
outline** (spikes, horns, teeth, frayed edges), the creature's matter
worked in, the creature's colour. Grouped by shape: S the weapons, T the
shields and helmets, U the body armour.

New materials, registered in `tools/gear_recipes.py`: `chitin` (a spider's
black-violet shell), `stalkerfur` (a tawny pelt, spotted with `dleather`),
`wisp` (a marsh wisp's pale green), `thornwood` (green-brown wood).

#### S. Weapons

| Item | From | Look | What it is |
|---|---|---|---|
| `broodfang` | spiders | `dagger_broodfang` | a curved `chitin` fang barbed along its back, a `silk`-bound grip, a cluster of `gem_red` eyes in the pommel |
| `highwayman_sabre` | bandits | `sabre_highwayman` | a rough `iron` sabre with an iron knuckle-bow and a `crimson` rag knotted at the hilt |
| `corsair_cutlass` | corsairs | `cutlass_corsair` | short and broad, `steel` with a `brass` cup over the knuckles, a `wine` grip |
| `gnawbone_knuckles` | bone rats | `fists_gnawbone` | leather-wrapped fists behind a `bone` bar studded with rat's teeth |
| `stalker_claws` | snow leopards, dune stalkers | `fists_stalker` | gauntlets of spotted `stalkerfur` with long `bone` claws |
| `wisplight_staff` | wisps | `staff_wisplight` | `darkwood` bound in `thornwood`, a `wisp` caught in a cage of roots at the top |
| `thornwood_bow` | thornbacks, the Rootwarden | `bow_thornwood` | a `thornwood` bow with thorns along both limbs and a `forest` vine grip |
| `trollbone_club` | snow trolls | `club_trollbone` | a troll's thigh-bone, knobbed at the top, `leather` at the grip, `iron` nails |
| `giantsplitter` | frost and ash giants | `axe_giantsplitter` | a long `dsteel` axe with a back spike, its edge chipped, a `fur` band |
| `infernal_brand` | imps, infernals | `staff_infernal` | a `dsteel` staff banded `crimson` and `ember`, two horns cradling a burning coal |

#### T. Shields and helmets

New materials: `carapace` (a beetle's glossy olive shell), `gel` (frozen
slime), `gravestone`, `shell` (a hermit crab's coral), `toadskin`,
`amber` (a gem), `salamander` (orange-red hide).

| Item | From | Look | What it is |
|---|---|---|---|
| `carapace_buckler` | beetles | `buckler_carapace` | an upright oval wing-case of `carapace`, split down the middle by a `chitin` seam, spotted dark, in a `dleather` rim |
| `gelshield` | frost slimes | `gelshield` | a lump of `gel` with a wobbling outline, a `rime` core and bubbles caught in it |
| `gravewarden_bulwark` | the barrow dead | `bulwark_gravewarden` | a tall `gravestone` slab arched at the top, two `iron` bands, a `bone` skull set in it |
| `hermit_shell_helm` | hermit crabs | `helm_hermit_shell` | a coiled `shell` over the head, ridged in `pale`, its spire turning up behind; the face open |
| `toadskin_cap` | bull toads | `cap_toadskin` | batch I's leather cap in warty `toadskin`, two bulging `amber` toad eyes on top |
| `basilisk_eye_circlet` | basilisks, sand cobras | `circlet_basilisk` | a band of `drake` scales holding a great `amber` eye with a slit pupil in a `brass` setting |
| `salamander_helm` | salamanders | `helm_salamander` | batch I's open helm in spotted `salamander` hide, a `char` brow band, an `ember` frill for a crest |

#### U. Body armour

New materials: `greypelt` (a grey wolf's shaggy fur), `sirenscale` (sea-green
scales), `drakescale` (a drake's red scales), `golemstone` (rough grey
stone), `shroud` (pale grave-cloth).

| Item | From | Look | What it is |
|---|---|---|---|
| `greypelt_jerkin` | wolves, rats | `leather_greypelt` | batch J's leathers in shaggy `greypelt`, the hem left ragged, a `fur` collar, a string of `bone` teeth across the chest |
| `sirenscale_leathers` | sirens | `leather_sirenscale` | batch J's leathers in `sirenscale`, a coral `shell` belt with a `pearl` buckle, a `seafoam` scarf over one shoulder |
| `drakescale_mail` | drakes | `mail_drakescale` | batch K's mail in `drakescale` with `bone` trim, a pale ribbed belly in front, `bone` spines down the back and on the shoulders |
| `golemheart_plate` | golems | `plate_golemheart` | batch M's plate in `golemstone`, boulders for shoulders, a burning `ember` heart-stone with cracks running from it |
| `wailing_shroud` | banshees, flame wraiths | `robe_wailing` | batch L's robe in pale `shroud`, torn into points at the hem, a `shadow` void of a panel down the front |

### V onward. The fine line (crafted, added by ITEMS I4)

Sixty-four crafted pieces: sixteen families at four tiers. The owner left
the art to this line. **One recipe per family with a `tier`** (`fine()`
in `tools/gear_recipes.py`); each tier is the same shape made richer:

| Tier | Items | Looks | Metal | Trim | Dye | Gem | Added |
|---|---|---|---|---|---|---|---|
| 2 | `blackened_*`, `blackwood_*`, `dark_dyed_*` | `<stem>_blackened` | `dsteel` | `iron` | `shadow` | none | |
| 3 | `brass_bound_*`, `brass_stitched_*` | `<stem>_brass` | `steel` | `brass` | `crimson` | none | studs, bands |
| 4 | `silver_chased_*`, `silver_inlaid_*`, `silver_threaded_*` | `<stem>_silver` | `steel` | `silver` | `blue` | `crystal` | a fuller, a crest or a cape |
| 5 | `masterwork_*` | `<stem>_masterwork` | `mithril` | `brass` | `violet` | `gem_red` | the richest: a tabard, a half-cape, a mantle, points |

Stems by family: `sword`, `axe`, `mace`, `blades`, `fists`, `staff`,
`bow`, `plate`, `mail`, `leather`, `robe`, `helm`, `hood`, `circlet`,
`buckler`, `tower`. New: `mithrilmail` (mithril as rings), `hood_soft`
(a cloth hood), `tower_fine` (a tower faced in metal).

#### V. The masterwork pieces (tier 5)

The sixteen `masterwork_*` items, done first as the top of the line. Line A
gives their weapons and shields glows; none is drawn in the frames.

#### W, X, Y. Tiers 4, 3 and 2

The same recipes at lower tiers, one batch per tier: W the sixteen
`silver_*` pieces (`<stem>_silver`), X the `brass_*` pieces
(`<stem>_brass`), Y the `blackened_*`, `blackwood_*` and `dark_dyed_*`
pieces (`<stem>_blackened`). Then the 37 plain shop pieces, most as cheap
variants of looks that exist.

### Z. The plain shop line (ITEMS I4)

Thirty-seven sold pieces filling every family at tiers 2 to 5. The sold
line (`docs/GEAR_ART.md` 5.1): the family's shape in one plain material,
greys and browns, iron or leather trim at most. Cheap variants of shapes
that exist (`plain()` in `tools/gear_recipes.py`), each told apart from
the sold pieces already drawn by one small thing: a straight blade or a
thin one, a wrapped haft, rings sewn on leather, splints, lamellae, bands
across plate, bars over the face, quilting, a runed rim. New materials:
`bronze`, `copper`, `yew`, `horn`, `boiled` (hardened red-brown leather),
`wool`.

| Items | Looks |
|---|---|
| weapons | `broadsword` `sword_broad`, `bearded_axe` `axe_bearded`, `broad_axe` `axe_broad`, `flanged_mace` `mace_flanged`, `wardens_mace` `mace_warden`, `paired_dirks` `dirks_paired`, `stilettos` `stilettos`, `bronze_cestus` `fists_bronze`, `yew_staff` `staff_yew`, `bound_staff` `staff_bound`, `hunting_bow` `bow_hunting`, `horn_bow` `bow_horn` |
| armour | `banded_plate` `plate_banded`, `ring_mail` `mail_ring`, `splint_mail` `mail_splint`, `lamellar_mail` `mail_lamellar`, `hardened_leather` `leather_hardened`, `boiled_leather` `leather_boiled`, `wool_robe` `robe_wool`, `scholars_robe` `robe_scholar` |
| helmets | `nasal_helm` `helm_nasal`, `barred_helm` `helm_barred`, `visored_helm` `helm_visored`, `padded_cap` `cap_padded`, `hide_cap` `cap_hide`, `fur_hood` `hood_fur`, `rangers_hood` `hood_ranger`, `copper_circlet` `circlet_copper`, `bronze_circlet` `circlet_bronze`, `gilded_circlet` `circlet_gilded` |
| shields | `iron_buckler` `buckler_iron`, `round_shield` `shield_round`, `steel_buckler` `buckler_steel`, `runed_buckler` `buckler_runed`, `heater_shield` `shield_heater`, `pavise` `pavise`, `runed_tower_shield` `tower_runed` |

With Z, every worn item in `sim/data.gd` has a look.

## What this list does not cover

- **Clothes for townsfolk and for adventurers with no armour** (the
  `clothes` family of `docs/GEAR_ART.md` 5.9): there are no such items in
  the game yet.
- **Glows** (`docs/GEAR_ART.md` 6): *built since, outside this list
  (a6a860d1, 2096ab00).*
- **Attack and casting poses:** *built since (63a0bf2f to e0b404a1, in the
  game abf84da8).*
- **Icons** for the bag: *built since (GEAR A2, 4a8f63f8 to f4a3ed1e).*
- **New items** of `docs/ITEMS.md` (the crafted and dropped lines, boss
  sets): *added, and drawn as batches Q to Z.* Later new items join this
  list.

## Progress

`python3 tools/gear_art.py items` is the record. Do not keep a second
list here; it would go stale.
