extends RefCounted
## An adventurer's mind (docs/PEOPLE.md 4): a utility layer that picks what to
## do every DECISION_TICKS, and small steps that do it every tick. Static and
## node-free; `w` is the world, `e` the adventurer, always in the zone in use.

const Data = preload("res://sim/data.gd")
const Combat = preload("res://sim/combat.gd")
const Sessions = preload("res://sim/sessions.gd")
const Events = preload("res://sim/events.gd")
const Senses = preload("res://sim/ai/senses.gd")
const Steer = preload("res://sim/ai/steer.gd")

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
	_spell_reflex(w, e)
	if e.session_end >= 0 and w.tick >= e.session_end and _logging_out(w, e):
		return
	var t0: int = Time.get_ticks_usec() if w.profile else 0
	if (w.tick + e.id) % w.decision_ticks() == 0 or e.activity == "":
		_decide(w, e)
		# The look lasts one decision: kept, it would tie adventurers to each
		# other (RefCounted cycles) and none would ever be freed.
		e.percept = {}
	if w.profile:
		w.prof["a:decide"] = int(w.prof.get("a:decide", 0)) + Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
	_act(w, e)
	if w.profile:
		w.prof["a:" + e.activity] = int(w.prof.get("a:" + e.activity, 0)) + Time.get_ticks_usec() - t0


static func _act(w, e) -> void:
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
		"event":
			_event(w, e)
		"follow":
			var leader = _leader(w, e)
			if leader == null:
				e.activity = ""
			else:
				_step_toward(w, e, leader.pos)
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


# --- spells as reflexes (docs/AI.md H1-H3) -----------------------------------

## Like drinking a potion, every tick and in the middle of a fight: at most
## one cast a tick, itself first, then a friend. Dice only when a friend in
## need was found (the loyalty roll).
static func _spell_reflex(w, e) -> void:
	if e.max_mana > 0:
		if e.cast_cd > 0:
			return
		if _mana_self(w, e):
			return
		_mana_friend(w, e)
	elif not Data.CLASSES[e.class_id]["spells"].is_empty():
		_technique_reflex(w, e)


## The strongest plain heal (no cures) it knows, may cast and can pay for.
static func _best_heal(w, e) -> String:
	var best := ""
	for id in Data.CLASSES[e.class_id]["spells"] + e.learned:
		var sp: Dictionary = Data.SPELLS[id]
		if sp.has("heal_min") and not sp.has("cures") and e.level >= int(sp.get("level", 1)) and e.mana >= int(sp.get("mana", 0)):
			if best == "" or int(sp["heal_max"]) > int(Data.SPELLS[best]["heal_max"]):
				best = id
	return best


## Whether it knows `id`, may cast it and can pay for it now.
static func _can(w, e, id: String) -> bool:
	var sp: Dictionary = Data.SPELLS[id]
	return w.knows(e, id) and e.level >= int(sp.get("level", 1)) and e.mana >= int(sp.get("mana", 0))


## The cure `t` needs from `e`, or "": Release when held with a foe on it;
## Purify when bleeding or burning under 60% health; Cure Poison (or
## Purify) when poisoned under 70%.
static func _cure_for(w, e, t) -> String:
	var share: float = float(t.hp) / float(maxi(1, t.max_hp))
	if (t.effects.has("paralysed") or t.effects.has("rooted")) and _can(w, e, "release") and not Senses.foes_on(w, t).is_empty():
		return "release"
	if (t.effects.has("bleeding") or t.effects.has("burning")) and share < 0.6 and _can(w, e, "purify"):
		return "purify"
	if t.effects.has("poisoned") and share < 0.7:
		if _can(w, e, "cure_poison"):
			return "cure_poison"
		if _can(w, e, "purify"):
			return "purify"
	return ""


static func _mana_self(w, e) -> bool:
	# Healthy and with nothing on it: nothing to do (the common case).
	if e.hp >= e.max_hp * REST_BELOW and e.effects.is_empty():
		return false
	if e.hp < e.max_hp * REST_BELOW:
		var heal: String = _best_heal(w, e)
		if heal != "" and w.try_cast(e, heal, e.pos):
			return true
	var cure: String = _cure_for(w, e, e)
	return cure != "" and w.try_cast(e, cure, e.pos)


## The nearest friend in reach and sight below half health (a heal) or in
## need of a cure; with the loyalty roll, the spell lands on it.
static func _mana_friend(w, e) -> void:
	# Nobody in need within reach (the common case): nothing to work out.
	var anyone := false
	for f in Senses.needy(w):
		if f != e and w.distance(f.pos, e.pos) <= 6:
			anyone = true
			break
	if not anyone:
		return
	var heal: String = _best_heal(w, e)
	if heal == "" and not (_can(w, e, "release") or _can(w, e, "purify") or _can(w, e, "cure_poison")):
		return
	var best = null
	var spell := ""
	# Only those hurt or ailing when the tick began can need it.
	for f in Senses.needy(w):
		if f == e or w.distance(f.pos, e.pos) > 6 or not w.entities.has(f.id) or not w.friend(e, f) \
				or (best != null and not Senses.nearer(w, f, best, e.pos)):
			continue
		var want := ""
		if heal != "" and f.hp < f.max_hp / 2:
			want = heal
		else:
			want = _cure_for(w, e, f)
		if want != "" and w.has_los(e.pos, f.pos):
			best = f
			spell = want
	if best != null and w.rng.randf() < 0.3 + 0.7 * e.loyal:
		w.try_cast(e, spell, best.pos)


