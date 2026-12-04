extends "res://tests/base.gd"
## Adventurers, living towns, sessions and the roster (two of the slow tests).
const Towns = preload("res://sim/towns.gd")

const TESTS: Array[String] = [
	"test_everyone_fights",
	"test_adventurers",
	"test_living_towns",
	"test_sessions",
	"test_roster",
	"test_watchers",
	"test_nobody_swaps",
]


## docs/PEOPLE.md 6 (P1): threat tables, attack tokens, claims, and fights
## that do not all land on the player.
func test_everyone_fights() -> void:
	# Tokens: four wolves round one character, only three bite at once.
	var w = open_world()
	var p = w.player
	p.max_hp = 1000000
	p.hp = p.max_hp
	p.skills["evasion"] = 0
	var wolves: Array = []
	for d in World.DIRS:
		wolves.append(w.spawn_npc("wolf", p.pos + d))
	var biters := {}
	for i in range(120):
		w.step()
		for id in p.tokens:
			biters[id] = true
		if p.tokens.size() > Data.MELEE_TOKENS:
			break
	check(p.tokens.size() <= Data.MELEE_TOKENS and biters.size() >= Data.MELEE_TOKENS, "four wolves round you: no more than three hold a token to bite (%d)" % p.tokens.size())
	# A boss needs no token.
	var b = w.spawn_npc("greymane", w._free_near(p.pos + Vector2i(3, 3)))
	check(w._take_token(b, p, "melee"), "a boss strikes whatever the tokens say")
	# Threat: a wolf on A stays on A when B barely touches it, turns to B when B hits hard.
	var t = open_world()
	var a_char = t.player
	a_char.max_hp = 1000000
	a_char.hp = a_char.max_hp
	var wolf = t.spawn_npc("wolf", a_char.pos + Vector2i(1, 0))
	var b_char = stand_in(t, a_char.pos + Vector2i(2, 0))
	wolf.threat = {a_char.id: 5000}
	wolf.target_id = a_char.id
	t._damage(wolf, 2, b_char)
	# Its turn by the zone's own clock (docs/SPEED.md S5).
	t.ztick = (t.ztick / Data.DECISION_TICKS + 1) * Data.DECISION_TICKS - wolf.id % Data.DECISION_TICKS
	check(t._choose_target(wolf) == a_char, "a light blow from someone else does not turn it (threats %s)" % str(wolf.threat))
	wolf.max_hp = 100000
	wolf.hp = wolf.max_hp
	t._damage(wolf, 80, b_char)
	t.tick += Data.DECISION_TICKS
	t.ztick += Data.DECISION_TICKS
	check(t._choose_target(wolf) == b_char, "a heavy one does")
	# Creatures fight characters, not soldiers; soldiers of two sides fight each other.
	var s1 = open_world()
	var cs = s1.spawn_npc("concord_soldier", Vector2i(12, 12))
	var es = s1.spawn_npc("ember_soldier", Vector2i(14, 12))
	var hound = s1.spawn_npc("war_hound", Vector2i(12, 14))
	check(s1.hostile_to(cs, es) and s1.hostile_to(es, cs) and not s1.hostile_to(hound, cs), "soldiers of two sides are enemies; creatures leave soldiers be")
	s1.occupancy.erase(s1.player.pos)
	s1.entities.erase(s1.player.id)
	var fallen := false
	for i in range(3000):
		s1.step()
		if not cs.alive or not es.alive:
			fallen = true
			break
	check(fallen, "a Concord and an Ember soldier fight it out on their own")
	check(cs.level == 30 and es.level == 30, "and no soldier levels up from it")
	# Claims: a creature you are fighting cannot be taken by your own side.
	var c = open_world()
	var me = c.player
	me.max_hp = 1000
	me.hp = me.max_hp
	var prey = c.spawn_npc("wolf", me.pos + Vector2i(1, 0))
	c._damage(prey, 1, me)
	check(prey.claimed_by == me.id, "striking a creature first claims it")
	var friend = stand_in(c, prey.pos + Vector2i(1, 0), "concord")
	var foe = stand_in(c, prey.pos + Vector2i(0, 1), "unsworn")
	check(not c._can_harm(friend, prey), "someone of your side cannot take it")
	check(c._can_harm(foe, prey), "an enemy of your side can")
	me.hp = me.max_hp / 2 - 1
	check(c._can_harm(friend, prey), "below half health, your side may help you with it")


