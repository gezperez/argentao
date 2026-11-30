extends RefCounted
## An adventurer's mind (docs/PEOPLE.md 4): a utility layer that picks what to
## do every DECISION_TICKS, and small steps that do it every tick. Static and
## node-free; `w` is the world, `e` the adventurer, always in the zone in use.

const Data = preload("res://sim/data.gd")
const Combat = preload("res://sim/combat.gd")

## Health shares: drink a red potion below DRINK_AT; the cautious flee below
## FLEE_AT (the bold go lower, see _flee_at); rest until REST_UNTIL.
const DRINK_AT := 0.4
const MANA_DRINK_AT := 0.3
const FLEE_AT := 0.3
const REST_BELOW := 0.6
const REST_UNTIL := 0.85
## How far it looks for prey, and how far it strays from its camp.
const HUNT_RADIUS := 12
const ROAM_RADIUS := 22
## Casters and archers keep at least this far from their target.
const KEEP_AWAY := 3
## Ticks between two things one adventurer says.
const SPEAK_EVERY := 20 * 20


static func think(w, e) -> void:
	if not e.alive:
		return
	_drink(w, e)
	if (w.tick + e.id) % Data.DECISION_TICKS == 0 or e.activity == "":
		_decide(w, e)
	match e.activity:
		"fight":
			_fight(w, e)
		"flee":
			_flee(w, e)
		"loot":
			_loot(w, e)
		"town":
			_town(w, e)
		"return":
			_return(w, e)
		"rest":
			pass
		_:
			_roam(w, e)


## Potions with the same item cooldown as yours.
static func _drink(w, e) -> void:
	if e.item_cd > 0:
		return
	if e.hp < e.max_hp * DRINK_AT and int(e.inventory.get("red_potion", 0)) > 0:
		w.use_item(e, "red_potion")
		if int(e.inventory.get("red_potion", 0)) == 0:
			w.speak(e, "out_of_potions")
	elif e.max_mana > 0 and e.mana < e.max_mana * MANA_DRINK_AT and int(e.inventory.get("blue_potion", 0)) > 0:
		w.use_item(e, "blue_potion")


static func _flee_at(e) -> float:
	return FLEE_AT * (1.2 - e.bold)


## The utility layer, kept to plain rules: survival first, then the fight it
## is in, then helping a friend, then resting, looting, and hunting.
static func _decide(w, e) -> void:
	var foes: Array = _foes_on(w, e)
	var hp_share: float = float(e.hp) / float(maxi(1, e.max_hp))
	var potions: int = int(e.inventory.get("red_potion", 0))
	if not foes.is_empty() and hp_share < _flee_at(e) and potions == 0:
		if e.activity != "flee":
			w.speak(e, "flee")
		e.activity = "flee"
		return
	var current = w.entities.get(e.target_id) if e.target_id >= 0 else null
	if current != null and current.alive and w._can_harm(e, current) and w.distance(e.pos, current.pos) <= HUNT_RADIUS + 4:
		e.activity = "fight"
		return
	if not foes.is_empty():
		_engage(w, e, foes[0])
		return
	# On its way to town or back, it keeps going (P3).
	if e.activity == "town" and e.errand != "":
		return
	if e.activity == "return" and w.distance(e.pos, e.home) > ROAM_RADIUS / 2:
		return
	# Help a friend of its side who is being attacked nearby (loyalty decides).
	var ally_foe = _friend_in_trouble(w, e)
	if ally_foe != null and w.rng.randf() < 0.4 + e.loyal * 0.6:
		w.speak(e, "assist")
		_engage(w, e, ally_foe)
		return
	if hp_share < REST_BELOW and e.activity != "fight":
		e.activity = "rest"
		return
	if e.activity == "rest" and hp_share < REST_UNTIL:
		return
	if _needs_town(w, e):
		w.speak(e, "to_town")
		e.target_id = -1
		e.activity = "town"
		w.book(e, "merchant")
		return
	if w.distance(e.pos, e.home) > ROAM_RADIUS:
		e.target_id = -1
		e.activity = "return"
		return
	var pile: Vector2i = _nearby_pile(w, e)
	if pile.x >= 0:
		e.activity = "loot"
		e.loot_at = pile
		return
	var prey = _find_prey(w, e)
	if prey != null:
		_engage(w, e, prey)
		return
	e.activity = "roam"
	e.target_id = -1
	# A word for a passing friend.
	var p = w.player
	if p != null and p.alive and w.entities.has(p.id) and w.distance(p.pos, e.pos) <= 3 and not w.enemies(p, e) and w.rng.randf() < 0.25:
		w.speak(e, "greet")


static func _engage(w, e, t) -> void:
	e.target_id = t.id
	e.activity = "fight"


