extends RefCounted
## The far world in outline (docs/SPEED.md S7, S7b): zones OUTLINE_EXITS or
## more exits from the player do not run at all. When something needs one
## (it comes near, a login or logout there, at most every MAX_STALE ticks)
## Outline.catch_up brings it up to date: its adventurers hunt, rest, go to
## town and log out by simpler rules that give the same kind of result; its
## creatures only live, die and come back. Every body stays real: tiles, health, bags, levels.
## Static and node-free; `w` is the world, on the zone in use. Never preload
## sim/world.gd here.
##
## An adventurer's outline state is in its mind (saved with it):
##   "ol_fight"  [creature id, end tick, start tick, start hp, end hp,
##                red potions it drinks, whether it dies]
##   "ol_town"   the tick it is back from town
##   "ol_rest"   resting until REST_BELOW health (as the full rules' rest)
##   "ol_next"   the tick it next needs looking at in a catch-up (S7b)
##   "ol_at"     up to when its calm regeneration is counted
##
## Simplifications (noted, docs/SPEED.md S7): a team hunts as its leader:
## members start no fights of their own and keep beside the leader, so the
## kill's experience is shared by _kill's rule (the outcome is the leader's
## alone in the table); characters of different sides do not fight each
## other in outline; a town trip is a fixed time away, then a restock at
## home.

const Data = preload("res://sim/data.gd")
const Combat = preload("res://sim/combat.gd")
const Adventurers = preload("res://sim/adventurers.gd")
const Memory = preload("res://sim/ai/memory.gd")
const Group = preload("res://sim/ai/group.gd")
const Table = preload("res://sim/outline_table.gd")
const Profiles = preload("res://sim/ai/profiles.gd")
const Reflexes = preload("res://sim/ai/reflexes.gd")
const Towns = preload("res://sim/towns.gd")
const Dice = preload("res://sim/dice.gd")

## Kept equal to Senses.ROAM_RADIUS (test_outline checks).
const ROAM_RADIUS := 22
## How far above its level an aggressive creature still picks a fight
## with an adventurer in outline (and the table covers, BAND + 1 above).
const AGGRESSIVE_ABOVE := 4
## The waits at the merchant and the banker on a town trip (tasks.gd).
const TOWN_WAIT_TICKS := 80


## How often an adventurer with nothing to do looks again, in a catch-up.
const IDLE_RECHECK := 200
## A far zone is never left more than this far behind (S7b): rankings and
## the roster read its adventurers.
const MAX_STALE := 6000


## Brings the zone in use, in outline, up to `to_tick` (docs/SPEED.md S7b).
## It does not run second by second: it goes from one moment something
## happens to the next (a fight ends, a creature comes back, an adventurer
## is ready for its next step), so an hour away is a few hundred draws an
## adventurer. Its own dice (zone_rng): the order zones are caught up in
## does not change what happens in them.
static func catch_up(w, to_tick: int) -> void:
	var z: Dictionary = w.zones[w.map.name]
	var from: int = int(z.get("as_of", to_tick))
	if from >= to_tick:
		z["as_of"] = maxi(from, to_tick)
		set_due(w, z)
		return
	var real_tick: int = w.tick
	var real_rng = w.rng
	var open: bool = w._turns_open
	w._turns_open = false
	w.rng = zone_rng(w, z)
	var busy := {}
	for e in w.entities.values():
		var f = e.mind.get("ol_fight") if e.kind == "adventurer" else null
		if f != null:
			busy[int(f[0])] = e.id
	var t: int = from
	while true:
		# Moments up to to_tick itself: one that falls on it is not left for
		# the next catch-up, which (a zone due every tick, from a session
		# that ended mid-fight) may again cover just that one tick.
		var nt: int = to_tick + 1
		if not z.get("dead", {}).is_empty():
			nt = mini(nt, maxi(t + 1, int(z.get("dead_next", nt))))
		for e in w.entities.values():
			if e.kind == "adventurer" and e.alive:
				nt = mini(nt, maxi(t + 1, int(e.mind.get("ol_next", t + 1))))
		if nt > to_tick:
			break
		w.tick = nt
		w._respawn_due(z)
		for e in w.entities.values():
			if e.kind == "adventurer" and e.alive and w.entities.get(e.id) == e and int(e.mind.get("ol_next", nt)) <= nt:
				_advance(w, e, busy)
		t = nt
	w.tick = to_tick
	w._respawn_due(z)
	for e in w.entities.values():
		if e.kind == "adventurer" and e.alive and not e.mind.has("ol_fight"):
			_calm(w, e)
	z["as_of"] = to_tick
	z["dirty"] = true
	w.rng = real_rng
	w.tick = real_tick
	w._turns_open = open
	set_due(w, z)