func test_adventurers() -> void:
	# Made like a character: level, skills, gear for the class.
	var w = open_world()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var levels_ok := true
	var low := 0
	for i in range(200):
		var spec: Dictionary = Adventurers.describe(rng, Vector2i(10, 30), "mainland")
		if int(spec["level"]) < 10 or int(spec["level"]) > 30:
			levels_ok = false
		if int(spec["level"]) <= 20:
			low += 1
	check(levels_ok and low > 120, "described adventurers stay in the band, more low than high (%d of 200 at 10-20)" % low)
	var hunter = adventurer_at(w, Vector2i(12, 12), "hunter", 12)
	check(hunter.kind == "adventurer" and hunter.level == 12 and Combat.is_ranged(hunter) and int(hunter.inventory.get("arrow", 0)) >= 200,
		"a level 12 hunter carries a bow and arrows")
	check(int(hunter.skills["archery"]) > 0 and int(hunter.skills["archery"]) <= Combat.skill_cap(hunter, "archery"), "with Archery practised up to its cap at most")
	var rich = adventurer_at(w, Vector2i(14, 14), "warrior", 20, "concord", {"rich": true})
	var poor = adventurer_at(w, Vector2i(16, 16), "warrior", 20)
	check(rich.gold >= 5000 and int(Data.ITEMS[rich.equipment["armor"]]["price"]) >= int(Data.ITEMS[poor.equipment["armor"]]["price"]),
		"a rich one carries gold and the best armour its level allows")
	# A kill's drop is the killer's for a while: nobody else takes it.
	var kw = open_world()
	var taker = adventurer_at(kw, Vector2i(10, 10), "warrior", 10, "concord", {"greedy": 1.0})
	var kill_prey = kw.spawn_npc("wolf", Vector2i(30, 30))
	kill_prey.gold_min = 50
	kill_prey.gold_max = 50
	kill_prey.hp = 1
	kw._kill(kill_prey, kw.player)
	var kspot: Vector2i = kill_prey.pos
	check(kw.ground.has(kspot) and int(kw.ground[kspot].get("owner", -1)) == kw.player.id, "a kill's drop is marked as the killer's")
	kw.occupancy.erase(taker.pos)
	taker.pos = kspot
	var gold_before: int = taker.gold
	check(not kw.try_pickup(taker) and taker.gold == gold_before, "nobody else can pick it up while it is fresh")
	check(Senses.pile_for(kw, taker).x < 0, "and adventurers do not go for it")
	kw.tick += kw.LOOT_OWNED_TICKS
	check(kw.try_pickup(taker) and taker.gold == gold_before + 50, "after a while it is anyone's")
	# Drinks at 40%.
	var d = open_world()
	var a = adventurer_at(d, Vector2i(10, 10), "warrior", 10)
	a.hp = int(a.max_hp * 0.3)
	var pots: int = int(a.inventory["red_potion"])
	a.item_at = 0
	Reasoner.think(d, a)
	check(int(a.inventory["red_potion"]) == pots - 1 and a.hp > int(a.max_hp * 0.3), "below 40% health it drinks a red potion")
	# Flees when low with no potions and something on it.
	var f = open_world()
	var timid = adventurer_at(f, Vector2i(10, 10), "warrior", 10, "concord", {"bold": 0.0})
	timid.inventory.erase("red_potion")
	var wolf = f.spawn_npc("wolf", Vector2i(11, 10))
	wolf.target_id = timid.id
	timid.hp = int(timid.max_hp * 0.2)
	f.tick = (f.tick / Data.DECISION_TICKS + 1) * Data.DECISION_TICKS - timid.id % Data.DECISION_TICKS
	Reasoner.think(f, timid)
	check(timid.activity == "flee", "low on health with no potions and a wolf on it, a timid one flees")
	var bold_one = adventurer_at(f, Vector2i(14, 14), "warrior", 10, "concord", {"bold": 1.0})
	bold_one.inventory.erase("red_potion")
	var wolf2 = f.spawn_npc("wolf", Vector2i(15, 14))
	wolf2.target_id = bold_one.id
	bold_one.hp = int(bold_one.max_hp * 0.2)
	Reasoner.decide(f, bold_one)
	check(bold_one.activity == "fight", "a bold one at the same health fights on")
	# Hunts creatures of its level and keeps range as a hunter.
	var h = open_world()
	h.occupancy.erase(h.player.pos)
	h.entities.erase(h.player.id)
	var archer = adventurer_at(h, Vector2i(4, 12), "hunter", 5)
	var prey = h.spawn_npc("wolf", Vector2i(10, 12))
	var shots := 0
	for i in range(600):
		h.step()
		if not prey.alive:
			break
	check(not prey.alive, "a hunter kills a wolf of its level (%s, wolf hp %d, arrows %d, hunter %s %s)" % [archer.activity, prey.hp, int(archer.inventory.get("arrow", 0)), archer.pos, archer.alive])
	# Helps a friend of its side.
	var g = open_world()
	var helper = adventurer_at(g, Vector2i(5, 8), "warrior", 10)
	var friend = stand_in(g, Vector2i(9, 9), "concord")
	var biter = g.spawn_npc("wolf", Vector2i(10, 9))
	biter.target_id = friend.id
	Reasoner.decide(g, helper)
	check(helper.activity == "fight" and helper.target_id == biter.id, "a loyal one helps a friend under attack")
	# Never takes a creature you have claimed.
	var c = open_world()
	var me = c.player
	var mine = c.spawn_npc("wolf", me.pos + Vector2i(1, 0))
	c._damage(mine, 1, me)
	var neighbour = adventurer_at(c, me.pos + Vector2i(3, 0), "warrior", 5)
	check(Senses.look(c, neighbour)["prey"] != mine, "an adventurer of your side leaves your creature alone")
	# Dies like you: a bag where it fell, its small purse in it; back later, restocked.
	var k = open_world()
	var victim = adventurer_at(k, Vector2i(10, 10), "warrior", 10)
	victim.gold = 500
	var fell: Vector2i = victim.pos
	var kit_armor: String = victim.equipment["armor"]
	k._kill(victim, victim)
	check(not victim.alive and victim.equipment.is_empty() and victim.gold == 0, "a dead adventurer loses its gear and its purse under 10,000")
	check(k.ground.has(fell) and k.ground[fell]["bag"] and int(k.ground[fell]["gold"]) == 500, "into a bag where it fell")
	run(k, World.ADVENTURER_RESPAWN_TICKS + 2)
	check(victim.alive and victim.equipment.get("armor", "") == kit_armor and int(victim.inventory.get("red_potion", 0)) > 0, "it comes back later, restocked from its bank")
	var r2 = adventurer_at(k, Vector2i(14, 14), "warrior", 30, "concord", {"rich": true})
	r2.gold = 12000
	k._kill(r2, r2)
	check(r2.gold == 12000, "a purse of 10,000 or more is kept")
	# The shipped world has adventurers hunting; none stuck after two minutes.
	# Full rules everywhere: far zones in outline (SPEED S7) only move when
	# caught up.
	var sw = shipped_world()
	sw.outline_on = false
	sw.player.max_hp = 100000000
	sw.player.hp = sw.player.max_hp
	var advs: Array = []
	var start := {}
	for zone_name in sw.zones:
		for id in sw.zones[zone_name]["entities"]:
			var e = sw.zones[zone_name]["entities"][id]
			if e.kind == "adventurer":
				advs.append(e)
				start[e.id] = [e.pos, total_xp(e)]
	check(advs.size() >= 40, "the world has adventurers (%d)" % advs.size())
	run(sw, 2400)
	var stuck := 0
	var levelled := 0
	for e in advs:
		if e.alive and e.pos == start[e.id][0] and total_xp(e) == start[e.id][1] and e.activity != "rest":
			stuck += 1
		if total_xp(e) > start[e.id][1]:
			levelled += 1
	check(stuck <= advs.size() / 10, "after two minutes nearly all have moved or fought (%d stuck of %d)" % [stuck, advs.size()])
	check(levelled >= advs.size() / 3, "and many earned experience (%d of %d)" % [levelled, advs.size()])
	# Adventurers are saved with the world and come back the same.
	var text: String = JSON.stringify(sw.save_state())
	var sw2 = shipped_world()
	sw2.load_state(JSON.parse_string(text))
	var same := true
	for e in advs:
		var back = null
		for zone_name in sw2.zones:
			if sw2.zones[zone_name]["entities"].has(e.id):
				back = sw2.zones[zone_name]["entities"][e.id]
		if back == null or back.kind != "adventurer" or back.display_name != e.display_name or back.level != e.level or back.gold != e.gold or back.pos != e.pos:
			same = false
	check(same, "adventurers are saved with the world and come back the same")


