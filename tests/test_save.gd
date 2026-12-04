extends "res://tests/base.gd"
## Saving and loading, a world that goes on the same after a load, determinism.

const LocalLink = preload("res://sim/link/local_link.gd")

const TESTS: Array[String] = [
	"test_save_round_trip",
	"test_persistent_world",
	"test_save_walled_in",
	"test_determinism",
	"test_save_busy_world",
	"test_save_old_and_odd",
	"test_save_old_and_odd_rest",
	"test_save_timers",
	"test_save_changed_zones",
	"test_dormant_same",
	"test_save_in_pieces",
]

## Fields of sim/entity.gd that a save does not keep, on purpose: caches,
## scratch values and things worked out again after a load. A new field
## must either survive test_save_busy_world or be added here with a reason.
## Timers kept as the tick they come due and saved as ticks left
## (docs/SPEED.md S2): compared as ticks left.
const TIMERS := ["move_at", "attack_at", "cast_at", "item_at", "respawn_at"]

const NOT_SAVED := {
	# Whose turn already came this tick (docs/SPEED.md S2): a save is made
	# between ticks, when every body has had its turn.
	"npc.last_turn": "only within a tick",
	"player.inbox": "what a link has not yet taken (SERVER SV2): events, not state",
	"adventurer.last_turn": "only within a tick",
	"player.last_turn": "only within a tick",
	"npc.decisions": "a count for a test (S5)",
	"adventurer.decisions": "a count for a test (S5)",
	"player.decisions": "a count for a test (S5)",
	"npc.prev_pos": "only for drawing the step between two tiles",
	"adventurer.prev_pos": "only for drawing the step between two tiles",
	"player.prev_pos": "only for drawing the step between two tiles",
	"npc.last_fight": "read only for characters",
	# Worked out again when next needed (docs/FIXES.md P2 and P4).
	"npc.npc_role": "a cache: townsfolk, caravan or creature, found again on the first tick",
	"adventurer.fight_spell": "a cache: its attack spell, found again when its key differs",
	"adventurer.fight_spell_key": "the key of that cache",
	# The senses grid's link and bucket (docs/FIXES.md P7): the grid is a
	# cache, filled again from the zone on first use after a load.
	"npc._grid_ref": "the senses grid's cache, filled again after a load",
	"npc.cell": "the senses grid's cache, filled again after a load",
	"adventurer._grid_ref": "the senses grid's cache, filled again after a load",
	"adventurer.cell": "the senses grid's cache, filled again after a load",
	"player._grid_ref": "the senses grid's cache, filled again after a load",
	"player.cell": "the senses grid's cache, filled again after a load",
	"npc.moved_tick": "read only for a team's leader",
	# Read by team rest and following (how long the leader has stood
	# still): after a load a leader looks as if it never moved. Small, but
	# it means a loaded team may sit down a moment earlier than the saved
	# one would have. Save it, then take this line out.
	"adventurer.moved_tick": "not saved yet: see the comment above",
	"player.moved_tick": "not saved yet: see the comment above",
}
## Parts of a save whose whole numbers come back as decimals after a load
## (known, harmless while every reader wraps them in int()). Anything else
## that changes type fails test_save_busy_world.
const DECIMALS_KNOWN: Array[String] = ["save.roster."]


func test_save_round_trip() -> void:
	var w = open_world()
	var p = w.player
	p.gold = 777
	p.level = 4
	p.xp = 12
	p.skills["melee"] = 61
	p.inventory["blue_potion"] = 9
	p.equipment["helmet"] = "leather_cap"
	w.try_move(p, Vector2i(0, 1))
	var text: String = JSON.stringify(w.save_state())
	var w2 = open_world()
	check(w2.load_state(JSON.parse_string(text)), "state loads")
	var q = w2.player
	check(q.gold == 777 and q.level == 4 and q.xp == 12, "progress is restored")
	check(q.skills["melee"] == 61 and q.inventory["blue_potion"] == 9, "skills and items are restored")
	check(q.pos == p.pos and w2.entity_at(q.pos) == q, "position and occupancy are restored")
	check(typeof(q.gold) == TYPE_INT, "numbers come back as integers")
	check(q.equipment.get("helmet", "") == "leather_cap" and q.equipment.get("weapon", "") == "rusty_sword", "equipment is restored")
	check(not w2.load_state({}), "garbage is rejected")


