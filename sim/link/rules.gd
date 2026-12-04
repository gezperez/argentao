extends RefCounted
## The few rules the screen needs to read a snapshot, with no World in sight
## (docs/POLISH.md PO20; the C++ port flips the view onto a snapshot only).
## Pure: arguments in, answer out, no state. `World` keeps its own names for
## the simulation and calls these, so there is one body of each.

const Data = preload("res://sim/data.gd")

const TICKS_PER_SECOND := 20
## A door asks for a level this far under the floor's lowest creature.
const ENTRY_GAP := 5


## Tiles between two cells, diagonals counting one (Chebyshev).
static func distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


## "concord" or "host" (the Unsworn count as "renegade"), or "".
static func side_group(side_id: String) -> String:
	if side_id == "concord":
		return "concord"
	if side_id == "host":
		return "host"
	if side_id == "unsworn":
		return "renegade"
	return ""


## A player, or an adventurer: someone with a side, skills and gear.
static func is_character(e) -> bool:
	return e.kind == "player" or e.kind == "adventurer"


## The side-group of a body: its side for a character, its faction otherwise.
static func group_of(e) -> String:
	return side_group(e.side) if is_character(e) else side_group(e.faction)


## Whether two bodies are on opposite sides.
static func enemies(a, b) -> bool:
	var ga: String = group_of(a)
	var gb: String = group_of(b)
	return ga != "" and gb != "" and ga != gb


# --- FACTIONS 12: who may fight whom, kills and ranks (docs/FACTIONS.md 12) ---
# Pure rules, not wired into the world yet (12.8 step 1): a character is
# anything with `kind`, `side` ("concord", "unsworn", "host"), `army`, `level`.

## A character under this level cannot be attacked by another player, on any
## map (owner, SERVER.md 6.7).
const PLAYER_FLOOR := 10
## A kill of someone this many levels or more below does not count
## (SERVER.md 6.7: "10 or more"; FACTIONS 12.3 says "more than 10": one of the
## two texts is to be settled, change the constant's use in `kill_counts`).
const KILL_GAP := 10
const ARMY_START := {"dawn_guard": 300, "host": 500}
const RANK_EVERY := 100
const MAX_RANK := 10

## "concord", "unsworn" or "host" for a character, "" for anything else.
static func standing(e) -> String:
	return str(e.side) if is_character(e) and str(e.side) in ["concord", "unsworn", "host"] else ""


## What a blow from `a` at `b` is: "no" (not allowed), "yes", or "unsworn"
## (allowed, and `a` becomes Unsworn: a Concord strikes a Concord, 12.2; a Dawn
## Guard member doing it also loses the army, the caller's part). `in_city` is
## whether either stands in a city (nobody fights there, 12.1). With safe mode
## on, the blow that would make `a` Unsworn is not allowed.
static func may_attack(a, b, in_city: bool) -> String:
	var sa: String = standing(a)
	var sb: String = standing(b)
	if sa == "" or sb == "" or in_city:
		return "no"
	if a.kind == "player" and b.kind == "player" and int(b.level) < PLAYER_FLOOR:
		return "no"
	if sa == "concord" and sb == "concord":
		return "no" if bool(a.safe_mode) else "unsworn"
	# Concord may hit Unsworn and Host; Unsworn and Host may hit everyone.
	return "yes"


## What a kill of `victim` by `killer` adds: {"army": bool, "ember": bool}.
## Only the death of a character counts (an adventurer; players too, the
## owner is asked), never one of KILL_GAP levels or more below the killer.
## Army kills: victims of the Unsworn or the Host. Ember kills: every one.
static func kill_counts(killer, victim) -> Dictionary:
	var none := {"army": false, "ember": false}
	if standing(killer) == "" or standing(victim) == "" or killer == victim:
		return none
	if int(victim.level) <= int(killer.level) - KILL_GAP:
		return none
	return {"army": standing(victim) in ["unsworn", "host"], "ember": true}


## The rank `kills` give in an army (0 below the entry count): 1 at the
## entry, one more for every 100 kills, 10 at most (12.4).
static func rank_from_kills(army_id: String, kills: int) -> int:
	var start: int = int(ARMY_START.get(army_id, 0))
	if start == 0 or kills < start:
		return 0
	return mini(MAX_RANK, 1 + (kills - start) / RANK_EVERY)


## The level a character needs to go through map `m`'s way down: its lowest
## creature level less ENTRY_GAP, never below 1.
static func entry_level(m) -> int:
	return maxi(1, m.levels.x - ENTRY_GAP)


## "45 minutes" or "2h 05m" for a span of ticks.
static func play_time(ticks: int) -> String:
	var minutes: int = ceili(float(ticks) / (60.0 * TICKS_PER_SECOND))
	return "%dh %02dm" % [minutes / 60, minutes % 60] if minutes >= 60 else "%d minutes" % minutes


## How the bestiary names a creature's drop for `e`: found gear (a signature
## or boss piece, docs/ITEMS.md I5) is "???" until it has first dropped for
## `e` from that creature, then by name; the rest by name.
static func drop_label(e, template: String, item_id: String) -> String:
	var item: Dictionary = Data.ITEMS[item_id]
	if str(item.get("line", "")) in ["signature", "boss"]:
		var entry: Dictionary = e.bestiary.get(template, {})
		if not entry.get("found", []).has(item_id):
			return "???"
	return str(item["name"]).to_lower()