## P3 (docs/PEOPLE.md 5): townsfolk walk errands, queue at the counter, step
## aside for you; adventurers come to town to restock and go back out.
func test_living_towns() -> void:
	var m = MapLoader.load_file("res://maps/valemoor.json")
	var w = World.new(7, m)
	# The player waits in a corner of town, out of everyone's way (out in the
	# fields wolves would kill it and it would wake on the fountain).
	w.spawn_player(m.safe_rect.position + Vector2i(1, 1), "warrior")
	w.populate()
	var spots: Dictionary = w.town_spots()
	var merchant = w.entities[spots["merchant"]["folk"]]
	check(merchant.vendor and w.distance(spots["merchant"]["tile"], merchant.pos) == 1 and m.is_safe(spots["merchant"]["tile"]),
		"the merchant's counter is the tile in front of the merchant")
	var folk: Array = []
	for id in w.entities:
		if w.is_townsfolk(w.entities[id]):
			folk.append(w.entities[id])
	check(folk.size() >= 4 and folk.size() <= 10, "Valemoor has four to ten townsfolk (%d)" % folk.size())
	var at_counter_max := 0
	var queued_max := 0
	var still := {}
	var last := {}
	for t in range(12000):
		w.step()
		var at_counter := 0
		for f in folk:
			if f.pos == spots["merchant"]["tile"]:
				at_counter += 1
		at_counter_max = maxi(at_counter_max, at_counter)
		queued_max = maxi(queued_max, w.spot_queue("merchant").size())
		if t % 1200 == 0:
			for f in folk:
				if last.get(f.id, Vector2i(-9, -9)) == f.pos and f.wait_until <= w.tick:
					still[f.id] = int(still.get(f.id, 0)) + 1
				last[f.id] = f.pos
	var fewest := 999
	for f in folk:
		fewest = mini(fewest, f.errands_done)
	check(fewest >= 10, "in ten minutes every townsperson finishes at least ten errands (fewest %d)" % fewest)
	var stuck := 0
	for id in still:
		stuck = maxi(stuck, int(still[id]))
	check(stuck <= 2, "nobody stands stuck minute after minute (worst %d)" % stuck)
	check(at_counter_max == 1 and queued_max >= 2, "the merchant serves one at a time while others wait their turn (longest line %d)" % queued_max)
	# Nobody swaps places (TWEAKS R6): walking into a townsperson is blocked.
	var p = w.player
	var someone = folk[0]
	w.occupancy.erase(p.pos)
	w.occupancy.erase(someone.pos)
	p.pos = spots["fountain"] + Vector2i(0, 2)
	someone.pos = p.pos + Vector2i(1, 0)
	w.occupancy[p.pos] = p.id
	w.occupancy[someone.pos] = someone.id
	p.move_at = 0
	var was: Vector2i = p.pos
	var there: Vector2i = someone.pos
	check(not w.try_move(p, Vector2i(1, 0)) and p.pos == was and someone.pos == there, "walking into a townsperson is blocked: nobody swaps places")
	# An adventurer out of potions goes to the merchant, restocks, and goes back.
	var gate: Vector2i = spots["gate"][0]
	var a = adventurer_at(w, gate + Vector2i(0, -6), "warrior", 8)
	a.home = gate + Vector2i(0, -25)
	a.inventory["red_potion"] = 0
	a.inventory["hide"] = 5
	a.gold = 600
	var went := false
	var restocked := false
	for t in range(6000):
		w.step()
		if a.activity == "town":
			went = true
		if int(a.inventory.get("red_potion", 0)) >= int(a.kit["red"]):
			restocked = true
		if restocked and a.activity != "town" and a.activity != "":
			break
	check(went, "an adventurer out of potions heads to town")
	check(restocked, "and buys its potions back at the counter (%d red, %d gold)" % [int(a.inventory.get("red_potion", 0)), a.gold])
	for t in range(3000):
		w.step()
		if w.distance(a.pos, a.home) <= 22:
			break
	check(w.distance(a.pos, a.home) <= 22, "then walks back to its hunting ground")


