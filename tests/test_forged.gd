extends "res://tests/base.gd"
## Forged intents (docs/SERVER.md section 13, SV8): what a client that is not
## the game could send, and what the server does with it. The checks live in
## the rules (`sim/world.gd` and its helpers, the same for a player, an
## adventurer and a creature); these tests send what a cheat would and watch
## that nothing changes: too far, no line of sight, on cooldown, not enough
## mana or gold, an item that is not in the bag, someone else's loot, a spell
## the class does not know, a place that is not the right one (no vendor, no
## banker, no smith). The intents go through `LocalLink` as the server's
## links do; the wire's own checks are in test_net.

const LocalLink = preload("res://sim/link/local_link.gd")
const Wire = preload("res://sim/link/wire.gd")

const TESTS: Array[String] = [
	"test_wire_shapes",
	"test_nothing_changes",
	"test_too_far_and_unseen",
	"test_cooldowns",
	"test_not_yours",
	"test_loot_of_another",
	"test_dead_do_nothing",
]


## What an intent could change of a body, as text.
func _digest(w, e) -> String:
	return var_to_str([e.hp, e.mana, e.sta, e.gold, e.bank_gold, e.inventory, e.bank, e.equipment, e.pos, e.hotbar,
		e.attack_at, e.cast_at, e.move_at, e.alive, e.xp, e.level, e.sailing, e.mounted, e.hidden])


## Two players in an open field, far apart: a forger A (warrior) and B.
func _field():
	var w = open_world()
	var a = w.player
	var b = w.add_player("overworld", Vector2i(16, 16), "mage", "human", "Bea")
	return [w, a, b, LocalLink.new(w, a.id)]


func _send(w, link, name: String, args: Array) -> void:
	link._intent(name, args)
	link.flush()


func test_wire_shapes() -> void:
	for bad in [["move", [Vector2i(1, 1)]], ["move", [Vector2i(0, 0)]], ["move", [Vector2i(-1, 1)]]]:
		check(not Wire.valid_intent(bad[0], bad[1]), "%s is refused on the wire: one step along one axis" % str(bad))
	for good in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		check(Wire.valid_intent("move", [good]), "%s passes" % str(good))


func test_nothing_changes() -> void:
	var f = _field()
	var w = f[0]
	var a = f[1]
	var b = f[2]
	var link = f[3]
	var forged := [
		["attack", []], ["gather", []], ["pickup", []], ["talk", []], ["hide", []], ["ride", []],
		["use_item", ["no_such_item"]], ["use_item", ["iron_sword"]], ["equip", ["iron_sword"]], ["equip", ["no_such_item"]],
		["unequip", ["no_such_slot"]], ["unequip", ["head"]], ["throw_item", ["no_such_item", Vector2i(16, 16)]],
		["throw_item", ["iron_sword", Vector2i(16, 16)]],
		["cast", ["no_such_spell", Vector2i(16, 16)]], ["cast", ["fireball", Vector2i(5, 5)]], ["cast", ["mend", Vector2i(16, 16)]],
		["buy", ["no_such_item"]], ["buy", ["iron_sword"]], ["sell", ["iron_sword"]], ["sell", ["no_such_item"]],
		["craft", ["iron_sword"]], ["craft", ["no_such_item"]],
		["deposit", ["iron_sword"]], ["withdraw", ["iron_sword"]], ["deposit", ["no_such_item"]], ["withdraw", ["no_such_item"]],
		["deposit_gold", [1000000]], ["withdraw_gold", [1000000]], ["deposit_gold", [0]], ["withdraw_gold", [0]],
		["set_hot", [15, "item", "iron_sword"]], ["set_hot", [0, "spell", "no_such_spell"]], ["set_hot", [0, "bogus", "x"]],
		["set_hot", [0, "item", "no_such_item"]], ["clear_hot", [15]],
		["answer", ["no such option"]], ["accept_invite", []], ["leave_team", []], ["touch_priest", [Vector2i(16, 16)]],
		["touch_priest", [Vector2i(5, 5)]], ["shoot", [Vector2i(16, 16)]], ["shoot", [Vector2i(5, 5)]],
	]
	for it in forged:
		var before_a: String = _digest(w, a)
		var before_b: String = _digest(w, b)
		_send(w, link, it[0], it[1])
		var ha: String = _digest(w, a)
		# Setting a quick slot to a real item is allowed; a toggle of safe mode too.
		# A swing at the air or a try at hiding costs the sender their own
		# stamina, by the rules; what matters is that nobody else is touched.
		if it[0] in ["attack", "hide"]:
			ha = before_a
		check(ha == before_a, "forged %s %s changes nothing of the sender" % [it[0], str(it[1])], ha)
		check(_digest(w, b) == before_b, "and nothing of another player")
	# The same with the world turning.
	run(w, 5)
	check(a.alive and b.alive, "and the world runs on")