## The zone's own dice, made from the world's seed and its name, kept on
## the zone record (and its state saved with it).
static func zone_rng(w, z: Dictionary) -> RandomNumberGenerator:
	if not z.has("rng"):
		var r := RandomNumberGenerator.new()
		r.seed = hash("%d|%s" % [w.seed_value, w.map.name])
		z["rng"] = r
	return z["rng"]


## When the zone must next be caught up: its first session to end, at most
## MAX_STALE after it was last caught up.
static func set_due(w, z: Dictionary) -> void:
	var due: int = int(z.get("as_of", w.tick)) + MAX_STALE
	for e in z["entities"].values():
		# A session that ended mid-fight ends when the fight does.
		if e.kind == "adventurer" and e.alive and e.session_end >= 0:
			due = mini(due, maxi(e.session_end, int(e.mind.get("ol_next", e.session_end))))
	z["due"] = due


## A session in a far zone ends sooner than its zone expected (Sessions
## wraps some up): the zone is due then.
static func session_ends(w, z: Dictionary, e) -> void:
	z["dirty"] = true
	if z.has("due") and e.session_end >= 0:
		z["due"] = mini(int(z["due"]), e.session_end)


## One moment of an adventurer in a catch-up (w.tick is that moment): what
## the outline's second did, then when it next needs looking at.
static func _advance(w, e, busy: Dictionary) -> void:
	var m: Dictionary = e.mind
	if m.has("ol_fight"):
		var end: int = int(m["ol_fight"][1])
		if w.tick < end:
			m["ol_next"] = end
			return
		_end_fight(w, e, busy)
		m["ol_at"] = w.tick
		if not e.alive or w.entities.get(e.id) != e:
			return
	_calm(w, e)
	var next: int = w.tick + IDLE_RECHECK
	if e.session_end >= 0 and w.tick >= e.session_end:
		if e.group >= 0:
			Group.leave(w, e, "session")
		w.log_out(e)
		return
	if m.has("ol_town"):
		if w.tick < int(m["ol_town"]):
			m["ol_next"] = int(m["ol_town"])
			return
		# What the full rules' trip does there: sell the loot, buy potions
		# back to its kit, bank what it does not carry; then home.
		m.erase("ol_town")
		Towns.adventurer_shop(w, e)
		Towns.adventurer_bank(w, e)
		_place(w, e, e.home)
	# Below REST_BELOW its reflexes act as the full rules' do: its best heal
	# on itself, else red potions below DRINK_AT; then it rests to REST_BELOW
	# at the calm rate.
	while e.hp < e.max_hp * Profiles.REST_BELOW:
		var heal: String = Reflexes._best_heal(w, e)
		if heal != "":
			var sp: Dictionary = Data.SPELLS[heal]
			e.hp = mini(e.max_hp, e.hp + maxi(1, (int(sp["heal_min"]) + int(sp["heal_max"])) / 2))
			e.mana -= int(sp.get("mana", 0))
		elif e.hp < e.max_hp * Profiles.DRINK_AT and int(e.inventory.get("red_potion", 0)) > 0:
			e.hp = mini(e.max_hp, e.hp + int(Data.ITEMS["red_potion"]["heal"]))
			e.inventory["red_potion"] = int(e.inventory["red_potion"]) - 1
			if int(e.inventory["red_potion"]) <= 0:
				e.inventory.erase("red_potion")
		else:
			break
	if e.hp < e.max_hp * Profiles.REST_BELOW:
		m["ol_rest"] = true
		var short: float = e.max_hp * Profiles.REST_BELOW - e.hp
		next = w.tick + int(ceil(short / _mend_a_second(e))) * w.TICKS_PER_SECOND
	else:
		m.erase("ol_rest")
		var g = w.groups.get(e.group) if e.group >= 0 else null
		if g != null and int(g["leader"]) != e.id:
			# A member keeps beside its leader and leaves the hunting to it.
			var leader = w.entities.get(int(g["leader"]))
			if leader != null and leader.alive and w.distance(leader.pos, e.pos) > 2:
				_place(w, e, w._free_near(leader.pos))
		elif Group.needs_town(w, e):
			# A town trip when the full rules would make one: away for the
			# walk to the merchant and back and the waits there.
			var spot: Dictionary = Towns.town_spots(w).get("merchant", {})
			var at: Vector2i = spot.get("tile", e.home)
			m["ol_town"] = w.tick + 2 * w.distance(e.pos, at) * maxi(1, e.move_delay) + TOWN_WAIT_TICKS
			next = int(m["ol_town"])
		else:
			var c = _prey(w, e, busy)
			if c != null:
				start_fight(w, e, c, busy, 1.0)
				next = int(m["ol_fight"][1])
	if e.session_end >= 0 and e.session_end > w.tick:
		next = mini(next, e.session_end)
	m["ol_next"] = maxi(next, w.tick + 1)


