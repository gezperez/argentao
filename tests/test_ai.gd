extends "res://tests/base.gd"
## The AI engine (docs/AI.md): senses, steering, the reasoner, tasks, memory, spells on friends, teams.

const TESTS: Array[String] = [
	"test_senses",
	"test_steering",
	"test_dormant",
	"test_friendly_spells",
	"test_cures",
	"test_warrior_spells",
	"test_level_gap",
	"test_reasoner",
	"test_ai_tables",
	"test_tasks",
	"test_memory",
	"test_teams",
	"test_team_sharing",
	"test_team_invites",
	"test_team_roles",
	"test_team_heals_across_sides",
	"test_followers_do_not_circle",
	"test_talk_beside",
	"test_wait_here_holds",
	"test_fight_sight_every_4",
	"test_heal_friend_every_4",
	"test_grid_exact",
	"test_awake",
	"test_sleeper_wakes",
	"test_far_fairness",
	"test_far_progress",
	"test_far_nobody_starves",
	"test_far_arrival",
	"test_creature_turn",
	"test_outline_no_seam",
	"test_outline_table",
	"test_outline_same_lives",
	"test_outline_catch_up",
]


## docs/AI.md A1: the senses' buckets find exactly who a walk over the whole
## zone finds, and an adventurer's look sees what the old scan saw, with
## ties to the nearer, then the lower id.
func test_senses() -> void:
	check(Senses.HUNT_RADIUS == Profiles.HUNT_RADIUS and Senses.ROAM_RADIUS == Profiles.ROAM_RADIUS, "the senses' radii are the brain's")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var w = senses_world(rng)
	Senses.rebuild(w)
	var all_ok := true
	var kinds_ok := true
	for i in range(100):
		var at := Vector2i(rng.randi_range(-2, 41), rng.randi_range(-2, 41))
		var radius: int = rng.randi_range(1, 14)
		var got: Array = []
		Senses.near(w, at, radius, Senses.ALL, got)
		if ids_of(got) != brute_near(w, at, radius, Senses.ALL):
			all_ok = false
		var kinds: int = rng.randi_range(1, 15)
		Senses.near(w, at, radius, kinds, got)
		if ids_of(got) != brute_near(w, at, radius, kinds):
			kinds_ok = false
	check(all_ok, "near finds exactly who a walk over the zone finds")
	check(kinds_ok, "and only the kinds asked for")
	# Moved a step or two after the rebuild, it is found where it stands now.
	var mover = null
	for id in w.entities:
		if w.entities[id].alive and w.entities[id].kind == "npc":
			mover = w.entities[id]
			break
	var from: Vector2i = mover.pos
	mover.pos = from + Vector2i(2, 1)
	var got: Array = []
	Senses.near(w, mover.pos, 0, Senses.ALL, got)
	check(got.has(mover), "a mover is found at its new tile without a rebuild")
	Senses.near(w, from, 1, Senses.ALL, got)
	check(not got.has(mover), "and not beyond the radius from where it was")
	# Dead after the rebuild: left out.
	mover.alive = false
	Senses.near(w, mover.pos, 3, Senses.ALL, got)
	check(not got.has(mover), "one killed after the rebuild is left out")
	mover.alive = true
	# Far moves and arrivals are told to the senses.
	mover.pos = Vector2i(38, 38)
	Senses.touch(w, mover, true)
	Senses.near(w, mover.pos, 0, Senses.ALL, got)
	check(got.has(mover), "one moved far and touched is found where it is")
	Senses.near(w, mover.pos, 0, Senses.ALL, got, false)
	check(not got.has(mover), "and one that arrived this tick can be left out")
	# Piles: a new one is seen at once.
	w.drop_on_ground(Vector2i(20, 21), "red_potion", 1, 0)
	var tiles: Array = []
	Senses.piles_near(w, Vector2i(20, 20), 1, tiles)
	check(tiles.has(Vector2i(20, 21)), "a new pile is found without a rebuild")
	# The look: every key against a reference written from the old scan's
	# rules and the tie rule, from several adventurers in several worlds.
	var look_ok := true
	var looked := 0
	for layout in range(6):
		var lw = senses_world(rng)
		for id in lw.entities:
			var e = lw.entities[id]
			if e.kind != "adventurer" or not e.alive:
				continue
			var seen: Dictionary = Senses.look(lw, e)
			var want: Dictionary = look_reference(lw, e)
			looked += 1
			for key in ["foes", "enemies"]:
				if ids_in_order(seen[key]) != ids_in_order(want[key]):
					look_ok = false
					print("  look %s: %s, want %s" % [key, ids_in_order(seen[key]), ids_in_order(want[key])])
			for key in ["ally_foe", "prey"]:
				if seen[key] != want[key]:
					look_ok = false
					print("  look %s differs for %d" % [key, e.id])
			for key in ["allies", "hostiles", "pile"]:
				if seen[key] != want[key]:
					look_ok = false
					print("  look %s: %s, want %s" % [key, seen[key], want[key]])
			if seen["hp_share"] != float(e.hp) / float(maxi(1, e.max_hp)) or not is_same(seen, e.percept):
				look_ok = false
			e.percept = {}
	check(look_ok and looked > 30, "an adventurer's look matches the reference (%d looks)" % looked)


## docs/AI.md A2: a search is kept and followed, failed searches wait
## longer each time, a zone searches at most 8 times a tick, and a kept
## path survives a save.
func test_steering() -> void:
	# Around a wall: one search, then the kept path, not one search a step.
	var w = open_world()
	for y in range(2, 9):
		w.map.set_tile(Vector2i(7, y), Tiles.WALL)
	var wolf = w.spawn_npc("wolf", Vector2i(9, 5))
	var goal := Vector2i(3, 5)
	w.profile = true
	w.prof = {}
	for i in range(200):
		if wolf.pos == goal:
			break
		w.tick += 1
		wolf.move_at = 0
		w.searches_left = Steer.SEARCHES_PER_TICK
		Steer.toward(w, wolf, goal, 20, true)
	var searches: int = int(w.prof.get("n:path", 0))
	check(wolf.pos == goal and searches >= 1 and searches <= 2, "round a wall with %d searches, not one a step" % searches)
	# Walled in: each failed search waits longer (1, 2, then 4 seconds).
	var boxed = open_world()
	for q in [Vector2i(4, 5), Vector2i(6, 5), Vector2i(5, 4), Vector2i(5, 6)]:
		boxed.map.set_tile(q, Tiles.WALL)
	var far = boxed.spawn_npc("wolf", Vector2i(9, 5))
	boxed.profile = true
	boxed.prof = {}
	var failed_at: Array = []
	for i in range(400):
		boxed.tick += 1
		far.move_at = 0
		boxed.searches_left = Steer.SEARCHES_PER_TICK
		var before: int = int(boxed.prof.get("n:path_failed", 0))
		Steer.toward(boxed, far, boxed.player.pos, 10)
		if int(boxed.prof.get("n:path_failed", 0)) > before:
			failed_at.append(boxed.tick)
	check(failed_at.size() >= 4, "a walled-in target: searches keep failing (%d)" % failed_at.size())
	if failed_at.size() >= 4:
		var gaps: Array = [failed_at[1] - failed_at[0], failed_at[2] - failed_at[1], failed_at[3] - failed_at[2]]
		check(gaps[0] >= 20 and gaps[1] >= 40 and gaps[2] >= 80, "and they come at least 20, 40 and 80 ticks apart (%s)" % str(gaps))
	# Budget: thirty walkers behind a wall with no way through; one tick of
	# searches is eight of them.
	var m = GameMap.new(40, 40)
	m.spawn = Vector2i(2, 2)
	var bw = World.new(3, m)
	bw.spawn_player(Vector2i(2, 2))
	for y in range(40):
		bw.map.set_tile(Vector2i(9, y), Tiles.WALL)
	var crowd: Array = []
	for i in range(30):
		crowd.append(bw.spawn_npc("wolf", Vector2i(10, 5 + i)))
	bw.profile = true
	bw.prof = {}
	bw.searches_left = Steer.SEARCHES_PER_TICK
	for c in crowd:
		Steer.toward(bw, c, Vector2i(2, c.pos.y), 20)
	check(int(bw.prof.get("n:path", 0)) == Steer.SEARCHES_PER_TICK, "thirty blocked walkers make 8 searches in a tick (%d)" % int(bw.prof.get("n:path", 0)))
	bw.profile = false
	bw.searches_left = 0
	bw.step()
	check(bw.searches_left >= 0 and bw.searches_left <= Steer.SEARCHES_PER_TICK, "each zone's tick starts with its searches")
	# A kept path survives a save: both worlds go on the same.
	var sw = open_world()
	var sp = sw.player
	sp.max_hp = 100000
	sp.hp = sp.max_hp
	for y in range(2, 9):
		sw.map.set_tile(Vector2i(7, y), Tiles.WALL)
	var chaser = sw.spawn_npc("wolf", Vector2i(9, 5))
	chaser.target_id = sp.id
	var kept := false
	for i in range(200):
		sw.step()
		if not chaser.path.is_empty():
			kept = true
			break
	check(kept, "a chasing creature keeps the path it found")
	var text: String = JSON.stringify(sw.save_state())
	var sw2 = open_world()
	for y in range(2, 9):
		sw2.map.set_tile(Vector2i(7, y), Tiles.WALL)
	sw2.load_state(JSON.parse_string(text))
	var loaded = sw2.entities.get(chaser.id)
	check(loaded != null and loaded.path == chaser.path and loaded.path_goal == chaser.path_goal, "the kept path is saved")
	for i in range(100):
		sw.step()
		sw2.step()
	check(snapshot(sw) == snapshot(sw2), "after loading, both worlds go on the same for 100 ticks")


func test_dormant() -> void:
	var widest := 0
	for t in Data.NPCS:
		widest = maxi(widest, int(Data.NPCS[t].get("aggro", 0)))
	check(widest + Senses.PAD <= 2 * Senses.CELL, "no creature sees further than the senses' two rings cover (%d)" % widest)
	# Never "nobody near" while someone it could fight is in its range, even
	# after characters moved a step or two since the rebuild.
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var never_wrong := true
	var asleep := 0
	for layout in range(8):
		var lw = senses_world(rng, 96)
		for id in lw.entities:
			var c = lw.entities[id]
			if c.kind == "npc":
				c.aggro_range = rng.randi_range(0, 9)
				c.threat.clear()
				c.target_id = -1
		Senses.rebuild(lw)
		for id in lw.entities:
			var c = lw.entities[id]
			if c.kind != "npc" and rng.randf() < 0.5:
				c.pos += Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1)) * rng.randi_range(1, 2) / 2
		for id in lw.entities:
			var e = lw.entities[id]
			if e.kind != "npc" or not e.alive:
				continue
			var someone := false
			for jd in lw.entities:
				var c = lw.entities[jd]
				if c == e or not c.alive or lw.distance(c.pos, e.pos) > e.aggro_range:
					continue
				if c.kind != "npc" or (e.faction != "" and c.faction != ""):
					someone = true
			var near: bool = Senses.anyone_near(lw, e)
			if someone and not near:
				never_wrong = false
			if not near:
				asleep += 1
	check(never_wrong and asleep > 0, "the senses never sleep a creature with someone in its range (%d slept)" % asleep)
	# The far case: at the edge of its bucket, sight 9, someone 9 tiles off
	# in the bucket beyond the first ring; and someone who stepped in from
	# two buckets off after the rebuild.
	var ew = dormant_world()
	var watcher = ew.spawn_npc("wolf", Vector2i(15, 15))
	watcher.aggro_range = 9
	ew.occupancy.erase(ew.player.pos)
	ew.player.pos = Vector2i(24, 15)
	ew.occupancy[ew.player.pos] = ew.player.id
	Senses.rebuild(ew)
	check(Senses.anyone_near(ew, watcher), "sight 9 at a bucket's edge reaches the bucket beyond")
	ew.player.pos = Vector2i(33, 15)
	Senses.rebuild(ew)
	ew.player.pos = Vector2i(31, 15)
	watcher.pos = Vector2i(23, 15)
	check(Senses.anyone_near(ew, watcher), "and finds someone who moved toward it since the rebuild")
	# Thirty tiles from anyone: no thinking; it falls asleep where it stands
	# (docs/SPEED.md S3: nobody is near to see it wander).
	var w = dormant_world()
	var wolf = w.spawn_npc("wolf", Vector2i(40, 40))
	var start: Vector2i = wolf.pos
	w.profile = true
	w.prof = {}
	var moved := false
	var kept_home := true
	for i in range(200):
		w.step()
		if wolf.pos != start:
			moved = true
		if w.distance(wolf.pos, wolf.home) > World.WANDER_RADIUS:
			kept_home = false
	check(int(w.prof.get("n:ai", 0)) == 0, "a wolf thirty tiles from anyone does not think (%d)" % int(w.prof.get("n:ai", 0)))
	check(kept_home and w.zones[w.map.name]["asleep"].has(wolf.id), "it falls asleep near home (S3)")
	# Someone walks up to six tiles: it wakes and attacks.
	var p = w.player
	w.occupancy.erase(p.pos)
	p.pos = wolf.pos + Vector2i(6, 0)
	w.occupancy[p.pos] = p.id
	var hp_before: int = p.hp
	for i in range(300):
		w.step()
		if p.hp < hp_before:
			break
	check(wolf.target_id == p.id and p.hp < hp_before, "a character six tiles away wakes it, and it attacks")
	# Two soldiers of opposing sides, no character near: they find each other.
	var sw = dormant_world()
	var knight = sw.spawn_npc("concord_patrol", Vector2i(40, 40))
	var raider = sw.spawn_npc("ember_raider", Vector2i(45, 40))
	var hurt := false
	for i in range(400):
		sw.step()
		if knight.hp < knight.max_hp or raider.hp < raider.max_hp:
			hurt = true
			break
	check(hurt and (knight.target_id == raider.id or raider.target_id == knight.id), "two opposing soldiers alone still find each other and fight")
	# A gaze under way is never cut short by sleep.
	var gw = dormant_world()
	var r = gw.player
	var looker = gw.spawn_npc("adder", r.pos + Vector2i(3, 0))
	looker.abilities = ["stone_gaze"]
	looker.target_id = r.id
	gw._use_abilities(looker, r)
	check(not looker.gaze.is_empty() and not gw._dormant(looker), "a creature gathering a gaze is awake")
	for i in range(int(Data.CREATURE_SPELLS["stone_gaze"]["warn"]) + 2):
		gw.step()
	check(looker.gaze.is_empty() and r.effects.has("stone"), "and its gaze lands")
	# Nobody near, nothing under way: asleep; a grudge wakes it.
	var lone = gw.spawn_npc("wolf", Vector2i(50, 50))
	Senses.rebuild(gw)
	check(gw._dormant(lone), "alone with nothing to do, it sleeps")
	lone.threat[r.id] = 100
	check(not gw._dormant(lone), "a grudge keeps it awake")