## A warrior's techniques (H3), no dice: Break Free when held with a foe on
## it, or poisoned, bleeding or burning under half health with health to
## spare for the price; Frenzy in a fight with health over 70% and stamina
## over 60%, against a target with more than half its health.
static func _technique_reflex(w, e) -> void:
	if e.effects.is_empty() and e.activity != "fight":
		return
	if not e.effects.is_empty() and _ready(w, e, "break_free"):
		var held: bool = e.effects.has("paralysed") or e.effects.has("rooted")
		var hurt: bool = e.effects.has("poisoned") or e.effects.has("bleeding") or e.effects.has("burning")
		var price: int = maxi(1, e.max_hp * int(Data.SPELLS["break_free"]["hp_pct"]) / 100)
		if (held and not Senses.foes_on(w, e).is_empty()) or (hurt and e.hp < e.max_hp / 2 and e.hp > price * 2):
			if w.try_cast(e, "break_free", e.pos):
				return
	if e.activity == "fight" and _ready(w, e, "frenzy") and not e.effects.has("frenzy") \
			and e.hp * 10 > e.max_hp * 7 and e.sta * 10 > e.max_sta * 6:
		var t = w.entities.get(e.target_id) if e.target_id >= 0 else null
		if t != null and t.alive and t.hp * 2 > t.max_hp:
			w.try_cast(e, "frenzy", e.pos)


static func _ready(w, e, id: String) -> bool:
	return w.knows(e, id) and e.level >= int(Data.SPELLS[id].get("level", 1)) and w.tick >= int(e.spell_ready.get(id, 0))


static func _flee_at(e) -> float:
	return FLEE_AT * (1.2 - e.bold)


## The utility layer, kept to plain rules: survival first, then the fight it
## is in, then helping a friend, then resting, looting, and hunting.
static func _decide(w, e) -> void:
	if w.profile:
		w.prof["n:decide"] = int(w.prof.get("n:decide", 0)) + 1
	# Grudges fade: threat from other characters drops a tenth a decision.
	for id in e.threat.keys():
		e.threat[id] = int(e.threat[id]) * 9 / 10
		if int(e.threat[id]) < 50:
			e.threat.erase(id)
	var seen: Dictionary = Senses.look(w, e)
	var foes: Array = seen["foes"]
	var hp_share: float = float(e.hp) / float(maxi(1, e.max_hp))
	var potions: int = int(e.inventory.get("red_potion", 0))
	if not foes.is_empty() and hp_share < _flee_at(e) and potions == 0:
		if e.activity != "flee":
			w.speak(e, "flee")
		e.activity = "flee"
		return
	var current = w.entities.get(e.target_id) if e.target_id >= 0 else null
	if current != null and current.alive and w._can_harm(e, current) and not w.peaceful(e, current) and w.distance(e.pos, current.pos) <= HUNT_RADIUS + 4:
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
	# A party sticks together: the leader's fight is everyone's (P5).
	var leader = _leader(w, e)
	if leader != null:
		var lt = w.entities.get(leader.target_id) if leader.target_id >= 0 else null
		if lt != null and lt.alive and w._can_harm(e, lt) and not w.peaceful(e, lt):
			_engage(w, e, lt)
			return
		if w.distance(e.pos, leader.pos) > 4:
			e.target_id = -1
			e.activity = "follow"
			return
	# Help a friend of its side who is being attacked nearby (loyalty decides;
	# a party member always helps).
	var ally_foe = seen["ally_foe"]
	if ally_foe != null and (e.party >= 0 or w.rng.randf() < 0.4 + e.loyal * 0.6):
		w.speak(e, "assist")
		_engage(w, e, ally_foe)
		return
	if hp_share < REST_BELOW and e.activity != "fight":
		e.activity = "rest"
		return
	# Casters low on mana sit and meditate (PLAN 7.9).
	if e.max_mana > 0 and e.mana < e.max_mana / 3 and foes.is_empty() and e.activity != "fight":
		if not e.meditating:
			w.try_meditate(e)
		e.activity = "rest"
		return
	if e.meditating:
		return
	# Someone of the other side in reach, and the odds look good (courage).
	var foe_char = _brave_enough(w, e, seen, hp_share)
	if foe_char != null:
		w.speak(e, "taunt")
		_engage(w, e, foe_char)
		return
	if e.activity == "rest" and hp_share < REST_UNTIL:
		return
	# A faction event here: the loyal go and take part (Phase H).
	if Events.answers(w, e):
		if e.activity != "event":
			w.speak(e, "event")
		e.target_id = -1
		e.activity = "event"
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
	var pile: Vector2i = seen["pile"]
	if pile.x >= 0:
		e.activity = "loot"
		e.loot_at = pile
		return
	var prey = seen["prey"]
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
		if far < 2 and e.move_cd == 0 and Steer.away(w, e, t.pos):
			return
		if far <= 7 and w.has_los(e.pos, t.pos):
			w.try_shoot(e, t.pos)
		else:
			_step_toward(w, e, t.pos)
		return
	var spell: String = _attack_spell(w, e)
	if spell != "" and e.mana >= int(Data.SPELLS[spell]["mana"]):
		if far < KEEP_AWAY - 1 and e.move_cd == 0 and Steer.away(w, e, t.pos):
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