func test_persistent_world() -> void:
	var w = shipped_world()
	var p = w.player
	p.newcomer = false
	p.max_hp = 1000000
	p.hp = p.max_hp
	# Leave something going in Valemoor's fields: a hurt wolf and a bag.
	w.travel("valemoor", w.zones["valemoor"]["map"].spawn)
	var wolf = null
	for id in w.entities:
		if w.entities[id].template == "wolf":
			wolf = w.entities[id]
	wolf.hp = 5
	var wolf_id: int = wolf.id
	w.drop_on_ground(wolf.pos + Vector2i(0, 1), "red_potion", 3, 50)
	w.ground[wolf.pos + Vector2i(0, 1)]["bag"] = true
	w.ground[wolf.pos + Vector2i(0, 1)]["expires"] = -1
	# Go elsewhere; the fields go on without us.
	w.travel("wreck_beach", w.zones["wreck_beach"]["map"].spawn)
	var wolf_at: Vector2i = wolf.pos
	run(w, 600)
	check(wolf.hp > 5, "the wolf left behind healed while we were away (%d)" % wolf.hp)
	# Save, close, open: the same world.
	var text: String = JSON.stringify(w.save_state())
	var w2 = shipped_world()
	check(w2.load_state(JSON.parse_string(text)), "the whole world loads")
	var back = w2.zones["valemoor"]["entities"].get(wolf_id)
	check(back != null and back.template == "wolf" and back.pos == wolf.pos and back.hp == wolf.hp,
		"the same wolf, by its id, where it was and as hurt as it was")
	var bag_found := false
	for at in w2.zones["valemoor"]["ground"]:
		var pile: Dictionary = w2.zones["valemoor"]["ground"][at]
		if pile.get("bag", false) and int(pile["gold"]) == 50 and int(pile["items"].get("red_potion", 0)) == 3:
			bag_found = true
	check(bag_found, "the bag lies where it was, with its gold")
	check(w2.tick == w.tick, "the clock stopped when the game closed, and starts where it was")
	check(world_snapshot(w2) == world_snapshot(w), "every creature in every zone is as it was")
	# And from here the two worlds go on exactly alike.
	run(w, 400)
	run(w2, 400)
	check(world_snapshot(w2) == world_snapshot(w), "and the world goes on exactly as it would have")
	# Events from other zones stay out of the player's way.
	w.events.clear()
	run(w, 200)
	check(w.events.all(func(ev): return ev.has("zone") and w.zones.has(ev["zone"])), "every event is marked with the zone it happened in")


func test_determinism() -> void:
	var a: String = scripted_run(7)
	check(a == scripted_run(7), "same seed and inputs give the same world")
	check(a != scripted_run(8), "a different seed gives a different world")


## Every difference between two saves, as lines "path: what". Whole numbers
## and decimals are different things here: 5 is not 5.0.
func save_diff(a, b, path: String, out: Array) -> void:
	if out.size() >= 5000:
		return
	if typeof(a) != typeof(b):
		out.append("%s: type %s became %s (%s, %s)" % [path, type_string(typeof(a)), type_string(typeof(b)), str(a).left(30), str(b).left(30)])
	elif typeof(a) == TYPE_DICTIONARY:
		for k in a:
			if not b.has(k):
				out.append("%s.%s: gone" % [path, k])
			else:
				save_diff(a[k], b[k], "%s.%s" % [path, k], out)
		for k in b:
			if not a.has(k):
				out.append("%s.%s: new" % [path, k])
	elif typeof(a) == TYPE_ARRAY:
		if a.size() != b.size():
			out.append("%s: %d entries became %d" % [path, a.size(), b.size()])
		else:
			for i in a.size():
				save_diff(a[i], b[i], "%s[%d]" % [path, i], out)
	elif typeof(a) == TYPE_FLOAT and absf(a - b) < 0.000000001:
		# A decimal is not kept to its last bit by a save (see the note in
		# test_save_busy_world); close enough is the same here.
		pass
	elif a != b:
		out.append("%s: %s became %s" % [path, str(a).left(40), str(b).left(40)])