## docs/AI.md H1: friendly spells land on a friend of the same side in
## reach and sight, else on the caster; healing draws the fighters' threat.
func test_friendly_spells() -> void:
	var w = new_char("cleric")
	var p = w.player
	raise_to(p, 10)
	p.learned.append_array(["mend", "greater_mend", "purify"])  # bought (ITEMS I7)
	var friend = adventurer_at(w, Vector2i(9, 5), "warrior", 10, "concord")
	friend.hp = 10
	var mana0: int = p.mana
	check(w.try_cast(p, "mend", friend.pos) and friend.hp > 10 and p.mana == mana0 - 15, "a cleric mends a friend of its side four tiles away, and pays the mana")
	check(w.events.filter(func(ev): return ev["type"] == "heal" and ev.get("from", Vector2i(-1, -1)) == p.pos).size() == 1, "the heal is shown coming from the healer")
	# Another side, a ghost, a creature: the spell falls back on the caster.
	var other = adventurer_at(w, Vector2i(5, 9), "warrior", 10, "host")
	other.hp = 10
	p.hp = p.max_hp - 30
	p.cast_at = 0
	check(w.try_cast(p, "mend", other.pos) and other.hp == 10 and p.hp > p.max_hp - 30, "one of another side is not healed: the caster is")
	var wolf = w.spawn_npc("wolf", Vector2i(2, 5))
	wolf.hp = 5
	p.cast_at = 0
	w.try_cast(p, "mend", wolf.pos)
	check(wolf.hp == 5, "nor a creature")
	friend.ghost = true
	friend.hp = 10
	p.cast_at = 0
	w.try_cast(p, "mend", friend.pos)
	check(friend.hp == 10, "nor a ghost")
	friend.ghost = false
	# Out of reach or out of sight: refused, nothing spent.
	w.occupancy.erase(friend.pos)
	friend.pos = Vector2i(12, 5)
	w.occupancy[friend.pos] = friend.id
	p.cast_at = 0
	mana0 = p.mana
	check(not w.try_cast(p, "mend", friend.pos) and p.mana == mana0 and friend.hp == 10, "a friend seven tiles away is out of reach")
	w.occupancy.erase(friend.pos)
	friend.pos = Vector2i(9, 5)
	w.occupancy[friend.pos] = friend.id
	w.map.set_tile(Vector2i(7, 5), Tiles.WALL)
	check(not w.try_cast(p, "mend", friend.pos) and p.mana == mana0 and friend.hp == 10, "nor through a wall")
	w.map.set_tile(Vector2i(7, 5), Tiles.GRASS)
	# An empty tile: the caster.
	p.hp = p.max_hp - 30
	check(w.try_cast(p, "mend", Vector2i(3, 3)) and p.hp > p.max_hp - 30, "aimed at nobody, it heals the caster")
	# In town too.
	w.map.safe_rect = Rect2i(0, 0, 14, 14)
	check(w.map.is_safe(friend.pos), "(the ground is a town)")
	p.cast_at = 0
	check(w.try_cast(p, "mend", friend.pos) and friend.hp > 10, "healing a friend works inside a town")
	w.map.safe_rect = Rect2i(0, 0, 0, 0)
	# A wolf fighting the friend turns some of its anger on the healer.
	var biter = w.spawn_npc("wolf", Vector2i(10, 6))
	biter.threat[friend.id] = 1000
	friend.hp = 10
	p.cast_at = 0
	w.try_cast(p, "mend", friend.pos)
	check(int(biter.threat.get(p.id, 0)) > 0, "a wolf fighting the friend gains threat on the healer")
	# A level 1 cleric cannot cast Greater Mend on anyone.
	var young = new_char("cleric")
	var mate = adventurer_at(young, Vector2i(7, 5), "warrior", 3, "concord")
	mate.hp = 5
	check(not young.try_cast(young.player, "greater_mend", mate.pos) and mate.hp == 5, "a level 1 cleric cannot cast Greater Mend on anyone")
	# An adventurer cleric heals a hurt friend of its side nearby, and you
	# hear about it when it is you.
	var aw = open_world()
	var healer = adventurer_at(aw, Vector2i(5, 8), "cleric", 12, "concord", {"loyal": 1.0})
	var hurt = adventurer_at(aw, Vector2i(8, 8), "warrior", 12, "concord")
	hurt.hp = hurt.max_hp / 4
	var before: int = hurt.hp
	friend_look_tick(aw, healer)
	Reasoner.think(aw, healer)
	check(hurt.hp > before, "an adventurer cleric heals a hurt adventurer of its side")
	aw.player.hp = aw.player.max_hp / 4
	aw.player.side = "concord"
	healer.cast_at = 0
	aw.events.clear()
	# A new tick: the senses see who is hurt as each tick begins.
	friend_look_tick(aw, healer, 1)
	Senses.rebuild(aw)
	Reasoner.think(aw, healer)
	check(aw.events.filter(func(ev): return ev["type"] == "info" and str(ev["text"]).contains("mends you")).size() == 1, "and you are told when it mends you")
	# It heals itself when hurt (before H1 clerics never did).
	healer.hp = healer.max_hp / 2
	healer.cast_at = 0
	before = healer.hp
	Reasoner.think(aw, healer)
	check(healer.hp > before, "a hurt adventurer cleric heals itself")


## docs/AI.md H2: cures, learned spells, scrolls, casting while held.
func test_cures() -> void:
	var w = new_char("cleric")
	var p = w.player
	raise_to(p, 12)
	p.learned.append_array(["mend", "greater_mend", "purify"])  # bought (ITEMS I7)
	p.skills["magic"] = 50  # the Magic their gates ask (SPELLS S0)
	p.inventory["scroll_cure_poison"] = 1
	check(w.use_item(p, "scroll_cure_poison") and p.learned.has("cure_poison") and int(p.inventory.get("scroll_cure_poison", 0)) == 0, "a cleric reads the scroll and learns Cure Poison")
	# 1. Poison cured.
	w.apply_effect(p, "poisoned", 200, 5)
	p.effect_source["poisoned"] = p.id
	var mana0: int = p.mana
	check(w.try_cast(p, "cure_poison", p.pos), "Cure Poison is cast")
	check(not p.effects.has("poisoned") and not p.effect_power.has("poisoned") and not p.effect_source.has("poisoned"), "the poison is gone from every table")
	check(p.mana == mana0 - 12 and w.tick < p.cast_at, "the mana and the cooldown are spent")
	var hp0: int = p.hp
	for i in range(40):
		w.step()
	check(p.hp >= hp0, "no more poison damage arrives")
	# 2. Nothing to cure.
	p.cast_at = 0
	mana0 = p.mana
	check(not w.try_cast(p, "cure_poison", p.pos) and p.mana == mana0, "with nothing to cure it is refused, nothing spent")
	# 3. Purify on a friend.
	var friend = adventurer_at(w, Vector2i(8, 5), "warrior", 10, "concord")
	w.apply_effect(friend, "bleeding", 200, 3)
	w.apply_effect(friend, "burning", 200, 6)
	friend.hp = friend.max_hp / 2
	var fh: int = friend.hp
	check(w.try_cast(p, "purify", friend.pos) and not friend.effects.has("bleeding") and not friend.effects.has("burning") and friend.hp > fh,
		"Purify ends bleeding and burning on a friend and heals it")
	friend.hp = friend.max_hp
	p.cast_at = 0
	mana0 = p.mana
	check(not w.try_cast(p, "purify", friend.pos) and p.mana == mana0, "on a healthy friend with nothing to cure it is refused")
	friend.hp = friend.max_hp - 40
	check(w.try_cast(p, "purify", friend.pos) and friend.hp > friend.max_hp - 40, "on a hurt friend with nothing to cure it heals")
	# 4. Only a cleric has Purify; Release comes from a scroll.
	var mw = new_char("mage")
	var mage = mw.player
	raise_to(mage, 10)
	mage.skills["magic"] = 50  # Release asks Magic 45 (SPELLS S0)
	check(not mw.try_cast(mage, "purify", mage.pos), "a mage cannot cast Purify")
	mw.apply_effect(mage, "rooted", 100)
	check(not mw.try_cast(mage, "release", mage.pos), "nor Release before reading the scroll")
	mage.inventory["scroll_release"] = 2
	check(mw.use_item(mage, "scroll_release") and mage.learned.has("release"), "the mage reads the Scroll of Release")
	mage.item_at = 0
	check(not mw.use_item(mage, "scroll_release") and int(mage.inventory["scroll_release"]) == 1, "reading it twice is refused, and the scroll kept")
	check(mw.try_cast(mage, "release", mage.pos) and not mage.effects.has("rooted"), "then Release frees it")
	var text: String = JSON.stringify(mw.save_state())
	var mw2 = new_char("mage")
	mw2.load_state(JSON.parse_string(text))
	check(mw2.player.learned.has("release"), "what it learned survives a save")
	check(mw2.set_hot(mw2.player, 3, "spell", "release") and not mw2.set_hot(mw2.player, 4, "spell", "cure_poison"), "a learned spell goes on a quick slot; an unlearned one does not")
	# 5. Who may read the scroll.
	var ww = new_char("warrior")
	raise_to(ww.player, 20)
	ww.player.inventory["scroll_release"] = 1
	check(not ww.use_item(ww.player, "scroll_release") and int(ww.player.inventory["scroll_release"]) == 1, "a warrior cannot read it, and keeps it")
	var low = new_char("mage")
	raise_to(low.player, 5)
	low.player.skills["magic"] = 44
	low.player.inventory["scroll_release"] = 1
	check(not low.use_item(low.player, "scroll_release") and not low.player.learned.has("release"), "a mage with Magic 44 is refused (Release asks 45)")
	# 6. Released while paralysed, then steadied; nothing else through a hold.
	mage.cast_at = 0
	mw.apply_effect(mage, "paralysed", 60)
	check(mw.try_cast(mage, "release", mage.pos) and not mage.effects.has("paralysed") and mw.has_effect(mage, "steadied"), "a paralysed mage that knows Release frees itself, and is steadied")
	mage.effects.erase("steadied")
	mage.cast_at = 0
	mw.apply_effect(mage, "paralysed", 60)
	check(not mw.try_cast(mage, "spark", mage.pos + Vector2i(1, 0)), "but cannot cast Spark while paralysed")
	# 7. Dazed: nothing works.
	mage.effects.clear()
	mw.apply_effect(mage, "dazed", 20)
	mw.apply_effect(mage, "rooted", 60)
	check(not mw.try_cast(mage, "release", mage.pos), "a dazed mage cannot cast Release")
	mw.apply_effect(mage, "paralysed", 60)
	check(not mw.try_cast(mage, "release", mage.pos), "nor one both paralysed and dazed")
	# 8. A cleric frees a rooted friend; not another side; not through a wall.
	p.learned.append("release")
	p.cast_at = 0
	w.occupancy.erase(friend.pos)
	friend.pos = Vector2i(9, 5)
	w.occupancy[friend.pos] = friend.id
	w.apply_effect(friend, "rooted", 100)
	check(w.try_cast(p, "release", friend.pos) and not friend.effects.has("rooted"), "a cleric frees a rooted friend four tiles away")
	var enemy = adventurer_at(w, Vector2i(5, 9), "warrior", 10, "host")
	w.apply_effect(enemy, "rooted", 100)
	p.cast_at = 0
	check(not w.try_cast(p, "release", enemy.pos) and enemy.effects.has("rooted"), "not one of another side")
	w.apply_effect(friend, "rooted", 100)
	w.map.set_tile(Vector2i(7, 5), Tiles.WALL)
	p.cast_at = 0
	check(not w.try_cast(p, "release", friend.pos) and friend.effects.has("rooted"), "not through a wall")
	w.map.set_tile(Vector2i(7, 5), Tiles.GRASS)
	# 9. Released from a gladiator's paralysis: steadied, cannot be paralysed again at once.
	friend.effects.clear()
	w.apply_effect(friend, "paralysed", 60)
	p.cast_at = 0
	w.try_cast(p, "release", friend.pos)
	check(not friend.effects.has("paralysed") and not w.apply_effect(friend, "paralysed", 60), "released, a warrior cannot be paralysed again while steadied")
	# 11. Adventurer clerics cure themselves and their friends.
	var aw = open_world()
	# Level 30: Magic enough for Purify (25) as adventurers train it (SPELLS S0).
	var cleric = adventurer_at(aw, Vector2i(5, 8), "cleric", 30, "concord", {"loyal": 1.0})
	aw.apply_effect(cleric, "poisoned", 200, 5)
	# Between the heal's 60% and the cure's 70%: under 60% it heals first.
	cleric.hp = int(cleric.max_hp * 0.65)
	Reflexes.spells(aw, cleric)
	check(not cleric.effects.has("poisoned"), "an adventurer cleric cures its own poison under 70% health")
	var mate = adventurer_at(aw, Vector2i(8, 8), "warrior", 12, "concord")
	aw.apply_effect(mate, "bleeding", 200, 3)
	mate.hp = mate.max_hp / 2 + 5
	cleric.hp = cleric.max_hp
	cleric.cast_at = 0
	friend_look_tick(aw, cleric)
	Senses.rebuild(aw)
	Reflexes.spells(aw, cleric)
	check(not mate.effects.has("bleeding"), "and purifies a bleeding friend")
	# 12. The tables.
	for id in Data.SPELLS:
		if Data.SPELLS[id].get("learned", false):
			for c in Data.CLASSES:
				check(not Data.CLASSES[c]["spells"].has(id), "%s is learned, never a class's (%s)" % [id, c])
	for id in Data.ITEMS:
		if Data.ITEMS[id].has("teaches"):
			check(Data.SPELLS.has(Data.ITEMS[id]["teaches"]), "%s teaches a real spell" % id)


