extends RefCounted
## Static game data: creature templates, items and spells. The tables live
## in content/*.json (docs/ENGINE.md E1), loaded below; the numbers that are
## not tables stay here.

const Content = preload("res://sim/content.gd")

static var NPCS: Dictionary = Content.table("npcs")

const BANK_STACKS := 40

static var SLOTS: Array[String] = Content.strings("slots")
## Gear families by slot (docs/ITEMS.md 3.3). Each piece of gear has one
## ("family"); a class lists the families it may use per slot ("gear").
static var FAMILIES: Dictionary = Content.table("families")
const MAX_STACKS := 20
## Quick slots on the bar along the bottom of the view (keys 1 to 9, then 0).
const HOTBAR_SLOTS := 10
## How far the character sees for the purposes of filling in the map.
const SIGHT := 9

## Item logic:
##   weapons         min_hit / max_hit, rolled on every swing
##   armor, helmets  min_def / max_def, rolled when a blow lands on that part
##   shields         min_def / max_def (added to the body roll) and a block chance
##   any gear        "melee" / "evasion" add to attack / evasion power,
##                   "spell_bonus" adds that many percent to spell damage,
##                   "family" says which classes may use it (FAMILIES, CLASSES "gear"),
##                   "level" is the character level needed to equip it,
##                   "magic_resist" removes that many percent of magic damage
##   weapons         "knuckles": the wearer fights unarmed (Brawling skill);
##                   "stab": a chance, by class, of a much harder blow;
##                   "bane": a family of creature it hits a quarter harder
##   weapons         "look" picks the sprite drawn in the hand (default: sword)
static var ITEMS: Dictionary = Content.table("items")

## What the smith can forge: materials consumed and Smithing skill required.
static var RECIPES: Dictionary = Content.table("recipes")

## kind "kill": slay `count` creatures of template `target`.
## kind "fetch": hand over `count` of item `target`.
## Quests. Kinds: "kill" (count creatures of "target"), "fetch" (bring
## "count" of item "target"), "visit" (talk to the person "target"; handed in
## there, not to the giver). "hint" is the short line on the quest card.
## The Isle's tutorial runs through them in order (docs/WORLD.md 2.1):
## Old Corrin at the camp, then the warden, the smith and the harbour master.
## Their experience is set so the Isle ends near its level 15 cap, as IAO's
## island steps do; most of a newcomer's levels come from here.
static var QUESTS: Dictionary = Content.table("quests")

## What each town's merchant sells (docs/WORLD.md 2.4), by area id. Towns
## not listed sell the Valemoor list, SHOP.
static var SHOPS: Dictionary = Content.table("shops")
## What the merchant sells in Valemoor, and anywhere without a list.
static var SHOP: Array[String] = Content.strings("shop")

## Every spell has a "kind" (bolt, heal, cure, ward: docs/SPELLS.md S0), one
## piece of World.try_cast each; "who" may learn it ("common": every class
## with mana; a group, "half_fighters", "half_casters", "casters"; or a list
## of class ids: Combat.spell_classes); and a gate: "magic": N, the Magic
## skill, for mana spells, "level" for warrior spells. "mana_pct" costs that
## share of the caster's maximum mana instead of "mana"; "own_cooldown"
## keeps a cooldown of its own (Entity.spell_ready) instead of cast_at.
## A spell with "range" is an attack; one with "heal_min" heals; one with
## "cures" ends the effects it lists (docs/AI.md H2). "friendly": cast on a
## friend within "reach" or on oneself (H1). "learned": no class has it;
## it is learned from a scroll (Entity.learned). "through_hold": may be
## cast while held, if every effect stopping the cast is one it cures.
## A spell with "sta" is a warrior's technique (H3): paid in health
## ("hp_pct" of maximum) and stamina, no mana, its own cooldown
## (Entity.spell_ready), no Magic practice; "self_only" acts on the caster.
static var SPELLS: Dictionary = Content.table("spells")

## Bestiary marks (IAO's bronze, silver and gold): the kills of one kind of
## creature needed for each, and the gold paid once on reaching it, per
## level of the creature. Bosses and mini-bosses use BOSS_MARKS; a creature
## may set its own "marks" (docs/CREATURES.md 3.5).
static var BESTIARY_TIERS: Array = Content.table("bestiary_tiers")
static var BOSS_MARKS: Array = Content.table("boss_marks")
## One-time challenges against each kind of creature (IAO's, less "alone",
## which a single-player game always meets). Each pays its experience again.
const FEAT_FAST_TICKS := 300
const FEAT_SPREE_KILLS := 10
const FEAT_SPREE_TICKS := 12000
static var FEATS: Dictionary = Content.table("feats")
const STAB_MULTIPLIER := 1.6
## War Cry's damage while it lasts (SPELLS S4).
const WAR_CRY_DAMAGE := 1.2
const BANE_MULTIPLIER := 1.25