## P4 (docs/PEOPLE.md 7.6): a roster of players and characters; who is
## online follows the hour; nobody vanishes mid-fight; they come back where
## and as they left.
func test_sessions() -> void:
	check(absf(Sessions.share(5.0, false) - 0.35) < 0.01 and Sessions.share(21.0, false) >= 0.98, "fewest online at 5 am, most in the evening")
	var w = session_world(60, 21.0)
	check(w.roster["chars"].size() >= 3000 and w.roster["players"].size() >= 1800, "the roster holds 3,000 characters of 1,800 players")
	var low := 0
	for c in w.roster["chars"]:
		if int(c["spec"].get("level", 99)) < 15:
			low += 1
	check(low > 750 and low < 1050, "about 30%% of them are below level 15 (%d)" % low)
	var bodies: Array = online_bodies(w)
	check(bodies.size() == Sessions.target(w) and int(w.roster["online"]) == bodies.size(), "at 9 pm the online count is what the hour asks for (%d of %d)" % [bodies.size(), Sessions.target(w)])
	var per_player := {}
	var isle_ok := true
	for e in bodies:
		var c: Dictionary = w.roster["chars"][e.record]
		per_player[int(c["player"])] = int(per_player.get(int(c["player"]), 0)) + 1
		if e.level >= Data.ISLE_LEVEL_CAP and WorldSpec.AREAS[str(c["zone"])]["landmass"] == "isle":
			isle_ok = false
	var twice := 0
	for p in per_player:
		if int(per_player[p]) > 1:
			twice += 1
	check(twice == 0, "no player has two characters online")
	check(isle_ok, "nobody past the Isle's cap logs in on the Isle")
	# Logging out in the field: never mid-fight, then ten seconds standing still.
	# Full rules wherever it is: a field four exits from the player is in
	# outline (docs/SPEED.md S7), which logs out by its own, simpler rule.
	w.outline_on = false
	w._tier_key = ""
	var a = null
	for e in bodies:
		var z: String = w.roster["chars"][e.record]["zone"]
		if not w.zones[z]["map"].is_safe(e.pos) and w.zones[z]["map"].town == "":
			a = e
			break
	var zone: String = w.roster["chars"][a.record]["zone"]
	w._use_zone(zone)
	# Alone in its zone, so no other character's fight holds it (P5).
	for id in w.entities.keys():
		var other = w.entities.get(id)
		if other != null and other.kind == "adventurer" and other != a:
			w.log_out(other)
	if a.group >= 0:
		Group.leave(w, a, "dismissed")
	a.threat.clear()
	# And no creature nearby to keep it fighting.
	for id in w.entities.keys():
		var near = w.entities.get(id)
		# (Creatures stand anywhere now, TWEAKS R4: every hostile one goes.)
		if near != null and near.kind == "npc" and (w.distance(near.pos, a.pos) <= 16 or World.spawns_anywhere(near.template)):
			w.occupancy.erase(near.pos)
			w.entities.erase(id)
	a.target_id = -1
	a.activity = ""
	var spot: Vector2i = w._free_near(a.pos + Vector2i(1, 0))
	var wolf = w.spawn_npc("wolf", spot)
	wolf.max_hp = 100000
	wolf.hp = 100000
	wolf.min_hit = 0
	wolf.max_hit = 0
	wolf.target_id = a.id
	a.session_end = w.tick
	w._use_zone(w.player.zone)
	for t in range(300):
		w.step()
	check(w.zones[zone]["entities"].has(a.id), "a character whose session is over does not leave mid-fight")
	w.zones[zone]["entities"].erase(wolf.id)
	w.zones[zone]["occupancy"].erase(wolf.pos)
	a.hp = a.max_hp
	var left_at := -1
	var gone_at := -1
	for t in range(400):
		w.step()
		if a.logout_at >= 0 and left_at < 0:
			left_at = w.tick
		if not w.zones[zone]["entities"].has(a.id):
			gone_at = w.tick
			break
	check(gone_at > 0 and left_at > 0 and gone_at - left_at >= Sessions.LOGOUT_TICKS - 1, "with the fight over it stands ten seconds, then leaves (%d ticks)" % (gone_at - left_at))
	var rec: Dictionary = w.roster["chars"][a.record]
	check(not rec["online"] and int(w.roster["players"][int(rec["player"])]["online"]) == -1, "its record is offline again")
	# Logging back in: same place, same character.
	var was_pos: Vector2i = a.pos
	var was_gold: int = a.gold
	var was_xp: int = a.xp
	var idx: int = a.record
	var r := RandomNumberGenerator.new()
	check(w.log_in(idx, 1000, r), "it can log in again")
	var back = w.body_of(idx)
	check(back != null and back.id == a.id and back.gold == was_gold and back.xp == was_xp and w.distance(back.pos, was_pos) <= 1,
		"it comes back where it left, as it left")
	w.outline_on = true
	w._tier_key = ""
	# Late at night fewer are online: some wrap up and leave.
	w.hour = 5.0
	var before: int = int(w.roster["online"])
	for t in range(3000):
		w.step()
	check(int(w.roster["online"]) < before and int(w.roster["online"]) <= Sessions.target(w) + 12,
		"at 5 am the crowd thins (%d -> %d, target %d)" % [before, int(w.roster["online"]), Sessions.target(w)])
	# Saved and loaded, the roster and the people online are the same.
	var data: Dictionary = JSON.parse_string(JSON.stringify(w.save_state()))
	var w2 = session_world(60, 5.0)
	check(w2.load_state(data), "a world with sessions loads")
	check(int(w2.roster["online"]) == int(w.roster["online"]) and online_bodies(w2).size() == online_bodies(w).size(), "with the same people online")
	for t in range(200):
		w.step()
		w2.step()
	check(world_snapshot(w) == world_snapshot(w2), "and goes on exactly as the saved one would have")