## docs/AI.md H3: warrior spells, paid in health and stamina.
func test_warrior_spells() -> void:
	var w = new_char("warrior")
	var p = w.player
	raise_to(p, 8)
	var magic0: int = int(p.skills.get("magic", 0))
	var practice0_d: Dictionary = p.practice.duplicate()
	var survival0: int = int(p.practice.get("survival", 0))
	w.apply_effect(p, "paralysed", 60)
	var hp0: int = p.hp
	var price: int = maxi(1, p.max_hp * 10 / 100)
	check(w.try_cast(p, "break_free", p.pos), "a paralysed level 8 warrior breaks free")
	check(not p.effects.has("paralysed") and w.has_effect(p, "steadied"), "it is free, and steadied")
	check(p.hp == hp0 - price and p.sta == p.max_sta - 25, "for a tenth of its health and 25 stamina")
	# R8: the stamina it costs is a practice of Survival, and nothing else is practised.
	var practice_now: Dictionary = p.practice.duplicate()
	practice_now.erase("survival")
	var practice_was: Dictionary = practice0_d.duplicate()
	practice_was.erase("survival")
	check(w.tick >= p.cast_at and int(p.skills.get("magic", 0)) == magic0 and str(practice_now) == str(practice_was) and int(p.practice.get("survival", 0)) > survival0, "with no cast cooldown and no Magic practice (Survival practised)")
	# Twice in a row: the second waits 200 ticks.
	w.apply_effect(p, "rooted", 60)
	check(not w.try_cast(p, "break_free", p.pos) and p.effects.has("rooted"), "a second Break Free at once is refused")
	w.tick += 200
	p.sta = p.max_sta
	check(w.try_cast(p, "break_free", p.pos) and not p.effects.has("rooted"), "after 200 ticks it works again")
	# Poison, bleeding, burning at once.
	w.tick += 200
	p.effects.clear()
	w.apply_effect(p, "poisoned", 100, 5)
	w.apply_effect(p, "bleeding", 100, 3)
	w.apply_effect(p, "burning", 100, 6)
	p.sta = p.max_sta
	check(w.try_cast(p, "break_free", p.pos) and not p.effects.has("poisoned") and not p.effects.has("bleeding") and not p.effects.has("burning"), "poison, bleeding and burning go at once")
	# The price is never paid with its life; tired, nothing.
	w.tick += 200
	w.apply_effect(p, "rooted", 60)
	p.hp = price
	p.sta = p.max_sta
	check(not w.try_cast(p, "break_free", p.pos) and p.hp == price and p.sta == p.max_sta, "with health at or under the price it is refused")
	p.hp = p.max_hp
	p.sta = 10
	check(not w.try_cast(p, "break_free", p.pos) and p.sta == 10, "too tired: refused")
	p.sta = p.max_sta
	p.effects.clear()
	check(not w.try_cast(p, "break_free", p.pos) and p.sta == p.max_sta, "nothing to shake off: refused, nothing spent")
	w.apply_effect(p, "paralysed", 60)
	w.apply_effect(p, "dazed", 20)
	check(not w.try_cast(p, "break_free", p.pos), "dazed: refused")
	p.effects.clear()
	# Aimed at a friend, it still acts on the caster only.
	var mate = adventurer_at(w, Vector2i(6, 5), "warrior", 10, "concord")
	w.apply_effect(mate, "rooted", 100)
	w.apply_effect(p, "rooted", 100)
	check(w.try_cast(p, "break_free", mate.pos) and not p.effects.has("rooted") and mate.effects.has("rooted"), "aimed at a friend, Break Free frees only the caster")
	# Frenzy: blows a quarter quicker for 200 ticks.
	raise_to(p, 12)
	p.effects.clear()
	var dummy = w.spawn_npc("wolf", p.pos + Vector2i(0, 1))
	dummy.max_hp = 100000
	dummy.hp = dummy.max_hp
	p.heading = Vector2i(0, 1)
	p.attack_at = 0
	w.try_attack(p)
	var usual: int = w.cooldown_left(p, "attack")
	check(w.try_cast(p, "frenzy", p.pos) and w.has_effect(p, "frenzy"), "Frenzy starts")
	check(not w.try_cast(p, "frenzy", p.pos), "a second Frenzy while it runs is refused")
	p.attack_at = 0
	w.try_attack(p)
	check(w.cooldown_left(p, "attack") == int(round(usual * float(Data.EFFECTS["frenzy"]["haste"]))), "the next blow comes as much sooner as Frenzy's haste says (%d against %d)" % [w.cooldown_left(p, "attack"), usual])
	var text: String = JSON.stringify(w.save_state())
	var w2 = new_char("warrior")
	w2.load_state(JSON.parse_string(text))
	check(w2.has_effect(w2.player, "frenzy") and int(w2.player.spell_ready.get("frenzy", 0)) == int(p.spell_ready["frenzy"]), "a running Frenzy and the techniques' cooldowns survive a save")
	for i in range(201):
		w.step()
	p.attack_at = 0
	p.sta = p.max_sta
	w.try_attack(p)
	check(not w.has_effect(p, "frenzy") and w.cooldown_left(p, "attack") == usual, "after 200 ticks the blows are back to their pace")
	# The same for a hunter's shots.
	var hw = new_char("hunter")
	var h = hw.player
	raise_to(h, 12)
	h.equipment["weapon"] = "short_bow"
	h.inventory["arrow"] = 50
	var mark = hw.spawn_npc("wolf", h.pos + Vector2i(3, 0))
	mark.max_hp = 100000
	mark.hp = mark.max_hp
	hw.try_shoot(h, mark.pos)
	var shot_cd: int = hw.cooldown_left(h, "attack")
	hw.try_cast(h, "frenzy", h.pos)
	h.attack_at = 0
	hw.try_shoot(h, mark.pos)
	check(hw.cooldown_left(h, "attack") == int(round(shot_cd * float(Data.EFFECTS["frenzy"]["haste"]))), "Frenzy quickens a hunter's shots too (%d against %d)" % [hw.cooldown_left(h, "attack"), shot_cd])
	# Who has them.
	for c in ["warrior", "hunter", "gladiator"]:
		check(Data.CLASSES[c]["spells"].has("break_free") and Data.CLASSES[c]["spells"].has("frenzy"), "%s has Break Free and Frenzy" % c)
	for c in ["paladin", "mage", "cleric", "assassin", "wanderer"]:
		check(not Data.CLASSES[c]["spells"].has("break_free") and not Data.CLASSES[c]["spells"].has("frenzy"), "%s has neither" % c)
	var young = new_char("warrior")
	raise_to(young.player, 7)
	young.apply_effect(young.player, "rooted", 60)
	check(not young.try_cast(young.player, "break_free", young.player.pos), "a level 7 warrior cannot cast Break Free")
	young.player.inventory["scroll_release"] = 1
	check(not young.use_item(young.player, "scroll_release"), "nor read the Scroll of Release")
	# An adventurer gladiator paralysed in a fight breaks free.
	var aw = open_world()
	var g = adventurer_at(aw, Vector2i(10, 10), "gladiator", 12, "concord")
	var foe = aw.spawn_npc("wolf", Vector2i(11, 10))
	foe.target_id = g.id
	aw.apply_effect(g, "paralysed", 60)
	Senses.rebuild(aw)
	Reflexes.spells(aw, g)
	check(not g.effects.has("paralysed"), "an adventurer gladiator paralysed in a fight breaks free")


## docs/AI.md G1: a beast does not start on a character ten levels above it.
func test_level_gap() -> void:
	var w = open_world()
	var p = w.player
	raise_to(p, 20)
	var rat = w.spawn_npc("rat", p.pos + Vector2i(1, 0))
	for i in range(200):
		w.step()
	check(rat.target_id == -1 and rat.threat.is_empty(), "a level 1 rat beside a level 20 character leaves it alone")
	check(w.ignores(rat, p), "(and the view can tell)")
	# Struck, it fights back.
	p.heading = rat.pos - p.pos
	p.skills["melee"] = 0
	rat.max_hp = 100000
	rat.hp = rat.max_hp
	var struck := false
	for i in range(200):
		if w.tick >= p.attack_at:
			var before: int = rat.hp
			w.try_attack(p)
			if rat.hp < before:
				struck = true
		w.step()
		if struck and rat.target_id == p.id:
			break
	check(struck and rat.target_id == p.id, "struck, it turns on the character")
	# The same rat goes for a level 5 one at once.
	var lw = open_world()
	raise_to(lw.player, 5)
	var rat2 = lw.spawn_npc("rat", lw.player.pos + Vector2i(1, 0))
	for i in range(Data.DECISION_TICKS * 2 + 1):
		lw.step()
	check(rat2.target_id == lw.player.id, "a level 5 character is attacked")
	# The gap: 9 is attacked, 10 is not.
	var gw = open_world()
	var beast = gw.spawn_npc("wolf", Vector2i(10, 10))
	beast.level = 10
	var nine = adventurer_at(gw, Vector2i(12, 12), "warrior", 19, "concord")
	var ten = adventurer_at(gw, Vector2i(14, 14), "warrior", 20, "concord")
	check(not gw.ignores(beast, nine) and gw.ignores(beast, ten), "a level 10 beast starts on a level 19 character, not a level 20")
	beast.boss = true
	check(not gw.ignores(beast, ten), "a boss starts on anyone")
	beast.boss = false
	var soldier = gw.spawn_npc("concord_patrol", Vector2i(3, 3))
	var enemy = adventurer_at(gw, Vector2i(4, 3), "warrior", 50, "host")
	check(not gw.ignores(soldier, enemy), "a soldier starts on an enemy of any level")
	soldier.threat.clear()
	for i in range(Data.DECISION_TICKS * 2 + 1):
		gw.step()
	check(soldier.target_id == enemy.id, "and does")
	# Two in range: the rat goes for the weak one.
	var tw = open_world()
	raise_to(tw.player, 30)
	var weak = adventurer_at(tw, Vector2i(9, 5), "warrior", 5, "concord")
	var rat3 = tw.spawn_npc("rat", Vector2i(7, 5))
	# One decision, with nobody else moving (a level 5 warrior kills a rat fast).
	# Its turn by the zone's own clock (docs/SPEED.md S5).
	tw.ztick = (tw.ztick / tw.decision_steps() + 1) * tw.decision_steps() - rat3.id % tw.decision_steps()
	Senses.rebuild(tw)
	check(tw._choose_target(rat3) == weak and not rat3.threat.has(tw.player.id), "with a level 5 and a level 30 character in range, the rat goes for the level 5")


## docs/AI.md A4: the reasoner's table picks, row by row, what the old rules
## picked. One small scene per option; each asserts what won (e.mind["why"]).
func test_reasoner() -> void:
	# Hurt, attacked, no potions: it flees; with one potion it stands.
	var w = reasoner_world()
	var a = adventurer_at(w, Vector2i(10, 10), "warrior", 10, "concord", {"bold": 0.0})
	a.inventory.erase("red_potion")
	var wolf = w.spawn_npc("wolf", Vector2i(11, 10))
	wolf.target_id = a.id
	a.hp = int(a.max_hp * 0.2)
	check(why_of(w, a) == "flee" and a.activity == "flee", "hurt, attacked and out of potions: flee")
	a.inventory["red_potion"] = 1
	a.activity = ""
	check(why_of(w, a) == "defend" and a.activity == "fight" and a.target_id == wolf.id, "the same with one potion: defend, against the wolf on it")
	# Its target still in reach: it keeps fighting it.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(10, 10), "warrior", 10)
	var far_wolf = w.spawn_npc("wolf", Vector2i(13, 10))
	a.target_id = far_wolf.id
	check(why_of(w, a) == "keep_fighting" and a.target_id == far_wolf.id, "a target alive and in reach: keep_fighting")
	# On its way to town: it keeps going.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(10, 10), "warrior", 10)
	a.activity = "town"
	a.errand = "merchant"
	check(why_of(w, a) == "keep_errand" and a.activity == "town", "on a town errand: keep_errand, still in town")
	# A team (T1 replaced A4's leader_fight and follow): the team's focus,
	# then its place behind the leader.
	w = reasoner_world()
	var leader = adventurer_at(w, Vector2i(10, 10), "warrior", 10)
	a = adventurer_at(w, Vector2i(10, 8), "mage", 10)
	var gid: int = Group.form(w, leader, a)
	var its_wolf = w.spawn_npc("wolf", Vector2i(16, 16))
	leader.target_id = its_wolf.id
	Group.update(w, w.groups[gid])
	check(why_of(w, a) == "team_fight" and a.target_id == its_wolf.id, "the leader fights: team_fight, against the team's focus")
	# A front fighter's own option (T4), the same test, above it.
	var fronter = adventurer_at(w, Vector2i(12, 8), "warrior", 10)
	Group.join(w, gid, fronter)
	check(why_of(w, fronter) == "team_fight_front" and fronter.target_id == its_wolf.id, "a front teammate: team_fight_front, against the same focus")
	Group.leave(w, fronter, "dismissed")
	w.occupancy.erase(fronter.pos)
	w.entities.erase(fronter.id)
	leader.target_id = -1
	w.occupancy.erase(its_wolf.pos)
	w.entities.erase(its_wolf.id)
	Group.update(w, w.groups[gid])
	w.occupancy.erase(a.pos)
	a.pos = Vector2i(17, 10)
	w.occupancy[a.pos] = a.id
	a.target_id = -1
	a.activity = ""
	check(why_of(w, a) == "team_follow" and a.activity == "follow", "away from its place behind the leader: team_follow")
	# A friend of its side under attack: it helps.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(5, 8), "warrior", 10)
	var friend = stand_in(w, Vector2i(9, 9), "concord")
	var biter = w.spawn_npc("wolf", Vector2i(10, 9))
	biter.target_id = friend.id
	check(why_of(w, a) == "assist" and a.target_id == biter.id, "a friend bitten nearby: assist, against the biter")
	# Hurt and calm: it rests; still under 85% while resting, it keeps resting.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(10, 10), "warrior", 10)
	a.hp = int(a.max_hp * 0.5)
	check(why_of(w, a) == "rest" and a.activity == "rest", "under 60% health and calm: rest")
	a.hp = int(a.max_hp * 0.7)
	check(why_of(w, a) == "keep_resting" and a.activity == "rest", "resting at 70%: keep_resting")
	a.hp = a.max_hp
	check(why_of(w, a) == "roam", "healed: back to roaming")
	# A caster low on mana meditates; one already meditating stays put.
	w = reasoner_world()
	var c = adventurer_at(w, Vector2i(10, 10), "cleric", 10)
	c.mana = 0
	c.last_fight = w.tick - Data.CALM_TICKS
	check(why_of(w, c) == "meditate" and c.activity == "rest" and c.meditating, "a caster under a third of its mana: meditate (it sits down)")
	a = adventurer_at(w, Vector2i(14, 14), "warrior", 10)
	a.activity = "loot"
	a.meditating = true
	check(why_of(w, a) == "keep_meditating" and a.activity == "loot", "meditating: keep_meditating, nothing changed")
	# A weak enemy alone nearby, and the odds look good: it picks a fight.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(10, 10), "warrior", 30, "concord", {"bold": 1.0})
	var weakling = adventurer_at(w, Vector2i(13, 10), "warrior", 1, "host")
	check(why_of(w, a) == "pick_fight" and a.target_id == weakling.id, "a lone weak enemy near: pick_fight, against it")
	# Far from home: it goes back.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(10, 10), "warrior", 10)
	a.home = Vector2i(40, 10)
	a.target_id = 999
	check(why_of(w, a) == "go_home" and a.activity == "return" and a.target_id == -1, "beyond its roaming radius: go_home, target forgotten")
	# Gold on the ground nearby: it loots it.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(10, 10), "warrior", 10)
	w.drop_on_ground(Vector2i(12, 10), "", 0, 30)
	check(why_of(w, a) == "loot" and a.activity == "loot" and a.loot_at == Vector2i(12, 10), "a pile near: loot, at its tile")
	# A creature of its level near: it hunts it.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(5, 10), "warrior", 3)
	var prey = w.spawn_npc("wolf", Vector2i(12, 10))
	check(why_of(w, a) == "hunt" and a.target_id == prey.id, "prey of its level near: hunt, against it")
	# Nothing at all: it roams.
	w = reasoner_world()
	a = adventurer_at(w, Vector2i(10, 10), "warrior", 10)
	check(why_of(w, a) == "roam" and a.activity == "roam" and a.target_id == -1, "nothing to do: roam")
	# In a town, out of potions with gold: off to the merchant, in its queue.
	var m = MapLoader.load_file("res://maps/valemoor.json")
	var tw = World.new(7, m)
	tw.spawn_player(m.safe_rect.position + Vector2i(1, 1), "warrior")
	tw.populate()
	var gate: Vector2i = tw.town_spots()["gate"][0]
	a = adventurer_at(tw, tw._free_near(gate + Vector2i(0, -3)), "warrior", 8)
	a.inventory["red_potion"] = 0
	a.gold = 600
	check(why_of(tw, a) == "town" and a.activity == "town" and tw.spot_queue("merchant").has(a.id), "short of potions in town: town, in the merchant's queue")
	# A faction event the loyal answer.
	var ew = marches_world()
	ew.tick = ew.next_event if ew.next_event > 0 else 0
	Events.start(ew, "border")
	clear_squad(ew)
	var r: Rect2i = Events.rect_of(ew)
	a = adventurer_at(ew, ew._free_near(r.position + Vector2i(-8, 0)), "warrior", 30, "concord", {"loyal": 1.0})
	check(why_of(ew, a) == "event" and a.activity == "event", "a faction event here: event")
	# The why is saved with the adventurer.
	var saved: Dictionary = a.to_adventurer_dict()
	var back = adventurer_at(ew, ew._free_near(r.position + Vector2i(-10, 2)), "warrior", 30)
	back.load_mind(JSON.parse_string(JSON.stringify(saved["mind"])))
	check(str(back.mind.get("why", "")) == "event", "e.mind comes back from a save")