## A value as plain data, so a typed array and an untyped one with the same
## contents are the same.
func _plain(v):
	return Array(v) if typeof(v) == TYPE_ARRAY else v


## The lines of save_diff with the numbers in their paths taken out, one of
## each kind: 2,000 adventurers with the same fault are one line.
func kinds_of(lines: Array) -> Array:
	var r := RegEx.new()
	r.compile("\\[\\d+\\]|zones\\.[a-z_0-9]+|\\.\\d+")
	var seen := {}
	for line in lines:
		var path: String = str(line).get_slice(": ", 0)
		var kind: String = r.sub(path, "*", true)
		if not seen.has(kind):
			seen[kind] = "%s  (%s)" % [kind, str(line).get_slice(": ", 1)]
	return seen.values()


## A busy world (adventurers logged in, fights, teams, effects, an event
## clock) saved in the middle of everything: the load holds exactly what
## was saved, every field of every body survives, and the two worlds go on
## alike.
func test_save_busy_world() -> void:
	var w = session_world(80, 20.0)
	w.events_on = true
	run(w, 1500)
	var before: Dictionary = w.save_state()
	# Full precision: the default drops the last digits of decimals.
	var text: String = JSON.stringify(before, "", true, true)
	var w2 = session_world(80, 20.0)
	w2.events_on = true
	check(w2.load_state(JSON.parse_string(text)), "a busy world loads")
	var after: Dictionary = w2.save_state()
	var lines: Array = []
	save_diff(before, after, "save", lines)
	var changed: Array = []
	var decimals: Array = []
	for line in lines:
		if str(line).contains(": type int became float"):
			var known := false
			for prefix in DECIMALS_KNOWN:
				if str(line).begins_with(prefix):
					known = true
			if not known:
				decimals.append(line)
		else:
			changed.append(line)
	check(changed.is_empty(), "saved, loaded and saved again, nothing is lost or changed", "; ".join(kinds_of(changed).slice(0, 8)))
	check(decimals.is_empty(), "whole numbers come back as whole numbers", "; ".join(kinds_of(decimals).slice(0, 8)))
	# Every field of every body, saved or not: what a save drops must be
	# on the list above.
	var lost := {}
	var bodies := 0
	for zone_name in w.zones:
		var there: Dictionary = w2.zones[zone_name]["entities"]
		for id in w.zones[zone_name]["entities"]:
			var a = w.zones[zone_name]["entities"][id]
			var b = there.get(id)
			if b == null:
				lost["(the whole body)"] = "%s %d" % [a.template, id]
				continue
			bodies += 1
			for prop in a.get_property_list():
				if not (int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE):
					continue
				var field: String = "%s.%s" % [a.kind, prop["name"]]
				if lost.has(field):
					continue
				var one: Array = []
				var va = a.get(prop["name"])
				var vb = b.get(prop["name"])
				# Timers are saved as ticks left (docs/SPEED.md S2): compared so.
				if TIMERS.has(prop["name"]):
					va = maxi(0, int(va) - w.tick)
					vb = maxi(0, int(vb) - w2.tick)
				elif prop["name"] == "effects":
					va = _left(va, w.tick)
					vb = _left(vb, w2.tick)
				save_diff(_plain(va), _plain(vb), "", one)
				if not one.is_empty():
					lost[field] = "id %d: %s became %s" % [id, var_to_str(a.get(prop["name"])).left(40), var_to_str(b.get(prop["name"])).left(40)]
	var surprises: Array = []
	for field in lost:
		if not NOT_SAVED.has(field):
			surprises.append("%s (%s)" % [field, lost[field]])
	surprises.sort()
	check(surprises.is_empty(), "every field of every body survives a save, or is listed in NOT_SAVED (%d bodies)" % bodies, "; ".join(surprises))
	var stale: Array = []
	for field in NOT_SAVED:
		# The player stands still in this run: its entries cannot show.
		if not lost.has(field) and not str(field).begins_with("player."):
			stale.append(field)
	if not stale.is_empty():
		print("    note: listed in NOT_SAVED but came back the same in this run: %s" % ", ".join(stale))
	# And from here the two go on alike.
	run(w, 400)
	run(w2, 400)
	lines = []
	save_diff(w.save_state(), w2.save_state(), "save", lines)
	changed = lines.filter(func(line): return not str(line).contains(": type int became float"))
	check(changed.is_empty(), "400 ticks later the loaded world is where the saved one is", "; ".join(kinds_of(changed).slice(0, 8)))