## Status effects. Each blocks some actions while it lasts.
##   "harmful": shortened by the target's control share and can be shrugged off.
##   "dot": deals its power in damage every second.
##   "slow": cooldowns after moving and attacking are this many times longer.
##   "haste": cooldowns after attacking are this many times as long (< 1).
##   "icon": the colour of its badge over the health bar.
static var EFFECTS: Dictionary = Content.table("effects")
## Creature roles (docs/CREATURES.md 3.1) and creature attack speeds, in ticks
## between blows (characters swing every 16, the gladiator every 12).
const CREATURE_ATTACK_FAST := 12
const CREATURE_ATTACK_NORMAL := 16
const CREATURE_ATTACK_SLOW := 21

## Creature spells and abilities. Owner's rule (2026-11-30): these are
## separate from the characters' SPELLS and never shared (docs/CREATURES.md
## 3.2). Kinds:
##   "bolt": a ranged attack from where the creature stands (as "casts" in NPCS).
##   "on_hit": a chance on each landed melee blow to put "effect" on the
##     target for "ticks", with "power" (damage per second for a dot).
##     "stacks": how many times its power can add up.
##   "fury": below half health, the creature goes into a fury (faster blows).
##   "charge": runs in a straight line at a target 2 to "range" tiles away,
##     knocks it back a tile and dazes it.
##   "pounce": leaps at a target 2 to "range" tiles away along a row or
##     column, landing next to it; its next blow cannot be blocked.
##   "rain": marks a 5x5 patch ("radius" 2) round the target for "warn"
##     ticks, then strikes it: damage less "falloff" per tile from the centre,
##     and "effect" (a magic attack: the Resistance skill helps).
##   A "bolt" may carry "effect" with "effect_chance" and "effect_ticks".
##   "rally": gives every other creature of its family within "range" the
##     "effect" (a fury) for "ticks".
##   "pull": draws a target in sight within "range" up to "pull" tiles
##     toward the creature, then puts "effect" on it (a siren's song).
##   "gaze": in sight within "range", a warning for "warn" ticks, then the
##     target turns to stone for "ticks" if it is still in sight.
## "cooldown" is in ticks.
static var CREATURE_SPELLS: Dictionary = Content.table("creature_spells")
## Fighting unarmed (no weapon, or knuckles) for a class with no "unarmed" mod.
const UNARMED_MOD_DEFAULT := 0.6
## Paralysing blows: 5%, plus a fifth of a point per point of Brawling (the
## main driver: +20% at 100), plus a fifth of a point per level above the
## first (a slight push: +3.8% at level 20), never above PARALYSE_CAP.
## Paralysis lasts three seconds.
const PARALYSE_BASE := 0.05
const PARALYSE_PER_SKILL := 0.002
const PARALYSE_PER_LEVEL := 0.002
const PARALYSE_CAP := 0.35

## Shield block: a blow that would land is stopped. 5%, plus a fifth of a
## point per point of Shields skill, plus a fifth of a point per level above
## the first, times the class's shield aptitude ("mods.shield"), never above
## BLOCK_CAP.
const BLOCK_BASE := 0.05
const BLOCK_PER_SKILL := 0.002
const BLOCK_PER_LEVEL := 0.002
const BLOCK_CAP := 0.4
## Characters gain this much attack and evasion power per level above the first.
const LEVEL_POWER := 1.0
## Each level the attacker is above the defender adds this to its chance to
## land a blow (and each level below takes it away), up to LEVEL_GAP_CAP.
const LEVEL_GAP_PER_LEVEL := 0.01
const LEVEL_GAP_CAP := 0.1