## Creatures and enemies fighting this adventurer now.
static func _foes_on(w, e) -> Array:
	var found: Array = []
	for id in w.entities:
		var c = w.entities[id]
		if c.alive and c.kind == "npc" and c.target_id == e.id and w.distance(c.pos, e.pos) <= 8:
			found.append(c)
	found.sort_custom(func(a, b): return w.distance(a.pos, e.pos) < w.distance(b.pos, e.pos))
	return found


## A creature fighting someone of its side within 8 tiles, if any.
static func _friend_in_trouble(w, e):
	for id in w.entities:
		var c = w.entities[id]
		if not c.alive or c.kind != "npc" or c.target_id < 0:
			continue
		var victim = w.entities.get(c.target_id)
		if victim == null or victim == e or not w.is_character(victim) or w.enemies(victim, e):
			continue
		if w.distance(e.pos, c.pos) <= 8 and w._can_harm(e, c):
			return c
	return null


## The nearest creature of a fitting level within reach that nobody of its
## side has claimed, outside towns.
static func _find_prey(w, e):
	var best = null
	for id in w.entities:
		var c = w.entities[id]
		if not c.alive or c.kind != "npc" or not c.hostile or c.faction != "":
			continue
		if c.level > e.level + 2 or c.level < e.level - 8:
			continue
		if w.distance(c.pos, e.pos) > HUNT_RADIUS or w.distance(c.pos, e.home) > ROAM_RADIUS:
			continue
		if w.map.is_safe(c.pos) or not w._can_harm(e, c):
			continue
		if best == null or w.distance(c.pos, e.pos) < w.distance(best.pos, e.pos):
			best = c
	return best


## Loot lying near: any pile within 5 tiles; someone's death bag within 8,
## but only for the greedy.
static func _nearby_pile(w, e) -> Vector2i:
	for at in w.ground:
		var bag: bool = w.ground[at].get("bag", false)
		if bag and e.greedy <= 0.5:
			continue
		if w.loot_owned_by_other(e, at):
			continue
		if w.distance(at, e.pos) <= (8 if bag else 5):
			return at
	return Vector2i(-1, -1)


## Close in and strike, or keep at range and shoot or cast.
static func _fight(w, e) -> void:
	var t = w.entities.get(e.target_id) if e.target_id >= 0 else null
	if t == null or not t.alive:
		e.activity = ""
		return
	var d: Vector2i = t.pos - e.pos
	var far: int = w.distance(e.pos, t.pos)
	if Combat.is_ranged(e):
		# Step back from what reaches it; cornered, shoot point-blank.
		if far < 2 and e.move_cd == 0 and _step_away(w, e, t.pos):
			return
		if far <= 7 and w.has_los(e.pos, t.pos):
			w.try_shoot(e, t.pos)
		else:
			_step_toward(w, e, t.pos)
		return
	var spell: String = _attack_spell(e)
	if spell != "" and e.mana >= int(Data.SPELLS[spell]["mana"]):
		if far < KEEP_AWAY - 1 and e.move_cd == 0 and _step_away(w, e, t.pos):
			return
		if far <= int(Data.SPELLS[spell]["range"]) and w.has_los(e.pos, t.pos):
			w.try_cast(e, spell, t.pos)
		else:
			_step_toward(w, e, t.pos)
		return
	if absi(d.x) + absi(d.y) == 1:
		e.heading = d
		w.try_attack(e)
	else:
		_step_toward(w, e, t.pos)


static func _attack_spell(e) -> String:
	var best := ""
	for id in Data.CLASSES[e.class_id]["spells"]:
		var sp: Dictionary = Data.SPELLS[id]
		if sp.has("range") and e.level >= int(sp.get("level", 1)):
			if best == "" or int(sp["max"]) > int(Data.SPELLS[best]["max"]):
				best = id
	return best


static func _flee(w, e) -> void:
	var foes: Array = _foes_on(w, e)
	if foes.is_empty():
		e.activity = "rest"
		return
	_step_away(w, e, foes[0].pos)


static func _loot(w, e) -> void:
	if not w.ground.has(e.loot_at):
		e.activity = ""
		return
	if e.pos == e.loot_at:
		var was_bag: bool = w.ground[e.loot_at].get("bag", false)
		if w.try_pickup(e) and was_bag:
			w.speak(e, "loot_bag")
		e.activity = ""
		return
	_step_toward(w, e, e.loot_at, true)


static func _roam(w, e) -> void:
	if e.move_cd > 0 or w.rng.randf() > 0.05:
		return
	var dir = w.DIRS[w.rng.randi_range(0, 3)]
	if w.distance(e.pos + dir, e.home) <= ROAM_RADIUS:
		w.try_move(e, dir)


static func _step_toward(w, e, goal: Vector2i, onto: bool = false) -> void:
	if e.move_cd > 0:
		return
	var dir: Vector2i = w.path_step(e, goal, HUNT_RADIUS + 6)
	if dir == Vector2i.ZERO:
		var d: Vector2i = goal - e.pos
		dir = Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
	if dir != Vector2i.ZERO:
		w.try_move(e, dir)