## A save from before a map changed (docs/MAPS.md 8: zone "thornhold" was
## the moor round the town, and is now the walled High Square): the player
## and a townsman saved on tiles that are walls now stand on free tiles
## near the zone's spawn, and the townsman's home is moved with him.
func test_save_walled_in() -> void:
	var w = shipped_world()
	w.travel("thornhold", w.zones["thornhold"]["map"].spawn)
	var m = w.map
	var wall := Vector2i(-1, -1)
	for y in range(m.height):
		for x in range(m.width):
			if wall.x < 0 and m.is_blocked(Vector2i(x, y)):
				wall = Vector2i(x, y)
	var man = w.spawn_npc("citizen", w._free_near(m.spawn + Vector2i(3, 0)))
	var state: Dictionary = JSON.parse_string(JSON.stringify(w.save_state()))
	state["player"]["pos"] = [wall.x, wall.y]
	for d in state["zones"]["thornhold"]["entities"]:
		if int(d["id"]) == man.id:
			d["pos"] = [wall.x, wall.y]
			d["home"] = [wall.x, wall.y]
	var w2 = shipped_world()
	check(wall.x >= 0 and w2.load_state(state), "an old Thornhold save loads (a wall at %s)" % wall)
	var p = w2.player
	check(p.zone == "thornhold" and not w2.map.is_blocked(p.pos) and w2.occupancy.get(p.pos, -1) == p.id, "the player stands on a free tile (%s)" % p.pos)
	var man2 = w2.zones["thornhold"]["entities"].get(man.id)
	check(man2 != null and not w2.zones["thornhold"]["map"].is_blocked(man2.pos) and w2.zones["thornhold"]["occupancy"].get(man2.pos, -1) == man2.id
		and not w2.zones["thornhold"]["map"].is_blocked(man2.home), "and so does the townsman, at home there (%s)" % (man2.pos if man2 != null else "gone"))


## Saves that are not today's: a character alone (before the world was
## saved), one written with fewer digits, and one with parts missing.
func test_save_old_and_odd() -> void:
	var w = shipped_world()
	var p = w.player
	p.gold = 321
	p.level = 7
	p.inventory["red_potion"] = 4
	run(w, 100)
	var whole: Dictionary = JSON.parse_string(JSON.stringify(w.save_state()))
	# 1. Only the character, as the first saves were.
	var w1 = shipped_world()
	check(w1.load_state({"player": whole["player"].duplicate(true)}), "a save with only the character loads")
	check(w1.player.gold == 321 and w1.player.level == 7 and int(w1.player.inventory.get("red_potion", 0)) == 4, "and the character is restored")
	var creatures := 0
	for id in w1.entities:
		if w1.entities[id].kind == "npc":
			creatures += 1
	check(creatures > 0, "and the world around it is still there (%d in its zone)" % creatures)
	run(w1, 200)
	check(w1.player.alive or w1.player.ghost or w1.player.respawn_at > w1.tick, "and it runs on")
	# 2. Each top-level part missing in turn: it still loads and runs (half
	# of the parts here, the other half in test_save_old_and_odd_rest).
	_parts_missing(whole, 0)
	# 3. A character with fields missing (an older version of the game).
	var thin: Dictionary = whole.duplicate(true)
	for key in ["skills", "quests", "hotbar", "equipment", "points", "reputation", "learned", "bestiary"]:
		thin["player"].erase(key)
	var wt = shipped_world()
	check(wt.load_state(thin), "a character saved before some features existed loads")
	run(wt, 40)
	check(wt.player.hotbar.size() == Data.HOTBAR_SLOTS, "and has its quick slots")