## The highest character level. Skill caps reach 100 here (see Combat.skill_cap).
const MAX_LEVEL := 50
## A newcomer cannot pass this level before sailing from the Isle of First
## Light (IAO's island cap, docs/WORLD.md 2.1).
const ISLE_LEVEL_CAP := 15
## Who fights whom (docs/PEOPLE.md 6). A fighter switches target only when
## another passes the current one's threat by this share (in melee range /
## at range). Threat fades by THREAT_DECAY at each decision; standing in
## aggro range adds THREAT_NEAR. Decisions come every DECISION_TICKS.
## Threat is kept in hundredths, as whole numbers, so a saved world loads to
## the exact same values (decimals lose their last digit through JSON).
const THREAT_SWITCH_MELEE_PCT := 110
const THREAT_SWITCH_RANGED_PCT := 130
const THREAT_DECAY_PCT := 95
const THREAT_NEAR := 50
## A beast does not start a fight with a character this many levels above
## it (docs/AI.md G1; tunable). Struck, it fights back.
const AGGRO_LEVEL_GAP := 10
## Healing someone a creature or soldier is fighting draws its threat on
## the healer: a heal counts as this share of the same amount of damage
## (docs/AI.md H1; tunable).
const THREAT_HEAL_PCT := 50
const DECISION_TICKS := 10
## The overload ladder A (docs/SCALE.md 18.12): by level 0 to 3, what a zone with no player does less of. `amb`: its bodies decide
## every `amb` times as many steps apart (townsfolk, creatures, adventurers); `scap`: path searches a tick (8 normally);
## `envp`: seconds between ground sweeps. A zone with a player, and a zone in outline, never use it. Level 0 is the rules as they were.
const LADDER := [
	{"amb": 1, "scap": 8, "envp": 1},
	{"amb": 2, "scap": 8, "envp": 1},
	{"amb": 2, "scap": 2, "envp": 1},
	{"amb": 4, "scap": 2, "envp": 10},
]
## Far zones (docs/SPEED.md S5): zones more than NEAR_EXITS exits from the
## player's run every FAR_EVERY ticks.
const FAR_EVERY := 4
const NEAR_EXITS := 1
## Zones this many exits or more from the player's run in outline (S7).
const OUTLINE_EXITS := 4
## Ticks between two things one adventurer or townsperson says.
const SPEAK_EVERY := 20 * 20
## Teams (docs/AI.md T1): at most this many members; experience shared
## within this many tiles (T2); "Team up" is yes from this score (tunable);
## a member this far from its place drops what it does to catch up.
const TEAM_MAX := 4
const TEAM_XP_RANGE := 15
const TEAM_ACCEPT := 0.35
const TEAM_LEASH := 12
## Attack tokens a character hands out: so many at once in melee and at
## range; a token lasts TOKEN_TICKS unless renewed by attacking.
const MELEE_TOKENS := 3
const RANGED_TOKENS := 2
const TOKEN_TICKS := 60
## What adventurers say (docs/PEOPLE.md 4.3), our own words, by situation.
## "{side}" becomes their side's greeting word.
static var SPEECH: Dictionary = Content.table("speech")
static var TOWNSFOLK: Array[String] = Content.strings("townsfolk")
## A town errand: where townsfolk go, how likely, and how long they stay (s).
static var ERRANDS: Dictionary = Content.table("errands")
static var SIDE_WORDS: Dictionary = Content.table("side_words")
## Owner's rule (2026-11-30), for you and adventurers alike: dying where
## things are lost drops all carried gold below this amount; a purse of
## this much or more is kept whole.
const GOLD_KEPT_FROM := 10000
## Reputation (FACTIONS 8): benefits grow from REPUTATION_FROM to
## REPUTATION_FULL (up to +20% when selling, 8% off when buying); a Legend
## of one's side from LEGEND_REPUTATION.
const REPUTATION_FROM := 100
const REPUTATION_FULL := 2000
const LEGEND_REPUTATION := 1500
## Changing sides (docs/FACTIONS.md 6). Renouncing the Concord: from
## RENOUNCE_LEVEL, for RENOUNCE_GOLD, at Eldergrove. The pardon back: a wait of
## PARDON_TICKS of play, PARDON_PER_KILL more for each Concord soldier killed
## since renouncing, at most PARDON_MAX_TICKS; or PARDON_GOLD_PER_HOUR per
## hour left.
const RENOUNCE_LEVEL := 25
const RENOUNCE_GOLD := 3000
const PARDON_TICKS := 2 * 3600 * 20
const PARDON_PER_KILL := 5 * 60 * 20
const PARDON_MAX_TICKS := 10 * 3600 * 20
const PARDON_GOLD_PER_HOUR := 1000
## Armies (docs/FACTIONS.md 12.4): who may join (`from`: the standing, `level`,
## `kills` of the `counter`), the experience they pay, and the ten titles.
## Rank follows the kill counter (`Rules.rank_from_kills`).
static var ARMIES: Dictionary = Content.table("armies")
const MAX_RANK := 10
const JOIN_XP := 6000
const RANK_XP := 2000
## Weapon tiers come at these ranks; armour at ranks 1 and 15.
static var WEAPON_TIER_RANKS: Array[int] = Content.ints("weapon_tier_ranks")
static var ARMOUR_TIER_RANKS: Array[int] = Content.ints("armour_tier_ranks")
static var RANKS: Dictionary = Content.table("ranks")
## Where each side may sail from the Isle (docs/FACTIONS.md 4), by area id
## (Eldergrove is in Elderwood, Duskwater in Mirefen). Towns not
## built yet are skipped; if a side has none, every Mainland harbour is offered.
## The two factions you can start in (FACTIONS 11), and their towns of
## origin; the Unsworn are renegades, made in play, never chosen.
static var SIDE_HOMES: Dictionary = Content.table("side_homes")
static var SIDE_NAMES: Dictionary = Content.table("side_names")
## The cities you may start from (PLAN 7.3a): each faction's own towns;
## the free towns are kept for exploring.
## The training grounds' creatures dressed for each city (PLAN 7.3a): the
## same templates and strength everywhere, another name and colour. The
## tint is laid over the sprite. Thornhold's grounds keep the plain ones.
static var REGION_SKINS: Dictionary = Content.table("region_skins")
static var ORIGIN_CITIES: Dictionary = Content.table("origin_cities")
## The class a saved name stands for now: the rogue is an assassin (CLASSES C0c), the wanderer a warrior (C0d).
static func class_now(id: String) -> String:
	match id:
		"rogue": return "assassin"
		"wanderer": return "warrior"
	return id