func test_roster() -> void:
	for id in Data.NPCS:
		var n: Dictionary = Data.NPCS[id]
		for drop in n.get("drops", []):
			check(Data.ITEMS.has(drop[0]) and float(drop[1]) > 0.0 and float(drop[1]) <= 1.0, "%s drops a real item" % id)
		if n.has("casts"):
			check(Data.CREATURE_SPELLS.has(n["casts"]) and Data.CREATURE_SPELLS[n["casts"]]["kind"] == "bolt", "%s casts a real creature spell" % id)
		for ability in n.get("abilities", []):
			check(Data.CREATURE_SPELLS.has(ability), "%s: its %s is a creature ability" % [id, ability])
		# IAO's rule of thumb: plain fights early, more tricks later.
		var count: int = n.get("abilities", []).size()
		if n.get("hostile", false):
			check((int(n["level"]) >= 5 or count == 0) and (int(n["level"]) >= 15 or count <= 1),
				"%s (level %d) has %d abilities: none below 5, at most one below 15" % [id, int(n["level"]), count])
		for qid in n.get("quests", []):
			check(Data.QUESTS.has(qid), "%s gives a real quest" % id)
		if n["hostile"]:
			check(int(n["min_hit"]) <= int(n["max_hit"]) and int(n["hp"]) > 0 and int(n["xp"]) > 0, "%s has sane numbers" % id)
	# Creature spells and character spells never share an id (owner's rule).
	for spell_id in Data.CREATURE_SPELLS:
		check(not Data.SPELLS.has(spell_id), "%s is a creature spell only" % spell_id)
	for id in Data.ITEMS:
		var item: Dictionary = Data.ITEMS[id]
		if item.get("ranged", false):
			check(Data.ITEMS.has(item["ammo"]) and int(item["range"]) > 1, "%s has real ammunition and reach" % id)
	for id in Data.SHOP:
		check(Data.ITEMS.has(id), "the merchant sells a real item (%s)" % id)
	var seen := {}
	var maps: Dictionary = all_maps()
	for name in maps:
		for s in maps[name].spawns:
			seen[s["template"]] = true
	for id in Data.NPCS:
		# Event-only figures (the caravan) appear when their event starts.
		if Data.NPCS[id].get("event_only", false):
			continue
		check(seen.has(id), "%s appears somewhere in the world" % id)
	check(Data.NPCS.size() >= 14 and Data.ITEMS.size() >= 28, "a broad roster (%d creatures and folk, %d items)" % [Data.NPCS.size(), Data.ITEMS.size()])