## Each top-level part of `whole` missing in turn (every second one, from
## `from`): the save still loads and runs.
func _parts_missing(whole: Dictionary, from: int) -> void:
	var broke: Array = []
	var n := 0
	for key in whole.keys():
		if key == "player":
			continue
		n += 1
		if n % 2 != from:
			continue
		var partial: Dictionary = whole.duplicate(true)
		partial.erase(key)
		var wp = shipped_world()
		if not wp.load_state(partial):
			broke.append("%s: refused" % key)
			continue
		run(wp, 40)
		if wp.player == null or wp.tick <= 0:
			broke.append("%s: no world after" % key)
	check(broke.is_empty(), "a save with any one part missing still loads and runs", ", ".join(broke))


## The other half of test_save_old_and_odd's missing parts.
func test_save_old_and_odd_rest() -> void:
	var w = shipped_world()
	var p = w.player
	p.gold = 321
	p.level = 7
	p.inventory["red_potion"] = 4
	run(w, 100)
	_parts_missing(JSON.parse_string(JSON.stringify(w.save_state())), 1)


## docs/SPEED.md S2 (written before the change): saved mid-cooldown, a
## body is ready at the same tick after a load, for every timer: moving,
## attacking, casting, using an item, an effect, and a respawn.
func test_save_timers() -> void:
	var w = shipped_world()
	var p = w.player
	var still = w.spawn_npc("wolf", w._free_near(p.pos + Vector2i(4, 0)))
	var dead = w.spawn_npc("wolf", w._free_near(p.pos + Vector2i(-4, 0)))
	run(w, 3)
	# Held still for the whole test, so it never resets its own timers.
	w.apply_effect(still, "paralysed", 400)
	w.apply_effect(still, "slowed", 30)
	set_timer(w, still, "move", 5)
	set_timer(w, still, "attack", 7)
	set_timer(w, still, "cast", 9)
	set_timer(w, still, "item", 11)
	w._kill(dead, p)
	set_timer(w, dead, "respawn", 25)
	var text: String = JSON.stringify(w.save_state())
	var w2 = shipped_world()
	check(w2.load_state(JSON.parse_string(text)), "the world loads")
	var zone: String = p.zone
	var still2 = w2.zones[zone]["entities"].get(still.id)
	var dead2 = w2.zones[zone]["entities"].get(dead.id)
	check(still2 != null and dead2 != null, "both wolves are back by id")
	if still2 == null or dead2 == null:
		return
	var same := true
	var seen_ready := {}
	for t in range(40):
		var a: Dictionary = timers_of(w, still)
		var b: Dictionary = timers_of(w2, still2)
		var c: Dictionary = timers_of(w, dead)
		var d: Dictionary = timers_of(w2, dead2)
		if a != b or c.get("respawn") != d.get("respawn") or c["alive"] != d["alive"]:
			if same:
				print("    tick +%d: saved world %s %s, loaded %s %s" % [t, a, c, b, d])
			same = false
		for k in ["move", "attack", "cast", "item"]:
			if int(a[k]) == 0 and not seen_ready.has(k):
				seen_ready[k] = t
		w.step()
		w2.step()
	check(same, "every timer runs down the same in the saved and the loaded world, for 40 ticks")
	check(seen_ready.get("move", -1) == 5 and seen_ready.get("item", -1) == 11, "ready after 5 and 11 ticks (%s)" % str(seen_ready))
	check(dead.alive and dead2.alive, "the dead wolf came back in both")


## Effects as ticks left at `now`.
func _left(effects: Dictionary, now: int) -> Dictionary:
	var out := {}
	for k in effects:
		out[k] = maxi(0, int(effects[k]) - now)
	return out


