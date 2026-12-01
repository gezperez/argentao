extends RefCounted
## Memory (docs/AI.md 3.9, step A4b), in e.mind, small and plain numbers:
##   "people"    {id (as a string): -100 to 100}, at most MAX_PEOPLE;
##               changed only by note()
##   "last_seen" [x, y, tick, id]: where it last saw its target (fight.gd)
##   "died_at"   {"zone", "level", "tick"}: where it last died, at what level
## Only adventurers keep it. Never preload sim/world.gd here.

const MAX_PEOPLE := 8
const LIMIT := 100
## After a death, how long its hunting there stays below its level (10 min).
const DIED_TICKS := 10 * 60 * 20
## How long it searches where it last saw its target before giving up.
const SEARCH_TICKS := 100


## `e` notes `amount` toward `other_id`. When its list is full, the entry
## nearest zero (then the lowest id) makes room for a newcomer.
static func note(e, other_id: int, amount: int) -> void:
	if e == null or e.kind != "adventurer" or other_id == e.id or other_id < 0:
		return
	if not e.mind.has("people"):
		e.mind["people"] = {}
	var people: Dictionary = e.mind["people"]
	var key := str(other_id)
	if not people.has(key) and people.size() >= MAX_PEOPLE:
		var drop := ""
		for k in people:
			if drop == "" or absi(int(people[k])) < absi(int(people[drop])) \
					or (absi(int(people[k])) == absi(int(people[drop])) and int(k) < int(drop)):
				drop = k
		people.erase(drop)
	people[key] = clampi(int(people.get(key, 0)) + amount, -LIMIT, LIMIT)


## What `e` thinks of `other_id` (0: nothing remembered).
static func value(e, other_id: int) -> int:
	return int(e.mind.get("people", {}).get(str(other_id), 0))


## Whether a creature of `level` is too strong to hunt here, so soon after
## dying here: at most the level that killed it minus one, for DIED_TICKS.
static func too_soon(w, e, level: int) -> bool:
	return level > level_cap(w, e)


## The highest creature level `e` hunts here now: below what killed it
## when it died here in the last DIED_TICKS, else no limit. Worked out once
## per look (docs/FIXES.md F5), not per creature.
static func level_cap(w, e) -> int:
	var died = e.mind.get("died_at")
	if died == null or str(died.get("zone", "")) != w.map.name or w.tick - int(died.get("tick", 0)) >= DIED_TICKS:
		return 1 << 30
	return int(died.get("level", 0)) - 1
