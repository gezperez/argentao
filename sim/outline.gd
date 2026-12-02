extends RefCounted
## The far world in outline (docs/SPEED.md S7): zones OUTLINE_EXITS or more
## exits from the player do not run their tick. Once a second each runs
## Outline.second: its adventurers hunt, rest, go to town and log out by
## simpler rules that give the same kind of result; its creatures only live,
## die and come back. Every body stays real: tiles, health, bags, levels.
## Static and node-free; `w` is the world, on the zone in use. Never preload
## sim/world.gd here.
##
## An adventurer's outline state is in its mind (saved with it):
##   "ol_fight"  [creature id, end tick, start tick, start hp, end hp,
##                red potions it drinks, whether it dies]
##   "ol_town"   the tick it is back from town
##   "ol_rest"   resting until REST_BELOW health (as the full rules' rest)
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

## Kept equal to Senses.ROAM_RADIUS (test_outline checks).
const ROAM_RADIUS := 22
## How far above its level an aggressive creature still picks a fight
## with an adventurer in outline (and the table covers, BAND + 1 above).
const AGGRESSIVE_ABOVE := 4
## The waits at the merchant and the banker on a town trip (tasks.gd).
const TOWN_WAIT_TICKS := 80


## One second of the zone in use, in outline.
static func second(w) -> void:
	var busy := {}
	var crew: Array = []
	for e in w.entities.values():
		if e.kind == "adventurer" and e.alive:
			crew.append(e)
			var f = e.mind.get("ol_fight")
			if f != null:
				busy[int(f[0])] = e.id
	for e in crew:
		if e.alive and w.entities.get(e.id) == e:
			_turn(w, e, busy)


static func _turn(w, e, busy: Dictionary) -> void:
	var m: Dictionary = e.mind
	if m.has("ol_fight"):
		if w.tick >= int(m["ol_fight"][1]):
			_end_fight(w, e, busy)
		return
	if e.session_end >= 0 and w.tick >= e.session_end:
		if e.group >= 0:
			Group.leave(w, e, "session")
		w.log_out(e)
		return
	if m.has("ol_town"):
		if w.tick >= int(m["ol_town"]):
			# What the full rules' trip does there: sell the loot, buy potions
			# back to its kit, bank what it does not carry; then home.
			m.erase("ol_town")
			w.adventurer_shop(e)
			w.adventurer_bank(e)
			_place(w, e, e.home)
		return
	# A calm second, as the full rules' timers give it: health (base and
	# Survival), mana and stamina.
	e.hp = mini(e.max_hp, e.hp + _mend_a_second(e))
	e.mana = mini(e.max_mana, e.mana + 1)
	e.sta = mini(e.max_sta, e.sta + 4)
	# Below REST_BELOW its reflexes act as the full rules' do: its best heal
	# on itself, else a red potion below DRINK_AT; it rests until REST_BELOW.
	if e.hp < e.max_hp * Profiles.REST_BELOW:
		var heal: String = Reflexes._best_heal(w, e)
		if heal != "":
			var sp: Dictionary = Data.SPELLS[heal]
			e.hp = mini(e.max_hp, e.hp + (int(sp["heal_min"]) + int(sp["heal_max"])) / 2)
			e.mana -= int(sp.get("mana", 0))
		elif e.hp < e.max_hp * Profiles.DRINK_AT and int(e.inventory.get("red_potion", 0)) > 0:
			e.hp = mini(e.max_hp, e.hp + int(Data.ITEMS["red_potion"]["heal"]))
			e.inventory["red_potion"] = int(e.inventory["red_potion"]) - 1
			if int(e.inventory["red_potion"]) <= 0:
				e.inventory.erase("red_potion")
		if e.hp < e.max_hp * Profiles.REST_BELOW:
			m["ol_rest"] = true
			return
	m.erase("ol_rest")
	# A member keeps beside its leader and leaves the hunting to it.
	var g = w.groups.get(e.group) if e.group >= 0 else null
	if g != null and int(g["leader"]) != e.id:
		var leader = w.entities.get(int(g["leader"]))
		if leader != null and leader.alive and w.distance(leader.pos, e.pos) > 2:
			_place(w, e, w._free_near(leader.pos))
		return
	# A town trip when the full rules would make one (a town with a merchant
	# here, short of potions or the bag nearly full): away for the walk to
	# the merchant and back and the waits there.
	if Group.needs_town(w, e):
		var spot: Dictionary = w.town_spots().get("merchant", {})
		var at: Vector2i = spot.get("tile", e.home)
		m["ol_town"] = w.tick + 2 * w.distance(e.pos, at) * maxi(1, e.move_delay) + TOWN_WAIT_TICKS
		return
	var c = _prey(w, e, busy)
	if c != null:
		start_fight(w, e, c, busy, 1.0)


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
	var ticks: int = maxi(10, int(round(w.rng.randfn(float(t[0]), float(t[1])) * share)))
	var dies: bool = w.rng.randf() < float(t[5]) * share
	var lost: float = clampf(w.rng.randfn(float(t[2]), float(t[3])) * share, 0.0, 0.95)
	var end_hp: int = 0 if dies else maxi(1, e.hp - int(round(lost * e.max_hp)))
	var drink: int = int(float(t[4]) * share)
	if w.rng.randf() < float(t[4]) * share - drink:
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
			var spots: Dictionary = w.town_spots()
			_place(w, e, spots["merchant"]["tile"] if spots.has("merchant") else e.home)
		m.erase("ol_fight")
		m.erase("ol_town")
		m.erase("ol_rest")
		m.erase("why")
		e.activity = ""
	var asleep = w.zones[w.map.name].get("asleep")
	if asleep != null:
		asleep.clear()