## docs/AI.md A4: the tables name only things that exist, and the
## adventurer's ranks are all different (so it makes the old choices).
func test_ai_tables() -> void:
	for profile in Profiles.PROFILES:
		for package in Profiles.PROFILES[profile]:
			check(Profiles.PACKAGES.has(package), "%s's package %s exists" % [profile, package])
	var bad: Array = []
	# The creatures' and townsfolk's packages (A5, A6) use their own inputs
	# and actions.
	var creature_packages: Array = Profiles.PROFILES["beast"] + Profiles.PROFILES["townsfolk"]
	for package in Profiles.PACKAGES:
		if package in creature_packages:
			continue
		for o in Profiles.PACKAGES[package]:
			var where: String = "%s/%s" % [package, o["name"]]
			if o["do"] != "" and (not ResourceLoader.exists("res://sim/ai/actions/%s.gd" % o["do"]) or not Reasoner.ACTIONS.has(o["do"])):
				bad.append(where + " action " + o["do"])
			if o.has("target") and not Inputs.new().has_method(o["target"]):
				bad.append(where + " target " + o["target"])
			if o.has("then") and not Effects.new().has_method(o["then"]):
				bad.append(where + " then " + o["then"])
			for cons in o["why"]:
				if not Inputs.new().has_method(cons[0]):
					bad.append(where + " input " + str(cons[0]))
				if not Curves.new().has_method(Curves.func_name(cons[1])) or not Reasoner.CURVE_CODES.has(cons[1]):
					bad.append(where + " curve " + str(cons[1]))
				for i in range(2, cons.size()):
					if typeof(cons[i]) == TYPE_STRING and not Inputs.new().has_method(cons[i]):
						bad.append(where + " parameter " + cons[i])
	check(bad.is_empty(), "every action, input, curve, target and effect named exists", ", ".join(bad))
	# Creatures (A5): every option's action and input exist, all on or off.
	var cbad: Array = []
	for package in creature_packages:
		for o in Profiles.PACKAGES[package]:
			if not Reasoner.CREATURE_ACTIONS.has(o["do"]) or not ResourceLoader.exists("res://sim/ai/actions/%s.gd" % o["do"]):
				cbad.append("%s action %s" % [o["name"], o["do"]])
			for cons in o["why"]:
				if not CreatureInputs.new().has_method(cons[0]) or not str(cons[1]) in ["switch", "not"]:
					cbad.append("%s input %s %s" % [o["name"], cons[0], cons[1]])
	check(cbad.is_empty(), "the creatures' and townsfolk's options name actions and inputs that exist, all on or off", ", ".join(cbad))
	var no_profile: Array = []
	for template in Data.NPCS:
		if not Profiles.PROFILES.has(str(Data.NPCS[template].get("ai", "beast"))):
			no_profile.append(template)
	check(no_profile.is_empty(), "every creature template's profile exists", ", ".join(no_profile))
	var kinds_missing: Array = []
	for kind in ["fury", "gaze", "charge", "rain", "rally", "pull", "pounce"]:
		if not Abilities.KINDS.has(kind) or not ResourceLoader.exists("res://sim/ai/actions/ability_%s.gd" % kind):
			kinds_missing.append(kind)
	check(kinds_missing.is_empty(), "each of the seven chosen ability kinds has its action file", ", ".join(kinds_missing))
	check(int(Profiles.SETTINGS["beast"]["every"]) == 1 and float(Profiles.SETTINGS["beast"]["inertia"]) == 1.0, "creatures decide every tick, with no inertia")
	var ranks := {}
	var dup: Array = []
	for package in Profiles.PROFILES["adventurer"]:
		for o in Profiles.PACKAGES[package]:
			if ranks.has(o["rank"]):
				dup.append("%s and %s" % [ranks[o["rank"]], o["name"]])
			ranks[o["rank"]] = o["name"]
	check(dup.is_empty(), "the adventurer's ranks are all different", ", ".join(dup))
	var opts: Array = Reasoner.options("adventurer")
	var sorted := true
	for i in range(1, opts.size()):
		if int(opts[i][Reasoner.O_RANK]) > int(opts[i - 1][Reasoner.O_RANK]):
			sorted = false
	check(sorted and opts.size() == ranks.size(), "compiled highest rank first, every option kept")
	for name in Reasoner.ACTIONS:
		check(str(Reasoner.ACTIONS[name].ACTIVITY) != "", "action %s writes an activity" % name)
	check(Curves.rising(0.5, 0.0, 1.0) == 0.5 and Curves.falling(0.25, 0.0, 1.0) == 0.75 and Curves.bell(1.0, 2.0, 2.0) == 0.5 \
			and Curves.below(0.2, 0.3, 0.0) == 1.0 and Curves.above(0.3, 0.3, 0.0) == 1.0 and Curves.not_(0.0, 0.0, 0.0) == 1.0,
		"the curves give the values of their formulas")


## docs/AI.md A4b: task lists. A failing step fails the list; "if" skips to
## after its "end"; the town trip is the old one, step for step.
func test_tasks() -> void:
	var w = reasoner_world()
	var a = adventurer_at(w, Vector2i(10, 10), "warrior", 10)
	a.mind["task"] = {"name": "test", "at": 0}
	check(Tasks.run(w, a, a.mind["task"], ["end", "no_such_step"]) == Act.FAILED and not a.mind.has("task"), "a list with a failing step fails, and is forgotten")
	a.gold = 0
	a.mind["task"] = {"name": "test", "at": 0}
	var r: int = Tasks.run(w, a, a.mind["task"], ["if:gold_to_bank", "no_such_step", "end", "wait:5"])
	check(r == Act.RUNNING and a.wait_until == w.tick + 5 and int(a.mind["task"]["at"]) == 3, "if: with nothing to bank skips to the step after its end")
	# The town trip: merchant, two seconds there, banker, two seconds, home.
	var m = MapLoader.load_file("res://maps/valemoor.json")
	var tw = World.new(7, m)
	tw.spawn_player(m.safe_rect.position + Vector2i(1, 1), "warrior")
	tw.populate()
	var spots: Dictionary = tw.town_spots()
	a = adventurer_at(tw, tw._free_near(spots["merchant"]["tile"] + Vector2i(0, 2)), "warrior", 8)
	a.home = a.pos
	a.inventory["red_potion"] = 0
	a.gold = 5000
	var done_before: int = a.errands_done
	var traded_at := -1
	var banker_at := -1
	var banked_at := -1
	var home_at := -1
	for t in range(3000):
		tw.step()
		if traded_at < 0 and int(a.inventory.get("red_potion", 0)) > 0:
			traded_at = tw.tick
		if banker_at < 0 and a.errand == "banker":
			banker_at = tw.tick
		if banked_at < 0 and a.errand == "banker" and a.wait_until > 0:
			banked_at = tw.tick
		if a.activity == "return" or (traded_at >= 0 and a.activity != "town"):
			home_at = tw.tick
			break
	check(traded_at >= 0 and banker_at - traded_at == 40, "it buys at the counter and stays two seconds (%d to %d)" % [traded_at, banker_at])
	check(banked_at > banker_at and a.gold <= 800, "then queues at the banker and banks its surplus (gold %d)" % a.gold)
	check(home_at - banked_at == 40 and a.errands_done == done_before + 2 and a.errand == "" and not a.mind.has("task"),
		"two seconds there, two errands done, and it heads home (%d, %d)" % [home_at - banked_at, a.errands_done - done_before])


## docs/AI.md A4b: memory. Each hook by its amount, a full list, the save,
## searching where a target was last seen, and hunting after a death.
func test_memory() -> void:
	var w = reasoner_world()
	var a = adventurer_at(w, Vector2i(5, 5), "warrior", 10)
	var b = adventurer_at(w, Vector2i(7, 5), "cleric", 10)
	var c = adventurer_at(w, Vector2i(9, 5), "warrior", 10)
	# Struck by a character (you): -60.
	var you = w.player
	w._damage(a, 1, you)
	check(Memory.value(a, you.id) == -60, "struck by a character, it notes -60 (%d)" % Memory.value(a, you.id))
	# Healed by a friend: +15.
	w._mend(b, a, 5)
	check(Memory.value(a, b.id) == 15, "healed by a friend, +15 (%d)" % Memory.value(a, b.id))
	# Two friends both fought a creature that dies: +10 each way; standing
	# near (50) does not count.
	var wolf = w.spawn_npc("wolf", Vector2i(10, 10))
	wolf.claimed_by = c.id
	wolf.threat = {c.id: 100, b.id: 300, a.id: 50}
	w._damage(wolf, wolf.hp, c)
	check(Memory.value(b, c.id) == 10 and Memory.value(c, b.id) == 10, "fought side by side, +10 each way (%d, %d)" % [Memory.value(b, c.id), Memory.value(c, b.id)])
	check(Memory.value(a, c.id) == 0, "only standing near does not count")
	# Saved under 30% health: +25 for the killer.
	var wolf2 = w.spawn_npc("wolf", Vector2i(12, 12))
	wolf2.target_id = a.id
	a.hp = a.max_hp / 5
	w._damage(wolf2, wolf2.hp, b)
	check(Memory.value(a, b.id) == 15 + 25, "saved under 30%% health, +25 for the killer (%d)" % Memory.value(a, b.id))
	# Its claimed creature killed by someone else: -20.
	var wolf3 = w.spawn_npc("wolf", Vector2i(14, 14))
	wolf3.claimed_by = c.id
	w._damage(wolf3, wolf3.hp, b)
	check(Memory.value(c, b.id) == 10 - 20, "its claim killed by someone else, -20 (%d)" % Memory.value(c, b.id))
	# A ninth person pushes out the one nearest zero.
	var full = adventurer_at(w, Vector2i(15, 2), "warrior", 10)
	var amounts := [50, -40, 30, 5, -70, 60, 90, -20]
	for i in range(amounts.size()):
		Memory.note(full, 1000 + i, amounts[i])
	Memory.note(full, 2000, -10)
	check(full.mind["people"].size() == 8 and Memory.value(full, 1003) == 0 and Memory.value(full, 2000) == -10, "a ninth pushes out the entry nearest zero")
	Memory.note(full, 1006, 50)
	check(Memory.value(full, 1006) == 100, "values stop at 100")
	# The save keeps it.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(full.to_adventurer_dict()["mind"]))
	var back = adventurer_at(w, Vector2i(16, 2), "warrior", 10)
	back.load_mind(saved)
	check(Memory.value(back, 1004) == -70 and Memory.value(back, 2000) == -10 and typeof(back.mind["people"]["1004"]) == TYPE_INT, "a save round trip keeps it")
	# Out of sight, it searches where it last saw its target, then gives up.
	var sw = reasoner_world()
	for y in range(3, 18):
		sw.map.set_tile(Vector2i(10, y), Tiles.WALL)
	var hunter = adventurer_at(sw, Vector2i(5, 10), "warrior", 10)
	var quarry = sw.spawn_npc("wolf", Vector2i(8, 10))
	hunter.target_id = quarry.id
	hunter.activity = "fight"
	Fight.tick(sw, hunter, hunter.mind)
	check(hunter.mind.has("last_seen") and int(hunter.mind["last_seen"][0]) == 8, "in sight, it notes where its target is")
	sw.occupancy.erase(quarry.pos)
	quarry.pos = Vector2i(12, 10)
	sw.occupancy[quarry.pos] = quarry.id
	var result := Act.RUNNING
	var went_right := true
	for i in range(60):
		sw.tick += 1
		sw.searches_left = Steer.SEARCHES_PER_TICK
		hunter.move_at = 0
		result = Fight.tick(sw, hunter, hunter.mind)
		if hunter.pos.y != 10:
			went_right = false
		if result != Act.RUNNING:
			break
	check(result == Act.FAILED and hunter.pos == Vector2i(8, 10) and hunter.target_id == -1 and went_right,
		"behind a wall, it walks to where it last saw it and gives up there (%s, %s)" % [hunter.pos, result])
	hunter.target_id = quarry.id
	hunter.mind["last_seen"] = [9, 9, sw.tick - Memory.SEARCH_TICKS - 1, quarry.id]
	check(Fight.tick(sw, hunter, hunter.mind) == Act.FAILED and hunter.target_id == -1, "and gives up after a while, wherever it is")
	# After dying here, it hunts only below its level for ten minutes.
	var dw = reasoner_world()
	var d = adventurer_at(dw, Vector2i(5, 10), "warrior", 5)
	var killer = dw.spawn_npc("wolf", Vector2i(6, 10))
	# Remembered is the level of what killed it (docs/FIXES.md F5).
	killer.level = 5
	dw._kill(d, killer)
	check(d.mind.has("died_at") and int(d.mind["died_at"]["level"]) == 5 and str(d.mind["died_at"]["zone"]) == dw.map.name, "its death is remembered: zone, level, tick")
	check(Memory.too_soon(dw, d, 5) and not Memory.too_soon(dw, d, 4), "there, nothing at its level or above")
	d.alive = true
	d.hp = d.max_hp
	dw.occupancy[d.pos] = d.id
	dw.occupancy.erase(killer.pos)
	dw.entities.erase(killer.id)
	var prey = dw.spawn_npc("wolf", Vector2i(10, 10))
	prey.level = 5
	check(why_of(dw, d) != "hunt", "a wolf of its level is left alone (%s)" % why_of(dw, d))
	prey.level = 4
	check(why_of(dw, d) == "hunt", "one below its level is hunted")
	prey.level = 5
	d.target_id = -1
	d.activity = ""
	dw.tick += Memory.DIED_TICKS
	var later: String = why_of(dw, d)
	check(later == "hunt", "ten minutes later, its level again (%s)" % later)
	# docs/FIXES.md F5: killed by a level 9 creature at level 10, it hunts
	# the level 6 one beside it, not the nearer level 9 (before, it picked
	# the level 9, was refused it, and hunted nothing).
	var fw = reasoner_world()
	var f = adventurer_at(fw, Vector2i(5, 10), "warrior", 10)
	var slayer = fw.spawn_npc("wolf", Vector2i(6, 10))
	slayer.level = 9
	fw._kill(f, slayer)
	check(int(f.mind["died_at"]["level"]) == 9, "it remembers the level that killed it, 9, not its own 10")
	f.alive = true
	f.hp = f.max_hp
	fw.occupancy[f.pos] = f.id
	fw.occupancy.erase(slayer.pos)
	fw.entities.erase(slayer.id)
	var strong = fw.spawn_npc("wolf", Vector2i(8, 10))
	strong.level = 9
	var weak = fw.spawn_npc("wolf", Vector2i(11, 10))
	weak.level = 6
	var chose: String = why_of(fw, f)
	check(chose == "hunt" and f.target_id == weak.id, "back at the spot, it hunts the level 6 and leaves the nearer level 9 (%s, target %d)" % [chose, f.target_id])
	check(Memory.level_cap(fw, f) == 8, "its cap there is 8 (%d)" % Memory.level_cap(fw, f))
	fw.tick += Memory.DIED_TICKS
	check(Memory.level_cap(fw, f) > 100, "ten minutes later, no cap")
	# Killed by itself (its own spell): its own level, as before.
	var own = adventurer_at(fw, Vector2i(5, 14), "warrior", 7)
	fw._kill(own, own)
	check(int(own.mind["died_at"]["level"]) == 7, "killed by itself, its own level")