static func _attack_spell(w, e) -> String:
	var best := ""
	for id in w.spells_of(e):
		var sp: Dictionary = Data.SPELLS[id]
		if sp.has("range") and e.level >= int(sp.get("level", 1)):
			if best == "" or int(sp["max"]) > int(Data.SPELLS[best]["max"]):
				best = id
	return best


static func _flee(w, e) -> void:
	var foes: Array = Senses.foes_on(w, e)
	if foes.is_empty():
		e.activity = "rest"
		return
	Steer.away(w, e, foes[0].pos)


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


## One step toward `goal` (Steer.toward), searching as far as the goal
## and a little more, never beyond HUNT_RADIUS + 6.
static func _step_toward(w, e, goal: Vector2i, onto: bool = false) -> void:
	Steer.toward(w, e, goal, mini(HUNT_RADIUS + 6, w.distance(e.pos, goal) + 6), onto)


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
	# Home out of reach (walled off, crowded): it makes camp where it is.
	# Three failed searches in a row (about 7 seconds) make it give up.
	if w.distance(e.pos, e.home) <= ROAM_RADIUS / 2 or e.path_fails >= 3:
		if e.path_fails >= 3:
			e.home = e.pos
		e.path_fails = 0
		e.blocked_ticks = 0
		e.activity = ""
		return
	_step_toward(w, e, e.home, true)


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


# --- logging out (P4, PEOPLE 7.6) -------------------------------------------------

## Its session is over: never mid-fight; in town it goes at once; near a town
## it walks in first; in the field it stands still for ten seconds (attacked,
## it fights and starts again). True while it is busy leaving.
static func _logging_out(w, e) -> bool:
	if not Senses.foes_on(w, e).is_empty():
		e.logout_at = -1
		return false
	var t = w.entities.get(e.target_id) if e.target_id >= 0 else null
	if t != null and t.alive and e.activity == "fight" and w.distance(e.pos, t.pos) <= 6:
		return false
	if e.activity == "town" and e.errand != "":
		return false
	e.target_id = -1
	if w.map.is_safe(e.pos) or (e.logout_at >= 0 and w.tick >= e.logout_at):
		w.log_out(e)
		return true
	if e.logout_at < 0 and w.map.town != "" and not w.enemy_town(e):
		var steps: int = w.steps_to(e.pos, w.map.spawn)
		if steps >= 0 and steps <= 25:
			e.activity = "leaving"
			w.walk_to(e, w.map.spawn)
			return true
	if e.logout_at < 0:
		e.logout_at = w.tick + Sessions.LOGOUT_TICKS
	e.activity = "logout"
	return true


# --- the sides at war and parties (P5) ------------------------------------------

## The courage rule (PEOPLE 6.6): its level and health, with its friends
## near, against the enemy's with theirs. Bold ones take worse odds; an
## Unsworn picks on another of its own side only when greedy and much the
## stronger. Returns the character to attack, or null.
static func _brave_enough(w, e, seen: Dictionary, hp_share: float):
	if hp_share < REST_BELOW:
		return null
	var need: float = 1.3 - 0.6 * e.bold
	var mine: float = float(e.level) * hp_share * float(1 + int(seen["allies"]))
	for c in seen["enemies"]:
		var theirs: float = float(c.level) * (float(c.hp) / float(maxi(1, c.max_hp))) * float(maxi(1, int(seen["hostiles"])))
		var bar: float = need
		if not w.enemies(e, c):
			if e.greedy <= 0.5:
				continue
			bar += 0.4
		if mine / maxf(1.0, theirs) >= bar:
			return c
	return null


## The leader of its party when that is someone else, alive and here.
static func _leader(w, e):
	if e.party < 0 or e.party == e.id:
		return null
	var l = w.entities.get(e.party)
	if l == null or not l.alive:
		e.party = -1
		return null
	return l


## Taking part in a faction event (Phase H): strike the enemy's carrier or
## caravan; otherwise go where it happens (into the Border's crossing, to
## the Relic's mark, beside the caravan).
static func _event(w, e) -> void:
	var t = Events.target_for(w, e)
	if t != null and w.distance(e.pos, t.pos) <= HUNT_RADIUS:
		_engage(w, e, t)
		return
	if str(w.event.get("kind", "")) == "border":
		var r: Rect2i = Events.rect_of(w)
		if not r.has_point(e.pos):
			_step_toward(w, e, r.position + r.size / 2, true)
		return
	var goal: Vector2i = Events.point(w)
	if goal.x >= 0 and w.distance(e.pos, goal) > 2:
		_step_toward(w, e, goal)