func test_too_far_and_unseen() -> void:
	var f = _field()
	var w = f[0]
	var a = f[1]
	var b = f[2]
	# A hunter with a bow shoots at someone far away.
	var h = w.add_player("overworld", Vector2i(2, 12), "hunter", "human", "Hu")
	var link = LocalLink.new(w, h.id)
	h.safe_mode = false
	b.safe_mode = false
	var ammo_before: Dictionary = h.inventory.duplicate()
	var hp: int = b.hp
	_send(w, link, "shoot", [b.pos])
	check(b.hp == hp and h.inventory == ammo_before, "a shot at a target out of range changes nothing (ranged %s)" % str(Combat.is_ranged(h)))
	# A bolt at a target past the spell's reach.
	var m = b
	var mlink = LocalLink.new(w, m.id)
	var bolt := ""
	for id in Data.SPELLS:
		if str(Data.SPELLS[id].get("kind", "")) == "bolt" and w.knows(m, id):
			bolt = id
			break
	check(bolt != "", "the mage knows a bolt (%s)" % bolt)
	if bolt != "":
		var mana: int = m.mana
		var ahp: int = a.hp
		_send(w, mlink, "cast", [bolt, a.pos])
		check(m.mana == mana and a.hp == ahp, "a bolt at someone across the field is not cast")
	# No line of sight: a wall between.
	var near_h = h
	for y in range(0, 20):
		w.map.set_tile(Vector2i(6, y), Tiles.WALL)
	place(w, h, Vector2i(4, 12))
	place(w, a, Vector2i(8, 12))
	var hp_a: int = a.hp
	_send(w, link, "shoot", [a.pos])
	check(a.hp == hp_a, "a shot through a wall hits nothing")
	_send(w, link, "throw_item", ["iron_sword", a.pos])
	check(a.hp == hp_a, "nor a throw")


func test_cooldowns() -> void:
	var f = _field()
	var w = f[0]
	var a = f[1]
	var link = f[3]
	var start: Vector2i = a.pos
	for i in range(6):
		link._intent("move", [Vector2i(1, 0)])
	link.flush()
	check(a.pos.distance_to(Vector2(start)) <= 1.0, "six moves in one tick make one step (%s to %s)" % [str(start), str(a.pos)])
	var wolf = w.spawn_npc("wolf", a.pos + Vector2i(0, 1))
	a.heading = Vector2i(0, 1)
	wolf.max_hp = 100000
	wolf.hp = 100000
	var sta: int = a.sta
	for i in range(6):
		link._intent("attack", [])
	link.flush()
	check(sta - a.sta <= w.ATTACK_STAMINA, "six blows in one tick cost one blow's stamina (%d to %d)" % [sta, a.sta])
	var mage = w.add_player("overworld", Vector2i(10, 10), "mage", "human", "Mia")
	var mlink = LocalLink.new(w, mage.id)
	var bolt := ""
	for id in Data.SPELLS:
		if str(Data.SPELLS[id].get("kind", "")) == "bolt" and w.knows(mage, id):
			bolt = id
			break
	var target = w.spawn_npc("wolf", Vector2i(12, 10))
	target.max_hp = 100000
	target.hp = 100000
	mage.mana = mage.max_mana
	var mana: int = mage.mana
	for i in range(5):
		mlink._intent("cast", [bolt, target.pos])
	mlink.flush()
	var cost: int = Combat.spell_cost(mage, Data.SPELLS[bolt])
	check(mana - mage.mana <= cost, "five casts in one tick pay once (%d of %d)" % [mana - mage.mana, cost])


func test_not_yours() -> void:
	var f = _field()
	var w = f[0]
	var a = f[1]
	var b = f[2]
	var link = f[3]
	# B owns an item and gold; A names them.
	b.inventory["iron_sword"] = 1
	b.gold = 500
	b.bank["iron_sword"] = 1
	b.bank_gold = 700
	place(w, b, a.pos + Vector2i(1, 0))
	var before_b: String = _digest(w, b)
	var before_a: String = _digest(w, a)
	for it in [["equip", ["iron_sword"]], ["use_item", ["iron_sword"]], ["sell", ["iron_sword"]], ["deposit", ["iron_sword"]], ["withdraw", ["iron_sword"]],
			["throw_item", ["iron_sword", b.pos]], ["withdraw_gold", [700]], ["deposit_gold", [500]]]:
		_send(w, link, it[0], it[1])
	check(_digest(w, b) == before_b, "another player's bag, vault and gold are not touched")
	check(_digest(w, a) == before_a, "and the sender gains nothing")


func test_loot_of_another() -> void:
	var f = _field()
	var w = f[0]
	var a = f[1]
	var b = f[2]
	var link = f[3]
	w.ground[a.pos] = {"gold": 50, "items": {"iron_sword": 1}, "owner": b.id, "owned_until": w.tick + 200}
	var gold: int = a.gold
	_send(w, link, "pickup", [])
	check(a.gold == gold and not a.inventory.has("iron_sword") and w.ground.has(a.pos), "a pile that is another's kill is left alone while it is theirs")


func test_dead_do_nothing() -> void:
	var f = _field()
	var w = f[0]
	var a = f[1]
	var link = f[3]
	a.alive = false
	a.hp = 0
	var before: String = _digest(w, a)
	for it in [["move", [Vector2i(1, 0)]], ["attack", []], ["use_item", ["no_such_item"]], ["gather", []], ["hide", []]]:
		_send(w, link, it[0], it[1])
	check(_digest(w, a) == before, "a dead body's intents change nothing")
