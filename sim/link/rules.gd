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