## docs/AI.md T1: teams. Asking and the answers, who may team, a full team,
## no harm between teammates, following, the team's focus, crossing into
## another zone, saving, leaving when the session ends, logging out.
func test_teams() -> void:
	var w = team_world(30)
	var p = w.player
	# 1. A sociable one of your side and level says yes; you lead.
	var a = adventurer_at(w, p.pos + Vector2i(0, 1), "warrior", 10, "concord", {"sociable": 0.9})
	p.heading = Vector2i(0, 1)
	check(w.talk(p) and str(w.question().get("speaker", "")) == a.display_name, "E on an adventurer asks it something")
	check(w.question()["options"][0][0] == "team", "the first choice is Team up")
	w.answer("team")
	check(p.group >= 0 and p.group == a.group and int(w.groups[p.group]["leader"]) == p.id, "a sociable one says yes, and you lead")
	check(last_talk(w).contains(a.display_name), "it says so (%s)" % last_talk(w))
	# 12. Never placed by sessions (session_end -1): not "about to leave".
	check(a.session_end == -1, "one never placed by sessions is not refused as leaving")
	# 2. A loner says no, the same way each time.
	var loner = adventurer_at(w, Vector2i(20, 20), "warrior", 10, "concord", {"sociable": 0.1})
	var no1: Dictionary = Group.willing(w, p, loner)
	check(not Group.ask(w, p, loner) and str(no1["reason"]) == "sociable" and last_talk(w).contains("alone") or last_talk(w).contains("own"), "a loner says no: it hunts alone (%s)" % last_talk(w))
	var said: String = last_talk(w)
	Group.ask(w, p, loner)
	check(last_talk(w) == said and loner.group == -1, "asking again gives the same answer")
	# 3. Levels and sides.
	var green = adventurer_at(w, Vector2i(22, 20), "warrior", 22, "concord", {"sociable": 1.0})
	check(str(Group.willing(w, p, green)["reason"]) == "level" and float(Group.willing(w, p, green)["score"]) < Data.TEAM_ACCEPT, "twelve levels apart: no, the level")
	var ash = adventurer_at(w, Vector2i(24, 20), "warrior", 10, "host", {"sociable": 1.0})
	check(str(Group.willing(w, p, ash)["reason"]) == "side", "another side: no")
	var rw = team_world(30)
	rw.player.side = "unsworn"
	var host = adventurer_at(rw, Vector2i(8, 8), "warrior", 10, "host", {"sociable": 1.0})
	check(Group.ask(rw, rw.player, host), "a renegade and the Host: yes")
	var cw = team_world(30)
	var rene = adventurer_at(cw, Vector2i(8, 8), "warrior", 10, "unsworn", {"sociable": 1.0})
	check(not Group.ask(cw, cw.player, rene) and str(Group.willing(cw, cw.player, rene)["reason"]) == "side", "the Concord and a renegade: no")
	# 4. A fifth is refused.
	for i in range(2):
		var more = adventurer_at(w, Vector2i(26 + i, 26), "warrior", 10, "concord", {"sociable": 1.0})
		Group.ask(w, p, more)
	check(w.groups[p.group]["members"].size() == Data.TEAM_MAX, "four in the team")
	var fifth = adventurer_at(w, Vector2i(28, 2), "warrior", 10, "concord", {"sociable": 1.0})
	check(str(Group.willing(w, p, fifth)["reason"]) == "full" and not Group.ask(w, p, fifth), "a fifth is refused: full")
	# 5. No harm between teammates; a teammate's claim is yours to strike.
	check(not w._can_harm(p, a) and not w._can_harm(a, p), "teammates cannot harm each other (safe mode on)")
	var claimed = w.spawn_npc("wolf", a.pos + Vector2i(1, 0))
	w._damage(claimed, 1, a)
	check(claimed.claimed_by == a.id and w._can_harm(p, claimed), "a creature a teammate claimed may be struck")
	# 6. You walk 20 tiles: the member keeps up (FIXES F2: no places).
	var fw = team_world(40)
	var fp = fw.player
	var f = adventurer_at(fw, fp.pos + Vector2i(-1, 0), "warrior", 10, "concord", {"sociable": 1.0})
	Group.ask(fw, fp, f)
	for i in range(20):
		fp.move_at = 0
		fw.try_move(fp, Vector2i(1, 0))
		for t in range(maxi(1, fp.move_delay)):
			fw.step()
	for t in range(100):
		fw.step()
	check(fw.distance(f.pos, fp.pos) <= 2, "you walk 20 tiles: it ends within 2 tiles of you (%s, you %s)" % [f.pos, fp.pos])
	# 7. You strike a wolf: the member joins in.
	var wolf = fw.spawn_npc("wolf", fp.pos + Vector2i(0, 3))
	fp.max_hp = 100000
	fp.hp = fp.max_hp
	fw._damage(wolf, 1, fp)
	var joined := false
	for t in range(60):
		fw.step()
		# A warrior is a front fighter: team_fight_front (T4).
		if str(f.mind.get("why", "")) == "team_fight_front" and f.target_id == wolf.id:
			joined = true
			break
	check(joined, "you strike a wolf: it fights it with you (%s)" % f.mind.get("why", ""))
	# 8. You go into another zone: it follows.
	var lw = linked_world()
	var lp = lw.player
	raise_to(lp, 10)
	lp.side = "concord"
	lp.max_hp = 100000
	lp.hp = lp.max_hp
	var m = adventurer_at(lw, lp.pos + Vector2i(0, 1), "warrior", 10, "concord", {"sociable": 1.0})
	m.max_hp = 100000
	m.hp = m.max_hp
	Group.ask(lw, lp, m)
	walk_to(lw, Vector2i(10, 10))
	var crossed := false
	for t in range(30 * 20):
		lw.step()
		if lw.zone_of(m.id) == "cave" and lw.distance(m.pos, lp.pos) <= 4:
			crossed = true
			break
	check(lp.zone == "cave" and crossed and m.group == lp.group, "you go into the cave: within 30 seconds it is there beside you, still in the team (%s %s)" % [lw.zone_of(m.id), m.pos])
	# 9. Save and load: the team, its leader and "wait here".
	w.groups[p.group]["hold"] = true
	var saved: Dictionary = JSON.parse_string(JSON.stringify(w.save_state()))
	var w2 = team_world(30)
	w2.load_state(saved)
	var a2 = w2.body_by_id(a.id)
	check(w2.player.group >= 0 and a2 != null and a2.group == w2.player.group and int(w2.groups[w2.player.group]["leader"]) == w2.player.id
		and bool(w2.groups[w2.player.group]["hold"]) and w2.groups[w2.player.group]["members"].size() == Data.TEAM_MAX,
		"saved and loaded: the same team, you leading, still waiting (you %d in %d, it %s, teams %s, a %d, here %s, saved %s)" % [w2.player.group, w2.player.id, str(a2.group) if a2 != null else "missing", str(w2.groups), a.id, str(w2.entities.keys()), str(saved["zones"]["overworld"]["entities"].map(func(d): return [d.get("id"), d.get("template", ""), d.has("character")]))])
	# An old save's party becomes a team.
	var old: Dictionary = JSON.parse_string(JSON.stringify(saved))
	old.erase("groups")
	old["player"]["group"] = -1
	var lead_id := -1
	for d in old["zones"]["overworld"]["entities"]:
		if d.has("character"):
			d["character"]["group"] = -1
			if int(d["id"]) == a.id or int(d["id"]) == loner.id:
				if lead_id < 0:
					lead_id = int(d["id"])
				d["mind"]["party"] = lead_id
	var w3 = team_world(30)
	w3.load_state(old)
	var l3 = w3.body_by_id(a.id)
	var m3 = w3.body_by_id(loner.id)
	check(l3 != null and m3 != null and l3.group >= 0 and l3.group == m3.group and int(w3.groups[l3.group]["leader"]) == lead_id, "an old save's party loads as a team (%s %s, teams %s)" % [str(l3.group) if l3 != null else "missing", str(m3.group) if m3 != null else "missing", str(w3.groups)])
	# 10. The member's session ends: it says so and leaves; a team of one
	# is no team.
	var sw = team_world(30)
	var sp = sw.player
	var goer = adventurer_at(sw, sp.pos + Vector2i(0, 1), "warrior", 10, "concord", {"sociable": 1.0})
	Group.ask(sw, sp, goer)
	goer.session_end = sw.tick
	for t in range(3):
		sw.step()
	check(goer.group == -1 and sp.group == -1 and sw.groups.is_empty(), "its session ends: it leaves, and the team of one is gone")
	check(Data.SPEECH["team_leave_session"].any(func(line): return last_talk(sw).contains(line)), "saying why (%s)" % last_talk(sw))
	# 13. A member that logs out leaves first, and comes back remembering you.
	var ow = team_world(30)
	var op = ow.player
	var out = adventurer_at(ow, op.pos + Vector2i(0, 1), "warrior", 10, "concord", {"sociable": 1.0})
	Group.ask(ow, op, out)
	Memory.note(out, op.id, 30)
	ow.roster = {"chars": [{"online": true, "zone": ow.map.name, "pos": [out.pos.x, out.pos.y], "body": null, "id": out.id, "player": 0, "spec": {}}],
		"players": [{"online": 0, "group": -1, "quit": false}], "online": 1}
	out.record = 0
	ow.log_out(out)
	var body: Dictionary = ow.roster["chars"][0]["body"]
	check(int(body["character"]["group"]) == -1 and op.group == -1, "it is out of the team before its body is stored")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	check(ow.log_in(0, 1000, rng), "and logs in again")
	var back = ow.body_by_id(int(ow.roster["chars"][0]["id"]))
	check(back != null and back.group == -1 and Memory.value(back, op.id) == 30 and back.mind.has("from"), "alone, still remembering you")


## docs/AI.md T2: a team shares a kill's experience evenly within 15 tiles,
## a teammate's kill counts for your kill quest (not your bestiary), and a
## teammate leaves your pile alone.
func test_team_sharing() -> void:
	var w = team_world(40)
	var p = w.player
	var a = adventurer_at(w, p.pos + Vector2i(1, 0), "warrior", 30, "concord", {"sociable": 1.0})
	Group.form(w, p, a)
	var wolf = sharing_wolf(w, p.pos + Vector2i(0, 2))
	var p_xp: int = p.xp
	var a_xp: int = a.xp
	w._damage(wolf, wolf.hp, a)
	check(p.xp - p_xp == 50 and a.xp - a_xp == 50, "two in range split 100 as 50/50 (%d, %d)" % [p.xp - p_xp, a.xp - a_xp])
	# Your own kill: your line shows your share (your bestiary's bonus is
	# yours alone, on top).
	wolf = sharing_wolf(w, p.pos + Vector2i(0, 2))
	a_xp = a.xp
	w._damage(wolf, wolf.hp, p)
	check(kill_line(w).contains("+50 xp") and a.xp - a_xp == 50, "your kill line shows your own share (%s)" % kill_line(w))
	# A level 30 and a level 10 got the same: no level term.
	check(a.level == 30 and p.level == 10, "a level 30 and a level 10 get the same share")
	# Three: 34 to the killer, 33 each to the others.
	var b = adventurer_at(w, p.pos + Vector2i(-1, 0), "warrior", 30, "concord", {"sociable": 1.0})
	Group.join(w, p.group, b)
	wolf = sharing_wolf(w, p.pos + Vector2i(0, 2))
	p_xp = p.xp
	a_xp = a.xp
	var b_xp: int = b.xp
	w._damage(wolf, wolf.hp, a)
	check(a.xp - a_xp == 34 and p.xp - p_xp == 33 and b.xp - b_xp == 33, "three split 100 as 34/33/33, 34 to the killer (%d, %d, %d)" % [a.xp - a_xp, p.xp - p_xp, b.xp - b_xp])
	check(last_info(w) == "%s killed the Wolf (+33 xp)." % a.display_name, "a teammate's kill is told to you with your share (%s)" % last_info(w))
	# Far away, nothing: the killer takes it all.
	w.occupancy.erase(b.pos)
	b.pos = p.pos + Vector2i(20, 0)
	w.occupancy[b.pos] = b.id
	w.occupancy.erase(a.pos)
	a.pos = p.pos + Vector2i(21, 0)
	w.occupancy[a.pos] = a.id
	wolf = sharing_wolf(w, p.pos + Vector2i(0, 2))
	p_xp = p.xp
	b_xp = b.xp
	w._damage(wolf, wolf.hp, p)
	check(kill_line(w).contains("+100 xp") and b.xp == b_xp, "teammates 20 tiles away get nothing; the killer gets it all (%s)" % kill_line(w))
	# A teammate's kill in range counts for your kill quest, not your bestiary.
	w.occupancy.erase(a.pos)
	a.pos = p.pos + Vector2i(2, 0)
	w.occupancy[a.pos] = a.id
	p.quests["wolves"] = {"state": "active", "progress": 0}
	p.bestiary.erase("wolf")
	wolf = sharing_wolf(w, p.pos + Vector2i(0, 3))
	w._damage(wolf, wolf.hp, a)
	check(int(p.quests["wolves"]["progress"]) == 1, "a teammate's kill near you counts for your kill quest")
	check(not p.bestiary.has("wolf"), "but not for your bestiary")
	# A greedy teammate leaves your pile alone, timer or not, while you are near.
	var spot: Vector2i = p.pos + Vector2i(0, 4)
	w.ground.clear()
	w.drop_on_ground(spot, "", 0, 40)
	w.ground[spot]["owner"] = p.id
	w.ground[spot]["owned_until"] = w.tick - 1
	a.greedy = 1.0
	Senses.rebuild(w)
	check(Senses.pile_for(w, a) != spot, "a greedy teammate leaves your pile alone after its timer")
	Group.leave(w, a, "dismissed")
	Senses.rebuild(w)
	check(Senses.pile_for(w, a) == spot, "out of the team it would take it")


