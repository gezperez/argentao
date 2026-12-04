# Notes that stood inside the tables of sim/data.gd

JSON holds no comments. When the tables moved to content/*.json (docs/ENGINE.md E1) the comment lines inside them (sim/data.gd, and AREAS of sim/world_spec.gd) were kept here, each with the entry it stood above (or beside).

## classes

- `magic_group`: Its magic group (docs/SPELLS.md 3.1, S0): half_fighter, half_caster, caster, or "" with no mana.

## effects

- `well_fed`: From the cook's stew: health back each second, stamina twice as fast.
- `blinded`: SPELLS S2: blinded halves hit chance and spell range (Combat.hit_chance,
- `blinded`: Combat.spell_reach); warded adds its power to the armour a blow meets
- `blinded`: (Combat.absorb).
- `veiled`: Veiled (SPELLS S3): hidden for its time, through walking and blows
- `veiled`: taken; the caster's own attack or harmful spell ends it.
- `war_cry`: War Cry (SPELLS S4): blows and shots a fifth harder (Combat._melee_damage).
- `blessed`: SPELLS S5: blessed adds its power to a character's magic resistance
- `blessed`: (Combat.resist); disarmed cannot strike or shoot.
- `frenzy`: A warrior's Frenzy (docs/AI.md H3): blows and shots a third faster.

## items

- `dawn_sword_1`: Faction gear (docs/FACTIONS.md 5.4): permanent, never sold or dropped,
- `dawn_sword_1`: worn only by members of its army at the rank it asks.
- `greater_red_potion`: Trades (PLAN 7.3): the alchemist's stronger potions (no antidote:
- `greater_red_potion`: Cure Poison does that, owner, FIXES F9), the cook's food, the herbalist's herbs, and thrown weapons.
- `scroll_cure_poison`: Scrolls teach a spell (docs/AI.md H2): any class with mana may read
- `scroll_cure_poison`: them, from the spell's level. Every merchant sells them.
- `scroll_cure_poison`: Scrolls (docs/ITEMS.md I7): sold by the magician; who may learn one is
- `scroll_cure_poison`: its spell's "who" (Combat.spell_classes, SPELLS S0).
- `warding_knot`: The Warding Knot (docs/ITEMS.md 3.8, I8): carried in the bag, it saves
- `warding_knot`: everything once on a death that would drop your things, and breaks.
- `riding_horse`: Horses (PLAN 7.10): kept in the bag (never dropped), ridden with J.
- `riding_horse`: "speed" scales the time a step takes; "hit" and "def" are the full
- `riding_horse`: bonuses, reached with Riding 100 (half at 0).
- `rowboat`: Boats (PLAN 7.10 M2): carried in the bag (never dropped); walk into the
- `rowboat`: water to board, onto land to leave it. "speed" scales a stroke's time.
- `sloop`: Ships (PLAN 7.10 M3): for the open sea too, from a dock. "nav": the
- `sloop`: Navigation they need.
- `short_bow`: Ranged weapons need "ammo" in the bag; one piece is used per shot and
- `short_bow`: its own damage roll is added to the bow's.
- `knight_sword`: Higher tiers (Phase W step 5): small steps above level 12 and below the
- `knight_sword`: armies' gear, sold in the better towns (docs/WORLD.md Phase W).
- `greypelt_jerkin`: Found gear (docs/ITEMS.md I5): signatures, one per creature family,
- `greypelt_jerkin`: and tier 6, from the bosses. Dropped only.
- `grave_salt`: Rare materials (ITEMS 3.4): dropped only, for the finest recipes.
- `broadsword`: The shop line filled (docs/ITEMS.md I4): a sold piece of every family
- `broadsword`: at every tier.
- `blackened_sword`: The fine line (docs/ITEMS.md I4): crafted only, a piece of every family
- `blackened_sword`: at tiers 2 to 5, better made than the shop's.
- `silver_band`: Jewellery (docs/ITEMS.md I6): rings and amulets raise attributes
- `silver_band`: ("attrs"); every class may wear them.

## npcs

- `rootwarden`: Bosses of the new dungeons (Phase W).
- `greymane`: Valemoor's pack leader, a mini-boss (docs/CREATURES.md 3.3).
- `sewer_rat`: The Undercroft and the Bog Warrens (docs/MAPS.md 11): proposed, numbers
- `sewer_rat`: by their neighbours of the same level and role; checked by Balance.
- `tide_crab`: The Wreckers' Cave, the Shoal Isles and the Coiled Temple (docs/MAPS.md
- `tide_crab`: 13): numbers by same-level neighbours; Balance checks them.
- `concord_guard`: Faction soldiers (docs/FACTIONS.md). "side" makes them friends of their
- `concord_guard`: side and enemies of the other: they attack and can be attacked only by
- `concord_guard`: characters of the other side, and pay faction points when killed.
- `carpenter`: The trainer at each city's training grounds (PLAN 7.3a): the same first
- `carpenter`: quests everywhere.
- `carpenter`: Artisans (PLAN 7.3): each works one trade ("trade"), like the smith.
- `ranger`: Quest-givers of the new towns and the factions' quartermasters.
- `stable_master`: The stable master sells horses ("sells": a list of its own).
- `magician`: The magician (docs/ITEMS.md I7): sells the scrolls, and shows each
- `magician`: class only those it may learn (World.shop_list).
- `ember_confessor`: A town priest (IAO's Sacerdote): brings ghosts back to life, for free,
- `ember_confessor`: and mends the living for gold like the healer.
- `ember_confessor`: Cinderfall's keeper of the pardon, for renegades who left the Host.
- `caravan`: Townsfolk (docs/PEOPLE.md 3.2): they walk town errands, never fight,
- `caravan`: and step aside for you.
- `caravan`: The Caravan event's wagon (FACTIONS 7): it rolls, it does not fight.
- `host_caravan`: The Host's supply wagon for the Caravan event (FACTIONS 7).

## quests

- `g_wolves`: The training grounds' quests (one per step, the same in every city).
- `sw_weavers`: Southwatch's ranger (Southwood and its dungeons).
- `br_drakes`: Blackreach's steward (the far south-east).
- `fq_concord_captain`: The factions' quartermasters: points and reputation for the war
- `fq_concord_captain`: ("side": only for that faction; "repeat": taken again once done).

## recipes

- `red_potion`: Alchemy (the alchemist): herbs into potions.
- `cooked_fish`: Cooking (the cook): fish and meat.
- `throwing_knife`: Thrown weapons (the smith).
- `blackened_sword`: The fine line (docs/ITEMS.md I4): the artisans' own pieces, crafted only.
- `silver_band`: Jewellery (docs/ITEMS.md I6): the smith's, from silver and gold.

## shops

- `southwood`: The free towns kept for exploring sell the widest choice (PLAN 7.3a).

## speech

- `team_yes`: Teams (docs/AI.md T1): answers to "Team up", and why one leaves.

## spells

- `mend`: "friendly": may be cast on a friend (World.friend) within "reach" tiles
- `mend`: and in sight, else on the caster (docs/AI.md H1). Never call that key
- `mend`: "range": attack spells are told apart by having "range".
- `frost_shard`: Cures (docs/AI.md H2; owner approved names and numbers 2026-11-30).
- `frost_shard`: Cure Poison and Release are learned from scrolls by any class with
- `frost_shard`: mana; Purify is the cleric's alone. Gated by the Magic skill (SPELLS.md S0).
- `frost_shard`: The common ladder (docs/SPELLS.md 4.1, S1; owner's yes 2026-12-02).
- `snare`: "hold": puts "effect" on one target for "ticks" (apply_effect: creatures'
- `snare`: control and bosses' shorter holds apply; Bind follows the paralysis rule).
- `ember_lash`: The groups (docs/SPELLS.md 4.2-4.4, S2; owner's yes 2026-12-02).
- `second_skin`: "ward": a helpful effect on a friend within "reach", else the caster.
- `hailfall`: "area": a point in range and sight; every foe within "radius" of it.
- `revive`: Revive, Veil, Homeward Gate (docs/SPELLS.md S3; owner's yes 2026-12-02).
- `immolate`: Signatures (docs/SPELLS.md 4.5, S5; owner's yes 2026-12-02): the mage's,
- `immolate`: the cleric's (Purify below) and the paladin's of pile A.
- `hallowed_ground`: "aura": a ward on every teammate within "reach" (the caster too; alone,
- `hallowed_ground`: the caster only).
- `blessed_edge`: A ward may ready the next blow ("next_blow": Entity.next_blow): Blessed
- `blessed_edge`: Edge's that lands disarms its target for "blow_ticks".
- `oathguard`: "effects": several on the caster at once, each [effect, ticks, power].
- `break_free`: Warrior techniques (H3; decided by the owner): warrior, gladiator, hunter.
- `second_wind`: Beyond the two (docs/SPELLS.md 4.6, S4; owner's yes 2026-12-02). "heal_pct"
- `second_wind`: heals that share of maximum health; "next_blow" readies the next blow
- `second_wind`: or shot for "ticks" (Entity.next_blow); "creatures_only" holds never
- `second_wind`: touch a character.

## areas (world_spec.gd)

- `thornhold_fields`: Thornhold's training grounds (PLAN 7.3a): the same creatures as the Isle's.
- `saltmere_fields`: Saltmere's training grounds (PLAN 7.3a): the same creatures as the Isle's.
- `cinderfall_fields`: Cinderfall's training grounds (PLAN 7.3a): the same creatures as the Isle's.
- `the_strait`: The sea (PLAN 7.10 M3): water with islets, sailed with a ship from the docks of the harbour towns ("docks": sea area -> [side, along]).
- `thornhold_moor`: The Mainland, docs/WORLD.md 2.2. "side" is the side a town belongs to: "concord", "host" or "free" (docs/FACTIONS.md 3). The moor round Thornhold (MAPS 8): the walled city stands in its middle, a gate on each side into the district there (the districts are at the end of this table). It keeps the old "thornhold" map's place and edges.
- `frostmarch`: The north, docs/WORLD.md 2.2.
- `the_marches`: The Marches, the Host lands and the endgame, docs/WORLD.md 2.2.
- `hoarfell`: Phase W step 4 (docs/WORLD.md): the Mainland grows to 6x5.
- `gullhaven_isle`: The Shoal Isles (docs/MAPS.md 13): two isles joined across a sand bar; Gullhaven's dock leads to the Strait. (Before the districts below, so their seeds stay as first built.)
- `thornhold`: Thornhold's districts (MAPS 8), laid out by hand in sim/city_gen.gd. The High Square keeps the id "thornhold": the town's heart, where you wake.

## profiles

- `errands.keep_errand`: On its way to town or back, it keeps going (P3).
- `team.team_cross`: A follower in a team (docs/AI.md T1): through the exit its leader
- `team.team_cross`: took, back to its place when far behind, at the team's focus, and
- `team.team_cross`: beside the leader.
- `team.team_guard`: After the player died: guard the bag, then wait on safe ground (T4).
- `team.team_fight_front`: The front engage first (T4): the same test as team_fight, above it.
- `team.team_rest`: Hurt, with the leader standing still, or the team resting: it sits.
- `team.team_hold`: Told to wait (FIXES F3): back to where it was told, and stays. Below
- `team.team_hold`: defend and keep_fighting: it still fights what attacks it.
- `team.team_stay`: Near its leader with nothing else to do, it stands still (FIXES F2):
- `team.team_stay`: above roam, below loot, hunt and invite.
- `team.assist`: Help a friend of its side attacked nearby; the roll comes last, so
- `team.assist`: the dice are drawn only when there is someone to help.
- `rest.meditate`: Casters low on mana sit and meditate (PLAN 7.9).
- `courage.pick_fight`: Someone of the other side in reach, and the odds look good.
- `social.invite`: A sociable one hunting alone asks someone near to team up (T3).
- `creature.finish_ability`: Creatures and soldiers (the old World._ai and _use_abilities, A5).
- `town_life.errand`: Townsfolk (the old Brain.townsfolk, A6): an errand while the place has
- `town_life.errand`: a town, else nothing. Walked like the creatures' (inputs and actions
- `town_life.errand`: take a target, always null here).