## docs/FIXES.md P3: every zone's count of watchers (characters, soldiers,
## caravans, the dead included) stays exact while a session world runs,
## with every way in and out forced: logouts and logins, a zone change, the
## player travelling, a faction event's soldiers coming and going, a save
## loaded. Checked against a fresh count every 100 ticks.
func test_watchers() -> void:
	var w = session_world(300, 21.0)
	w.events_on = true
	var wrong: Array = []
	var seen := {"logout": 0, "login": 0, "moved": false, "travel": false, "event": false, "event_end": false}
	for t in range(900):
		# Sessions end for twenty online adventurers: they log out (and
		# others log in by the sessions' rule).
		if t == 50:
			var n := 0
			for z in w.zones:
				for id in w.zones[z]["entities"]:
					var e = w.zones[z]["entities"][id]
					if e.kind == "adventurer" and n < 20:
						e.session_end = w.tick
						n += 1
		# An adventurer crosses into another zone.
		if t == 120:
			for z in w.zones:
				var moved_one := false
				for id in w.zones[z]["entities"]:
					var e = w.zones[z]["entities"][id]
					if e.kind == "adventurer" and e.alive:
						var to: String = w.zones.keys()[(w.zones.keys().find(z) + 7) % w.zones.size()]
						w.move_to_zone(e, to, w.zones[to]["map"].spawn)
						seen["moved"] = true
						moved_one = true
						break
				if moved_one:
					break
		# You travel to another zone.
		if t == 200:
			var away: String = w.zones.keys()[(w.zones.keys().find(w.player.zone) + 3) % w.zones.size()]
			seen["travel"] = w.travel(away, w.zones[away]["map"].spawn)
		# A faction event brings soldiers, and its end takes them away.
		if t == 300:
			w.tick = maxi(w.tick, w.next_event)
			# The Caravan (escort, ambush and wagon). The Border would do as well,
			# but a lone renegade in its crossing trips a known bug (PLAN 6).
			seen["event"] = Events.start(w, "caravan")
		if t == 600 and not w.event.is_empty():
			Events._end(w)
			seen["event_end"] = true
		var before_logouts: int = w.events.filter(func(ev): return ev["type"] == "logout").size()
		var before_logins: int = w.events.filter(func(ev): return ev["type"] == "login").size()
		w.step()
		seen["logout"] = int(seen["logout"]) + w.events.filter(func(ev): return ev["type"] == "logout").size() - before_logouts
		seen["login"] = int(seen["login"]) + w.events.filter(func(ev): return ev["type"] == "login").size() - before_logins
		w.events.clear()
		if (t + 1) % 100 == 0:
			wrong.append_array(_watchers_wrong(w, "at %d" % (t + 1)))
	check(int(seen["logout"]) > 0 and int(seen["login"]) > 0 and seen["moved"] and seen["travel"] and seen["event"] and seen["event_end"],
		"every way in and out happened (%s)" % str(seen))
	check(wrong.is_empty(), "every zone's watchers are counted exactly, every 100 ticks", ", ".join(wrong.slice(0, 5)))
	var quiet := 0
	for zone_name in w.zones:
		if int(w.zones[zone_name].get("watchers", 0)) == 0:
			quiet += 1
	check(quiet > 0, "and some zones are quiet (%d of %d)" % [quiet, w.zones.size()])
	# A save loads with the counts right.
	var w2 = session_world(300, 21.0)
	w2.load_state(JSON.parse_string(JSON.stringify(w.save_state())))
	var after_load: Array = _watchers_wrong(w2, "after a load")
	check(after_load.is_empty(), "and after loading a save", ", ".join(after_load))