## docs/AI.md T3: sociable adventurers ask. Two who know each other team up
## by themselves; loners never; an invitation to you waits 10 seconds for
## Y, never while you fight, and is not repeated within 10 minutes.
func test_team_invites() -> void:
	# Two sociable ones of a side, 5 tiles apart, who know each other a little.
	var w = team_world(40)
	var a = adventurer_at(w, Vector2i(25, 30), "warrior", 10, "concord", {"sociable": 0.7})
	var b = adventurer_at(w, Vector2i(30, 30), "warrior", 10, "concord", {"sociable": 0.7})
	Memory.note(a, b.id, 10)
	Memory.note(b, a.id, 10)
	var teamed := false
	for t in range(60 * 20):
		w.step()
		if a.group >= 0 and a.group == b.group:
			teamed = true
			break
	check(teamed, "two sociable ones hunting near each other team up within a minute")
	# Two loners never do.
	var lw = team_world(40)
	var l1 = adventurer_at(lw, Vector2i(25, 30), "warrior", 10, "concord", {"sociable": 0.1})
	var l2 = adventurer_at(lw, Vector2i(30, 30), "warrior", 10, "concord", {"sociable": 0.1})
	Memory.note(l1, l2.id, 10)
	Memory.note(l2, l1.id, 10)
	for t in range(60 * 20):
		lw.step()
	check(l1.group == -1 and l2.group == -1, "two loners never do")
	# An invitation to you: it waits, then lapses with no team and no grudge.
	var iw = team_world(30)
	var ip = iw.player
	var asker = adventurer_at(iw, ip.pos + Vector2i(3, 0), "warrior", 10, "concord", {"sociable": 0.9})
	var asked_at := -1
	for t in range(400):
		iw.step()
		if not iw.invite.is_empty():
			asked_at = iw.tick
			break
	check(asked_at >= 0 and int(iw.invite["from"]) == asker.id, "a sociable one near you asks you to team up")
	for t in range(Group.INVITE_TICKS + 1):
		iw.step()
	check(iw.invite.is_empty() and ip.group == -1 and asker.group == -1, "unanswered, it lapses after 10 seconds with no team")
	check(Memory.value(asker, ip.id) == 0, "and it is not held against you")
	# The same one does not ask you again within 10 minutes.
	var again := false
	for t in range(Group.ASK_EVERY_TICKS + 400):
		iw.step()
		if not iw.invite.is_empty():
			again = true
			break
	check(not again, "the same one does not ask you again within 10 minutes")
	# Never while you fight.
	var fw = team_world(30)
	var fp = fw.player
	adventurer_at(fw, fp.pos + Vector2i(3, 0), "warrior", 10, "concord", {"sociable": 0.9})
	var shown := false
	for t in range(400):
		fp.last_fight = fw.tick
		fw.step()
		if not fw.invite.is_empty():
			shown = true
	check(not shown, "never while you are fighting")
	# docs/FIXES.md F6: when it finds you unable to see an invitation (here,
	# another one waits), the try does not count as asking: it asks again
	# within about 20 seconds once yours is gone, not after 10 minutes.
	var bw = team_world(30)
	var bp = bw.player
	var waiter = adventurer_at(bw, bp.pos + Vector2i(3, 0), "warrior", 10, "concord", {"sociable": 0.9})
	bw.invite = {"from": -5, "until": 1 << 30}
	var tried := false
	for t in range(400):
		bw.step()
		if waiter.mind.has("asked_at"):
			tried = true
			break
	check(tried and bw.invite["from"] == -5, "it tried while another invitation waited, and could not ask")
	bw.invite = {}
	var asked_after := -1
	for t in range(600):
		bw.step()
		if not bw.invite.is_empty():
			asked_after = t
			break
	check(asked_after >= 0 and int(bw.invite.get("from", -1)) == waiter.id,
		"once that one is gone, it asks within 30 seconds (%d ticks), not 10 minutes" % asked_after)
	# Y accepts: you lead.
	var yw = team_world(30)
	var yp = yw.player
	var friend = adventurer_at(yw, yp.pos + Vector2i(3, 0), "warrior", 10, "concord", {"sociable": 0.9})
	for t in range(400):
		yw.step()
		if not yw.invite.is_empty():
			break
	check(yw.accept_invite() and yp.group >= 0 and friend.group == yp.group and int(yw.groups[yp.group]["leader"]) == yp.id,
		"Y takes it up, and you lead")
	check(not yw.accept_invite(), "there is nothing left to accept")


## docs/AI.md T4: roles. The front reach the fight first and the back stay
## behind them; a mender heals the lowest teammate first; hurt members sit
## while you stand and get up when you walk off; in town a member short of
## potions buys and comes back; an AI leader rests or resupplies its team;
## after your death they guard your bag.
func test_team_roles() -> void:
	check(Group.REST_BELOW == Profiles.REST_BELOW, "the team's idea of hurt is the reasoner's")
	var roles_ok := true
	for id in Data.CLASSES:
		if not str(Data.CLASSES[id].get("role", "")) in ["front", "back", "mender"]:
			roles_ok = false
	check(roles_ok, "every class has a role")
	# Front and back: a warrior and a hunter with you; you strike a wolf.
	var w = team_world(40)
	var p = w.player
	p.max_hp = 100000
	p.hp = p.max_hp
	var warrior = adventurer_at(w, p.pos + Vector2i(0, 1), "warrior", 10, "concord", {"sociable": 1.0})
	var hunter = adventurer_at(w, p.pos + Vector2i(0, -1), "hunter", 10, "concord", {"sociable": 1.0})
	Group.form(w, p, warrior)
	Group.join(w, p.group, hunter)
	var wolf = w.spawn_npc("wolf", p.pos + Vector2i(10, 0))
	wolf.max_hp = 100000
	wolf.hp = wolf.max_hp
	w._damage(wolf, 1, p)
	# It stays on you: this is about where your teammates stand, not about
	# whom the wolf turns on.
	wolf.threat[p.id] = 1 << 40
	var warrior_first := -1
	var hunter_first := -1
	var behind_when := ""
	for t in range(400):
		w.step()
		if warrior_first < 0 and w.distance(warrior.pos, wolf.pos) <= 1:
			warrior_first = t
			behind_when = "%d against %d" % [w.distance(hunter.pos, wolf.pos), w.distance(warrior.pos, wolf.pos)]
		if hunter_first < 0 and w.distance(hunter.pos, wolf.pos) <= 1:
			hunter_first = t
	check(warrior_first >= 0 and (hunter_first < 0 or warrior_first <= hunter_first), "the warrior reaches the wolf first (%d, hunter %d)" % [warrior_first, hunter_first])
	check(w.distance(hunter.pos, wolf.pos) > w.distance(warrior.pos, wolf.pos), "and the hunter ends further from it than the warrior (%d against %d; when the warrior got there: %s)" % [w.distance(hunter.pos, wolf.pos), w.distance(warrior.pos, wolf.pos), behind_when])
	# A mender heals the lowest teammate first.
	var mw = team_world(30)
	var mp = mw.player
	var cleric = adventurer_at(mw, mp.pos + Vector2i(2, 0), "cleric", 10, "concord", {"sociable": 1.0})
	var hurt = adventurer_at(mw, mp.pos + Vector2i(0, 2), "warrior", 10, "concord", {"sociable": 1.0})
	Group.form(mw, mp, cleric)
	Group.join(mw, mp.group, hurt)
	mp.hp = mp.max_hp / 2
	hurt.hp = hurt.max_hp * 3 / 10
	var your_hp: int = mp.hp
	var its_hp: int = hurt.hp
	cleric.cast_at = 0
	Senses.rebuild(mw)
	friend_look_tick(mw, cleric)
	Reflexes.spells(mw, cleric)
	check(hurt.hp > its_hp and mp.hp == your_hp, "a mender heals the lowest teammate first (it %d -> %d, you %d)" % [its_hp, hurt.hp, mp.hp])
	# Hurt members sit while you stand still, and get up when you walk off.
	var rw = team_world(40)
	var rp = rw.player
	var sitter = adventurer_at(rw, rp.pos + Vector2i(0, 1), "warrior", 10, "concord", {"sociable": 1.0})
	Group.form(rw, rp, sitter)
	sitter.hp = sitter.max_hp * 4 / 10
	for t in range(100):
		rw.step()
	check(str(sitter.mind.get("why", "")) == "team_rest" and sitter.activity == "rest", "hurt, with you standing still, it sits (%s)" % sitter.mind.get("why", ""))
	var sat_at: Vector2i = sitter.pos
	var got_up := false
	for i in range(13):
		rp.move_at = 0
		rw.try_move(rp, Vector2i(1, 0))
		for t in range(maxi(1, rp.move_delay)):
			rw.step()
			if sitter.activity != "rest":
				got_up = true
	for t in range(60):
		rw.step()
	check(got_up and sitter.pos != sat_at and rw.distance(sitter.pos, rp.pos) <= 3,
		"you walk 13 tiles off: it gets up and comes along (%s, %d tiles from you)" % [sitter.mind.get("why", ""), rw.distance(sitter.pos, rp.pos)])
	# In town, a member short of potions buys and comes back to you.
	var m = MapLoader.load_file("res://maps/valemoor.json")
	var tw = World.new(7, m)
	tw.spawn_player(m.safe_rect.position + Vector2i(1, 1), "warrior")
	tw.populate()
	var tp = tw.player
	tp.side = "concord"
	raise_to(tp, 8)
	var buyer = adventurer_at(tw, tw._free_near(tp.pos + Vector2i(0, 2)), "warrior", 8, "concord", {"sociable": 1.0})
	Group.form(tw, tp, buyer)
	buyer.inventory["red_potion"] = 0
	buyer.gold = 600
	var bought := false
	var back := false
	for t in range(4000):
		tw.step()
		if not bought and int(buyer.inventory.get("red_potion", 0)) > 0:
			bought = true
		if bought and buyer.activity != "town" and tw.distance(buyer.pos, tp.pos) <= 3:
			back = true
			break
	check(bought, "in town, a member short of potions goes and buys some")
	check(back and buyer.group == tp.group, "then comes back to you (%s, %d tiles)" % [buyer.activity, tw.distance(buyer.pos, tp.pos)])
	# An AI leader: rest when one is hurt and none fights; resupply when half need a town.
	var aw = team_world(30)
	var lead = adventurer_at(aw, Vector2i(20, 20), "warrior", 10, "concord", {"sociable": 1.0})
	var mate = adventurer_at(aw, Vector2i(21, 20), "warrior", 10, "concord", {"sociable": 1.0})
	var agid: int = Group.form(aw, lead, mate)
	mate.hp = mate.max_hp / 3
	Group.update(aw, aw.groups[agid])
	check(str(aw.groups[agid]["intent"]) == "rest", "an AI leader rests its team when one is hurt")
	mate.hp = mate.max_hp
	Group.update(aw, aw.groups[agid])
	check(str(aw.groups[agid]["intent"]) == "hunt", "and hunts again once all are well")
	# A member short of potions in the field says so.
	var sw = team_world(30)
	var sp = sw.player
	var shy = adventurer_at(sw, sp.pos + Vector2i(0, 1), "warrior", 10, "concord", {"sociable": 1.0})
	Group.form(sw, sp, shy)
	shy.inventory["red_potion"] = 0
	for t in range(Data.DECISION_TICKS * 2):
		sw.step()
	check(Data.SPEECH["team_potions"].any(func(l): return last_talk(sw).contains(l)) and shy.mind.has("short_since"), "short of potions in the field, it tells you (%s)" % last_talk(sw))
	# You die: they guard your bag, then wait on safe ground.
	var dw = team_world(40)
	var dp = dw.player
	var guard = adventurer_at(dw, dp.pos + Vector2i(6, 0), "warrior", 10, "concord", {"sociable": 1.0})
	Group.form(dw, dp, guard)
	var killer = dw.spawn_npc("wolf", dp.pos + Vector2i(0, 1))
	dw._kill(dp, killer)
	dw.occupancy.erase(killer.pos)
	dw.entities.erase(killer.id)
	check(dw.groups.has(dp.group) and dw.groups[dp.group].has("guard"), "you die: your team guards your bag")
	for t in range(200):
		dw.step()
	check(str(guard.mind.get("why", "")) == "team_guard" and dw.distance(guard.pos, Vector2i(int(dw.groups[dp.group]["guard"]["at"][0]), int(dw.groups[dp.group]["guard"]["at"][1]))) <= 2, "it stands by your bag (%s, %s)" % [guard.mind.get("why", ""), guard.pos])



## docs/FIXES.md F1 (owner, 2026-12-01): healing between sides follows who
## may team up. The Ember Host and renegades heal each other, in a team or
## not; the Concord heals only the Concord.
func test_team_heals_across_sides() -> void:
	var w = team_world(30)
	var cleric = adventurer_at(w, Vector2i(10, 10), "cleric", 10, "host")
	var renegade = adventurer_at(w, Vector2i(12, 10), "warrior", 10, "unsworn")
	renegade.hp = renegade.max_hp * 3 / 10
	var before: int = renegade.hp
	cleric.cast_at = 0
	cleric.mana = cleric.max_mana
	check(w.try_cast(cleric, "mend", renegade.pos) and renegade.hp > before, "a Host cleric's Mend heals a renegade (%d -> %d)" % [before, renegade.hp])
	check(Group.form(w, cleric, renegade) >= 0, "they may team up too")
	renegade.hp = renegade.max_hp * 3 / 10
	before = renegade.hp
	cleric.cast_at = 0
	check(w.try_cast(cleric, "mend", renegade.pos) and renegade.hp > before, "and heal each other in a team")
	# The Concord: only its own. A friendly spell aimed at a stranger lands
	# on the caster.
	var concord = adventurer_at(w, Vector2i(10, 14), "cleric", 10, "concord")
	var host = adventurer_at(w, Vector2i(12, 14), "warrior", 10, "host")
	var other_renegade = adventurer_at(w, Vector2i(10, 16), "warrior", 10, "unsworn")
	host.hp = host.max_hp * 3 / 10
	other_renegade.hp = other_renegade.max_hp * 3 / 10
	var host_before: int = host.hp
	var renegade_before: int = other_renegade.hp
	concord.cast_at = 0
	concord.mana = concord.max_mana
	w.try_cast(concord, "mend", host.pos)
	concord.cast_at = 0
	w.try_cast(concord, "mend", other_renegade.pos)
	check(host.hp == host_before and other_renegade.hp == renegade_before, "a Concord cleric heals neither the Host nor a renegade")


## docs/FIXES.md F2: followers do not circle. Turning on the spot moves
## nobody; walking back through a follower's side does not send it round
## you; three followers keep up.
func test_followers_do_not_circle() -> void:
	# You stand still 200 ticks, turning every 10: its tile never changes.
	var w = team_world(40)
	var p = w.player
	var f = adventurer_at(w, p.pos + Vector2i(-1, 1), "warrior", 10, "concord", {"sociable": 1.0})
	Group.form(w, p, f)
	for t in range(40):
		w.step()
	var stood: Vector2i = f.pos
	var moved := false
	var ways: Array = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for t in range(200):
		if t % 10 == 0:
			p.heading = ways[(t / 10) % 4]
		w.step()
		if f.pos != stood:
			moved = true
	check(not moved, "you stand turning on the spot: it does not move (%s -> %s, %s)" % [stood, f.pos, f.mind.get("why", "")])
	# You walk 10 east, then 10 west straight back past it.
	var bw = team_world(40)
	var bp = bw.player
	bp.pos = Vector2i(15, 20)
	var b = adventurer_at(bw, Vector2i(14, 20), "warrior", 10, "concord", {"sociable": 1.0})
	bw.occupancy.erase(Vector2i(5, 5))
	bw.occupancy[bp.pos] = bp.id
	Group.form(bw, bp, b)
	var worst := 0
	for leg in [Vector2i(1, 0), Vector2i(-1, 0)]:
		var changes := 0
		var last: Vector2i = b.pos
		for i in range(10):
			bp.move_at = 0
			bw.try_move(bp, leg)
			for t in range(maxi(1, bp.move_delay)):
				bw.step()
				worst = maxi(worst, bw.distance(b.pos, bp.pos))
				if b.pos != last:
					changes += 1
					last = b.pos
		if leg == Vector2i(-1, 0):
			check(changes <= 12, "walking back past it, it moves no more than it must (%d steps)" % changes)
	for t in range(60):
		bw.step()
		worst = maxi(worst, bw.distance(b.pos, bp.pos))
	check(worst <= 4, "it never falls more than 4 tiles behind (%d)" % worst)
	# Three followers, 20 tiles: all keep up.
	var tw = team_world(40)
	var tp = tw.player
	var three: Array = []
	for i in range(3):
		var m = adventurer_at(tw, tp.pos + Vector2i(-1, i - 1), "warrior", 10, "concord", {"sociable": 1.0})
		if tp.group < 0:
			Group.form(tw, tp, m)
		else:
			Group.join(tw, tp.group, m)
		three.append(m)
	for i in range(20):
		tp.move_at = 0
		tw.try_move(tp, Vector2i(1, 0))
		for t in range(maxi(1, tp.move_delay)):
			tw.step()
	for t in range(100):
		tw.step()
	var far := 0
	for m in three:
		far = maxi(far, tw.distance(m.pos, tp.pos))
	check(far <= 2, "three followers, 20 tiles: all end within 2 of you (furthest %d)" % far)



