extends "res://tests/base.gd"
const Armies = preload("res://sim/armies.gd")
## GameLink (docs/SERVER.md section 8): intents queued and applied at a
## tick's start, the same world as direct calls, a snapshot of plain data.

const LocalLink = preload("res://sim/link/local_link.gd")
const ZoneInfo = preload("res://sim/link/zone_info.gd")
const Recorder = preload("res://sim/recorder.gd")

const TESTS: Array[String] = [
	"test_link_queues_intents",
	"test_link_same_world",
	"test_link_snapshot_is_plain",
	"test_link_opening",
	"test_link_zone_info",
	"test_intent_inbox",
]


func test_link_queues_intents() -> void:
	var w = open_world()
	var link = LocalLink.new(w)
	var from: Vector2i = w.player.pos
	link.move(Vector2i(1, 0))
	check(w.player.pos == from and link.queue.size() == 1, "an intent waits in the queue, the world is untouched")
	link.step()
	check(w.player.pos == from + Vector2i(1, 0) and link.queue.is_empty(), "the next tick applies it once")
	link.step()
	check(w.player.pos == from + Vector2i(1, 0), "and not again")
	link.move(Vector2i(0, 1))
	link.move(Vector2i(0, 1))
	check(link.flush() == 2, "flush applies every queued intent, in order")


## Held keys were applied just before `step_begin`; the queue applies at the
## same point, so a link-driven world equals one driven by direct calls.
func test_link_same_world() -> void:
	var a = shipped_world()
	var b = shipped_world()
	var link = LocalLink.new(b)
	var dirs := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
	for i in range(300):
		var d: Vector2i = dirs[(i / 7) % 4]
		a.try_move(a.player, d)
		a.try_attack(a.player)
		a.step()
		link.move(d)
		link.attack()
		link.step()
	check(a.tick == b.tick and a.player.pos == b.player.pos and a.player.hp == b.player.hp and a.player.zone == b.player.zone,
		"300 ticks through the link give the same player as direct calls")
	check(a.entities.size() == b.entities.size() and a.rng.randi() == b.rng.randi(), "the same creatures and the same dice")
	# The sliced clock (the view's loop) lands on the same tick count.
	var c = shipped_world()
	var l2 = LocalLink.new(c)
	for i in range(40):
		l2.advance(1.0 / 20.0)
	check(c.tick == 40 or c.tick == 39, "advance(delta) runs the fixed 20 a second tick (%d)" % c.tick)


func _plain(v, path: String, bad: Array) -> void:
	match typeof(v):
		TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID:
			bad.append(path)
		TYPE_ARRAY:
			for i in v.size():
				_plain(v[i], path + "[%d]" % i, bad)
		TYPE_DICTIONARY:
			for k in v:
				_plain(k, path + ".key", bad)
				_plain(v[k], path + "." + str(k), bad)


func test_link_snapshot_is_plain() -> void:
	var w = shipped_world()
	var link = LocalLink.new(w)
	var wolf = w.spawn_npc("wolf", w.player.pos + Vector2i(3, 0))
	wolf.hidden = true
	var s = link.snapshot()
	check(s.tick == w.tick and s.zone.name == w.map.name and s.me.id == w.player.id, "the snapshot names the tick, the zone and the player")
	check(s.me.hp == w.player.hp and s.me.inventory == w.player.inventory and s.me.private, "the player's own part carries the bag and stats")
	check(not s.bodies.has(wolf.id), "a hidden creature is not sent")
	check(s.bodies[w.player.id] == s.me, "the player in the bodies is `me` itself")
	check(link.snapshot() == s, "the snapshot is kept until the world runs")
	link.step()
	check(link.snapshot() != s, "and built again after a tick")
	check(s.bodies.has(w.player.id) and s.bodies[w.player.id] != null, "the player is among the bodies")
	var bad: Array = []
	for id in s.bodies:
		for prop in s.bodies[id].get_property_list():
			if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
				_plain(s.bodies[id].get(prop["name"]), "body." + prop["name"], bad)
	for prop in s.me.get_property_list():
		if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			_plain(s.me.get(prop["name"]), "me." + prop["name"], bad)
	_plain(s.ground, "ground", bad)
	_plain(s.events, "events", bad)
	check(bad.is_empty(), "no object inside a snapshot", str(bad))
	var other_bag := false
	for id in s.bodies:
		if id != s.me.id and not s.bodies[id].inventory.is_empty():
			other_bag = true
	check(not other_bag, "nobody else's bag is sent")
	_combat_on_bodies()


## The opening, through the link only: stand by Old Corrin, talk, take the
## quest, walk out of the camp.
func test_link_opening() -> void:
	var w = shipped_world()
	var link = LocalLink.new(w)
	check(face_npc(w, "castaway_elder"), "setup: the elder is in the first zone")
	link.talk()
	link.step()
	var s = link.snapshot()
	check(s.me.quests.has("shore"), "talking through the link gives the first quest")
	var open: Dictionary = s.question
	if not open.is_empty():
		link.answer("later")
		link.step()
		check(link.snapshot().question.is_empty(), "'later' closes a question")
	var from: Vector2i = s.me.pos
	for i in range(40):
		link.move(Vector2i(0, 1))
		link.step()
	var after = link.snapshot().me
	check(after.pos != from or after.cooldown["move"] >= 0, "the player can be walked through the link")
	check(link.snapshot().body_at(after.pos) != null, "the player's own tile holds a body in the snapshot")