## The cities a new character may start from: everyone starts Concord, in
## Thornhold or Saltmere (FACTIONS 12.2); Cinderfall is not a start.
static func start_cities() -> Dictionary:
	var out := {}
	for id in ORIGIN_CITIES:
		if bool(ORIGIN_CITIES[id].get("start", false)):
			out[id] = ORIGIN_CITIES[id]
	return out
static var GENDERS: Dictionary = Content.table("genders")
## Heads to pick from per race and gender (art for them comes later).
const HEADS := 4
static var FACTIONS: Dictionary = Content.table("factions")
## Magic resistance: half a point of damage removed per point of Resistance
## (the main driver: 50% at 100), plus a fifth of a point per level above the
## first (a slight push), never more than RESIST_CAP. Gear wards apply after.
const RESIST_PER_SKILL := 0.005
const RESIST_PER_LEVEL := 0.002
const RESIST_CAP := 0.6
const PARALYSE_TICKS := 60
## Bosses shake off harmful effects in this share of the time.
const BOSS_EFFECT_SHARE := 0.5
## After a paralysis ends the creature cannot be paralysed again for this long,
## so a lucky run of blows cannot hold it for ever.
const STEADIED_TICKS := 40

static var ATTRIBUTES: Array[String] = Content.strings("attributes")
const BASE_ATTRIBUTE := 18
## Skills grow by practice: each use earns practice points, more for a
## success than a failure, and the next point costs PRACTICE_FIRST_POINT
## times PRACTICE_GROWTH to the power of the current skill (5% more each).
const PRACTICE_SUCCESS := 50
## R8c: a stamina-spending act practises Survival by half of a successful practice (50 / 2 = 25; R8b had a quarter: 12).
const PRACTICE_EFFORT := PRACTICE_SUCCESS / 2
const PRACTICE_FAILURE := 20
const PRACTICE_FIRST_POINT := 200
const PRACTICE_GROWTH := 1.05
## Every character starts with 0 in every skill; skills are earned by use
## (fighting, being hit, casting, gathering, forging), never chosen.
static var SKILL_LABELS: Dictionary = Content.table("skill_labels")
## New skills (PLAN 7.9). Meditation: mana each second while meditating, a
## share of the most mana, growing with the skill.
const MEDITATE_BASE := 0.01
const MEDITATE_PER_SKILL := 0.0004
## Survival: out of a fight this long, health and stamina come back faster.
const CALM_TICKS := 5 * 20
const SURVIVAL_BASE := 0.004
const SURVIVAL_PER_SKILL := 0.0002
## Survival also speeds the stamina that comes back every few ticks, in a fight and out of it (docs/TWEAKS.md R8): the base amount is
## multiplied by (100 + Survival * this) / 100, kept in hundredths in `Entity.sta_carry` so the fraction is not lost.
const SURVIVAL_STA_REGEN_PCT := 1
## Stabbing: chance of a deep wound with a stabbing weapon, by skill and
## level, scaled by the class's aptitude, capped.
const STAB_BASE := 0.04
const STAB_PER_SKILL := 0.0025
const STAB_PER_LEVEL := 0.001
const STAB_CAP := 0.45
static var STAB_APTITUDE: Dictionary = Content.table("stab_aptitude")
## Luck: drop chances and gold grow by this much per point.
const LUCK_DROPS := 0.003
const LUCK_GOLD := 0.002
## Hiding: each try (key O) is a chance; first blow from hiding hits harder.
const HIDE_BASE := 0.15
const HIDE_PER_SKILL := 0.006
static var HIDE_APTITUDE: Dictionary = Content.table("hide_aptitude")
const HIDE_CAP := 0.9
const HIDE_TRY_TICKS := 15
const HIDE_STAMINA := 2
## TWEAKS R7: a hide is a short invisibility you can walk in (at HIDE_SPEED of
## the usual pace): 5 s at Hiding 0 up to 15 s at the cap, then 10 s of rest.
const HIDE_MIN_TICKS := 100
const HIDE_MAX_TICKS := 300
const HIDE_REST_TICKS := 200
const HIDE_SPEED := 0.7
const AMBUSH_MULTIPLIER := 1.5
## Ship tickets (PLAN 7.10): the price of a passage between landmasses;
## a newcomer's first passage off the Isle is free. Your faction's
## reputation takes up to TICKET_REPUTATION off in its own towns.
static var TICKET_PRICES: Dictionary = Content.table("ticket_prices")
const TICKET_REPUTATION := 0.2
## The trades (PLAN 7.3): each artisan's craft, its skill, and the word
## for working it.
static var TRADES: Dictionary = Content.table("trades")
## Herbalism: what a herb patch gives (chance in a hundred, in order).
static var HERBS: Array = Content.table("herbs")
## Throwing: hit chance (the class's knack for it is its "throw").
const THROW_BASE := 0.5
const THROW_PER_SKILL := 0.004