## docs/FIXES.md F2: E with nobody in front talks to the adventurer beside you (a
## teammate first) and turns you to it. Someone in front still comes first.
func test_talk_beside() -> void:
	var w = team_world(30)
	var p = w.player
	var mate = adventurer_at(w, p.pos + Vector2i(1, 0), "warrior", 10, "concord", {"sociable": 1.0})
	var other = adventurer_at(w, p.pos + Vector2i(-1, 0), "warrior", 10, "concord", {"sociable": 1.0})
	Group.form(w, p, mate)
	p.heading = Vector2i(0, 1)
	check(w.talk(p) and str(w.question().get("speaker", "")) == mate.display_name and p.heading == Vector2i(1, 0),
		"nobody in front: E talks to the teammate beside you, and turns you to it")
	check(w.question()["options"][0][0] == "hold", "with a teammate's choices")
	w.answer("later")
	var front = adventurer_at(w, p.pos + Vector2i(0, 1), "warrior", 10, "concord", {"sociable": 1.0})
	p.heading = Vector2i(0, 1)
	check(w.talk(p) and str(w.question().get("speaker", "")) == front.display_name, "someone in front comes first")
	w.answer("later")


## docs/FIXES.md F3: a member told to wait stays where it was told. A wolf
## attacks it: it kills it, is back within 100 ticks, and still there 600
## ticks later.
func test_wait_here_holds() -> void:
	var w = team_world(40)
	var p = w.player
	var m = adventurer_at(w, p.pos + Vector2i(1, 1), "warrior", 10, "concord", {"sociable": 1.0})
	Group.form(w, p, m)
	check(w.set_team_hold(true) and m.mind.has("hold_at"), "Wait here: the member notes its tile")
	var spot := Vector2i(int(m.mind["hold_at"][0]), int(m.mind["hold_at"][1]))
	# You walk off: it stays.
	for i in range(10):
		p.move_at = 0
		w.try_move(p, Vector2i(1, 0))
		for t in range(maxi(1, p.move_delay)):
			w.step()
	check(w.distance(m.pos, spot) <= 1, "you walk off: it stays (%s, told at %s)" % [m.pos, spot])
	var wolf = w.spawn_npc("wolf", w._free_near(spot + Vector2i(0, 6)))
	wolf.threat[m.id] = 1 << 30
	var dead_at := -1
	for t in range(1500):
		w.step()
		if not wolf.alive:
			dead_at = t
			break
	check(dead_at >= 0, "a wolf attacks it: it kills the wolf")
	# Gone for good: a respawned wolf would attack it again (it defends
	# itself, as it should), and this is about where it waits.
	w.entities.erase(wolf.id)
	var back := false
	for t in range(100):
		w.step()
		if w.distance(m.pos, spot) <= 1:
			back = true
			break
	check(back, "and is back on its tile within 100 ticks (%s, told at %s, %s)" % [m.pos, spot, m.mind.get("why", "")])
	var stayed := true
	var left_for := ""
	for t in range(600):
		w.step()
		if stayed and w.distance(m.pos, spot) > 1:
			stayed = false
			left_for = "%s / %s at tick %d" % [m.mind.get("why", ""), m.activity, t]
	check(stayed, "600 ticks later it is still there (%s; left for %s)" % [m.pos, left_for])
	check(w.set_team_hold(false) and not m.mind.has("hold_at"), "Follow me: it forgets the tile")


## docs/FIXES.md P4: a fighter looks at its target's line of sight every 4
## ticks, so a caster whose target steps behind a wall stops casting within
## 5 ticks; and its attack spell is worked out again when it learns one.
func test_fight_sight_every_4() -> void:
	var w = team_world(30)
	for y in range(3, 18):
		w.map.set_tile(Vector2i(10, y), Tiles.WALL)
	var mage = adventurer_at(w, Vector2i(5, 10), "mage", 10)
	var foe = w.spawn_npc("wolf", Vector2i(8, 10))
	foe.max_hp = 100000
	foe.hp = foe.max_hp
	mage.target_id = foe.id
	mage.activity = "fight"
	mage.mana = mage.max_mana
	Fight.tick(w, mage, mage.mind)
	check(mage.fight_spell != "", "a mage remembers its attack spell (%s)" % mage.fight_spell)
	# The wolf steps behind the wall.
	w.occupancy.erase(foe.pos)
	foe.pos = Vector2i(12, 10)
	w.occupancy[foe.pos] = foe.id
	var last_cast := -1
	for i in range(20):
		w.tick += 1
		mage.cast_at = 0
		mage.mana = mage.max_mana
		mage.move_at = w.tick + 99
		var mana_before: int = mage.mana
		Fight.tick(w, mage, mage.mind)
		if mage.mana < mana_before:
			last_cast = i
	check(last_cast < 4, "its target behind a wall, it stops casting within 5 ticks (last cast %d ticks after)" % (last_cast + 1))
	var warrior = adventurer_at(w, Vector2i(3, 3), "warrior", 10)
	warrior.target_id = foe.id
	Fight.tick(w, warrior, warrior.mind)
	check(warrior.fight_spell == "" and warrior.fight_spell_key == -1, "a fighter with no mana never looks for a spell")


## docs/FIXES.md P5: a caster looks for a friend to heal every 4 ticks (on
## its own tick), and heals itself at once.
func test_heal_friend_every_4() -> void:
	var w = open_world()
	var healer = adventurer_at(w, Vector2i(5, 8), "cleric", 12, "concord", {"loyal": 1.0})
	var hurt = adventurer_at(w, Vector2i(8, 8), "warrior", 12, "concord")
	hurt.hp = hurt.max_hp / 4
	var before: int = hurt.hp
	var healed_after := -1
	for i in range(8):
		Senses.rebuild(w)
		Reflexes.spells(w, healer)
		if hurt.hp > before:
			healed_after = i
			break
		check((w.ztick + healer.id) % 4 != 0, "no heal yet only off its look tick")
		w.tick += 1
		w.ztick += 1
	check(healed_after >= 0 and healed_after < 4 and (w.ztick + healer.id) % 4 == 0, "a hurt friend is healed within 4 ticks, on the caster's look (%d)" % healed_after)
	healer.hp = healer.max_hp / 2
	healer.cast_at = 0
	while (w.ztick + healer.id) % 4 == 0:
		w.tick += 1
		w.ztick += 1
	var own: int = healer.hp
	Reflexes.spells(w, healer)
	check(healer.hp > own, "it heals itself at once, off its look tick too")


## docs/FIXES.md P7: the senses grid is kept up to date, not rebuilt. After
## 1,200 ticks of a session world, in every zone with a grid, each living
## body is in exactly one bucket, the one its tile and kind belong to, and
## no dead body and no body of another zone is in any.
func test_grid_exact() -> void:
	var w = session_world(600, 20.0)
	for t in range(1200):
		w.step()
	var zones_checked := 0
	var wrong: Array = []
	var here_zone: String = w.map.name
	for zn in w.zones:
		var z: Dictionary = w.zones[zn]
		var g: Dictionary = z.get("grid", {})
		if g.is_empty():
			continue
		w._use_zone(zn)
		# Refill first if the zone's records changed outside a hook (that
		# refill is part of the design); then the buckets must be exact.
		Senses.grid(w)
		zones_checked += 1
		var cols: int = g["cols"]
		var rows: int = g["rows"]
		var count := {}
		for i in g["cells"].size():
			for c in g["cells"][i]:
				if not c.alive or w.entities.get(c.id) != c:
					wrong.append("%s: %d filed but %s" % [zn, c.id, "dead" if not c.alive else "not of this zone"])
					continue
				var want: int = Senses.kind_slot(c) * cols * rows + Senses._cell(g, c.pos)
				if i != want:
					wrong.append("%s: %d in bucket %d, its tile wants %d" % [zn, c.id, i, want])
				count[c.id] = int(count.get(c.id, 0)) + 1
		for c in w.entities.values():
			if c.alive and int(count.get(c.id, 0)) != 1:
				wrong.append("%s: %d living, in %d buckets" % [zn, c.id, int(count.get(c.id, 0))])
	w._use_zone(here_zone)
	check(zones_checked > 5, "grids to check (%d zones)" % zones_checked)
	check(wrong.is_empty(), "every living body in exactly its own bucket, no dead or departed one (%s)" % str(wrong.slice(0, 5)))


## docs/SPEED.md S3, written before the change: no body that should be
## awake is ever asleep. Checked every 20 ticks through 600 ticks of a
## session world (World.check_awake measures reach by true distance).
func test_awake() -> void:
	var w = session_world(600, 20.0)
	var wrong: Array = []
	var slept := 0
	for t in range(600):
		w.step()
		if t % 20 == 19:
			wrong.append_array(w.check_awake())
			for zn in w.zones:
				slept = maxi(slept, w.zones[zn].get("asleep", {}).size())
	check(wrong.is_empty(), "nobody that should be awake is asleep (%s)" % str(wrong.slice(0, 4)))
	print("    most asleep in one zone at a check: %d" % slept)


## docs/SPEED.md S3, point 9: a sleeping wolf; you walk at it from 30
## tiles; it has you as its target no later after you come within its
## reach than a wolf in a world where nobody sleeps.
func test_sleeper_wakes() -> void:
	var lag: Array[int] = []
	for sleeping in [true, false]:
		var m = GameMap.new(60, 20)
		m.spawn = Vector2i(2, 10)
		var w = World.new(5, m)
		w.spawn_player(Vector2i(5, 10))
		raise_to(w.player, 6)
		w.player.max_hp = 100000
		w.player.hp = w.player.max_hp
		w.sleeping = sleeping
		var wolf = w.spawn_npc("wolf", Vector2i(40, 10))
		for t in range(120):
			w.step()
		if sleeping:
			check(w.zones[w.map.name]["asleep"].has(wolf.id), "far from you, the wolf falls asleep")
		var p = w.player
		var in_reach := -1
		var targeted := -1
		for t in range(600):
			if w.tick >= p.move_at and w.distance(p.pos, wolf.pos) > 1:
				w.try_move(p, Vector2i(signi(wolf.pos.x - p.pos.x), 0) if wolf.pos.x != p.pos.x else Vector2i(0, signi(wolf.pos.y - p.pos.y)))
			w.step()
			if in_reach < 0 and w.distance(p.pos, wolf.pos) <= wolf.aggro_range:
				in_reach = w.tick
			if targeted < 0 and wolf.target_id == p.id:
				targeted = w.tick
				break
		check(in_reach >= 0 and targeted >= 0, "the wolf finds you (%s world)" % ("sleeping" if sleeping else "awake"))
		lag.append(targeted - in_reach)
	check(lag[0] <= maxi(lag[1], Data.DECISION_TICKS), "asleep, it takes no longer to notice you (%d ticks against %d awake)" % [lag[0], lag[1]])


## A world with the player's small zone, a field next to it (one exit:
## tier 0 under docs/SPEED.md S5) and a copy of the same field with no way
## in (tier 1). Returns [world, near zone name, far zone name].
func tier_world(seed_value: int, field: String = "southfields", populated: bool = true) -> Array:
	var home = GameMap.new(12, 12)
	home.name = "home_test"
	home.spawn = Vector2i(2, 2)
	var w = World.new(seed_value, home)
	w.spawn_player(Vector2i(2, 2))
	var near = MapLoader.load_file("res://maps/%s.json" % field)
	near.name = "near_field"
	var far = MapLoader.load_file("res://maps/%s.json" % field)
	far.name = "far_field"
	if not populated:
		# A test that clears the creatures anyway need not make them (making
		# them was most of a world's cost: 20 ms a zone).
		near.spawns = []
		far.spawns = []
	home.exits[Vector2i(10, 10)] = {"to": "near_field", "at": near.spawn, "kind": "gate"}
	# The far field two exits away, through a small stepping zone (tier 1
	# under S5; unlinked it would be in outline under S7).
	var hop = GameMap.new(8, 8)
	hop.name = "hop_test"
	hop.spawn = Vector2i(2, 2)
	home.exits[Vector2i(9, 10)] = {"to": "hop_test", "at": hop.spawn, "kind": "gate"}
	hop.exits[Vector2i(6, 6)] = {"to": "far_field", "at": far.spawn, "kind": "gate"}
	w.add_zone(near)
	w.add_zone(hop)
	w.add_zone(far)
	return [w, "near_field", "far_field"]


## docs/SPEED.md S5, written before the change: a far zone resolves fights
## as fairly as a near one. 200 duels of a level 10 warrior against a wolf
## in each (same seeds): win rate within 3 points, mean length within 10%.
## 600, not 200: with 200 the mean length swings by about 10% between dice
## streams (measured 47 against 53; with 600, 49 against 52).
var DUELS := 600


func test_far_fairness() -> void:
	var results := {}
	for zone in ["near_field", "far_field"]:
		var wins := 0
		var total := 0
		var n := 0
		for i in range(DUELS):
			var parts: Array = tier_world(100 + i, "southfields", false)
			var w = parts[0]
			var home: String = w.map.name
			# Only the two duellists, in either field: nothing else draws on
			# the dice, so near and far duels see the same rolls.
			for zn in ["near_field", "far_field"]:
				w._use_zone(zn)
				for id in w.entities.keys():
					if w.entities[id].kind == "npc":
						w.occupancy.erase(w.entities[id].pos)
						w.entities.erase(id)
			w._use_zone(zone)
			var at: Vector2i = w._free_near(w.map.spawn + Vector2i(6, 6))
			var a = adventurer_at(w, at, "warrior", 10, "concord", {"sociable": 0.0})
			var wolf = w.spawn_npc("wolf", w._free_near(at + Vector2i(3, 0)))
			wolf.level = 9
			w._use_zone(home)
			var ticks := 0
			while ticks < 4000 and a.alive and wolf.alive:
				w.step()
				ticks += 1
			if wolf.alive == false and a.alive:
				wins += 1
			if not wolf.alive or not a.alive:
				total += ticks
				n += 1
		results[zone] = [wins, float(total) / maxf(1.0, n)]
	var near: Array = results["near_field"]
	var far: Array = results["far_field"]
	print("    near: %d of %d won, %.0f ticks a duel; far: %d won, %.0f ticks" % [near[0], DUELS, near[1], far[0], far[1]])
	check(absi(int(near[0]) - int(far[0])) <= DUELS * 3 / 100, "far duels are won as often (within 3 points: %d against %d of %d)" % [far[0], near[0], DUELS])
	check(absf(float(far[1]) - float(near[1])) <= 0.1 * float(near[1]), "and last as long (within 10%%: %.0f against %.0f ticks)" % [far[1], near[1]])