## Steps to the neighbouring tile furthest from `from`; false when none is
## further (cornered) or it cannot move yet.
static func _step_away(w, e, from: Vector2i) -> bool:
	if e.move_cd > 0:
		return false
	var best := Vector2i.ZERO
	var best_far: int = w.distance(e.pos, from)
	for d in w.DIRS:
		var to: Vector2i = e.pos + d
		if w.is_walkable(to) and not w.map.exits.has(to) and w.distance(to, from) > best_far:
			best = d
			best_far = w.distance(to, from)
	if best != Vector2i.ZERO:
		return w.try_move(e, best)
	return false


# --- town (P3) ---------------------------------------------------------------

## Short of potions or carrying a full bag, with a town here that serves it.
static func _needs_town(w, e) -> bool:
	if w.map.town == "" or w.enemy_town(e) or not w.town_spots().has("merchant"):
		return false
	var low: bool = int(e.inventory.get("red_potion", 0)) < maxi(2, int(e.kit.get("red", 6)) / 3)
	var full: bool = e.inventory.size() >= Data.MAX_STACKS - 3
	var price: int = Combat.buy_price(e, "red_potion")
	return (low and e.gold >= price * 3) or full


## The trip: queue at the merchant, trade, bank the surplus, then head back.
static func _town(w, e) -> void:
	if e.errand == "":
		e.activity = "return"
		return
	if e.wait_until > 0:
		if w.tick < e.wait_until:
			return
		e.wait_until = 0
		w.unbook(e)
		e.errands_done += 1
		if e.errand == "merchant" and e.gold > (9000 if e.rich else 800) and w.town_spots().has("banker"):
			w.book(e, "banker")
			return
		e.errand = ""
		e.activity = "return"
		return
	if w.walk_queue(e):
		var spot: Dictionary = w.town_spots()[e.errand]
		var folk = w.entities.get(spot["folk"])
		if folk != null:
			e.heading = folk.pos - e.pos
		if e.errand == "merchant":
			w.adventurer_shop(e)
			w.speak(e, "shop")
		elif e.errand == "banker":
			w.adventurer_bank(e)
		e.wait_until = w.tick + 2 * 20


## Back to its hunting ground.
static func _return(w, e) -> void:
	if w.distance(e.pos, e.home) <= ROAM_RADIUS / 2:
		e.activity = ""
		return
	w.walk_to(e, e.home)


# --- townsfolk (P3) ----------------------------------------------------------

## A townsperson's routine: pick an errand, walk there, stay a while, next.
static func townsfolk(w, e) -> void:
	if e.errand == "":
		_next_errand(w, e)
		return
	if e.wait_until > 0:
		if w.tick >= e.wait_until:
			w.unbook(e)
			e.wait_until = 0
			e.errand = ""
			e.errands_done += 1
		return
	var arrived := false
	if e.booked >= 0:
		arrived = w.walk_queue(e)
	else:
		w.walk_to(e, e.goal)
		# A bench or the fountain taken by someone else: next to it will do.
		arrived = e.pos == e.goal or (w.distance(e.pos, e.goal) <= 1 and w.occupancy.has(e.goal))
	if arrived:
		var stay: Array = Data.ERRANDS[e.errand]["stay"]
		e.wait_until = w.tick + w.rng.randi_range(int(stay[0]), int(stay[1])) * 20
		e.activity = "wait"
		if w.rng.randf() < 0.15:
			w.speak(e, "town")
	elif e.blocked_ticks > 10 * 20:
		# Given up on it: something else instead.
		w.unbook(e)
		e.errand = ""
		e.blocked_ticks = 0


static func _next_errand(w, e) -> void:
	var spots: Dictionary = w.town_spots()
	if spots.is_empty():
		return
	var weights := {}
	for kind in Data.ERRANDS:
		var spot = spots.get(kind)
		if spot == null or (typeof(spot) == TYPE_ARRAY and spot.is_empty()):
			continue
		weights[kind] = int(Data.ERRANDS[kind]["weight"])
	if weights.is_empty():
		return
	var total := 0
	for k in weights:
		total += int(weights[k])
	var roll: int = w.rng.randi_range(1, total)
	var kind := ""
	for k in weights:
		roll -= int(weights[k])
		if roll <= 0:
			kind = k
			break
	e.activity = "walk"
	e.blocked_ticks = 0
	var spot = spots[kind]
	if typeof(spot) == TYPE_DICTIONARY:
		w.book(e, kind)
		e.goal = spot["tile"]
	elif typeof(spot) == TYPE_ARRAY:
		e.errand = kind
		e.goal = spot[w.rng.randi_range(0, spot.size() - 1)]
	else:
		e.errand = kind
		# Around the fountain, not on top of each other.
		e.goal = spot + w.DIRS[w.rng.randi_range(0, 3)] * w.rng.randi_range(1, 2)
		if w.map.is_blocked(e.goal) or not w.map.is_safe(e.goal):
			e.goal = spot