## Each race shifts the base attributes. What the attributes do:
##   strength      extra melee damage          agility    attack and evasion power
##   intelligence  mana                        constitution  health and stamina
##   charisma      prices at the merchant
static var RACES: Dictionary = Content.table("races")

## "mods" multiply the character's attack power, melee damage, evasion power
## and shield use; "ranged" further scales both attack and damage with a bow.
## A class with no "mana" never has any, whatever its race.
## Fighting unarmed: "mods.unarmed" scales attack power and damage (default
## UNARMED_MOD_DEFAULT); "paralyse"
## lets unarmed hits paralyse; "fist" is [min, max, min per level, max per
## level] for the bare-fist roll (default FIST_MIN..FIST_MAX).
## "role" is its place in a team (docs/AI.md T4): "front" engages first,
## "back" keeps behind a front teammate, "mender" heals teammates first.
## One entry says everything about a class (docs/CLASSES.md 2.1):
## "attributes" the two it leans on (the creation screen's advice);
## "practises" the fighting skills an adventurer of it has trained;
## "prefers" the weapon family an adventurer of it carries ("": any it may
## use but a bow); "army_weapon" and "army_body" the families an army issues
## it (the body: the heaviest it may wear, casters the robe; owner,
## 2026-12-01); "weight" how common it is among adventurers (0: never one);
## "throw" its knack for throwing, added to the hit chance; "gear" the
## families it may use by slot (docs/ITEMS.md 3.3); "mods.heal" how much it
## heals and "mods.cast" its time between spells (1.0 usual; not read yet).
## The spells each class started with before scrolls (docs/ITEMS.md I7),
## kept only so an older save's characters keep what they had: on load they
## learn each of these whose level they have reached.
## And the levels those spells asked before the Magic gates (SPELLS S0), for
## the same purpose.
static var SPELL_LEVELS_BEFORE_MAGIC: Dictionary = Content.table("spell_levels_before_magic")
static var SPELLS_BEFORE_SCROLLS: Dictionary = Content.table("spells_before_scrolls")
static var CLASSES: Dictionary = Content.table("classes")