## docs/SPEED.md S5, written before the change: adventurers progress as
## fast in a far zone. 20 hunting for 12,000 ticks in each: experience
## gained within 10%, deaths within 2.
func test_far_progress() -> void:
	# Three seeds summed: one alone differs by about 10% with every zone
	# running every tick (measured before the change: 10,061 against 9,070).
	var gained := {"near_field": 0, "far_field": 0}
	var deaths := {"near_field": 0, "far_field": 0}
	for seed_value in [77, 78, 79]:
		var parts: Array = tier_world(seed_value, "southfields")
		var w = parts[0]
		var home: String = w.map.name
		var crews := {}
		for zone in ["near_field", "far_field"]:
			w._use_zone(zone)
			var crew: Array = []
			for i in range(20):
				var at: Vector2i = w._free_near(w.map.spawn + Vector2i(4 + i % 5, 4 + i / 5))
				crew.append(adventurer_at(w, at, ["warrior", "hunter", "cleric", "mage"][i % 4], 4, "concord", {"sociable": 0.0}))
			crews[zone] = crew
		w._use_zone(home)
		var start := {}
		var was_alive := {}
		for zone in crews:
			var xp := 0
			for a in crews[zone]:
				xp += _xp_total(a)
				was_alive[a.id] = true
			start[zone] = xp
		for t in range(12000):
			w.step()
			for zone in crews:
				for a in crews[zone]:
					if was_alive[a.id] and not a.alive:
						deaths[zone] += 1
					was_alive[a.id] = a.alive
		for zone in crews:
			var xp := 0
			for a in crews[zone]:
				xp += _xp_total(a)
			gained[zone] += xp - int(start[zone])
	print("    near: %d xp, %d deaths; far: %d xp, %d deaths (three seeds)" % [gained["near_field"], deaths["near_field"], gained["far_field"], deaths["far_field"]])
	check(gained["near_field"] > 0, "they gain experience")
	# 20% (was 10%) far against near: with creatures at random spots (TWEAKS R4,
	# at most 1.5 times as many, owner 2026-12-03) the experience is a fifth
	# of what it was, so the same noise is a larger share (6,778 against 5,622).
	check(absi(int(gained["far_field"]) - int(gained["near_field"])) <= int(0.2 * float(gained["near_field"])), "as much far as near (within 20%%: %d against %d)" % [gained["far_field"], gained["near_field"]])
	# The reference measured on 2026-12-04 after TWEAKS R8b (Survival from effort,
	# a quarter practice; was 6,778 at R4, 6,570 at R8's full practice): level-4
	# crews gain a little less than when mending trained Survival.
	check(absi(int(gained["near_field"]) - 5899) <= int(0.1 * 5899.0), "experience is where TWEAKS R8b measured it (%d against 5899, within 10%%)" % gained["near_field"])
	check(absi(int(deaths["far_field"]) - int(deaths["near_field"])) <= 2, "and die as often (%d against %d)" % [deaths["far_field"], deaths["near_field"]])


func _xp_total(a) -> int:
	var xp: int = a.xp
	for l in range(1, a.level):
		xp += Combat.xp_for_level(l)
	return xp


## docs/SPEED.md S5: in a far zone over 400 ticks every living adventurer
## decides at least 3 times, and every creature awake throughout at least
## once (by its zone's own clock, nobody's turn is skipped for ever).
func test_far_nobody_starves() -> void:
	var parts: Array = tier_world(31, "southfields")
	var w = parts[0]
	var home: String = w.map.name
	w._use_zone("far_field")
	var crew: Array = []
	for i in range(12):
		crew.append(adventurer_at(w, w._free_near(w.map.spawn + Vector2i(3 + i, 3)), "warrior", 4, "concord", {"sociable": 0.0}))
	var bodies: Array = w.entities.values()
	w._use_zone(home)
	w.step()
	check(int(w.zones["far_field"].get("tier", 0)) == 1, "the copied field is a far zone")
	for e in bodies:
		e.decisions = 0
	var awake_all := {}
	for e in bodies:
		awake_all[e.id] = true
	for t in range(400):
		w.step()
		for id in w.zones["far_field"].get("asleep", {}):
			awake_all.erase(id)
	var starved: Array = []
	for a in crew:
		if a.alive and a.decisions < 3:
			starved.append("%s %d: %d" % [a.display_name, a.id, a.decisions])
	for e in bodies:
		if e.kind == "npc" and e.alive and awake_all.has(e.id) and e.faction == "" and e.hostile and e.decisions < 1:
			starved.append("%s %d: %d" % [e.template, e.id, e.decisions])
	check(starved.is_empty(), "nobody starves (%s)" % str(starved.slice(0, 4)))


## docs/SPEED.md S5: you walk into a far zone mid-fight. The fight goes on,
## nobody moves more than a tile a tick, and no timer runs wild.
func test_far_arrival() -> void:
	var parts: Array = tier_world(41, "southfields")
	var w = parts[0]
	var home: String = w.map.name
	w._use_zone("far_field")
	for id in w.entities.keys():
		if w.entities[id].kind == "npc":
			w.occupancy.erase(w.entities[id].pos)
			w.entities.erase(id)
	var at: Vector2i = w._free_near(w.map.spawn + Vector2i(6, 6))
	var a = adventurer_at(w, at, "warrior", 10, "concord", {"sociable": 0.0})
	var wolf = w.spawn_npc("wolf", w._free_near(at + Vector2i(2, 0)))
	wolf.level = 9
	wolf.max_hp = 2000
	wolf.hp = wolf.max_hp
	w._use_zone(home)
	for t in range(40):
		w.step()
	check(int(w.zones["far_field"].get("tier", 0)) == 1 and (a.target_id == wolf.id or wolf.target_id == a.id), "a fight is under way in the far zone")
	w.travel("far_field", w._free_near(at + Vector2i(0, 4)))
	var jumps := 0
	var wild := 0
	var before := {a.id: a.pos, wolf.id: wolf.pos}
	for t in range(80):
		w.step()
		for e in [a, wolf]:
			if e.alive and w.distance(e.pos, before[e.id]) > 1:
				jumps += 1
			before[e.id] = e.pos
			for which in ["move", "attack", "cast", "item"]:
				if w.cooldown_left(e, which) > 200:
					wild += 1
	check(int(w.zones["far_field"].get("tier", 0)) == 0, "your arrival makes it a near zone at once")
	check(a.alive and wolf.hp < wolf.max_hp and (a.target_id == wolf.id or not wolf.alive), "the fight goes on")
	check(jumps == 0, "nobody moves more than a tile a tick (%d jumps)" % jumps)
	check(wild == 0, "no timer runs wild (%d)" % wild)


## docs/SPEED.md S6: the creatures' hand-written walk chooses as the table
## walk does. A session world for 600 ticks each way ends the same.
func test_creature_turn() -> void:
	var ends: Array[String] = []
	for hand in [true, false]:
		Reasoner.hand_walk = hand
		var w = session_world(300, 20.0)
		for t in range(600):
			w.step()
		var parts: Array[String] = []
		for zn in w.zones:
			w._use_zone(zn)
			parts.append(snapshot(w))
		ends.append("|".join(parts))
	Reasoner.hand_walk = true
	check(ends[0] == ends[1], "the hand-written walk and the table walk end in the same world")


## docs/SPEED.md S7, written before the change: a zone four or more exits
## from you runs in outline; after 6,000 ticks there it comes back to full
## rules without a seam: every body on a walkable tile, nobody inside
## another, nobody above its maximum health, no target that is dead.
func test_outline_no_seam() -> void:
	var parts: Array = tier_world(61, "southfields")
	var w = parts[0]
	var home: String = w.map.name
	w.outline_on = true
	var far = MapLoader.load_file("res://maps/southfields.json")
	far.name = "outline_field"
	w.add_zone(far)
	w._use_zone("outline_field")
	for i in range(16):
		adventurer_at(w, w._free_near(w.map.spawn + Vector2i(3 + i % 4, 3 + i / 4)), ["warrior", "hunter", "cleric", "mage"][i % 4], 6, "concord", {"sociable": 0.0})
	w._use_zone(home)
	w.step()
	check(int(w.zones["outline_field"].get("tier", 0)) == 2, "an unlinked zone is in outline")
	for t in range(6000):
		w.step()
	# You arrive: the zone comes back to full rules. Checked at the hand-back
	# itself, before a full-rules step (in which a creature may die while
	# someone still holds it as a target, as the full rules allow).
	w.travel("outline_field", w.zones["outline_field"]["map"].spawn)
	w._zone_order()
	check(int(w.zones["outline_field"].get("tier", 2)) == 0, "your arrival brings it back to full rules")
	var wrong: Array = []
	var taken := {}
	for e in w.entities.values():
		if not e.alive:
			continue
		if w.map.is_blocked(e.pos):
			wrong.append("%d on a blocked tile %s" % [e.id, e.pos])
		if taken.has(e.pos):
			wrong.append("%d and %d on %s" % [e.id, taken[e.pos], e.pos])
		taken[e.pos] = e.id
		if e.hp > e.max_hp:
			wrong.append("%d above its health" % e.id)
		if e.target_id >= 0:
			var t = w.entities.get(e.target_id)
			if t != null and not t.alive:
				wrong.append("%d targets a dead %d" % [e.id, e.target_id])
	check(wrong.is_empty(), "no seam (%s)" % str(wrong.slice(0, 4)))


## docs/SPEED.md S7: the outline's table is built from the combat rules of
## now (rebuild: tools/build_outline.sh), and its roaming radius is the
## senses'.
func test_outline_table() -> void:
	var now: String = OutlineTable.rules_hash()
	# A note, never a failure (owner's coordinator, 2026-12-02): balance
	# commits change sim/data.gd one number at a time, and a table a little
	# out of date only shifts outline lives a little. The guard against
	# drift is test_outline_same_lives (optional); rebuild after a wave of
	# combat changes.
	if OutlineTable.HASH != now:
		print("    note: the outline table is older than content/*.json or sim/combat.gd; rebuild it after this wave of changes: tools/build_outline.sh (20 to 40 minutes)")
	check(OutlineTable.T.size() > 1000, "and covers every class, band and creature (%d entries)" % OutlineTable.T.size())
	check(Outline.ROAM_RADIUS == Senses.ROAM_RADIUS, "the outline roams as far as the senses look")


## docs/SPEED.md S7, written before the change (OPTIONAL: run it by name,
## about a quarter of an hour). Six classes at levels 5, 15 and 30, 20
## adventurers each for 24,000 ticks in a field of their level, under full
## rules and in outline: experience, deaths and gold an hour within 15%.
func test_outline_same_lives() -> void:
	var fields := {5: "southfields", 15: "greywood", 30: "frozen_shore"}
	var classes: Array = ["warrior", "hunter", "mage", "cleric", "assassin", "paladin"]
	var lines: Array[String] = []
	var off := 0
	for level in fields:
		var got := {}
		for outline in [false, true]:
			var parts: Array = tier_world(91 + level, fields[level])
			var w = parts[0]
			w.outline_on = outline
			var home: String = w.map.name
			var zone: String = "far_field"
			w._use_zone(zone)
			# Only the crew hunts here: the map's own adventurers would take
			# kills the comparison counts as the crew's.
			for id in w.entities.keys():
				if w.entities[id].kind == "adventurer":
					w.occupancy.erase(w.entities[id].pos)
					w.entities.erase(id)
			var crew: Array = []
			for i in range(20):
				var at: Vector2i = w._free_near(w.map.spawn + Vector2i(4 + i % 5, 4 + i / 5))
				crew.append(adventurer_at(w, at, classes[i % classes.size()], level, "concord", {"sociable": 0.0}))
			w._use_zone(home)
			# In outline: the far field moved out of reach (4+ exits).
			if outline:
				w.zones["hop_test"]["map"].exits.clear()
				w._tier_key = ""
			var xp0 := 0
			var gold0 := 0
			var was := {}
			var deaths := 0
			for a in crew:
				xp0 += _xp_total(a)
				gold0 += a.gold
				was[a.id] = true
			for t in range(24000):
				w.step()
				for a in crew:
					if was[a.id] and not a.alive:
						deaths += 1
					was[a.id] = a.alive
			# A far zone is current as of its last catch-up (S7b): bring it to
			# now before counting.
			if outline:
				w._use_zone(zone)
				Outline.catch_up(w, w.tick)
				w._use_zone(home)
			var xp := 0
			var gold := 0
			for a in crew:
				xp += _xp_total(a)
				gold += a.gold
			got[outline] = [xp - xp0, deaths, gold - gold0, int(w.zones[zone].get("tier", 0))]
		var full: Array = got[false]
		var out: Array = got[true]
		lines.append("level %d: full xp %d deaths %d gold %d; outline (tier %d) xp %d deaths %d gold %d" % [level, full[0], full[1], full[2], out[3], out[0], out[1], out[2]])
		if absf(float(out[0]) - float(full[0])) > 0.15 * maxf(1.0, float(full[0])):
			off += 1
		# Gold: within 30%, or 1,500 (75 a head over the twenty minutes),
		# whichever is more. It comes from which creatures die more than from
		# looting (full rules pick up 94% of what drops), and at level 30
		# almost none drops (295 in a run) while one death drops a purse.
		if absf(float(out[2]) - float(full[2])) > maxf(1500.0, 0.30 * absf(float(full[2]))):
			off += 1
		if absi(int(out[1]) - int(full[1])) > maxi(2, int(0.15 * float(full[1]))):
			off += 1
	for line in lines:
		print("    " + line)
	check(off == 0, "lives in outline match full rules within 15%% (%d off)" % off)


## docs/SPEED.md S7b: a far zone caught up once after 12,000 ticks ends like
## one caught up every 200 ticks: experience, deaths and gold within 15%
## (gold within 15% or 1,000, as in test_outline_same_lives).
func test_outline_catch_up() -> void:
	var got: Array = []
	for every in [12000, 200]:
		var parts: Array = tier_world(131, "greywood")
		var w = parts[0]
		w.outline_on = true
		var home: String = w.map.name
		w._use_zone("far_field")
		for id in w.entities.keys():
			if w.entities[id].kind == "adventurer":
				w.occupancy.erase(w.entities[id].pos)
				w.entities.erase(id)
		var crew: Array = []
		for i in range(20):
			crew.append(adventurer_at(w, w._free_near(w.map.spawn + Vector2i(4 + i % 5, 4 + i / 5)), ["warrior", "hunter", "mage", "cleric", "assassin", "paladin"][i % 6], 15, "concord", {"sociable": 0.0}))
		w._use_zone(home)
		w.zones["hop_test"]["map"].exits.clear()
		w._tier_key = ""
		var xp0 := 0
		var gold0 := 0
		for a in crew:
			xp0 += _xp_total(a)
			gold0 += a.gold
		var deaths := 0
		for t in range(12000):
			# Only the caught-ups this test asks for.
			w.zones["far_field"]["due"] = 1 << 40
			w.step()
			if (t + 1) % every == 0:
				w._use_zone("far_field")
				Outline.catch_up(w, w.tick)
				w._use_zone(home)
		var xp := 0
		var gold := 0
		for a in crew:
			xp += _xp_total(a)
			gold += a.gold
			if a.mind.has("died_at"):
				deaths += 1
		got.append([xp - xp0, deaths, gold - gold0])
	print("    caught up once: xp %d, died %d, gold %d; every 200 ticks: xp %d, died %d, gold %d" % [got[0][0], got[0][1], got[0][2], got[1][0], got[1][1], got[1][2]])
	check(got[0][0] > 0, "the far zone's adventurers progress")
	check(absf(float(got[0][0]) - float(got[1][0])) <= 0.15 * float(got[1][0]), "caught up once or often, the same experience within 15%")
	check(absi(int(got[0][1]) - int(got[1][1])) <= 2, "the same deaths, within 2")
	check(absf(float(got[0][2]) - float(got[1][2])) <= maxf(1000.0, 0.15 * absf(float(got[1][2]))), "and the same gold")