## The calm seconds since it was last brought up to date, as the full
## rules' timers give them: health (base and Survival), mana and stamina.
static func _calm(w, e) -> void:
	var m: Dictionary = e.mind
	var at: int = int(m.get("ol_at", w.tick))
	var seconds: int = maxi(0, (w.tick - at) / w.TICKS_PER_SECOND)
	if seconds > 0:
		e.hp = mini(e.max_hp, e.hp + _mend_a_second(e) * seconds)
		e.mana = mini(e.max_mana, e.mana + seconds)
		e.sta = mini(e.max_sta, e.sta + 4 * seconds)
	m["ol_at"] = at + seconds * w.TICKS_PER_SECOND


## What a second of calm mends under full rules: 1 health and the Survival
## gain every REGEN_INTERVAL (40 ticks), so half of that a second.
static func _mend_a_second(e) -> int:
	return maxi(1, (1 + Combat.survival_gain(e, e.max_hp)) / 2)


## The creature it fights next, nearest first, none another outline fight
## holds, within its roaming radius of home and off safe ground: prey as
## Senses.look picks it (fitting level, not stronger than what killed it
## here lately), or an aggressive creature up to AGGRESSIVE_ABOVE levels
## above it, which under full rules comes at it (creatures in outline do
## nothing, so the fight they would start is drawn here).
static func _prey(w, e, busy: Dictionary):
	var top: int = mini(e.level + 2, Memory.level_cap(w, e))
	var angry_top: int = e.level + AGGRESSIVE_ABOVE
	var best = null
	var best_d := 0
	for c in w.entities.values():
		if c.kind != "npc" or not c.alive or not c.hostile or c.faction != "" or busy.has(c.id):
			continue
		if c.level < e.level - 8 or c.level > (angry_top if c.aggro_range > 0 else top):
			continue
		# One above its prey's levels comes at it only from within its own
		# aggro range, as under full rules.
		if c.level > top and w.distance(c.pos, e.pos) > c.aggro_range:
			continue
		if w.distance(c.pos, e.home) > ROAM_RADIUS or w.map.is_safe(c.pos) or not w._can_harm(e, c):
			continue
		var d: int = w.distance(c.pos, e.pos)
		if best == null or d < best_d or (d == best_d and c.id < best.id):
			best = c
			best_d = d
	return best


## Starts a fight with `c`, its outcome drawn now from the table. `share`:
## the share of the creature's health left (1.0 for a fresh one; less for a
## fight already under way when the zone went into outline), which scales
## the time it lasts and the health it costs.
static func start_fight(w, e, c, busy: Dictionary, share: float) -> void:
	var t: Array = entry(e, c)
	var ticks: int = maxi(10, int(round(Dice.normal(w.rng, float(t[0]), float(t[1])) * share)))
	var dies: bool = Dice.unit(w.rng) < float(t[5]) * share
	var lost: float = clampf(Dice.normal(w.rng, float(t[2]), float(t[3])) * share, 0.0, 0.95)
	var end_hp: int = 0 if dies else maxi(1, e.hp - int(round(lost * e.max_hp)))
	var drink: int = int(float(t[4]) * share)
	if Dice.unit(w.rng) < float(t[4]) * share - drink:
		drink += 1
	_place(w, e, w._free_near(c.pos) if w.distance(e.pos, c.pos) > 1 else e.pos)
	e.target_id = c.id
	e.activity = ""
	e.mind["ol_fight"] = [c.id, w.tick + ticks, w.tick, e.hp, end_hp, drink, dies]
	busy[c.id] = e.id


## The table's line for `e` against `c`: [mean ticks, spread, health share
## lost, spread, red potions, death chance]. Missing (a level or creature
## the table does not cover): a plain guess by the level gap.
static func entry(e, c) -> Array:
	var band: int = ((maxi(1, e.level) - 1) / Table.BAND) * Table.BAND + 1
	var key: String = "%s|%d|%s" % [e.class_id, band, c.template]
	if Table.T.has(key):
		return Table.T[key]
	var gap: int = c.level - e.level
	return [120.0 + 10.0 * gap, 40.0, clampf(0.3 + 0.05 * gap, 0.05, 0.9), 0.1, 0.0, clampf(0.02 + 0.04 * gap, 0.0, 0.6)]