## The zones whose kept count of watchers differs from a fresh count.
func _watchers_wrong(w, when: String) -> Array:
	var out: Array = []
	for zone_name in w.zones:
		var z: Dictionary = w.zones[zone_name]
		var fresh := 0
		for id in z["entities"]:
			if w.is_watcher(z["entities"][id]):
				fresh += 1
		# A sleeping zone (docs/SPEED.md S7c) keeps its count; its record
		# says who is in it.
		if z.has("dormant"):
			for d in JSON.parse_string(z["dormant"])["entities"]:
				if d.has("character") or str(Data.NPCS.get(str(d.get("template", "")), {}).get("side", "")) != "":
					fresh += 1
		if int(z.get("watchers", 0)) != fresh:
			out.append("%s %s: %d kept, %d counted" % [zone_name, when, int(z.get("watchers", 0)), fresh])
	return out


## docs/TWEAKS.md R6: nobody swaps tiles. The player cannot walk onto a
## teammate or a friendly adventurer, two adventurers meeting in a corridor
## both get past by a detour, and no two bodies ever share a tile.
func test_nobody_swaps() -> void:
	var w = team_world(30)
	var p = w.player
	var mate = adventurer_at(w, p.pos + Vector2i(1, 0), "warrior", 10, "concord", {"sociable": 1.0})
	Group.form(w, p, mate)
	var friend = adventurer_at(w, p.pos + Vector2i(-1, 0), "warrior", 10, "concord", {"sociable": 1.0})
	var spot: Vector2i = p.pos
	var mate_at: Vector2i = mate.pos
	var friend_at: Vector2i = friend.pos
	p.move_at = 0
	check(not w.try_move(p, Vector2i(1, 0)) and p.pos == spot and mate.pos == mate_at, "you cannot walk onto a teammate")
	p.move_at = 0
	check(not w.try_move(p, Vector2i(-1, 0)) and p.pos == spot and friend.pos == friend_at, "nor onto a friendly adventurer")
	# Two adventurers walking at each other in a two-wide corridor.
	var c = World.new(3, GameMap.new(40, 9))
	c.map.spawn = Vector2i(2, 2)
	for y in range(9):
		for x in range(40):
			c.map.set_tile(Vector2i(x, y), Tiles.WALL if y < 3 or y > 4 else Tiles.GRASS)
	c.spawn_player(Vector2i(1, 3))
	var a = adventurer_at(c, Vector2i(5, 3), "warrior", 10)
	var b = adventurer_at(c, Vector2i(30, 3), "warrior", 10)
	var done_a := false
	var done_b := false
	var shared := 0
	for t in range(900):
		c.step()
		Towns.walk_to(c, a, Vector2i(30, 3))
		Towns.walk_to(c, b, Vector2i(5, 3))
		var seen := {}
		for id in c.entities:
			var e = c.entities[id]
			if e.alive and not e.ghost:
				if seen.has(e.pos):
					shared += 1
				seen[e.pos] = true
		done_a = done_a or a.pos.x >= 29
		done_b = done_b or b.pos.x <= 6
		if done_a and done_b:
			break
	check(done_a and done_b, "two adventurers meeting in a corridor both get past (%s, %s)" % [a.pos, b.pos])
	check(shared == 0, "no two bodies ever share a tile (%d times)" % shared)