## docs/SPEED.md S7c: a save of only the zones changed since the last one,
## put over the last full save as a folder of zone files would be, loads
## into a world that goes on exactly as the saved one.
func test_save_changed_zones() -> void:
	var w = session_world(300, 20.0)
	w.outline_on = true
	w.events_on = true
	run(w, 600)
	var full: Dictionary = JSON.parse_string(JSON.stringify(w.save_state(), "", true, true))
	run(w, 400)
	var part: Dictionary = JSON.parse_string(JSON.stringify(w.save_state(true), "", true, true))
	check(part["zones"].size() < full["zones"].size(), "only the zones that changed are written (%d of %d)" % [part["zones"].size(), full["zones"].size()])
	# As the folder is read: the newest head, each zone from its newest file.
	var merged: Dictionary = full.duplicate(true)
	for key in part:
		if key != "zones":
			merged[key] = part[key]
	for zn in part["zones"]:
		merged["zones"][zn] = part["zones"][zn]
	var w2 = session_world(300, 20.0)
	w2.outline_on = true
	w2.events_on = true
	check(w2.load_state(merged), "the folder's pieces load")
	run(w, 200)
	run(w2, 200)
	var lines: Array = []
	save_diff(w.save_state(), w2.save_state(), "save", lines)
	var changed: Array = lines.filter(func(line): return not str(line).contains(": type int became float"))
	check(changed.is_empty(), "200 ticks later it is where the saved world is", "; ".join(kinds_of(changed).slice(0, 8)))


## S7c points 2 and 3: far zones left alone sleep as their records, their
## maps' tiles let go. A world doing so ends exactly where one keeping every
## zone whole ends, and its save, sleeping zones written from their records,
## loads and goes on the same.
func test_dormant_same() -> void:
	var a = session_world(300, 20.0)
	var b = session_world(300, 20.0)
	b.dormant_zones = false
	a.sleep_after = 400
	for w in [a, b]:
		w.events_on = true
	run(a, 1500)
	run(b, 1500)
	var sleeping := 0
	for zn in a.zones:
		if a.zones[zn].has("dormant"):
			sleeping += 1
	check(sleeping > 0, "far zones sleep (%d of %d)" % [sleeping, a.zones.size()])
	# Saved while asleep, loaded into a fresh world.
	var held: Dictionary = JSON.parse_string(JSON.stringify(a.save_state(), "", true, true))
	var c = session_world(300, 20.0)
	c.events_on = true
	c.sleep_after = 400
	check(c.load_state(held), "a save with sleeping zones loads")
	run(a, 300)
	run(b, 300)
	run(c, 300)
	for w in [a, c]:
		for zn in w.zones:
			w.bodies_of(zn)
	for pair in [[a, "sleeping zones"], [c, "loaded from a save with sleeping zones"]]:
		var lines: Array = []
		save_diff(b.save_state(), pair[0].save_state(), "save", lines)
		var changed: Array = lines.filter(func(line): return not str(line).contains(": type int became float"))
		check(changed.is_empty(), "the world with %s is the whole one" % pair[1], "; ".join(kinds_of(changed).slice(0, 8)))


## The offline autosave in pieces (a few zones a frame): with no tick between
## the pieces it makes the very state `save_state(true)` makes, so the files are
## the same bytes; a body that changes zone meanwhile spoils it ({}), so the
## caller begins again; and what it copies is marked clean like the rest.
func test_save_in_pieces() -> void:
	var w = shipped_world()
	for i in range(30):
		w.step()
	var link = LocalLink.new(w)
	w.mark_all_changed()
	var whole: Dictionary = w.save_state(true)
	w.mark_all_changed()
	var job: Dictionary = link.save_begin()
	check(job["names"].size() == whole["zones"].size(), "the pieces cover the zones the whole save does (%d)" % job["names"].size())
	var slices := 0
	while not link.save_step(job, 2):
		slices += 1
	var state: Dictionary = link.save_end(job)
	check(slices >= 2, "it takes several slices (%d)" % slices)
	check(JSON.stringify(state) == JSON.stringify(whole), "pieces and whole make the same bytes")
	check(w.save_zone_names(true).is_empty(), "every copied zone is clean")
	# A body crossing zones between the pieces: no state.
	w.mark_all_changed()
	job = link.save_begin()
	link.save_step(job, 2)
	var moved = null
	for id in w.entities:
		if w.entities[id].kind != "player":
			moved = w.entities[id]
			break
	check(moved != null, "there is a body to move")
	if moved != null:
		var other: String = ""
		for name in w.zones:
			if name != w.map.name:
				other = name
				break
		w.move_to_zone(moved, other, w.zones[other]["map"].spawn)
		while not link.save_step(job, 2):
			pass
		check(link.save_end(job).is_empty(), "a body that changed zone spoils a save in pieces")