static func _end_fight(w, e, busy: Dictionary) -> void:
	var f: Array = e.mind["ol_fight"]
	e.mind.erase("ol_fight")
	busy.erase(int(f[0]))
	e.target_id = -1
	var c = w.entities.get(int(f[0]))
	if c == null or not c.alive:
		return
	if bool(f[6]):
		w._kill(e, c)
		return
	e.hp = clampi(int(f[4]), 1, e.max_hp)
	var drank: int = mini(int(f[5]), int(e.inventory.get("red_potion", 0)))
	if drank > 0:
		e.inventory["red_potion"] = int(e.inventory["red_potion"]) - drank
		if int(e.inventory["red_potion"]) <= 0:
			e.inventory.erase("red_potion")
	var at: Vector2i = c.pos
	w._kill(c, e)
	_take_pile(w, e, at)


## Takes what lies at `at` straight into the bag (no walk to it in outline).
static func _take_pile(w, e, at: Vector2i) -> void:
	var pile = w.ground.get(at)
	if pile == null or pile.get("bag", false):
		return
	e.gold += int(pile.get("gold", 0))
	pile["gold"] = 0
	for item_id in pile["items"].keys():
		if w.add_item(e, item_id, int(pile["items"][item_id])):
			pile["items"].erase(item_id)
	if pile["items"].is_empty():
		w.ground.erase(at)


## Moves `e` to `at` (or the nearest free tile) within its zone.
static func _place(w, e, at: Vector2i) -> void:
	if at == e.pos:
		return
	if w.occupancy.has(at) or not w.is_walkable(at):
		at = w._free_near(at)
		if at.x < 0:
			return
	if w.occupancy.get(e.pos, -1) == e.id:
		w.occupancy.erase(e.pos)
	e.prev_pos = at
	e.pos = at
	w.occupancy[at] = e.id


## The zone in use goes into outline: fights under way become outline
## fights, drawn now, the time left scaled by the creature's health left.
static func enter(w) -> void:
	var z: Dictionary = w.zones[w.map.name]
	z["as_of"] = w.tick
	var real_rng = w.rng
	w.rng = zone_rng(w, z)
	for e in w.entities.values():
		if e.kind == "adventurer":
			e.mind["ol_at"] = w.tick
			e.mind["ol_next"] = w.tick
	var busy := {}
	for e in w.entities.values():
		var f = e.mind.get("ol_fight") if e.kind == "adventurer" else null
		if f != null:
			busy[int(f[0])] = e.id
	for e in w.entities.values():
		if e.kind != "adventurer" or not e.alive or e.mind.has("ol_fight") or e.target_id < 0:
			continue
		var c = w.entities.get(e.target_id)
		if c == null or not c.alive or c.kind != "npc" or busy.has(c.id):
			continue
		start_fight(w, e, c, busy, clampf(float(c.hp) / float(maxi(1, c.max_hp)), 0.05, 1.0))
		e.mind["ol_next"] = int(e.mind["ol_fight"][1])
	w.rng = real_rng
	set_due(w, z)


## The zone in use comes back to full rules: each adventurer mid-fight is
## beside its creature, both with the health they would have by now, the
## creature on it; one in town is at the merchant's spot; activities are
## cleared so each decides afresh; everyone is awake.
static func leave(w) -> void:
	for e in w.entities.values():
		if e.kind != "adventurer" or not e.alive:
			continue
		var m: Dictionary = e.mind
		var f = m.get("ol_fight")
		if f != null:
			var c = w.entities.get(int(f[0]))
			if c != null and c.alive:
				var span: int = maxi(1, int(f[1]) - int(f[2]))
				var done: float = clampf(float(w.tick - int(f[2])) / span, 0.0, 1.0)
				var end_hp: int = int(f[4]) if int(f[4]) > 0 else 1
				e.hp = clampi(int(round(lerpf(float(f[3]), float(end_hp), done))), 1, e.max_hp)
				c.hp = clampi(int(round(c.max_hp * (1.0 - done))), 1, c.max_hp)
				_place(w, e, w._free_near(c.pos) if w.distance(e.pos, c.pos) > 1 else e.pos)
				e.target_id = c.id
				c.target_id = e.id
				c.threat[e.id] = maxi(int(c.threat.get(e.id, 0)), 1000)
			else:
				e.target_id = -1
		elif m.has("ol_town"):
			var spots: Dictionary = Towns.town_spots(w)
			_place(w, e, spots["merchant"]["tile"] if spots.has("merchant") else e.home)
		m.erase("ol_fight")
		m.erase("ol_town")
		m.erase("ol_rest")
		m.erase("ol_next")
		m.erase("ol_at")
		m.erase("why")
		e.activity = ""
	var asleep = w.zones[w.map.name].get("asleep")
	if asleep != null:
		asleep.clear()