## The view calls `Combat` helpers on a Body: the same answer as on the
## Entity it came from, for every class (one source of maths).
func _combat_on_bodies() -> void:
	for class_id in Data.CLASSES:
		var w = new_char(class_id)
		var e = w.player
		for item_id in Data.ITEMS:
			if Data.ITEMS[item_id].has("slot") and w.add_item(e, item_id):
				w.equip(e, item_id)
		var b = LocalLink.new(w).snapshot().me
		var ok: bool = Combat.attack_power(e) == Combat.attack_power(b) and Combat.attack_min(e) == Combat.attack_min(b) \
			and Combat.attack_max(e) == Combat.attack_max(b) and Combat.evasion_power(e) == Combat.evasion_power(b) \
			and Combat.body_defense(e) == Combat.body_defense(b) and Combat.head_defense(e) == Combat.head_defense(b) \
			and Combat.is_ranged(e) == Combat.is_ranged(b) and Combat.is_unarmed(e) == Combat.is_unarmed(b) \
			and Combat.stab_chance(e) == Combat.stab_chance(b) and Combat.resist_share(e) == Combat.resist_share(b) \
			and Combat.paralyse_chance(e) == Combat.paralyse_chance(b) and Combat.meditation_gain(e) == Combat.meditation_gain(b) \
			and Armies.army_title(e) == Armies.army_title(b) and World.is_character(e) == World.is_character(b)
		for id in Data.SPELLS:
			ok = ok and Combat.meets_gate(e, id) == Combat.meets_gate(b, id) and Combat.spell_cost(e, Data.SPELLS[id]) == Combat.spell_cost(b, Data.SPELLS[id])
		for key in e.skills:
			ok = ok and Combat.skill_cap(e, key) == Combat.skill_cap(b, key)
		for key in e.attrs:
			ok = ok and Combat.attr(e, key) == Combat.attr(b, key)
		ok = ok and Combat.bonus(e, "magic_resist") == Combat.bonus(b, "magic_resist")
		check(ok, "Combat helpers give the same on a body as on the entity (%s)" % class_id)
		for item_id in Data.ITEMS:
			if Combat.buy_price(e, item_id) != Combat.buy_price(b, item_id) or Combat.sell_price(e, item_id) != Combat.sell_price(b, item_id):
				check(false, "prices agree on a body", item_id)
				break


func test_link_zone_info() -> void:
	var w = shipped_world()
	var link = LocalLink.new(w)
	var zi = link.snapshot().zone
	check(zi == link.zone_info(w.map.name), "the same ZoneInfo whichever way it is asked")
	var probe := Vector2i(7, 7)
	check(zi.get_tile(probe) == w.map.get_tile(probe) and zi.is_safe(w.player.pos) == w.map.is_safe(w.player.pos), "tiles and safe rect read the same")
	check(zi.has_los(Vector2i(2, 2), Vector2i(12, 9)) == w.has_los(Vector2i(2, 2), Vector2i(12, 9)), "line of sight agrees")
	check(zi.levels == w.map.levels and zi.town == w.map.town and not link.has_zone("nowhere") and link.zone_info("nowhere") == null, "levels, town and unknown names")


## The intent inbox (docs/SCALE.md 18.13): intents of players in different zones are applied merged by seq, each in the zone of its
## player, and every one is a recorded line with its result.
func test_intent_inbox() -> void:
	var w = shipped_world()
	var names: Array = w.zones.keys()
	var za: String = w.map.name
	var zb := ""
	for n in names:
		if n != za:
			zb = n
			break
	var a = w.add_player(za, w._free_near(w.map.spawn), "warrior", "human", "Ina", "concord")
	var zmap = w.zones[zb]["map"]
	var b = w.add_player(zb, zmap.spawn, "warrior", "human", "Inb", "concord")
	Recorder.clear()
	Recorder.on = true
	w.queue_intent(b.id, "pickup", [])
	w.queue_intent(a.id, "move", [Vector2i(1, 0)])
	w.queue_intent(b.id, "talk", [])
	w.queue_intent(a.id, "pickup", [])
	var n: int = w.drain_intents()
	check(n == 4 and w.inbox.is_empty(), "four intents drained, the inbox is empty")
	var lines: PackedStringArray = Recorder.lines.duplicate()
	var gone_id: int = b.id
	w.queue_intent(gone_id, "pickup", [])
	w.remove_player(gone_id)
	w.drain_intents()
	var all: PackedStringArray = Recorder.lines.duplicate()
	Recorder.on = false
	Recorder.clear()
	var got: Array = []
	for l in lines:
		if l.begins_with("intent|"):
			got.append(l.split("|"))
	check(got.size() == 4, "one line per intent (%d)" % got.size())
	var seqs: Array = []
	for g in got:
		seqs.append(int(g[2]))
	check(seqs == [seqs[0], seqs[0] + 1, seqs[0] + 2, seqs[0] + 3], "in seq order, strictly increasing, across zones: %s" % str(seqs))
	check(got[0][3] == str(b.id) and got[0][4] == zb and got[0][5] == "pickup" and got[0][7] == "no", "first line: player b, its zone, pickup, refused: %s" % "|".join(got[0]))
	check(got[1][3] == str(a.id) and got[1][4] == za and got[1][5] == "move" and got[1][6] == "[[1,0]]", "a Vector2i is [x,y]: %s" % "|".join(got[1]))
	check(int(got[0][1]) == w.tick + 1, "the tick is the one the intents apply at the start of")
	check(all[all.size() - 1].ends_with("|gone"), "an intent of a player who left is a line saying gone: %s" % all[all.size() - 1])
