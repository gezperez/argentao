extends "res://tests/base.gd"
## Moving, fighting, spells, classes, creatures' abilities, skills and effects.

const TESTS: Array[String] = [
	"test_survival_by_effort",
	"test_event_weapon_kind",
	"test_hiding_moves",
	"test_move_and_cooldown",
	"test_wall_blocks_but_turns",
	"test_occupancy_blocks",
	"test_melee_kills_and_rewards",
	"test_spell_rules",
	"test_ai_chases_and_hits",
	"test_safe_zone",
	"test_player_death_and_respawn",
	"test_level_up",
	"test_pathfinding_around_wall",
	"test_classes",
	"test_spell_kinds",
	"test_common_ladder",
	"test_spell_groups",
	"test_revive_veil_gate",
	"test_warrior_spells_beyond",
	"test_signatures",
	"test_creature_abilities",
	"test_slip_past_creature",
	"test_new_skills",
	"test_assassin",
	"test_assassin_mana",
	"test_rogue_removed",
	"test_wanderer_removed",
	"test_races_and_attributes",
	"test_combat_rules",
	"test_shield_blocks_missiles",
	"test_stamina",
	"test_creation",
	"test_archery",
	"test_line_of_sight",
	"test_creature_casters",
	"test_levels_and_families",
	"test_gladiator",
	"test_brawling",
	"test_effects",
	"test_skill_caps",
	"test_practice",
	"test_dump_and_recording",
]

const Dump = preload("res://sim/dump.gd")
const Recorder = preload("res://sim/recorder.gd")


## Hit, miss and block events say what struck (docs/SERVER.md 8.7).
func test_survival_by_effort() -> void:
	# docs/TWEAKS.md R8: Survival trains when stamina is spent, and speeds stamina back.
	var w = new_char("warrior")
	var p = w.player
	p.skills["survival"] = 0
	p.practice.erase("survival")
	# A blow.
	w.spawn_npc("bandit", Vector2i(6, 5)).skills["melee"] = 0
	p.pos = Vector2i(5, 5)
	p.heading = Vector2i(1, 0)
	w.try_attack(p)
	check(int(p.practice.get("survival", 0)) == Data.PRACTICE_EFFORT, "a blow is a quarter practice of Survival (%d)" % int(p.practice.get("survival", 0)))
	# A gathering stroke.
	var g = new_char("warrior")
	var gp = g.player
	g.map.set_tile(Vector2i(5, 6), Tiles.TREE)
	g.add_item(gp, "hatchet")
	gp.heading = Vector2i(0, 1)
	run(g, World.GATHER_DELAY)
	gp.practice.erase("survival")
	g.try_gather(gp)
	check(int(gp.practice.get("survival", 0)) == Data.PRACTICE_EFFORT, "a gathering stroke is a quarter practice of Survival (%d)" % int(gp.practice.get("survival", 0)))
	# A hide try.
	var h = new_char("assassin")
	var hp = h.player
	hp.practice.erase("survival")
	hp.hide_ready = 0
	h.try_hide(hp)
	check(int(hp.practice.get("survival", 0)) == Data.PRACTICE_EFFORT, "a hide try is a quarter practice of Survival (%d)" % int(hp.practice.get("survival", 0)))
	# Mending out of a fight no longer trains it.
	var r = open_world()
	var rp = r.player
	rp.hp = 10
	rp.last_fight = r.tick - Data.CALM_TICKS
	rp.practice.erase("survival")
	run(r, World.REGEN_INTERVAL * 5)
	check(not rp.practice.has("survival") and int(rp.skills.get("survival", 0)) == 0, "resting out of a fight trains nothing")
	# Stamina comes back faster with Survival, in a fight and out of it.
	for calm in [false, true]:
		var back := []
		for sv in [0, 100]:
			var q = open_world()
			var qp = q.player
			qp.skills["survival"] = sv
			qp.sta = 0
			qp.sta_carry = 0
			qp.hp = qp.max_hp
			qp.last_fight = q.tick - (Data.CALM_TICKS if calm else 0)
			if not calm:
				qp.last_fight = q.tick + 100000
			run(q, World.REGEN_INTERVAL)
			back.append(qp.sta)
		check(back[0] > 0 and back[1] == back[0] * 2 or (calm and back[1] > back[0]), "stamina returns about twice as fast at Survival 100 (%s, calm %s)" % [str(back), str(calm)])
	# The hundredths are kept, not lost: Survival 10 pays 2.2 a step, so 5 steps give 11.
	var c = open_world()
	var cp = c.player
	cp.skills["survival"] = 10
	cp.sta = 0
	cp.sta_carry = 0
	cp.last_fight = c.tick + 100000
	run(c, World.REGEN_INTERVAL / 4 * 5)
	check(cp.sta == 11 and cp.sta_carry == 0, "the fraction is carried: 5 steps at Survival 10 give 11 (%d, carry %d)" % [cp.sta, cp.sta_carry])
	# The out-of-fight bonus is the one it was.
	check(Combat.survival_gain(cp, 100) == int(round(100 * (Data.SURVIVAL_BASE + 10 * Data.SURVIVAL_PER_SKILL))), "the out-of-fight bonus is unchanged")


func test_event_weapon_kind() -> void:
	var w = open_world()
	var p = w.player
	p.equipment.erase("weapon")
	check(w.weapon_kind(p) == "fists", "nothing in hand: fists")
	for pair in [["dawn_sword_1", "blade"], ["war_axe", "blade"], ["blessed_mace", "blunt"], ["dawn_staff_1", "staff"], ["dawn_bow_1", "bow"], ["dawn_knuckles_1", "fists"]]:
		p.equipment["weapon"] = pair[0]
		check(w.weapon_kind(p) == pair[1], "%s is %s" % [pair[0], pair[1]])
	var adder = w.spawn_npc("adder", Vector2i(6, 5))
	check(w.weapon_kind(adder) == "serpent", "an adder strikes as a serpent")
	# The events carry it.
	p.equipment["weapon"] = "dawn_sword_1"
	p.pos = Vector2i(5, 5)
	p.heading = Vector2i(1, 0)
	adder.hp = 100000
	adder.max_hp = 100000
	w.events.clear()
	var seen := {}
	for i in range(200):
		w.try_attack(p)
		w.step()
		for ev in w.events:
			if ev["type"] in ["hit", "miss", "block"] and ev.has("weapon"):
				seen[ev["type"] + ":" + ev["weapon"]] = true
		w.events.clear()
	check(seen.has("hit:blade") or seen.has("miss:blade"), "the player's blows say blade (%s)" % str(seen.keys()))


func test_move_and_cooldown() -> void:
	var w = open_world()
	var p = w.player
	check(w.try_move(p, Vector2i(1, 0)), "first step succeeds")
	check(p.pos == Vector2i(6, 5), "player moved one tile")
	check(not w.try_move(p, Vector2i(1, 0)), "second step is on cooldown")
	run(w, p.move_delay)
	check(w.try_move(p, Vector2i(0, -1)), "step after cooldown succeeds")
	check(p.pos == Vector2i(6, 4), "player moved up")
	check(w.entity_at(Vector2i(5, 5)) == null, "old tile is released")


func test_wall_blocks_but_turns() -> void:
	var w = open_world()
	w.map.set_tile(Vector2i(6, 5), Tiles.WALL)
	check(not w.try_move(w.player, Vector2i(1, 0)), "wall blocks the step")
	check(w.player.pos == Vector2i(5, 5), "player stays put")
	check(w.player.heading == Vector2i(1, 0), "player still turns to face the wall")
	w.map.set_tile(Vector2i(5, 6), Tiles.WATER)
	check(not w.try_move(w.player, Vector2i(0, 1)), "water blocks the step")
	check(not w.try_move(w.player, Vector2i(-1, 0)) or w.player.pos == Vector2i(4, 5), "open tile is fine")


func test_occupancy_blocks() -> void:
	var w = open_world()
	w.spawn_npc("merchant", Vector2i(6, 5))
	check(not w.try_move(w.player, Vector2i(1, 0)), "cannot walk into another actor")


func test_melee_kills_and_rewards() -> void:
	var w = open_world()
	var p = w.player
	p.skills["melee"] = 100
	var wolf = w.spawn_npc("wolf", Vector2i(6, 5))
	p.heading = Vector2i(1, 0)
	var ticks := 0
	while wolf.alive and ticks < 600:
		var d: Vector2i = wolf.pos - p.pos
		if absi(d.x) + absi(d.y) == 1:
			p.heading = d
		w.try_attack(p)
		w.step()
		ticks += 1
	check(not wolf.alive, "wolf dies")
	check(p.xp > 0 or p.level > 1, "player gains experience")
	check(w.entity_at(wolf.pos) == null or w.entity_at(wolf.pos) != wolf, "dead wolf frees its tile")
	run(w, World.NPC_RESPAWN_TICKS + 5)
	check(wolf.alive and wolf.hp == wolf.max_hp, "wolf respawns at full health")


func test_spell_rules() -> void:
	var w = open_world(1, "mage")
	var p = w.player
	var far = w.spawn_npc("skeleton", Vector2i(18, 18))
	check(not w.try_cast(p, "spark", far.pos), "out of range cast fails")
	check(p.mana == p.max_mana, "failed cast costs no mana")
	var near = w.spawn_npc("skeleton", Vector2i(9, 5))
	check(w.try_cast(p, "spark", near.pos), "in range cast succeeds")
	check(p.mana == p.max_mana - 12, "cast costs mana")
	check(near.hp < near.max_hp, "spell deals damage")
	check(not w.try_cast(p, "spark", near.pos), "cast is on cooldown")
	p.cast_at = 0
	p.mana = 3
	check(not w.try_cast(p, "spark", near.pos), "cast without mana fails")
	p.mana = 60
	p.hp = 10
	p.learned.append("mend")  # bought from the magician (ITEMS I7)
	check(w.try_cast(p, "mend", p.pos), "mend succeeds")
	check(p.hp > 10, "mend heals")
	check(not w.try_cast(p, "spark", Vector2i(1, 1)), "cast at empty tile fails")


func test_ai_chases_and_hits() -> void:
	var w = open_world()
	var p = w.player
	p.skills["evasion"] = 0
	var wolf = w.spawn_npc("wolf", Vector2i(9, 5))
	wolf.skills["melee"] = 100
	run(w, 200)
	var d: Vector2i = wolf.pos - p.pos
	check(absi(d.x) + absi(d.y) == 1, "wolf closes to melee range")
	check(p.hp < p.max_hp, "wolf damages the player")


func test_safe_zone() -> void:
	var w = open_world()
	var p = w.player
	w.map.safe_rect = Rect2i(0, 0, 8, 8)
	var wolf = w.spawn_npc("wolf", Vector2i(10, 5))
	run(w, 300)
	check(not w.map.is_safe(wolf.pos), "hostile creature never enters the town")
	check(p.hp == p.max_hp, "player is unharmed in the town")
	wolf.hp = wolf.max_hp
	w.occupancy.erase(wolf.pos)
	wolf.pos = Vector2i(6, 5)
	w.occupancy[wolf.pos] = wolf.id
	p.heading = Vector2i(1, 0)
	w.try_attack(p)
	check(wolf.hp == wolf.max_hp, "no fighting inside the town")


func test_player_death_and_respawn() -> void:
	var w = open_world()
	var p = w.player
	p.hp = 1
	p.gold = 100
	p.skills["evasion"] = 0
	var wolf = w.spawn_npc("wolf", Vector2i(6, 5))
	wolf.skills["melee"] = 100
	var ticks := 0
	while p.alive and ticks < 400:
		w.step()
		ticks += 1
	check(not p.alive, "player dies")
	check(p.gold == 0, "a purse under 10,000 gold is lost")
	check(p.inventory.is_empty() and p.equipment.is_empty(), "everything carried and worn is dropped out in the open")
	var bag: Dictionary = w.ground.get(Vector2i(5, 5), {})
	check(bag.get("bag", false) and int(bag["expires"]) == -1 and bag["items"].size() > 0 and int(bag["gold"]) == 100,
		"into a bag, with the gold, that stays where the player fell")
	run(w, World.PLAYER_RESPAWN_TICKS + 2)
	# Off the Isle the dead walk as ghosts until a priest raises them (IAO).
	check(not p.alive and p.ghost, "the dead player walks as a ghost, with no timer to wake")
	check(w.resurrect(p) and p.alive and p.hp == p.max_hp and w.entity_at(p.pos) == p, "a priest's raising brings it back at full health")


func test_level_up() -> void:
	var w = open_world()
	var p = w.player
	var hp_before: int = p.max_hp
	var gained: int = Combat.grant_xp(p, Combat.xp_for_level(1) + 5)
	check(gained == 1 and p.level == 2, "enough xp raises one level")
	check(p.max_hp == hp_before + 16, "level up raises max hp")
	check(p.xp == 5, "leftover xp carries over")


func test_pathfinding_around_wall() -> void:
	var w = open_world()
	var p = w.player
	p.skills["evasion"] = 0
	# Enough health to outlast the walk: this is about the route, not the fight.
	p.max_hp = 100000
	p.hp = p.max_hp
	# A wall between the two, open only at its top end.
	for y in range(2, 9):
		w.map.set_tile(Vector2i(7, y), Tiles.WALL)
	var wolf = w.spawn_npc("wolf", Vector2i(9, 5))
	wolf.skills["melee"] = 100
	check(w.path_step(wolf, p.pos, 10) != Vector2i.ZERO, "a route around the wall exists")
	run(w, 400)
	var d: Vector2i = wolf.pos - p.pos
	check(absi(d.x) + absi(d.y) == 1, "wolf walks around the wall to reach the player")
	var boxed = open_world()
	for q in [Vector2i(4, 5), Vector2i(6, 5), Vector2i(5, 4), Vector2i(5, 6)]:
		boxed.map.set_tile(q, Tiles.WALL)
	var far = boxed.spawn_npc("wolf", Vector2i(9, 5))
	check(boxed.path_step(far, boxed.player.pos, 10) == Vector2i.ZERO, "no route to a walled-in target")


## SPELLS S0: every spell has a kind the engine casts and a gate (Magic for
## mana spells, level for warrior spells); a share-of-mana price grows with
## the pool; "who" gives the classes, and the scrolls follow it; a spell
## known from before the gates stays castable.
func test_spell_kinds() -> void:
	for id in Data.SPELLS:
		var sp: Dictionary = Data.SPELLS[id]
		check(str(sp.get("kind", "")) in World.SPELL_KINDS, "%s has a kind the engine casts (%s)" % [id, sp.get("kind", "")])
		check(sp.has("magic") != sp.has("sta") and (sp.has("magic") or sp.has("level")), "%s has one gate: Magic for a mana spell, level for a warrior spell" % id)
		check(not Combat.spell_classes(id).is_empty() and Combat.spell_classes(id).all(func(c): return Data.CLASSES.has(c)), "%s names classes that exist" % id)
	# Groups: casters also learn the half-casters' spells.
	check(Combat.classes_for_who("common") == Data.CLASSES.keys().filter(func(c): return Combat.magic_group(c) != ""), "common: every class with a magic group")
	check(Combat.classes_for_who("half_casters").has("cleric") and Combat.classes_for_who("half_casters").has("mage") and not Combat.classes_for_who("half_casters").has("paladin"), "half-casters: the cleric, and the mage too")
	check(Combat.classes_for_who("casters") == ["mage"] and Combat.classes_for_who("half_fighters").has("paladin") and not Combat.classes_for_who("half_fighters").has("warrior"), "casters, half-fighters")
	for c in Data.CLASSES:
		check((Combat.magic_group(c) != "") == (int(Data.CLASSES[c]["mana"]) > 0), "%s has a magic group exactly when it has mana" % c)
	# The scrolls teach the same classes as before (ITEMS I7), now worked out.
	check(Combat.spell_classes("purify") == ["cleric"], "Purify is the cleric's (Firebolt is everyone's since S1)")
	var mana_classes: Array = Data.CLASSES.keys().filter(func(c): return int(Data.CLASSES[c]["mana"]) > 0)
	check(Combat.spell_classes("mend") == mana_classes and Combat.spell_classes("release") == mana_classes, "Mend and Release are every mana class's")
	# A share of mana: more for a larger pool, never nothing.
	var small = new_char("paladin").player
	var big = new_char("mage").player
	raise_to(big, 30)
	var share := {"mana_pct": 35}
	check(Combat.spell_cost(big, share) > Combat.spell_cost(small, share) and Combat.spell_cost(small, share) == maxi(1, small.max_mana * 35 / 100),
		"a share-of-mana spell costs more for a larger pool (%d vs %d)" % [Combat.spell_cost(big, share), Combat.spell_cost(small, share)])
	check(Combat.spell_cost(big, Data.SPELLS["spark"]) == 12, "a flat price stays flat")
	# Warrior spells keep their own cooldown and leave the shared one alone.
	var ww = new_char("warrior")
	var wp = ww.player
	raise_to(wp, 12)
	wp.cast_at = 0
	ww.apply_effect(wp, "rooted", 100)
	check(ww.try_cast(wp, "break_free", wp.pos) and wp.cast_at == 0 and int(wp.spell_ready.get("break_free", 0)) > ww.tick, "Break Free sets its own cooldown, not the shared one")
	# Known from before the gates: castable whatever the Magic.
	var old = new_char("mage")
	raise_to(old.player, 5)
	var d: Dictionary = JSON.parse_string(JSON.stringify(old.player.to_dict()))
	d.erase("scrolls")
	d["learned"] = []
	var back = new_char("mage")
	back.player.from_dict(d)
	var dummy = back.spawn_npc("skeleton", back.player.pos + Vector2i(3, 0))
	check(int(back.player.skills.get("magic", 0)) < 20 and back.player.grandfathered.has("firebolt") and back.try_cast(back.player, "firebolt", dummy.pos),
		"a level 5 mage from an older save casts Firebolt with Magic %d" % int(back.player.skills.get("magic", 0)))
	var fresh = new_char("mage")
	fresh.player.learned.append("firebolt")
	var target = fresh.spawn_npc("skeleton", fresh.player.pos + Vector2i(3, 0))
	check(not fresh.try_cast(fresh.player, "firebolt", target.pos), "a new mage without the Magic cannot")


## SPELLS S1: the common ladder. Firebolt and Greater Mend are every mana
## class's; three new bolts and two holds.
func test_common_ladder() -> void:
	var mana_classes: Array = Data.CLASSES.keys().filter(func(c): return int(Data.CLASSES[c]["mana"]) > 0)
	for id in ["firebolt", "greater_mend", "frost_shard", "arc_bolt", "thunderclap", "snare", "bind"]:
		check(Combat.spell_classes(id) == mana_classes, "%s may be learned by every class with mana" % id)
		check(Data.ITEMS.keys().filter(func(it): return Data.ITEMS[it].get("teaches", "") == id).size() == 1 and Data.NPCS["magician"]["sells"].has("scroll_" + id), "%s has one scroll, sold by the magician" % id)
	var w = new_char("paladin")
	var p = w.player
	raise_to(p, 50)
	p.skills["magic"] = 100
	for id in ["firebolt", "frost_shard", "arc_bolt", "thunderclap", "snare", "bind"]:
		p.learned.append(id)
	# Each bolt's damage lies in its scaled range over 1,000 seeded casts.
	var dummy = w.spawn_npc("skeleton", p.pos + Vector2i(3, 0))
	dummy.armor = 0
	dummy.ward = 0
	for id in ["spark", "firebolt", "frost_shard", "arc_bolt", "thunderclap"]:
		var span: Vector2i = Combat.spell_range(p, Data.SPELLS[id], "min", "max")
		var lo := 1000000
		var hi := 0
		var slowed := 0
		for i in range(1000):
			p.cast_at = 0
			p.mana = p.max_mana
			dummy.hp = 1000000
			dummy.effects.erase("slowed")
			if not w.try_cast(p, id, dummy.pos):
				lo = -1
				break
			var dealt: int = 1000000 - dummy.hp
			lo = mini(lo, dealt)
			hi = maxi(hi, dealt)
			if dummy.effects.has("slowed"):
				slowed += 1
		check(lo >= span.x and hi <= span.y and lo < hi, "%s hits within %d-%d over 1,000 casts (%d-%d)" % [id, span.x, span.y, lo, hi])
		if id == "frost_shard":
			check(slowed >= 420 and slowed <= 580, "Frost Shard slows about half the time (%d in 1,000)" % slowed)
	# Snare: a wolf stops moving, and still strikes.
	var sw = new_char("paladin")
	var sp = sw.player
	raise_to(sp, 50)
	sp.skills["magic"] = 100
	sp.learned.append("snare")
	var wolf = sw.spawn_npc("wolf", sp.pos + Vector2i(3, 0))
	check(sw.try_cast(sp, "snare", wolf.pos) and wolf.effects.has("rooted"), "Snare roots a wolf")
	var at: Vector2i = wolf.pos
	for t in range(30):
		sw.step()
	check(wolf.pos == at and wolf.effects.has("rooted"), "it does not move while rooted")
	var near = sw.spawn_npc("wolf", sp.pos + Vector2i(1, 0))
	sp.cast_at = 0
	sp.mana = sp.max_mana
	near.effects.erase("steadied")
	sw.try_cast(sp, "snare", near.pos)
	sp.max_hp = 100000
	sp.hp = sp.max_hp
	for t in range(100):
		sw.step()
	check(near.effects.has("rooted") or sp.hp < sp.max_hp, "a rooted wolf beside you still strikes (%d hp lost)" % (sp.max_hp - sp.hp))
	check(sp.hp < sp.max_hp, "and did strike")
	# Bind: half as long on a boss; a second Bind while steadied does nothing.
	var bw = new_char("paladin")
	var bp = bw.player
	raise_to(bp, 50)
	bp.skills["magic"] = 100
	bp.learned.append("bind")
	var foe = bw.spawn_npc("wolf", bp.pos + Vector2i(3, 0))
	# The Rat Matron takes holds at the boss share, a half (Greymane, a
	# pack leader, keeps more of them).
	var boss = bw.spawn_npc("rat_matron", bp.pos + Vector2i(0, 3))
	check(bw.try_cast(bp, "bind", foe.pos) and foe.effects.has("paralysed"), "Bind paralyses a wolf")
	var foe_left: int = int(foe.effects["paralysed"]) - bw.tick
	bp.cast_at = 0
	bp.mana = bp.max_mana
	check(bw.try_cast(bp, "bind", boss.pos) and boss.effects.has("paralysed"), "and a boss")
	var boss_left: int = int(boss.effects["paralysed"]) - bw.tick
	check(boss_left * 2 <= foe_left + 1, "on the boss it lasts half as long (%d vs %d ticks)" % [boss_left, foe_left])
	while foe.effects.has("paralysed"):
		bw.step()
	check(foe.effects.has("steadied"), "when it wears off the wolf is steadied")
	bp.cast_at = 0
	bp.mana = bp.max_mana
	bw.try_cast(bp, "bind", foe.pos)
	check(not foe.effects.has("paralysed"), "a second Bind inside the two seconds does nothing")
	# Adventurers open with a hold when it fits.
	var aw = open_world()
	var caster = adventurer_at(aw, Vector2i(5, 5), "mage", 50)
	caster.learned.append_array(["snare", "bind"])
	caster.skills["magic"] = 100
	caster.mana = caster.max_mana
	var runner = aw.spawn_npc("wolf", Vector2i(8, 5))
	runner.activity = "flee"
	check(Fight._opener(aw, caster, runner, 3) == "snare", "an adventurer snares a target running away")
	var foe_char = adventurer_at(aw, Vector2i(5, 8), "cleric", 30, "host")
	foe_char.activity = "fight"
	check(Fight._opener(aw, caster, foe_char, 3) == "bind", "and binds a character that could cast")
	foe_char.effects["steadied"] = aw.tick + 40
	check(Fight._opener(aw, caster, foe_char, 3) == "", "but not one that is steadied")


## SPELLS S2: the groups of pile A. Areas strike foes only; blindness
## halves hit chance and reach; a ward lasts its time. (True Sight is not in
## pile A, so its test waits with it.)
func test_spell_groups() -> void:
	check(Combat.spell_classes("ember_lash").has("paladin") and not Combat.spell_classes("ember_lash").has("mage"), "Ember Lash is the half-fighters'")
	check(Combat.spell_classes("hailfall").has("cleric") and Combat.spell_classes("hailfall").has("mage") and not Combat.spell_classes("hailfall").has("paladin"), "Hailfall is the half-casters', and the casters'")
	check(Combat.spell_classes("glacial_maw") == ["mage"], "Glacial Maw is the casters'")
	# Hailfall on three wolves and a teammate standing together.
	var w = new_char("cleric")
	var p = w.player
	raise_to(p, 50)
	p.skills["magic"] = 100
	p.learned.append("hailfall")
	var centre: Vector2i = p.pos + Vector2i(4, 0)
	var wolves: Array = []
	for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		var wolf = w.spawn_npc("wolf", centre + d)
		wolf.hp = 1000
		wolves.append(wolf)
	var mate = adventurer_at(w, centre + Vector2i(-1, 1), "warrior", 20)
	Group.form(w, p, mate)
	# Safe mode off: the player may strike anyone, yet an area spares its team.
	p.safe_mode = false
	var mate_hp: int = mate.hp
	check(w.try_cast(p, "hailfall", centre), "Hailfall is cast at a point")
	check(wolves.all(func(x): return x.hp < 1000 and x.effects.has("slowed")), "it hurts and slows the three wolves")
	check(mate.hp == mate_hp, "and not the teammate among them, even with safe mode off")
	check(wolves.all(func(x): return int(x.threat.get(p.id, 0)) > 0), "each wolf struck turns on the caster")
	# Blinded: hit chance and reach halved.
	var bw = new_char("hunter")
	var archer = bw.player
	var prey = bw.spawn_npc("wolf", archer.pos + Vector2i(5, 0))
	var seen_chance: float = Combat.shot_chance(archer, prey)
	bw.apply_effect(archer, "blinded", 120)
	check(is_equal_approx(Combat.shot_chance(archer, prey), seen_chance * 0.5), "a blinded archer hits half as often")
	check(Combat.reach(archer, int(Data.ITEMS[archer.equipment["weapon"]]["range"])) == int(Data.ITEMS[archer.equipment["weapon"]]["range"]) / 2, "and its bow reaches half as far")
	archer.inventory["arrow"] = 10
	archer.attack_at = 0
	check(not bw.try_shoot(archer, prey.pos) and int(archer.inventory["arrow"]) == 10, "so a wolf five tiles off is out of its reach")
	# Second Skin: armour up, gone after 30 seconds.
	var sw = new_char("paladin")
	var sp = sw.player
	raise_to(sp, 50)
	sp.skills["magic"] = 100
	sp.learned.append("second_skin")
	check(sw.try_cast(sp, "second_skin", sp.pos) and sp.effects.has("warded") and int(sp.effect_power.get("warded", 0)) == 4, "Second Skin wards the caster (+4 armour)")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var dummy = sw.spawn_npc("wolf", sp.pos + Vector2i(5, 5))
	sw.apply_effect(dummy, "warded", 600, 4)
	check(Combat.absorb(rng, dummy) == int(dummy.armor) + 4, "a ward adds its power to every blow's armour")
	for t in range(World.TICKS_PER_SECOND * 30 + 5):
		sw.step()
	check(not sp.effects.has("warded"), "after thirty seconds the ward is gone")
	# Adventurers: a ward when the fight starts; an area on three foes.
	var aw = open_world()
	var cleric = adventurer_at(aw, Vector2i(5, 5), "cleric", 50)
	cleric.skills["magic"] = 100
	cleric.learned.append_array(["hailfall"])
	cleric.mana = cleric.max_mana
	var lone = aw.spawn_npc("wolf", Vector2i(9, 5))
	check(Fight._opener(aw, cleric, lone, 4) == "", "one wolf: no area spell")
	for d in [Vector2i(0, 1), Vector2i(1, 1)]:
		aw.spawn_npc("wolf", Vector2i(9, 5) + d)
	check(Fight._opener(aw, cleric, lone, 4) == "hailfall", "three wolves together: Hailfall")
	var pal = adventurer_at(aw, Vector2i(5, 9), "paladin", 50)
	pal.skills["magic"] = 100
	pal.learned.append("second_skin")
	pal.mana = pal.max_mana
	var opening: String = Fight._opener(aw, pal, lone, 4)
	check(opening != "" and Data.SPELLS[opening]["kind"] == "ward", "a paladin wards itself when the fight starts (%s)" % opening)
	pal.effects["warded"] = aw.tick + 600
	check(Fight._opener(aw, pal, lone, 4) != "second_skin", "and not again while warded")


## SPELLS S3: Revive, Veil, Homeward Gate.
func test_revive_veil_gate() -> void:
	# Revive: a ghost raised at a quarter health; an enemy's ghost is not.
	var w = new_char("warrior")
	var p = w.player
	w.map.landmass = "mainland"
	raise_to(p, 20)
	var healer = adventurer_at(w, p.pos + Vector2i(3, 0), "cleric", 50)
	healer.skills["magic"] = 100
	healer.learned.append("revive")
	healer.mana = healer.max_mana
	var foe = adventurer_at(w, p.pos + Vector2i(0, 3), "cleric", 50, "host")
	foe.skills["magic"] = 100
	foe.learned.append("revive")
	foe.mana = foe.max_mana
	w._kill(p, p)
	check(p.ghost and not p.alive, "the player dies a ghost")
	check(not w.try_cast(foe, "revive", p.pos) and p.ghost and foe.mana == foe.max_mana, "one of the other side does not raise you, and spends nothing")
	check(w.try_cast(healer, "revive", p.pos) and p.alive and not p.ghost and p.hp == maxi(1, p.max_hp / 4), "Revive raises you at a quarter health (%d of %d)" % [p.hp, p.max_hp])
	# A teammate who knows Revive raises you by itself, once nothing is on it.
	var tw = new_char("warrior")
	var tp = tw.player
	tw.map.landmass = "mainland"
	var mate = adventurer_at(tw, tp.pos + Vector2i(2, 0), "cleric", 50)
	mate.skills["magic"] = 100
	mate.learned.append("revive")
	mate.mana = mate.max_mana
	Group.form(tw, tp, mate)
	tw._kill(tp, tp)
	Reflexes.spells(tw, mate)
	check(tp.alive and not tp.ghost, "a teammate who knows Revive raises you")
	# The player's teammate dying near one who knows Revive waits a ghost.
	var third = adventurer_at(tw, tp.pos + Vector2i(0, 2), "warrior", 20)
	check(Group.join(tw, tp.group, third), "a third joins the team")
	tw._kill(third, third)
	check(third.ghost and third.respawn_at - tw.tick >= World.GHOST_WAIT_TICKS - 1, "the player's teammate dying near a raiser waits a ghost for a minute")
	mate.cast_at = 0
	mate.mana = mate.max_mana
	Reflexes.spells(tw, mate)
	check(third.alive and not third.ghost and not tw.zones[tw.map.name].get("dead", {}).has(third.id), "and the raiser brings it back, out of the dead")
	var lone = adventurer_at(tw, tp.pos + Vector2i(6, 6), "warrior", 20)
	tw._kill(lone, lone)
	check(not lone.ghost, "an adventurer with nobody to raise it goes home as before")
	# Veil: 20 seconds through walking; the caster's blow ends it.
	var vw = new_char("mage")
	var vp = vw.player
	raise_to(vp, 50)
	vp.skills["magic"] = 100
	vp.learned.append("veil")
	check(vw.try_cast(vp, "veil", vp.pos) and vp.hidden and vp.effects.has("veiled"), "Veil hides the caster")
	for t in range(10):
		vp.move_at = 0
		vw.try_move(vp, Vector2i(1, 0) if t % 2 == 0 else Vector2i(-1, 0))
		vw.step()
	check(vp.hidden, "walking does not end it")
	for t in range(World.TICKS_PER_SECOND * 20):
		vw.step()
	check(not vp.hidden and not vp.effects.has("veiled"), "after twenty seconds it is gone")
	vp.cast_at = 0
	vp.mana = vp.max_mana
	vw.try_cast(vp, "veil", vp.pos)
	var wolf = vw.spawn_npc("wolf", vp.pos + Vector2i(1, 0))
	vp.heading = Vector2i(1, 0)
	vp.attack_at = 0
	vw.try_attack(vp)
	check(not vp.hidden and not vp.effects.has("veiled"), "the caster's own blow ends it")
	# Homeward Gate: home after 100 ticks still; a blow cancels it.
	var gw = new_char("mage")
	var gp = gw.player
	raise_to(gp, 50)
	gp.skills["magic"] = 100
	gp.learned.append("homeward_gate")
	gp.mana = gp.max_mana
	var spawn: Vector2i = gw.map.spawn
	gp.last_fight = -100000
	check(gw.try_cast(gp, "homeward_gate", gp.pos) and gp.gate_at == gw.tick + 100 and gp.mana < gp.max_mana / 4 + 2, "the gate opens in 100 ticks and costs four fifths of the mana")
	var d: Dictionary = JSON.parse_string(JSON.stringify(gp.to_dict(gw.tick)))
	var copy = new_char("mage").player
	copy.from_dict(d, gw.tick)
	check(copy.gate_at == gp.gate_at, "a save keeps the gate's count")
	gw.occupancy.erase(gp.pos)
	gp.pos = spawn + Vector2i(5, 5)
	gw.occupancy[gp.pos] = gp.id
	for t in range(99):
		gw.step()
	check(gp.pos == spawn + Vector2i(5, 5), "nothing yet at 99 ticks")
	gw.step()
	gw.step()
	check(gp.gate_at == 0 and gw.distance(gp.pos, spawn) <= 1, "after 100 ticks still it takes you home (%s)" % str(gp.pos))
	gp.cast_at = 0
	gp.mana = gp.max_mana
	gw.try_cast(gp, "homeward_gate", gp.pos)
	var at: Vector2i = gp.pos
	var biter = gw.spawn_npc("wolf", gp.pos + Vector2i(0, 1))
	gw._damage(gp, 1, biter)
	check(gp.gate_at == 0, "a blow cancels it")
	gp.cast_at = 0
	gp.mana = gp.max_mana
	check(not gw.try_cast(gp, "homeward_gate", gp.pos) and gp.mana == gp.max_mana, "and in a fight it will not open, spending nothing")


## SPELLS S4: warrior spells beyond Break Free and Frenzy.
func test_warrior_spells_beyond() -> void:
	for c in ["warrior", "gladiator", "hunter"]:
		check(Data.CLASSES[c]["spells"].has("second_wind") and Data.CLASSES[c]["spells"].has("pin"), "the %s has Second Wind and Pin" % c)
	check(Data.CLASSES["warrior"]["spells"].has("war_cry") and Data.CLASSES["gladiator"]["spells"].has("eclipse_fist") and Data.CLASSES["hunter"]["spells"].has("piercing_shot"), "and one of its own each")
	# Second Wind: a fifth of health back, paid in stamina only.
	var w = new_char("warrior")
	var p = w.player
	raise_to(p, 15)
	p.hp = p.max_hp / 2
	check(not w.try_cast(p, "second_wind", p.pos), "not before level 16")
	raise_to(p, 16)
	p.hp = p.max_hp / 2
	p.sta = p.max_sta
	var hp0: int = p.hp
	check(w.try_cast(p, "second_wind", p.pos) and p.hp == mini(p.max_hp, hp0 + p.max_hp / 5) and p.sta == p.max_sta - 40, "Second Wind heals a fifth of health for 40 stamina, no health")
	check(not w.try_cast(p, "second_wind", p.pos), "then waits its long cooldown")
	# Pin: roots a creature, never a character.
	raise_to(p, 20)
	var wolf = w.spawn_npc("wolf", p.pos + Vector2i(3, 0))
	p.sta = p.max_sta
	check(w.try_cast(p, "pin", wolf.pos) and wolf.effects.has("rooted"), "Pin roots a wolf")
	var rival = adventurer_at(w, p.pos + Vector2i(0, 3), "warrior", 20, "host")
	p.spell_ready.erase("pin")
	p.safe_mode = false
	var sta0: int = p.sta
	check(not w.try_cast(p, "pin", rival.pos) and not rival.effects.has("rooted") and p.sta == sta0, "but not a character, and spends nothing")
	# War Cry: a fifth more damage while it lasts.
	raise_to(p, 32)
	p.hp = p.max_hp
	p.sta = p.max_sta
	var plain: Vector2i = Combat.damage_range(p)
	check(w.try_cast(p, "war_cry", p.pos) and p.effects.has("war_cry"), "War Cry rings out")
	var cried: Vector2i = Combat.damage_range(p)
	check(cried.y >= int(plain.y * 1.2) - 1 and cried.y > plain.y, "blows hit a fifth harder (%d -> %d)" % [plain.y, cried.y])
	# Eclipse Fist: the next fist blow that lands surely paralyses.
	var gw = new_char("gladiator")
	var g = gw.player
	raise_to(g, 32)
	g.skills["brawling"] = 100
	var prey = gw.spawn_npc("wolf", g.pos + Vector2i(1, 0))
	prey.hp = 100000
	prey.max_hp = 100000
	check(gw.try_cast(g, "eclipse_fist", g.pos) and gw.next_blow_is(g, "eclipse"), "Eclipse Fist readies the next blow")
	var copy = new_char("gladiator").player
	copy.from_dict(JSON.parse_string(JSON.stringify(g.to_dict(gw.tick))), gw.tick)
	check(copy.next_blow.get("what", "") == "eclipse" and int(copy.next_blow["until"]) == int(g.next_blow["until"]), "a save keeps the readied blow")
	g.heading = Vector2i(1, 0)
	g.skills["brawling"] = 0
	# Five rounds in a row: the blow that lands paralyses every time (the
	# gladiator's own chance would not, five times running).
	var stunned := 0
	for round in range(5):
		if round > 0:
			g.spell_ready.erase("eclipse_fist")
			g.hp = g.max_hp
			g.sta = g.max_sta
			gw.try_cast(g, "eclipse_fist", g.pos)
		prey.effects.erase("paralysed")
		prey.effects.erase("steadied")
		for i in range(40):
			g.attack_at = 0
			var hp_before: int = prey.hp
			gw.try_attack(g)
			if prey.hp < hp_before:
				break
		if prey.effects.has("paralysed") and g.next_blow.is_empty():
			stunned += 1
	check(stunned == 5, "the blow that lands paralyses, every time, and is spent (%d of 5)" % stunned)
	g.spell_ready.erase("eclipse_fist")
	g.hp = g.max_hp
	g.sta = g.max_sta
	gw.try_cast(g, "eclipse_fist", g.pos)
	for t in range(210):
		gw.step()
	check(not gw.next_blow_is(g, "eclipse"), "unused, it lapses after ten seconds")
	# Piercing Shot: the next shot that lands ignores armour.
	var hw = new_char("hunter")
	var h = hw.player
	raise_to(h, 32)
	h.skills["archery"] = 100
	var tank = hw.spawn_npc("wolf", h.pos + Vector2i(3, 0))
	tank.armor = 10000
	tank.hp = 100000
	tank.max_hp = 100000
	h.inventory["arrow"] = 50
	var plain_hit := 100000
	for i in range(30):
		h.attack_at = 0
		var before: int = tank.hp
		hw.try_shoot(h, tank.pos)
		if tank.hp < before:
			plain_hit = before - tank.hp
			break
	check(plain_hit == 1, "against armour like a wall a plain shot does 1")
	check(hw.try_cast(h, "piercing_shot", h.pos), "Piercing Shot readies the next shot")
	var pierced := 0
	for i in range(30):
		h.attack_at = 0
		var before: int = tank.hp
		hw.try_shoot(h, tank.pos)
		if tank.hp < before:
			pierced = before - tank.hp
			break
	check(pierced > 1 and h.next_blow.is_empty(), "the piercing shot ignores it (%d), and is spent" % pierced)


## SPELLS S5: the signatures of pile A for the mage, cleric and paladin.
func test_signatures() -> void:
	var own := {"immolate": "mage", "cataclysm": "mage", "restore": "cleric", "hallowed_ground": "cleric",
		"blessed_edge": "paladin", "font_of_life": "paladin", "oathguard": "paladin"}
	for id in own:
		check(Combat.spell_classes(id) == [own[id]], "%s is the %s's alone" % [id, own[id]])
	var mw = new_char("mage")
	mw.spawn_npc("magician", mw.player.pos + Vector2i(1, 0))
	mw.player.heading = Vector2i(1, 0)
	var offer: Array = mw.shop_list(mw.player)
	check(offer.has("scroll_immolate") and not offer.has("scroll_oathguard") and not offer.has("scroll_restore"), "the magician offers each class its own signatures only")
	# Mage: Immolate costs a share of mana and burns; Cataclysm keeps its own cooldown.
	var m = mw.player
	raise_to(m, 50)
	m.skills["magic"] = 100
	m.learned.append_array(["immolate", "cataclysm"])
	var dummy = mw.spawn_npc("wolf", m.pos + Vector2i(3, 0))
	dummy.hp = 100000
	dummy.max_hp = 100000
	m.mana = m.max_mana
	check(mw.try_cast(m, "immolate", dummy.pos) and m.mana == m.max_mana - maxi(1, m.max_mana * 35 / 100), "Immolate costs 35% of the mana")
	check(dummy.effects.has("burning") and int(dummy.effect_power["burning"]) == 12, "and burns hard (12 a second)")
	m.mana = m.max_mana
	m.cast_at = 0
	check(mw.try_cast(m, "cataclysm", dummy.pos) and m.cast_at == 0, "Cataclysm strikes, on a cooldown of its own")
	m.mana = m.max_mana
	check(not mw.try_cast(m, "cataclysm", dummy.pos), "and not again within the minute")
	check(Fight.attack_spell(mw, m) != "cataclysm", "an adventurer never keeps it as its usual bolt")
	# Cleric: Restore heals a friend; Hallowed Ground blesses the team near.
	var cw = new_char("cleric")
	var c = cw.player
	raise_to(c, 50)
	c.skills["magic"] = 100
	c.learned.append_array(["restore", "hallowed_ground"])
	var near = adventurer_at(cw, c.pos + Vector2i(2, 0), "warrior", 20)
	var far = adventurer_at(cw, c.pos + Vector2i(8, 0), "warrior", 20)
	Group.form(cw, c, near)
	check(Group.join(cw, c.group, far), "a team of three")
	near.hp = near.max_hp / 3
	var hp0: int = near.hp
	var span: Vector2i = Combat.spell_range(c, Data.SPELLS["restore"], "heal_min", "heal_max")
	check(cw.try_cast(c, "restore", near.pos) and near.hp - hp0 >= mini(span.x, near.max_hp - hp0) and near.hp - hp0 <= span.y, "Restore heals a friend %d-%d (%d)" % [span.x, span.y, near.hp - hp0])
	c.mana = c.max_mana
	check(cw.try_cast(c, "hallowed_ground", c.pos) and c.effects.has("blessed") and near.effects.has("blessed") and not far.effects.has("blessed"),
		"Hallowed Ground blesses the caster and the teammate within 5 tiles, not the one at 8")
	var r1 := RandomNumberGenerator.new()
	var r2 := RandomNumberGenerator.new()
	r1.seed = 5
	r2.seed = 5
	var blessed_hit: int = Combat.resist(r1, near, 200)
	near.effects.erase("blessed")
	check(blessed_hit < Combat.resist(r2, near, 200), "blessed, magic hurts less")
	var solo = new_char("cleric")
	var sc = solo.player
	raise_to(sc, 50)
	sc.skills["magic"] = 100
	sc.learned.append("hallowed_ground")
	check(solo.try_cast(sc, "hallowed_ground", sc.pos) and sc.effects.has("blessed"), "alone, the aura blesses the caster")
	# Paladin: Blessed Edge from level 10 disarms on the blow that lands;
	# Font of Life heals a third; Oathguard wards and blesses.
	var pw = new_char("paladin")
	var pp = pw.player
	pp.learned.append_array(["blessed_edge", "font_of_life", "oathguard"])
	raise_to(pp, 9)
	check(not pw.try_cast(pp, "blessed_edge", pp.pos), "Blessed Edge waits for level 10")
	raise_to(pp, 10)
	pp.mana = pp.max_mana
	check(pw.try_cast(pp, "blessed_edge", pp.pos) and pw.next_blow_is(pp, "disarm"), "at level 10 it readies the next blow")
	var foe = pw.spawn_npc("wolf", pp.pos + Vector2i(1, 0))
	foe.hp = 100000
	foe.max_hp = 100000
	pp.heading = Vector2i(1, 0)
	pp.skills["melee"] = 100
	for k in range(40):
		pp.attack_at = 0
		var before: int = foe.hp
		pw.try_attack(pp)
		if foe.hp < before:
			break
	check(foe.effects.has("disarmed") and pp.next_blow.is_empty(), "the blow that lands disarms the wolf")
	foe.attack_at = 0
	foe.heading = Vector2i(-1, 0)
	check(not pw.try_attack(foe), "and a disarmed wolf cannot strike")
	raise_to(pp, 50)
	pp.skills["magic"] = 100
	pp.hp = pp.max_hp / 2
	pp.mana = pp.max_mana
	var hp1: int = pp.hp
	check(pw.try_cast(pp, "font_of_life", pp.pos) and pp.hp == mini(pp.max_hp, hp1 + pp.max_hp * 33 / 100), "Font of Life heals a third of health")
	pp.mana = pp.max_mana
	pp.cast_at = 0
	check(pw.try_cast(pp, "oathguard", pp.pos) and int(pp.effect_power.get("warded", 0)) == 4 and int(pp.effect_power.get("blessed", 0)) == 20, "Oathguard wards (+4) and blesses (+20) the paladin")


func test_classes() -> void:
	for id in Data.CLASSES:
		var m = GameMap.new(12, 12)
		var w = World.new(3, m)
		var p = w.spawn_player(Vector2i(5, 5), id)
		var c: Dictionary = Data.CLASSES[id]
		check(p.max_hp == c["hp"] and p.max_mana == c["mana"] and p.class_id == id, "%s starts with its own stats" % id)
		for slot in p.equipment:
			check(Data.ITEMS[p.equipment[slot]]["slot"] == slot, "%s starting gear sits in the right slot" % id)
		var hp: int = p.max_hp
		Combat.grant_xp(p, Combat.xp_for_level(1))
		check(p.max_hp == hp + int(c["hp_gain"]), "%s grows by its own amount per level" % id)
		p.inventory["red_potion"] = 99
		check(not Data.CLASSES[id]["inventory"].has("red_potion") or Data.CLASSES[id]["inventory"]["red_potion"] != 99, "class data is not shared with characters")
	var w = World.new(3, GameMap.new(12, 12))
	var warrior = w.spawn_player(Vector2i(5, 5), "warrior")
	var target = w.spawn_npc("skeleton", Vector2i(8, 5))
	check(not w.try_cast(warrior, "spark", target.pos) and warrior.mana == warrior.max_mana, "a warrior cannot cast")
	var w2 = World.new(3, GameMap.new(12, 12))
	var mage = w2.spawn_player(Vector2i(5, 5), "mage")
	mage.learned.append("firebolt")  # bought from the magician (ITEMS I7)
	var dummy = w2.spawn_npc("skeleton", Vector2i(8, 5))
	# Gated by the Magic skill (SPELLS S0).
	mage.skills["magic"] = 19
	check(not w2.try_cast(mage, "firebolt", dummy.pos), "a mage with Magic 19 cannot cast Firebolt")
	mage.skills["magic"] = 20
	check(w2.try_cast(mage, "firebolt", dummy.pos) and dummy.hp < dummy.max_hp, "with Magic 20 it can")
	var w3 = World.new(3, GameMap.new(12, 12))
	var quick = w3.spawn_player(Vector2i(5, 5), "assassin")
	check(quick.move_delay < warrior.move_delay, "the assassin is faster on its feet")
	var text: String = JSON.stringify(w2.save_state())
	var w4 = World.new(3, GameMap.new(12, 12))
	w4.spawn_player(Vector2i(5, 5), "mage")
	w4.load_state(JSON.parse_string(text))
	check(w4.player.class_id == "mage" and w4.player.mana_gain == 12, "class and growth are saved")


## docs/CREATURES.md 3.2: each creature ability does what its row says.
func test_creature_abilities() -> void:
	var w = open_world()
	var p = w.player
	p.max_hp = 100000
	p.hp = p.max_hp
	# Venom: poisoned, a bite every second, then it ends.
	var adder = w.spawn_npc("adder", Vector2i(12, 12))
	check(w.apply_effect(p, "poisoned", 100, 4, adder) and int(p.effect_power["poisoned"]) == 4, "venom poisons with its power")
	w.events.clear()
	run(w, World.TICKS_PER_SECOND * 3)
	var bites: Array = w.events.filter(func(ev): return ev["type"] == "hit" and ev["on_player"])
	check(bites.size() == 3 and bites.all(func(ev): return int(ev["amount"]) == 4), "poison bites 4 a second, three times in 3 seconds (%d bites)" % bites.size())
	run(w, 100)
	check(not p.effects.has("poisoned") and not p.effect_power.has("poisoned"), "and wears off")
	# Rend stacks twice, no more.
	var bandit = w.spawn_npc("bandit", Vector2i(14, 14))
	for i in range(4):
		w.apply_effect(p, "bleeding", 80, 3, bandit, 2)
	check(int(p.effect_power["bleeding"]) == 6, "rending stacks to twice its power (%d)" % int(p.effect_power["bleeding"]))
	p.effects.clear()
	p.effect_power.clear()
	# Slowed: longer cooldowns after moving and swinging.
	w.apply_effect(p, "slowed", 100)
	run(w, p.move_delay + 2)
	w.try_move(p, Vector2i(0, 1))
	check(w.cooldown_left(p, "move") == int(round(p.move_delay * 1.5)), "slowed: a step takes half as long again (%d)" % w.cooldown_left(p, "move"))
	p.effects.clear()
	# Root: no walking, but still fighting.
	w.apply_effect(p, "rooted", 60)
	run(w, p.move_delay + 2)
	var at: Vector2i = p.pos
	check(not w.try_move(p, Vector2i(1, 0)) and p.pos == at, "rooted: cannot walk")
	check(w.try_attack(p), "but can still swing")
	p.effects.clear()
	# Stone and dread.
	w.apply_effect(p, "stone", 40)
	check(not w.try_attack(p) and not w.try_move(p, Vector2i(1, 0)), "stone: nothing at all")
	p.effects.clear()
	run(w, 20)
	w.apply_effect(p, "dread", 40)
	check(not w.try_attack(p), "dread: no attacking")
	run(w, p.move_delay + 2)
	check(w.try_move(p, Vector2i(0, 1)), "but walking away is fine")
	p.effects.clear()
	# Fury below half health, once a life.
	var mane = w.spawn_npc("greymane", Vector2i(3, 3))
	mane.hp = mane.max_hp / 2 - 1
	w._use_abilities(mane, p)
	check(mane.effects.has("fury"), "below half health Greymane flies into a fury")
	var swing_cd: float = mane.attack_delay * w._cooldown_scale(mane, true)
	check(swing_cd < mane.attack_delay, "and swings faster")
	mane.effects.clear()
	w._use_abilities(mane, p)
	check(not mane.effects.has("fury"), "only once a life")
	# Charge: in a straight line, stops next to you, knocks you back, dazes.
	var cw = open_world()
	var q = cw.player
	q.max_hp = 100000
	q.hp = q.max_hp
	var boar = cw.spawn_npc("boar", Vector2i(9, 5))
	check(cw._use_abilities(boar, q), "a boar in line charges")
	check(boar.pos == Vector2i(5, 5) and q.pos == Vector2i(4, 5), "it knocks you back a tile and takes your place (boar %s, you %s)" % [boar.pos, q.pos])
	check(q.effects.has("dazed"), "and dazes you")
	check(not cw._use_abilities(boar, q), "then it waits for its cooldown")
	# Stone gaze: a warning, then stone if still in sight.
	var gw = open_world()
	var r = gw.player
	var looker = gw.spawn_npc("adder", Vector2i(8, 5))
	looker.abilities = ["stone_gaze"]
	gw.events.clear()
	check(gw._use_abilities(looker, r) and gw.events.filter(func(ev): return ev["type"] == "ability").size() == 1, "the gaze is announced before it lands")
	check(not r.effects.has("stone"), "nothing happens at once")
	gw.tick += int(Data.CREATURE_SPELLS["stone_gaze"]["warn"])
	gw._use_abilities(looker, r)
	check(r.effects.has("stone"), "then you turn to stone")
	r.effects.clear()
	looker.ability_ready.clear()
	gw._use_abilities(looker, r)
	gw.map.set_tile(Vector2i(6, 5), Tiles.WALL)
	gw.tick += int(Data.CREATURE_SPELLS["stone_gaze"]["warn"])
	gw._use_abilities(looker, r)
	check(not r.effects.has("stone"), "breaking line of sight in time saves you")
	# Control share and shrug.
	var sw = open_world()
	var tough = sw.spawn_npc("wolf", Vector2i(9, 9))
	tough.control = 0.4
	sw.apply_effect(tough, "paralysed", 60)
	check(sw.effect_left(tough, "paralysed") == 24, "a 0.4-control creature is paralysed for 40% of the time")
	tough.effects.clear()
	tough.shrug = 0.8
	var took := 0
	for i in range(200):
		tough.effects.clear()
		if sw.apply_effect(tough, "rooted", 30):
			took += 1
	check(took > 20 and took < 60, "one that shrugs 80%% of the time takes about one in five (%d of 200)" % took)
	# Creatures and characters keep to their own spells.
	var mw = new_char("mage")
	var caster = mw.spawn_npc("hedge_mage", Vector2i(9, 9))
	check(not mw.try_cast(mw.player, "hex", caster.pos), "a character cannot cast a creature spell")
	check(not mw.try_cast(caster, "spark", mw.player.pos), "a creature cannot cast a character spell")
	# Ward takes a flat amount off each spell.
	caster.ward = 1000
	var before: int = caster.hp
	mw.player.mana = 1000
	mw.try_cast(mw.player, "spark", caster.pos)
	check(caster.hp == before - 1 or caster.hp == before, "a ward of 1000 leaves a spell at its minimum (%d)" % (before - caster.hp))


## The owner's report (2026-11-30): a creature in your way mirrors every
## sidestep, so you can never get past. A person steps aside, then walks on.
func test_slip_past_creature() -> void:
	# As in the report: caught between two creatures on a road, the player
	# dodges up and down (back to the road each time) trying to get east.
	for template in ["wolf", "spider", "boar", "bandit"]:
		for alternate in [false, true]:
			var w = open_world()
			var p = w.player
			p.hp = 100000
			p.max_hp = 100000
			var foe = w.spawn_npc(template, Vector2i(6, 5))
			w.spawn_npc(template, Vector2i(4, 5))
			run(w, 10)
			var start_x: int = foe.pos.x
			var past := false
			var side := Vector2i(0, -1)
			for t in range(400):
				# A person decides about every 0.4 s (8 ticks), not every tick.
				if t % 8 != 0:
					w.step()
					continue
				# Step aside when something is in front, otherwise walk east.
				if w.entity_at(p.pos + Vector2i(1, 0)) != null:
					if w.try_move(p, side):
						if alternate:
							side = -side
					elif w.tick >= p.move_at:
						side = -side
				else:
					w.try_move(p, Vector2i(1, 0))
				w.step()
				if p.pos.x > start_x + 1:
					past = true
					break
			check(past, "a character can slip past two %ss in its way (%s)" % [template, "dodging up and down" if alternate else "stepping aside"])
	# Creatures are always a little slower than characters.
	var slowest_class := 0
	for c in Data.CLASSES:
		slowest_class = maxi(slowest_class, int(Data.CLASSES[c]["move_delay"]))
	var w2 = open_world()
	var fastest := 1000
	for id in Data.NPCS:
		if Data.NPCS[id]["hostile"]:
			var e = w2.spawn_npc(id, Vector2i(10, 10))
			fastest = mini(fastest, e.move_delay)
			w2.occupancy.erase(e.pos)
			w2.entities.erase(e.id)
	check(fastest > slowest_class, "every creature walks slower than every class (%d ticks a tile against %d)" % [fastest, slowest_class])


## Meditation, Survival, Stabbing, Luck and Hiding (PLAN 7.9): each trained
## by use, each doing what it says in the real rules.
func test_new_skills() -> void:
	# Meditation.
	var w = open_world()
	var m = w.spawn_player(Vector2i(12, 12), "mage")
	w.player = m
	m.mana = m.max_mana
	check(not w.try_meditate(m), "nobody meditates with full mana")
	m.mana = 0
	check(w.try_meditate(m) and m.meditating, "F6 sits a caster down to meditate")
	var before: int = m.mana
	run(w, World.TICKS_PER_SECOND)
	check(m.mana >= before + Combat.meditation_gain(m), "each second brings back mana (%d -> %d)" % [before, m.mana])
	check(int(m.practice.get("meditation", 0)) > 0 or int(m.skills["meditation"]) > 0, "and trains Meditation")
	var low: int = Combat.meditation_gain(m)
	m.skills["meditation"] = 100
	check(Combat.meditation_gain(m) > low * 3, "more skill, much faster (%d vs %d a second)" % [Combat.meditation_gain(m), low])
	m.move_at = 0
	w.try_move(m, Vector2i(1, 0))
	check(not m.meditating, "moving stands you up")
	w.try_meditate(m)
	var wolf = w.spawn_npc("wolf", m.pos + Vector2i(0, 1))
	w._damage(m, 1, wolf)
	check(not m.meditating, "being hit breaks it")
	check(not w.try_meditate(m), "and not in the middle of a fight")
	# Survival: out of a fight the body mends faster.
	var s = open_world()
	var sv = s.player
	sv.skills["survival"] = 80
	sv.hp = 10
	sv.last_fight = s.tick
	var t0: int = sv.hp
	run(s, World.REGEN_INTERVAL)
	var in_fight: int = sv.hp - t0
	sv.hp = 10
	sv.last_fight = s.tick - Data.CALM_TICKS
	run(s, World.REGEN_INTERVAL)
	check(sv.hp - 10 > in_fight, "out of a fight, Survival mends faster (%d vs %d)" % [sv.hp - 10, in_fight])
	# Stabbing.
	var k = open_world()
	var rogue = k.spawn_player(Vector2i(12, 12), "assassin")
	rogue.equipment["weapon"] = "dagger"
	var warrior = k.spawn_player(Vector2i(14, 14), "warrior")
	warrior.equipment["weapon"] = "dagger"
	var raw: float = Combat.stab_chance(rogue)
	rogue.skills["stabbing"] = 100
	check(Combat.stab_chance(rogue) > raw * 2.0, "Stabbing raises the chance of a deep wound (%.2f -> %.2f)" % [raw, Combat.stab_chance(rogue)])
	warrior.skills["stabbing"] = 100
	check(Combat.stab_chance(warrior) < Combat.stab_chance(rogue), "assassins have the knack for it")
	var target = k.spawn_npc("wolf", rogue.pos + Vector2i(1, 0))
	target.max_hp = 100000
	target.hp = 100000
	rogue.heading = Vector2i(1, 0)
	rogue.skills["stabbing"] = 0
	for i in range(30):
		rogue.attack_at = 0
		rogue.sta = rogue.max_sta
		k.try_attack(rogue)
	check(int(rogue.practice.get("stabbing", 0)) > 0 or int(rogue.skills["stabbing"]) > 0, "blows with a stabbing weapon train it")
	# Luck: more drops for the lucky.
	var drops := {}
	for luck in [0, 100]:
		var l = open_world()
		l.player.skills["luck"] = luck
		var n := 0
		for i in range(300):
			var prey = l.spawn_npc("wolf", Vector2i(10, 10))
			l._kill(prey, l.player)
			if l.ground.has(Vector2i(10, 10)) and not l.ground[Vector2i(10, 10)]["items"].is_empty():
				n += 1
			l.ground.clear()
			l.occupancy.erase(prey.pos)
			l.entities.erase(prey.id)
		drops[luck] = n
	check(drops[100] > drops[0], "Luck brings more drops (%d vs %d in 300 kills)" % [drops[100], drops[0]])
	# Hiding: a chance per try, trained either way.
	var h = open_world()
	var hider = h.player
	var tries := 0
	var hid := 0
	for i in range(40):
		hider.hidden = false
		hider.hide_ready = 0
		hider.sta = hider.max_sta
		tries += 1
		if h.try_hide(hider):
			hid += 1
	check(hid > 0 and hid < tries, "hiding is a chance: %d of %d tries worked" % [hid, tries])
	check(int(hider.practice.get("hiding", 0)) > 0 or int(hider.skills["hiding"]) > 0, "and every try trains Hiding")
	var weak: float = Combat.hide_chance(hider)
	hider.skills["hiding"] = 100
	check(Combat.hide_chance(hider) > weak + 0.3, "more skill, better odds (%.2f -> %.2f)" % [weak, Combat.hide_chance(hider)])
	hider.hidden = false
	hider.hide_ready = h.tick + 5
	check(not h.try_hide(hider), "keep pressing: tries come a moment apart")
	var hunter = h.spawn_npc("wolf", hider.pos + Vector2i(0, 2))
	hunter.target_id = hider.id
	hider.hidden = true
	check(not h._valid_target(hunter, hider), "hidden, creatures lose track")
	hider.ambush = true
	var prey2 = h.spawn_npc("wolf", hider.pos + Vector2i(2, 0))
	prey2.max_hp = 1000
	prey2.hp = 1000
	h._damage(prey2, 10, hider)
	check(prey2.hp == 1000 - 15 and not hider.ambush, "the first blow from hiding hits harder (%d)" % (1000 - prey2.hp))
	hider.hidden = true
	hider.effects["hidden"] = h._due(hider, 100)
	hider.move_at = 0
	h.try_move(hider, Vector2i(-1, 0))
	check(hider.hidden, "moving no longer gives you away (TWEAKS R7)")


## CLASSES C0c: the rogue is removed; a saved rogue comes back an assassin
## with its level and gold, wearing only what an assassin may use, with mana.
func test_rogue_removed() -> void:
	check(not Data.CLASSES.has("rogue") and Data.CLASSES.size() == 7, "seven classes, no rogue")
	check(int(Data.CLASSES["assassin"]["weight"]) == 24, "the assassin has the rogue's share of adventurers too (10 + 14)")
	# An adventurer saved as a rogue.
	var aw = open_world()
	var was = adventurer_at(aw, Vector2i(5, 5), "warrior", 20)
	was.equipment["weapon"] = "steel_sword"
	was.equipment["armor"] = "chain_mail"
	was.equipment["helmet"] = "leather_cap"
	was.gold = 345
	var d: Dictionary = JSON.parse_string(JSON.stringify(was.to_adventurer_dict(aw.tick)))
	d["character"]["class_id"] = "rogue"
	d["character"]["max_mana"] = 0
	var e = aw._adventurer_from_dict(d)
	check(e != null and e.class_id == "assassin" and e.level == 20 and e.gold == 345, "a saved rogue adventurer loads as an assassin of the same level and gold")
	check(e.equipment.values().all(func(id): return Combat.can_use(e, id)) and e.equipment.get("helmet", "") == "leather_cap", "wearing only what an assassin may use (%s)" % str(e.equipment))
	check(int(e.inventory.get("steel_sword", 0)) == 1 and int(e.inventory.get("chain_mail", 0)) == 1, "the rest in its bag")
	check(e.max_mana == Combat._mana_base(Data.CLASSES["assassin"], Combat.attr(e, "intelligence")) + e.mana_gain * 19, "with the assassin's mana (%d)" % e.max_mana)
	# A player saved as a rogue, bag full: what it may not use lies at its feet.
	var w = new_char("warrior")
	var p = w.player
	raise_to(p, 10)
	p.equipment["weapon"] = "steel_sword"
	var filler: Array = ["red_potion", "blue_potion", "hide", "silk", "wood", "iron_ore", "bronze_ore", "silver_ore", "gold_ore", "raw_fish",
		"raw_meat", "redleaf", "bluebell", "sunroot", "arrow", "hatchet", "pickaxe", "fishing_rod", "sickle", "throwing_knife"]
	p.inventory.clear()
	for id in filler:
		p.inventory[id] = 1
	var state: Dictionary = JSON.parse_string(JSON.stringify(w.save_state()))
	state["player"]["class_id"] = "rogue"
	var w2 = new_char("warrior")
	check(w2.load_state(state), "a save with a rogue player loads")
	var q = w2.player
	check(q.class_id == "assassin" and not q.equipment.has("weapon") and q.max_mana > 0, "the player is an assassin, without the sword, with mana")
	check(w2.ground.has(q.pos) and w2.ground[q.pos]["items"].has("steel_sword"), "the sword lies at its feet, its bag being full")


## CLASSES C0d: the wanderer is gone; the default class is the warrior; a saved wanderer, player or adventurer, loads as a warrior
## of the same level and gold, wearing only what a warrior may use, with the warrior's health and no mana, keeping the Spark it had.
func test_wanderer_removed() -> void:
	check(not Data.CLASSES.has("wanderer") and not Data.SPELLS_BEFORE_SCROLLS.has("wanderer") and Data.class_now("wanderer") == "warrior" and Data.class_now("rogue") == "assassin", "no wanderer in the tables; old names map to today's classes")
	check(load("res://sim/entity.gd").new().class_id == "warrior", "a body with no class is a warrior")
	var w0 = World.new(1, GameMap.new(20, 20))
	check(w0.spawn_player(Vector2i(2, 2)).class_id == "warrior", "spawn_player without a class makes a warrior")
	# A player saved as a wanderer.
	var w = new_char("warrior")
	var p = w.player
	raise_to(p, 12)
	p.equipment["weapon"] = "staff" if Data.ITEMS.has("staff") else "iron_sword"
	p.gold = 321
	var state: Dictionary = JSON.parse_string(JSON.stringify(w.save_state()))
	state["player"]["class_id"] = "wanderer"
	state["player"]["max_hp"] = 160
	state["player"]["hp"] = 80
	state["player"]["hp_gain"] = 10
	state["player"]["max_mana"] = 120
	state["player"]["mana"] = 60
	var w2 = new_char("warrior")
	check(w2.load_state(state), "a save with a wanderer player loads")
	var q = w2.player
	check(q.class_id == "warrior" and q.level == 12 and q.gold == 321, "the player is a warrior of the same level and gold")
	check(q.equipment.values().all(func(id): return Combat.can_use(q, id)), "wearing only what a warrior may use (%s)" % str(q.equipment))
	check(q.max_mana == 0 and q.mana == 0 and q.learned.has("spark"), "no mana, and the Spark it knew is kept")
	check(q.hp_gain == Combat._hp_gain(Data.CLASSES["warrior"], int(q.attrs["constitution"]) + int(q.worn_applied.get("constitution", 0))) and absf(float(q.hp) / q.max_hp - 0.5) < 0.05, "health worked out as a warrior's, at the same share (%d of %d)" % [q.hp, q.max_hp])
	# The server's way: a character file restored into a world.
	var w3 = new_char("warrior")
	w3.remove_player(w3.player.id)
	var file: Dictionary = {"player": state["player"], "explored": {}, "visited": []}
	var r = w3.player_restore(file)
	check(r != null and r.class_id == "warrior" and r.level == 12, "a wanderer's character file is restored as a warrior")
	# An adventurer saved as a wanderer.
	var aw = open_world()
	var was = adventurer_at(aw, Vector2i(5, 5), "warrior", 20)
	var d: Dictionary = JSON.parse_string(JSON.stringify(was.to_adventurer_dict(aw.tick)))
	d["character"]["class_id"] = "wanderer"
	var e = aw._adventurer_from_dict(d)
	check(e != null and e.class_id == "warrior" and e.level == 20, "a saved wanderer adventurer loads as a warrior of the same level")


## CLASSES C0b: the assassin gains mana, like a paladin, and nothing else
## changes (health and stabbing compared with values recorded before).
func test_assassin_mana() -> void:
	var w = new_char("assassin")
	var a = w.player
	check(a.max_mana == 50 and Combat.magic_group("assassin") == "half_fighter" and int(a.inventory.get("blue_potion", 0)) == 2, "a new assassin has 50 mana, two blue potions, and is a half-fighter")
	var dummy = w.spawn_npc("skeleton", a.pos + Vector2i(3, 0))
	check(w.try_cast(a, "spark", dummy.pos) and dummy.hp < dummy.max_hp, "and casts Spark")
	a.skills["stabbing"] = 60
	check(a.max_hp == 80 and a.hp_gain == 8 and is_equal_approx(Combat.stab_chance(a), 0.38) and Combat.damage_range(a) == Vector2i(8, 16),
		"its health and stabbing are as before (80, +8 a level, 0.38, 8-16)")
	var b = new_char("assassin")
	raise_to(b.player, 20)
	b.player.skills["stabbing"] = 60
	check(b.player.max_hp == 232 and is_equal_approx(Combat.stab_chance(b.player), 0.418) and Combat.damage_range(b.player) == Vector2i(26, 34), "at level 20 too (232, 0.418, 26-34)")
	# A level 20 assassin from a save made before it had mana.
	var d: Dictionary = JSON.parse_string(JSON.stringify(b.player.to_dict()))
	d["max_mana"] = 0
	d["mana"] = 0
	d["mana_gain"] = 0
	var back = new_char("assassin")
	back.player.from_dict(d)
	check(back.player.max_mana == 50 + 4 * 19 and back.player.mana_gain == 4 and back.player.mana == back.player.max_mana, "loaded from an old save it has the mana of 19 levels' gain (%d)" % back.player.max_mana)
	check(back.knows(back.player, "spark"), "and knows Spark")
	# Adventurer assassins have practised Magic.
	var aw = open_world()
	var adv = adventurer_at(aw, Vector2i(5, 5), "assassin", 20)
	check(int(adv.skills.get("magic", 0)) > 0 and adv.max_mana > 0, "an adventurer assassin has practised Magic (%d)" % int(adv.skills.get("magic", 0)))


## The Assassin (owner, 2026-11-30): daggers, the deepest wounds, frail.
func test_assassin() -> void:
	var w = open_world()
	var a = w.spawn_player(Vector2i(12, 12), "assassin")
	# The hunter, the other class with a knack for stabbing (the rogue is
	# gone, CLASSES C0c), is the yardstick.
	var r = w.spawn_player(Vector2i(14, 12), "hunter")
	var pal = w.spawn_player(Vector2i(16, 12), "paladin")
	check(a.equipment.get("weapon", "") == "dagger" and a.max_mana > 0, "an Assassin starts with a dagger, and a little magic since CLASSES C0b")
	check(a.max_hp < r.max_hp and a.max_hp < pal.max_hp and a.hp_gain < pal.hp_gain, "and is frailer than a Hunter or a Paladin (%d hp)" % a.max_hp)
	for x in [a, r]:
		x.equipment["weapon"] = "dagger"
		x.skills["stabbing"] = 60
	check(Combat.stab_chance(a) > Combat.stab_chance(r), "it lands deep wounds more often than a Hunter (%.2f vs %.2f)" % [Combat.stab_chance(a), Combat.stab_chance(r)])
	check(float(Data.CLASSES["assassin"]["mods"]["stab_damage"]) > 1.0 and not Data.CLASSES["hunter"]["mods"].has("stab_damage"), "and they cut deeper")
	check(Combat.can_use(a, "twin_blades") and Combat.can_use(a, "assassin_blades") and not Combat.can_use(a, "steel_sword") and not Combat.can_use(a, "war_axe"),
		"stabbing blades only: no swords or axes")
	check(not Combat.can_use(a, "wooden_shield") and not Combat.can_use(a, "kite_shield"), "no shield at all")
	check(Combat.can_use(a, "studded_leather") and not Combat.can_use(a, "chain_mail") and not Combat.can_use(a, "plate_armor") and not Combat.can_use(a, "iron_helm"),
		"light armour only, where a Paladin wears plate")
	check(Combat.can_use(pal, "plate_armor") and Combat.can_use(pal, "iron_helm"), "(the Paladin does)")
	# A deep wound from an Assassin hits harder than one from a Hunter.
	var dealt := {}
	for x in [a, r]:
		var t = w.spawn_npc("wolf", x.pos + Vector2i(0, 1))
		t.max_hp = 100000
		t.hp = 100000
		x.heading = Vector2i(0, 1)
		x.skills["stabbing"] = 100
		x.skills["melee"] = 100
		var stabs := 0
		var total := 0
		for i in range(300):
			x.attack_at = 0
			x.sta = x.max_sta
			var before: int = t.hp
			var events_before: int = w.events.size()
			w.try_attack(x)
			for ev in w.events.slice(events_before):
				if ev["type"] == "stab":
					stabs += 1
					total += before - t.hp
		dealt[x.class_id] = float(total) / float(maxi(1, stabs))
		w.events.clear()
	check(dealt["assassin"] > dealt["hunter"], "its deep wounds hurt more (%.1f vs %.1f a stab)" % [dealt["assassin"], dealt["hunter"]])


func test_races_and_attributes() -> void:
	var human = new_char("warrior").player
	for key in Data.ATTRIBUTES:
		check(human.attrs[key] == Data.BASE_ATTRIBUTE, "a human has base %s" % key)
	var dwarf = new_char("warrior", "dwarf").player
	var elf = new_char("warrior", "elf").player
	var orc = new_char("warrior", "orc").player
	check(dwarf.attrs["constitution"] == 22 and dwarf.attrs["intelligence"] == 14, "a race shifts attributes")
	check(dwarf.max_hp > human.max_hp and elf.max_hp < human.max_hp, "constitution sets health")
	check(dwarf.hp_gain > human.hp_gain, "and health gained per level")
	check(dwarf.max_sta > human.max_sta, "and stamina")
	check(Combat.attack_max(orc) > Combat.attack_max(human), "strength adds melee damage")
	human.skills["evasion"] = 40
	elf.skills["evasion"] = 40
	check(Combat.evasion_power(elf) > Combat.evasion_power(human), "agility adds evasion, once there is Tactics to multiply")
	human.skills["melee"] = 40
	elf.skills["melee"] = 40
	check(Combat.attack_power(elf) > Combat.attack_power(human), "agility adds attack power once skilled")
	var elf_mage = new_char("mage", "elf").player
	var orc_mage = new_char("mage", "orc").player
	var mage = new_char("mage").player
	check(elf_mage.max_mana > mage.max_mana and orc_mage.max_mana < mage.max_mana, "intelligence sets mana")
	check(elf_mage.mana_gain > orc_mage.mana_gain, "and mana gained per level")
	check(new_char("warrior", "elf").player.max_mana == 0, "a class without magic has no mana, whatever its race")
	var w = new_char("warrior", "halfling")
	var w2 = new_char("warrior", "orc")
	check(Combat.buy_price(w.player, "iron_sword") < 160 and Combat.buy_price(w2.player, "iron_sword") > 160, "charisma moves buying prices")
	check(Combat.sell_price(w.player, "iron_sword") > Combat.sell_price(w2.player, "iron_sword"), "and selling prices")
	check(Combat.buy_price(human, "iron_sword") == 160 and Combat.sell_price(human, "iron_sword") == 80, "base charisma pays list price and sells at half")
	for race in Data.RACES:
		var total := 0
		for key in Data.RACES[race]["mods"]:
			check(Data.ATTRIBUTES.has(key), "race %s only changes real attributes" % race)
			total += int(Data.RACES[race]["mods"][key])
		check(absi(total) <= 4, "race %s is roughly balanced (%d)" % [race, total])
	var text: String = JSON.stringify(w2.save_state())
	var w3 = new_char("warrior")
	w3.load_state(JSON.parse_string(text))
	check(w3.player.race_id == "orc" and w3.player.attrs["strength"] == 23 and w3.player.max_sta == w2.player.max_sta, "race, attributes and stamina are saved")


func test_combat_rules() -> void:
	var w = new_char("warrior")
	var p = w.player
	var wolf = w.spawn_npc("wolf", Vector2i(9, 9))
	p.skills["melee"] = 30
	var low: float = Combat.attack_power(p)
	p.skills["melee"] = 31
	check(Combat.attack_power(p) >= low + 18.0, "passing skill 30 brings agility into attack power")
	check(is_equal_approx(Combat.hit_chance(p, wolf), clampf(0.5 + (Combat.attack_power(p) - float(wolf.skills["evasion"])) * 0.004 - 0.01 * (wolf.level - p.level), 0.1, 0.9)),
		"hit chance is 50% moved by the power difference and by the level gap (one point per level the wolf is above you)")
	p.skills["melee"] = 100
	wolf.skills["evasion"] = 0
	check(is_equal_approx(Combat.hit_chance(p, wolf), 0.9), "nobody hits more than nine times in ten")
	p.skills["melee"] = 0
	wolf.skills["evasion"] = 500
	check(is_equal_approx(Combat.hit_chance(p, wolf), 0.1), "or less than one in ten")
	var mage = new_char("mage").player
	mage.skills["melee"] = 60
	p.skills["melee"] = 60
	check(Combat.attack_power(mage) < Combat.attack_power(p), "class decides how well skill turns into attack power")
	mage.equipment = {"weapon": "rusty_sword"}
	p.equipment = {"weapon": "rusty_sword"}
	check(Combat.attack_max(mage) < Combat.attack_max(p), "and how hard the same weapon hits")
	p.equipment = {}
	check(Combat.weapon_range(p) == Vector2i(Combat.FIST_MIN, Combat.FIST_MAX), "no weapon means fists")
	p.level = 20
	var old: float = Combat.evasion_power(p)
	var old_attack: float = Combat.attack_power(p)
	p.level = 10
	check(is_equal_approx(old, Combat.evasion_power(p) + 10.0) and is_equal_approx(old_attack, Combat.attack_power(p) + 10.0),
		"each level adds a point of attack and of evasion power, from the start")
	# The level gap: being above a creature helps both ways, and is capped.
	p.skills["melee"] = 60
	p.skills["evasion"] = 30
	var foe = w.spawn_npc("bandit", Vector2i(11, 11))
	p.level = foe.level
	var even_hit: float = Combat.hit_chance(p, foe)
	var even_miss: float = 1.0 - Combat.hit_chance(foe, p)
	p.level = foe.level + 5
	check(Combat.hit_chance(p, foe) > even_hit, "five levels above a creature, your blows land more often")
	check(1.0 - Combat.hit_chance(foe, p) > even_miss, "and its blows miss you more often")
	check(is_equal_approx(Combat.level_gap(p, foe), 0.05) and is_equal_approx(Combat.level_gap(foe, p), -0.05), "one point per level of gap, each way")
	p.level = 60
	check(is_equal_approx(Combat.level_gap(p, foe), Data.LEVEL_GAP_CAP), "never more than the cap")
	var boss = w.spawn_npc("bone_knight", Vector2i(12, 12))
	p.level = 5
	check(Combat.level_gap(boss, p) > 0.0, "a higher-level boss lands more on you")
	# Armor: every blow loses a roll inside the armor's range, never less than 1 gets through.
	p.equipment = {"armor": "chain_mail", "helmet": "leather_cap"}
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seen := {}
	for i in range(400):
		seen[Combat.absorb(rng, p)] = true
	var keys: Array = seen.keys()
	keys.sort()
	check(keys == [1, 2, 3, 4, 5, 6], "absorbed damage stays inside the armor and helmet ranges (%s)" % str(keys))
	wolf.min_hit = 1
	wolf.max_hit = 1
	wolf.skills["melee"] = 500
	var worst := 0
	for i in range(100):
		worst = maxi(worst, Combat.roll_melee(rng, wolf, p))
	check(worst == 1, "a hit that armor fully absorbs still does 1")
	# Shields: block grows with the Shields skill and a little with level.
	p.level = 1
	check(Combat.block_chance(p) == 0.0, "no shield, no block")
	p.equipment["shield"] = "wooden_shield"
	p.skills["defense"] = 0
	check(is_equal_approx(Combat.block_chance(p), 0.05), "a warrior with no Shields skill blocks 5%")
	p.skills["defense"] = 50
	check(is_equal_approx(Combat.block_chance(p), 0.15), "15% at Shields 50")
	p.level = 21
	check(is_equal_approx(Combat.block_chance(p), 0.19), "19% at Shields 50 and level 21")
	p.skills["defense"] = 100
	p.level = 200
	check(is_equal_approx(Combat.block_chance(p), Data.BLOCK_CAP), "never above the cap")
	p.level = 21
	p.skills["defense"] = 50
	var bare_evasion: float = Combat.evasion_power(p)
	p.equipment.erase("shield")
	check(is_equal_approx(bare_evasion, Combat.evasion_power(p)), "a shield blocks rather than adding to dodging")
	var glad = new_char("gladiator").player
	glad.equipment["shield"] = "wooden_shield"
	glad.skills["defense"] = 50
	glad.level = 21
	check(Combat.block_chance(glad) < 0.19 * 0.5, "a class with little shield aptitude blocks far less with the same skill")
	check(Combat.block_chance(w.spawn_npc("wolf", Vector2i(13, 13))) == 0.0, "creatures never block")
	# Race joins the chance (TWEAKS R2): dwarf > orc > human > elf > halfling.
	p.equipment["shield"] = "wooden_shield"
	p.skills["defense"] = 50
	p.level = 21
	var by_race := {}
	for race in ["dwarf", "orc", "human", "elf", "halfling"]:
		p.race_id = race
		by_race[race] = Combat.block_chance(p)
	check(by_race["dwarf"] > by_race["orc"] and by_race["orc"] > by_race["human"] and by_race["human"] > by_race["elf"] and by_race["elf"] > by_race["halfling"], "a dwarf blocks more than an orc, an orc than a human, a human than an elf, an elf than a halfling")
	check(is_equal_approx(by_race["human"], 0.19) and is_equal_approx(by_race["dwarf"], 0.19 * 1.1) and is_equal_approx(by_race["halfling"], 0.19 * 0.9), "the factors are 1.10, 1.00 and 0.90 of the human's chance")
	p.race_id = "dwarf"
	p.skills["defense"] = 100
	p.level = 200
	check(is_equal_approx(Combat.block_chance(p), Data.BLOCK_CAP), "the cap holds for a dwarf too")
	p.race_id = "human"
	p.equipment.erase("shield")
	# Measured in the world: blocks stop blows that would have landed.
	var bw = new_char("warrior")
	var guard = bw.player
	guard.skills["defense"] = 100
	guard.skills["evasion"] = 0
	guard.level = 20
	var biter = bw.spawn_npc("bandit", Vector2i(6, 5))
	biter.skills["melee"] = 1000
	biter.heading = Vector2i(-1, 0)
	var landed := 0
	var blocked := 0
	for i in range(3000):
		guard.hp = guard.max_hp
		biter.attack_at = 0
		bw.events.clear()
		bw.try_attack(biter)
		for ev in bw.events:
			if ev["type"] == "block":
				blocked += 1
			elif ev["type"] == "hit":
				landed += 1
	var rate: float = float(blocked) / float(maxi(1, blocked + landed))
	check(absf(rate - Combat.block_chance(guard)) < 0.03, "measured: %.3f of sure hits blocked, expected %.3f" % [rate, Combat.block_chance(guard)])
	# Spells
	var caster = new_char("mage").player
	var plain: Vector2i = Combat.spell_range(caster, Data.SPELLS["spark"], "min", "max")
	caster.equipment = {}
	var bare: Vector2i = Combat.spell_range(caster, Data.SPELLS["spark"], "min", "max")
	caster.level = 10
	check(plain.y > bare.y, "a staff strengthens spells")
	check(Combat.spell_range(caster, Data.SPELLS["spark"], "min", "max").y > bare.y, "and so does level")


## TWEAKS R3: a shield stops arrows and thrown weapons like blows; spells pass.
func test_shield_blocks_missiles() -> void:
	var w = new_char("hunter")
	var p = w.player
	p.safe_mode = false
	p.skills["archery"] = 1000
	p.skills["throwing"] = 1000
	var guard = adventurer_at(w, Vector2i(8, 5), "warrior", 20)
	guard.max_hp = 1000000
	guard.hp = guard.max_hp
	guard.equipment["shield"] = "wooden_shield"
	guard.skills["defense"] = 100
	guard.skills["evasion"] = 0
	guard.level = 20
	var want: float = Combat.block_chance(guard)
	check(want > 0.2, "the guard has a real chance to block (%.2f)" % want)
	var blocked := 0
	var landed := 0
	for i in range(1500):
		p.attack_at = 0
		p.sta = p.max_sta
		p.inventory["arrow"] = 10
		w.events.clear()
		w.try_shoot(p, guard.pos)
		for ev in w.events:
			if ev["type"] == "block":
				blocked += 1
			elif ev["type"] == "hit":
				landed += 1
	var rate: float = float(blocked) / float(maxi(1, blocked + landed))
	check(blocked > 0 and absf(rate - want) < 0.05, "arrows: %.3f of the hits were blocked, expected %.3f" % [rate, want])
	blocked = 0
	landed = 0
	for i in range(1500):
		p.attack_at = 0
		p.sta = p.max_sta
		p.inventory["throwing_knife"] = 5
		p.level = maxi(p.level, 10)
		w.events.clear()
		w.try_throw(p, "throwing_knife", guard.pos)
		for ev in w.events:
			if ev["type"] == "block":
				blocked += 1
			elif ev["type"] == "hit":
				landed += 1
	rate = float(blocked) / float(maxi(1, blocked + landed))
	check(blocked > 0 and absf(rate - want) < 0.05, "thrown knives: %.3f of the hits were blocked, expected %.3f" % [rate, want])
	# Spells pass a shield.
	var mage = new_char("mage")
	mage.player.safe_mode = false
	var shielded = adventurer_at(mage, Vector2i(7, 5), "warrior", 20)
	shielded.max_hp = 1000000
	shielded.hp = shielded.max_hp
	shielded.equipment["shield"] = "wooden_shield"
	shielded.skills["defense"] = 100
	shielded.level = 20
	var seen_block := false
	var seen_hit := false
	for i in range(200):
		mage.player.cast_at = 0
		mage.player.mana = mage.player.max_mana
		mage.events.clear()
		mage.try_cast(mage.player, "spark", shielded.pos)
		for ev in mage.events:
			seen_block = seen_block or ev["type"] == "block"
			seen_hit = seen_hit or ev["type"] == "hit"
	check(seen_hit and not seen_block, "a spell lands on a shield and is never blocked")


func test_stamina() -> void:
	var w = new_char("warrior")
	var p = w.player
	var full: int = p.sta
	check(full == 60 + 18 * 2, "stamina comes from constitution")
	w.try_attack(p)
	check(p.sta == full - World.ATTACK_STAMINA, "a swing costs stamina")
	p.sta = 2
	run(w, World.ATTACK_DELAY)
	var bandit = w.spawn_npc("bandit", Vector2i(6, 5))
	bandit.skills["melee"] = 0
	p.heading = Vector2i(1, 0)
	check(not w.try_attack(p) and bandit.hp == bandit.max_hp, "too tired to swing")
	run(w, 400)
	check(p.sta > 20, "stamina comes back with rest")
	w.map.set_tile(Vector2i(5, 6), Tiles.TREE)
	w.add_item(p, "hatchet")
	p.heading = Vector2i(0, 1)
	run(w, World.GATHER_DELAY)
	p.sta = 1
	check(not w.try_gather(p) and not p.inventory.has("wood"), "too tired to work")


func test_creation() -> void:
	# Every class, every race: every skill starts at 0.
	for class_id in Data.CLASSES:
		for race_id in Data.RACES:
			var fresh = new_char(class_id, race_id).player
			var all_zero := true
			for key in Data.SKILL_LABELS:
				if int(fresh.skills.get(key, -1)) != 0:
					all_zero = false
			check(all_zero and fresh.skills.size() == Data.SKILL_LABELS.size(), "a new %s %s has every skill at 0" % [race_id, class_id])
	var named = World.new(1, GameMap.new(10, 10))
	check(named.spawn_player(Vector2i(2, 2), "cleric", "elf", "  Maren  ").display_name == "Maren", "the chosen name is used")
	check(World.new(1, GameMap.new(10, 10)).spawn_player(Vector2i(2, 2), "cleric").display_name == "Cleric", "with no name the class is the name")
	var cleric = new_char("cleric")
	cleric.player.learned.append("greater_mend")  # bought from the magician (ITEMS I7)
	cleric.player.skills["magic"] = 34
	check(not cleric.try_cast(cleric.player, "greater_mend", cleric.player.pos), "greater mend is locked below Magic 35")
	cleric.player.skills["magic"] = 35
	cleric.player.hp = 1
	check(cleric.try_cast(cleric.player, "greater_mend", cleric.player.pos) and cleric.player.hp >= 50, "and heals a lot at Magic 35")
	check(Data.CLASSES.size() == 7 and Data.RACES.size() == 5, "seven classes (the Assassin joined, the rogue left in C0c, the wanderer in C0d) and five races")


func test_archery() -> void:
	var w = new_char("hunter")
	var p = w.player
	var arrows: int = p.inventory["arrow"]
	w.random_spawns = false  # the boar comes back at its own spot here (TWEAKS R4)
	check(Combat.is_ranged(p), "a hunter starts with a bow in hand")
	var boar = w.spawn_npc("boar", Vector2i(9, 5))
	boar.aggro_range = 0
	boar.skills["evasion"] = 0
	p.skills["archery"] = 100
	check(not w.try_shoot(p, Vector2i(8, 8)), "shooting at nothing does nothing")
	check(w.try_shoot(p, boar.pos), "a shot at a creature in range is loosed")
	check(p.inventory["arrow"] == arrows - 1, "each shot uses one arrow")
	check(p.sta == p.max_sta - World.ATTACK_STAMINA, "and costs stamina")
	check(not w.try_shoot(p, boar.pos), "shots have a cooldown")
	check(p.heading == Vector2i(1, 0), "the archer turns to face the target")
	for i in range(80):
		run(w, World.ATTACK_DELAY)
		p.sta = p.max_sta
		if boar.alive:
			w.try_shoot(p, boar.pos)
	check(not boar.alive and (p.xp > 0 or p.level > 1), "arrows kill and give experience")
	var far = w.spawn_npc("boar", Vector2i(13, 13))
	far.aggro_range = 0
	run(w, World.ATTACK_DELAY)
	var before: int = p.inventory["arrow"]
	check(not w.try_shoot(p, far.pos) and p.inventory["arrow"] == before, "out of range costs no arrow")
	var near = w.spawn_npc("boar", Vector2i(6, 5))
	near.aggro_range = 0
	p.heading = Vector2i(1, 0)
	run(w, World.ATTACK_DELAY)
	check(not w.try_attack(p) and near.hp == near.max_hp, "a bow cannot be swung like a sword")
	p.inventory.erase("arrow")
	run(w, World.ATTACK_DELAY)
	check(not w.try_shoot(p, near.pos), "no arrows, no shot")
	var hunter_power: float = Combat.ranged_power(p)
	var mage = new_char("mage").player
	mage.skills["archery"] = 100
	check(Combat.ranged_power(mage) < hunter_power, "class decides how well archery skill is used")
	var k = new_char("warrior")
	check(not Combat.is_ranged(k.player) and not k.try_shoot(k.player, Vector2i(6, 5)), "no bow, no shot")
	# Buying arrows comes in bundles; crafting them makes several.
	var shop = new_char("hunter")
	shop.spawn_npc("merchant", Vector2i(6, 5))
	shop.spawn_npc("carpenter", Vector2i(5, 6))
	var h = shop.player
	h.heading = Vector2i(1, 0)
	h.gold = 100
	var had: int = h.inventory["arrow"]
	check(shop.try_buy(h, "arrow") and h.inventory["arrow"] == had + 20 and h.gold == 80, "arrows are bought twenty at a time")
	check(not shop.try_sell(h, "arrow") and h.gold == 80, "and cannot be sold back")
	h.heading = Vector2i(0, 1)
	h.quests["ore"] = {"state": "done", "progress": 0}
	shop.add_item(h, "wood", 2)
	check(shop.craft(h, "arrow") and h.inventory["arrow"] == had + 35, "one piece of wood makes fifteen arrows")


func test_line_of_sight() -> void:
	var w = new_char("hunter")
	var p = w.player
	p.skills["archery"] = 100
	var boar = w.spawn_npc("boar", Vector2i(9, 5))
	boar.aggro_range = 0
	check(w.has_los(p.pos, boar.pos), "open ground gives a clear line")
	w.map.set_tile(Vector2i(7, 5), Tiles.WATER)
	check(w.has_los(p.pos, boar.pos), "water does not block sight")
	w.map.set_tile(Vector2i(7, 5), Tiles.WALL)
	check(not w.has_los(p.pos, boar.pos), "a wall does")
	var arrows: int = p.inventory["arrow"]
	check(not w.try_shoot(p, boar.pos) and p.inventory["arrow"] == arrows, "no shot through a wall")
	var m = new_char("mage")
	var target = m.spawn_npc("skeleton", Vector2i(9, 5))
	m.map.set_tile(Vector2i(7, 5), Tiles.TREE)
	check(not m.try_cast(m.player, "spark", target.pos) and m.player.mana == m.player.max_mana, "no spell through a tree")
	m.map.set_tile(Vector2i(7, 5), Tiles.GRASS)
	check(m.try_cast(m.player, "spark", target.pos), "and it works once the way is clear")
	check(w.has_los(Vector2i(2, 2), Vector2i(3, 3)) and w.has_los(Vector2i(2, 2), Vector2i(2, 2)), "neighbours always see each other")


func test_creature_casters() -> void:
	var w = new_char("warrior")
	var p = w.player
	var mage = w.spawn_npc("hedge_mage", Vector2i(10, 5))
	mage.move_delay = 0
	# Checked early: a mage left alone kills a new character in about ten seconds.
	run(w, 100)
	check(p.alive and p.hp < p.max_hp, "a casting creature hurts the player from a distance")
	check(mage.pos == Vector2i(10, 5), "without having to walk up")
	check(p.skills["resistance"] > 0 or int(p.practice.get("resistance", 0)) > 0, "being hit by magic trains resistance")
	# Resistance and warded gear cut magic; armor does not.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var plain = new_char("warrior").player
	plain.skills["resistance"] = 0
	check(Combat.resist(rng, plain, 40) == 40, "with no resistance all of it lands")
	plain.skills["resistance"] = 100
	check(Combat.resist(rng, plain, 40) == 20, "full resistance halves it")
	plain.equipment["helmet"] = "warded_circlet"
	check(Combat.resist(rng, plain, 40) == 17, "warded gear removes its percentage on top")
	plain.equipment["armor"] = "plate_armor"
	check(Combat.resist(rng, plain, 40) == 17, "plate does nothing against magic")
	# A wall protects from casters and archers alike.
	var hidden = new_char("warrior")
	for y in range(0, 14):
		hidden.map.set_tile(Vector2i(8, y), Tiles.WALL)
	hidden.spawn_npc("bandit_archer", Vector2i(10, 5))
	hidden.spawn_npc("wraith", Vector2i(10, 7))
	run(hidden, 300)
	check(hidden.player.hp == hidden.player.max_hp, "nothing shoots or casts through a wall")
	# Arrows from creatures are physical: armor stops them, resistance does not.
	var shot = new_char("warrior")
	shot.player.equipment = {"armor": "plate_armor", "helmet": "iron_helm"}
	shot.player.skills["resistance"] = 100
	var archer = shot.spawn_npc("bandit_archer", Vector2i(10, 5))
	archer.move_delay = 0
	run(shot, 400)
	var lost: int = shot.player.max_hp - shot.player.hp
	check(lost > 0 and shot.player.skills["resistance"] == 100, "arrows are not magic")
	check(mage.max_mana == 0 and mage.alive, "creatures cast without mana")


func test_levels_and_families() -> void:
	var w = new_char("warrior")
	var p = w.player
	for id in Data.NPCS:
		if Data.NPCS[id]["hostile"]:
			check(int(Data.NPCS[id].get("level", 0)) > 0 and str(Data.NPCS[id].get("family", "")) != "", "%s has a level and a family" % id)
	var wolf = w.spawn_npc("wolf", Vector2i(9, 9))
	check(wolf.level == int(Data.NPCS["wolf"]["level"]) and wolf.family == "beast" and not wolf.boss, "a creature carries its level and family")
	check(w.spawn_npc("bone_knight", Vector2i(11, 11)).boss, "the boss is marked as one")
	check(Combat.kill_xp(p, wolf) == wolf.xp_reward, "a creature gives its full experience")
	for level in [5, 10, 20, 40, 60]:
		p.level = level
		check(Combat.kill_xp(p, wolf) == wolf.xp_reward, "and still all of it at level %d" % level)
	# Progress slows because each level asks for more, not because kills pay less.
	var last := 0
	var rising := true
	for level in range(1, 40):
		if Combat.xp_for_level(level) <= last:
			rising = false
		last = Combat.xp_for_level(level)
	check(rising, "every level needs more experience than the one before")
	check(Combat.xp_for_level(10) > Combat.xp_for_level(1) * 10, "and the climb steepens (level 10 needs %d, level 1 needs %d)" % [Combat.xp_for_level(10), Combat.xp_for_level(1)])
	# Killing really moves the character's experience, at any level.
	var kw = open_world()
	var hero = kw.player
	hero.level = 30
	hero.newcomer = false
	var before: int = hero.xp
	kill_in_front(kw, "wolf")
	check(hero.xp - before >= int(Data.NPCS["wolf"]["xp"]) or hero.level > 30, "a kill adds experience even far above the creature's level (%d)" % (hero.xp - before))
	# The order of the world: tougher creatures are higher level.
	check(int(Data.NPCS["wolf"]["level"]) < int(Data.NPCS["bandit"]["level"]) and int(Data.NPCS["ghoul"]["level"]) < int(Data.NPCS["bone_knight"]["level"]), "levels rise with danger")


func test_gladiator() -> void:
	var w = new_char("gladiator")
	var g = w.player
	var k = new_char("warrior").player
	check(g.attack_delay < k.attack_delay, "a gladiator swings faster than a warrior")
	var glad_mana := false
	for spell in Data.CLASSES["gladiator"]["spells"]:
		if Data.SPELLS[spell].has("mana"):
			glad_mana = true
	check(g.max_mana == 0 and not glad_mana, "and has no magic")
	check(g.equipment.get("weapon", "") == "leather_wraps" and Combat.is_unarmed(g), "it starts fighting unarmed, in leather wraps")
	check(int(g.skills["brawling"]) == 0 and int(k.skills["brawling"]) == 0, "like every class it starts with Brawling at 0")
	# The warrior is the sturdier of the two (targets in docs/PLAN.md and tools/compare_classes.gd).
	check(k.max_hp >= g.max_hp * 1.2, "the warrior has more health")
	k.skills["evasion"] = 40
	g.skills["evasion"] = 40
	check(Combat.evasion_power(k) > Combat.evasion_power(g), "and, trained the same, dodges better")
	check(Combat.body_defense(k).y > Combat.body_defense(g).y, "and starts better armored, with a shield")
	w.add_item(g, "plate_armor")
	w.add_item(g, "tower_shield")
	w.add_item(g, "twin_blades")
	g.level = 20
	check(not w.equip(g, "plate_armor") and not w.equip(g, "tower_shield"), "it cannot wear heavy plate or a tower shield")
	check(not w.equip(g, "twin_blades"), "and twin blades are an assassin's weapon now")
	w.add_item(g, "dagger")
	check(w.equip(g, "dagger") and not Combat.is_unarmed(g), "it may still pick up a dagger")
	var gladiator_stab: float = Combat.stab_chance(g)
	g.class_id = "assassin"
	var rogue_stab: float = Combat.stab_chance(g)
	g.class_id = "gladiator"
	check(Combat.paralyse_chance(g) == 0.0 and gladiator_stab < rogue_stab, "but then it neither paralyses nor stabs well")
	# Swing rate measured, not assumed: count swings over the same time.
	var counts := {}
	for id in ["gladiator", "warrior"]:
		var cw = new_char(id)
		var c = cw.player
		var swings := 0
		for i in range(240):
			c.sta = c.max_sta
			if cw.try_attack(c):
				swings += 1
			cw.step()
		counts[id] = swings
	check(counts["gladiator"] > counts["warrior"], "over the same time it gets more swings in (%d vs %d)" % [counts["gladiator"], counts["warrior"]])


func test_brawling() -> void:
	var w = new_char("gladiator")
	var g = w.player
	g.level = 20
	check(Combat.is_unarmed(g), "knuckles count as fighting unarmed")
	g.equipment.erase("weapon")
	check(Combat.is_unarmed(g), "so do bare hands")
	w.add_item(g, "iron_sword")
	g.equipment["weapon"] = "iron_sword"
	check(not Combat.is_unarmed(g), "a sword does not")
	check(not Combat.is_unarmed(w.spawn_npc("wolf", Vector2i(10, 10))), "creatures are never 'unarmed' in this sense")
	for id in Data.ITEMS:
		if Data.ITEMS[id].get("knuckles", false):
			check(Data.ITEMS[id]["slot"] == "weapon" and Data.ITEMS[id]["look"] == "knuckles", "%s is worn in the hand and drawn as knuckles" % id)
	# Attack power comes from Brawling when unarmed, from Weapons otherwise.
	g.skills["brawling"] = 100
	g.skills["melee"] = 0
	var armed: float = Combat.attack_power(g)
	g.equipment["weapon"] = "leather_wraps"
	check(Combat.attack_power(g) > armed + 100.0, "unarmed, Brawling drives attack power (%d vs %d)" % [int(Combat.attack_power(g)), int(armed)])
	var warrior = new_char("warrior").player
	warrior.level = 20
	warrior.equipment = {"weapon": "leather_wraps"}
	warrior.skills["brawling"] = 100
	check(Combat.attack_power(warrior) < Combat.attack_power(g), "a class not trained for it gets less from the same Brawling")
	check(Combat.attack_max(warrior) < Combat.attack_max(g), "and hits softer with the same knuckles")
	# The gladiator's fists grow with level; everyone else's stay the same.
	var young = new_char("gladiator").player
	check(Combat.fist_range(young) == Vector2i(1, 2), "a new gladiator's fists roll 1 to 2")
	check(Combat.fist_range(g) == Vector2i(3, 6), "a level 20 gladiator's roll 3 to 6")
	check(Combat.fist_range(warrior) == Vector2i(Combat.FIST_MIN, Combat.FIST_MAX), "a warrior's fists do not grow")
	var wraps: Dictionary = Data.ITEMS["leather_wraps"]
	check(Combat.weapon_range(young) == Combat.fist_range(young) + Vector2i(int(wraps["min_hit"]), int(wraps["max_hit"])), "knuckles add their own roll to the fists")
	# Training follows the way of fighting.
	var tw = new_char("gladiator")
	var tg = tw.player
	dummy_for(tw, Vector2i(6, 5))
	tg.heading = Vector2i(1, 0)
	for i in range(300):
		tg.sta = tg.max_sta
		tg.attack_at = 0
		tw.try_attack(tg)
	check(int(tg.skills["brawling"]) > 0 and int(tg.skills["melee"]) == 0, "unarmed swings train Brawling, not Weapons (%d, %d)" % [int(tg.skills["brawling"]), int(tg.skills["melee"])])
	tg.level = 20
	tw.add_item(tg, "dagger")
	tw.equip(tg, "dagger")
	var brawl: int = int(tg.skills["brawling"])
	for i in range(300):
		tg.sta = tg.max_sta
		tg.attack_at = 0
		tw.try_attack(tg)
	check(int(tg.skills["melee"]) > 0 and int(tg.skills["brawling"]) == brawl, "a dagger trains Weapons instead")
	# The chance to paralyse, by the formula and by measurement.
	var c = new_char("gladiator").player
	for pair in [[0, 0.05], [50, 0.15], [100, 0.25], [150, 0.25]]:
		c.skills["brawling"] = pair[0]
		check(is_equal_approx(Combat.paralyse_chance(c), pair[1]), "at Brawling %d the chance is %d%%" % [pair[0], int(pair[1] * 100)])
	check(Combat.paralyse_chance(warrior) == 0.0, "a warrior's fists never paralyse")
	# Level adds a little on top of the skill.
	c.skills["brawling"] = 0
	c.level = 11
	check(is_equal_approx(Combat.paralyse_chance(c), 0.07), "ten levels add two points (%.3f)" % Combat.paralyse_chance(c))
	c.skills["brawling"] = 50
	c.level = 20
	check(is_equal_approx(Combat.paralyse_chance(c), 0.188), "Brawling 50 at level 20 gives 18.8%% (%.3f)" % Combat.paralyse_chance(c))
	check(Combat.paralyse_chance(c) - 0.15 < 0.15 - 0.05, "and the skill still matters more than the level")
	c.skills["brawling"] = 100
	c.level = 100
	check(is_equal_approx(Combat.paralyse_chance(c), Data.PARALYSE_CAP), "it never passes the cap")
	c.level = 1
	for pair in [[0, 0.05, 0.02], [100, 0.25, 0.035]]:
		var r: Dictionary = swing_at_dummy("gladiator", pair[0], 3000)
		var rate: float = float(r["paralyses"]) / float(maxi(1, r["hits"]))
		check(r["hits"] > 2000 and absf(rate - pair[1]) < pair[2], "measured at Brawling %d: %.3f of %d hits paralysed" % [pair[0], rate, r["hits"]])
	var none: Dictionary = swing_at_dummy("warrior", 100, 1500)
	check(none["hits"] > 1000 and none["paralyses"] == 0, "a warrior fighting unarmed never paralyses (%d hits)" % none["hits"])


func test_effects() -> void:
	for id in Data.EFFECTS:
		for action in Data.EFFECTS[id]["blocks"]:
			check(["move", "attack", "cast", "shoot", "gather"].has(action), "%s blocks a real action" % id)
	# A paralysed creature next to the player neither strikes nor walks.
	var w = new_char("warrior")
	var p = w.player
	p.skills["evasion"] = 0
	var wolf = w.spawn_npc("wolf", Vector2i(6, 5))
	wolf.skills["melee"] = 500
	w.events.clear()
	check(w.apply_effect(wolf, "paralysed", 60), "a creature can be paralysed")
	check(w.events.any(func(ev): return ev["type"] == "effect" and ev["effect"] == "paralysed"), "and the world says so")
	run(w, 59)
	check(p.hp == p.max_hp and wolf.pos == Vector2i(6, 5), "for three seconds it neither bites nor moves")
	check(w.has_effect(wolf, "paralysed"), "it is still paralysed on the last tick")
	w.events.clear()
	run(w, 1)
	check(not w.has_effect(wolf, "paralysed") and w.has_effect(wolf, "steadied"), "then it wears off and the creature is steadied")
	check(w.events.any(func(ev): return ev["type"] == "effect_end"), "the end is announced too")
	check(not w.apply_effect(wolf, "paralysed", 60), "a steadied creature cannot be paralysed again at once")
	run(w, 80)
	check(p.hp < p.max_hp, "freed, it bites again")
	check(not w.has_effect(wolf, "steadied") and w.apply_effect(wolf, "paralysed", 60), "once steadiness wears off it can be paralysed again")
	check(not w.apply_effect(wolf, "paralysed", 10) and w.effect_left(wolf, "paralysed") == 60, "a shorter paralysis does not cut a longer one short")
	check(not w.apply_effect(wolf, "dizzy", 60), "an unknown effect is refused")
	# A paralysed creature further away does not chase.
	var cw = new_char("warrior")
	var far = cw.spawn_npc("wolf", Vector2i(9, 5))
	cw.apply_effect(far, "paralysed", 60)
	run(cw, 55)
	check(far.pos == Vector2i(9, 5), "a paralysed creature does not chase")
	# Bosses resist.
	var boss = cw.spawn_npc("bone_knight", Vector2i(2, 12))
	check(boss.control <= Data.BOSS_EFFECT_SHARE and cw.apply_effect(boss, "paralysed", 60) and cw.effect_left(boss, "paralysed") == int(60 * boss.control),
		"a boss shakes paralysis off in half the time or less (%.1f)" % boss.control)
	# A paralysed character can do nothing.
	var kw = new_char("cleric")
	var k = kw.player
	kw.map.set_tile(Vector2i(5, 6), Tiles.TREE)
	kw.add_item(k, "hatchet")
	var foe = kw.spawn_npc("bandit", Vector2i(6, 5))
	foe.aggro_range = 0
	check(kw.apply_effect(k, "paralysed", 100), "a character can be paralysed")
	check(not kw.try_move(k, Vector2i(-1, 0)) and k.pos == Vector2i(5, 5), "it cannot move")
	k.heading = Vector2i(1, 0)
	check(not kw.try_attack(k) and foe.hp == foe.max_hp, "or attack")
	check(not kw.try_cast(k, "spark", foe.pos) and k.mana == k.max_mana, "or cast")
	k.heading = Vector2i(0, 1)
	check(not kw.try_gather(k) and not k.inventory.has("wood"), "or work")
	var hw = new_char("hunter")
	var target = hw.spawn_npc("boar", Vector2i(8, 5))
	target.aggro_range = 0
	hw.apply_effect(hw.player, "paralysed", 100)
	check(not hw.try_shoot(hw.player, target.pos) and int(hw.player.inventory["arrow"]) == 80, "or shoot")
	var text: String = JSON.stringify(kw.save_state())
	var kw2 = new_char("cleric")
	kw2.load_state(JSON.parse_string(text))
	check(kw2.effect_left(kw2.player, "paralysed") == 100 and typeof(kw2.player.effects["paralysed"]) == TYPE_INT, "effects are saved")
	# Death clears effects.
	w.apply_effect(wolf, "paralysed", 60)
	wolf.hp = 1
	p.heading = Vector2i(1, 0)
	p.skills["melee"] = 500
	wolf.skills["evasion"] = -500
	for i in range(40):
		if not wolf.alive:
			break
		p.attack_at = 0
		p.sta = p.max_sta
		w.try_attack(p)
	check(not wolf.alive and wolf.effects.is_empty(), "a creature that dies loses its effects",
		"alive %s, effects %s, at %s, tile holds %s" % [wolf.alive, wolf.effects, wolf.pos, w.entity_at(wolf.pos)])
	run(w, World.NPC_RESPAWN_TICKS + 5)
	check(wolf.alive and wolf.effects.is_empty(), "and comes back without them")


func test_skill_caps() -> void:
	var w = new_char("warrior")
	var p = w.player
	check(p.skill_base["melee"] == 0 and p.skill_base["mining"] == 0, "every skill starts, and is recorded, at 0")
	# Every skill's cap rises 100 / MAX_LEVEL = 2 a level, to 100 at the top.
	check(Data.MAX_LEVEL == 50, "the highest level is 50")
	for pair in [[1, 2], [10, 20], [25, 50], [49, 98], [50, 100], [70, 100]]:
		p.level = pair[0]
		check(Combat.skill_cap(p, "mining") == pair[1] and Combat.skill_cap(p, "melee") == pair[1],
			"every skill's cap at level %d is %d (%d)" % [pair[0], pair[1], Combat.skill_cap(p, "mining")])
	check(Combat.skill_cap(w.spawn_npc("wolf", Vector2i(10, 10)), "melee") == Combat.SKILL_CAP, "creatures have no cap")
	# Practice: the cap stops it, a higher level lets it go on.
	var rng := RandomNumberGenerator.new()
	p.level = 1
	p.skills["mining"] = 0
	for i in range(2000):
		Combat.try_raise(rng, p, "mining")
	check(p.skills["mining"] == 2, "at level 1 Mining stops at 2 however much it is used (%d)" % p.skills["mining"])
	p.level = 5
	for i in range(2000):
		Combat.try_raise(rng, p, "mining")
	check(p.skills["mining"] == 10, "at level 5 it can go on to 10 (%d)" % p.skills["mining"])
	p.skills["melee"] = 90
	p.level = 1
	check(not Combat.try_raise(rng, p, "melee") and p.skills["melee"] == 90, "a skill already above its cap is kept but does not rise")
	# Levels stop at the maximum.
	var top = new_char("gladiator").player
	top.newcomer = false
	for i in range(80):
		Combat.grant_xp(top, Combat.xp_for_level(top.level))
	check(top.level == Data.MAX_LEVEL and top.xp == 0, "no level beyond %d (reached %d)" % [Data.MAX_LEVEL, top.level])
	var hp_at_top: int = top.max_hp
	Combat.grant_xp(top, 1000000)
	check(top.level == Data.MAX_LEVEL and top.max_hp == hp_at_top, "and more experience changes nothing there")
	# Resistance grows mainly with the skill, slightly with level.
	var r = new_char("mage").player
	check(Combat.resist_share(r) == 0.0, "no Resistance at level 1 resists nothing")
	r.level = 21
	check(is_equal_approx(Combat.resist_share(r), 0.04), "twenty levels resist 4%% on their own (%.3f)" % Combat.resist_share(r))
	r.skills["resistance"] = 100
	check(is_equal_approx(Combat.resist_share(r), 0.54), "Resistance 100 at level 21 resists 54%% (%.3f)" % Combat.resist_share(r))
	r.level = 200
	check(is_equal_approx(Combat.resist_share(r), Data.RESIST_CAP), "never more than the cap")
	# Saves keep starting values and practice; saves from before caps still load.
	p.level = 10
	p.practice["fishing"] = 123
	var text: String = JSON.stringify(w.save_state())
	var w2 = new_char("cleric")
	w2.load_state(JSON.parse_string(text))
	check(w2.player.skill_base["melee"] == 0 and w2.player.practice.get("fishing", 0) == 123 and typeof(w2.player.practice["fishing"]) == TYPE_INT,
		"starting values and practice are saved")
	var old: Dictionary = JSON.parse_string(text)
	old["player"].erase("skill_base")
	var w3 = new_char("cleric")
	w3.load_state(old)
	check(w3.player.skill_base["mining"] == int(w3.player.skills["mining"]), "an older save takes its current skills as the start")


func test_practice() -> void:
	var w = new_char("warrior")
	var p = w.player
	p.level = 50
	var rng := RandomNumberGenerator.new()
	check(Combat.practice_needed(0) == 200 and Combat.practice_needed(1) == 210 and Combat.practice_needed(50) == 2293, "a point costs 200, then 5%% more each (50 costs %d)" % Combat.practice_needed(50))
	# Four successes buy the first point; ten failures do too.
	for i in range(3):
		check(not Combat.try_raise(rng, p, "melee", true), "success %d of 4 earns practice but no point yet" % (i + 1))
	check(Combat.try_raise(rng, p, "melee", true) and p.skills["melee"] == 1, "the fourth success buys the first point")
	check(int(p.practice["melee"]) == 0, "and the practice spent is gone")
	var fails := 0
	while not Combat.try_raise(rng, p, "evasion", false):
		fails += 1
	check(fails == 9 and p.skills["evasion"] == 1, "ten failures buy the first point too (%d before it)" % fails)
	check(int(p.practice["evasion"]) == 0, "with nothing left over")
	# Practice carries over: a point bought with more than needed keeps the rest.
	p.practice["magic"] = 190
	check(Combat.try_raise(rng, p, "magic", true) and int(p.practice["magic"]) == 40, "practice left over carries to the next point")
	# Creatures never train.
	var wolf = w.spawn_npc("wolf", Vector2i(10, 10))
	check(not Combat.try_raise(rng, wolf, "melee") and wolf.practice.is_empty(), "creatures do not practise")
	# In the world: swinging trains the weapon skill, being swung at trains Tactics.
	var fw = new_char("warrior")
	var fighter = fw.player
	fighter.level = 50
	var foe = fw.spawn_npc("bandit", Vector2i(6, 5))
	foe.hp = 1000000
	foe.max_hp = 1000000
	fighter.heading = Vector2i(1, 0)
	for i in range(800):
		fighter.attack_at = 0
		fighter.sta = fighter.max_sta
		fighter.hp = fighter.max_hp
		fw.try_attack(fighter)
		fw.step()
	check(fighter.skills["melee"] > 0 and fighter.skills["evasion"] > 0, "fighting trains Weapons and being attacked trains Tactics (%d, %d)" % [fighter.skills["melee"], fighter.skills["evasion"]])
	# Shields train on blows that land on the shield, so use an even fight.
	var sw = new_char("warrior")
	var holder = sw.player
	holder.level = 5
	var biter = sw.spawn_npc("bandit", Vector2i(6, 5))
	for i in range(800):
		holder.hp = holder.max_hp
		holder.skills["evasion"] = 0
		sw.step()
	check(holder.skills["defense"] > 0, "holding a shield while hit trains Shields (%d, practice %d)" % [holder.skills["defense"], int(holder.practice.get("defense", 0))])
	check(fighter.skills["archery"] == 0 and fighter.skills["magic"] == 0, "and nothing that was not used")


## The dump of docs/ENGINE.md 4.3 and the recording of 4.4: recording changes
## nothing in the world, the dump is the same run to run, and each recorded
## blow has the format's seven fields.
func test_dump_and_recording() -> void:
	var runs: Array = []
	for record in [true, false]:
		Recorder.on = record
		Recorder.clear()
		var w = session_world(60, 20.0)
		var text := PackedStringArray()
		for i in range(240):
			w.events.clear()
			w.step()
		text = Dump.tick_lines(w)
		runs.append([text, Recorder.lines.duplicate()])
	Recorder.on = false
	Recorder.clear()
	check(runs[0][0] == runs[1][0], "recording changes nothing in the world's dump")
	check(runs[0][0].size() > 100 and runs[0][0][0].begins_with("tick 240 rng "), "the dump starts with its tick and dice state")
	check(runs[1][1].is_empty(), "nothing is recorded while recording is off")
	var whole := true
	var blows := 0
	var seen := {}
	for line in runs[0][1]:
		var f: PackedStringArray = line.split("|", true, 2)
		if f[0] == "S":
			whole = whole and f.size() == 3 and JSON.parse_string(f[2]) is Dictionary
			seen[int(f[1])] = true
			continue
		f = line.split("|")
		blows += 1
		var bodies: Array = [] if f[0] in ["effect", "expire", "damage", "kill", "respawn", "due", "sweep", "owned", "use", "cast", "target", "turn", "steer", "idle", "decide", "memory", "cap", "reflex", "task", "logout", "group", "act", "upkeep", "zclock", "zorder"] else ([int(f[2]), int(f[3])] if f[0] in ["melee", "shot"] else [int(f[2])])
		for n in bodies:
			whole = whole and seen.has(n)
		if f[0] in ["effect", "expire"]:
			whole = whole and f.size() == 11 and JSON.parse_string(f[7]) is Dictionary and JSON.parse_string(f[8]) is Dictionary
			continue
		if f[0] in ["respawn", "due", "sweep", "owned", "use"]:
			continue
		if f[0] == "target":
			whole = whole and f.size() == 9 and JSON.parse_string(f[4]) is Dictionary and JSON.parse_string(f[5]) is Dictionary
			continue
		if f[0] == "decide":
			whole = whole and f.size() == 9 and JSON.parse_string(f[4]) is Dictionary and JSON.parse_string(f[5]) is Dictionary
			continue
		if f[0] in ["memory", "cap"]:
			continue
		if f[0] == "act":
			whole = whole and (f[1] == "k" or (f.size() == 9 and JSON.parse_string(f[4]) is Dictionary and JSON.parse_string(f[5]) is Dictionary))
			continue
		if f[0] in ["task", "logout", "group"]:
			continue
		if f[0] == "upkeep":
			whole = whole and (f[1] == "k" or (f.size() == 5 and JSON.parse_string(f[3]) is Dictionary and JSON.parse_string(f[4]) is Dictionary))
			continue
		if f[0] in ["zclock", "zorder"]:
			whole = whole and (f[1] == "k" or (f.size() == 4 and JSON.parse_string(f[2]) is Dictionary and JSON.parse_string(f[3]) is Dictionary))
			continue
		if f[0] == "reflex":
			whole = whole and f.size() == 8 and JSON.parse_string(f[5]) is Dictionary
			continue
		if f[0] == "idle":
			whole = whole and f.size() == 14 and JSON.parse_string(f[9]) is Dictionary and JSON.parse_string(f[10]) is Array
			continue
		if f[0] == "steer":
			whole = whole and f.size() == 14 and JSON.parse_string(f[9]) is Dictionary and JSON.parse_string(f[10]) is Dictionary
			continue
		if f[0] == "turn":
			whole = whole and f.size() == 14 and JSON.parse_string(f[6]) is Dictionary and JSON.parse_string(f[8]) is Dictionary
			continue
		if f[0] == "cast":
			whole = whole and f.size() == 14 and JSON.parse_string(f[7]) is Dictionary
			continue
		if f[0] == "kill":
			whole = whole and f.size() == 19 and JSON.parse_string(f[4]) is Dictionary and JSON.parse_string(f[7]) is Array
			continue
		if f[0] == "damage":
			whole = whole and f.size() == 12 and JSON.parse_string(f[6]) is Dictionary
			continue
		whole = whole and f[0] in ["melee", "shot", "shield"] and f.size() == (7 if f[0] == "melee" else (9 if f[0] == "shot" else 6))
	check(whole and blows > 0, "every recorded line has its fields and its snapshots come first", "%d blow lines" % blows)


## docs/TWEAKS.md R7: hiding lets you move. It lasts 5 s at Hiding 0 up to 15 s
## at the cap, walking is slower, an attack or a hit ends it, a potion does not,
## and there is a rest of 10 s before hiding again.
func _hide_now(w, p) -> bool:
	p.hide_ready = 0
	p.sta = p.max_sta
	for i in range(200):
		p.hide_ready = 0
		if w.try_hide(p):
			return true
	return false


func test_hiding_moves() -> void:
	var w = open_world()
	var p = w.player
	p.skills["hiding"] = 0
	check(_hide_now(w, p) and p.hidden and p.effects.has("hidden"), "a hide is an effect with its own time")
	var left: int = int(p.effects["hidden"]) - w.tick
	check(left == Data.HIDE_MIN_TICKS, "5 seconds at Hiding 0 (%d ticks)" % left)
	# Walking: still hidden, and slower than a plain step.
	var plain: int = int(round(p.move_delay * w._cooldown_scale(p, false)))
	p.move_at = 0
	check(w.try_move(p, Vector2i(1, 0)) and p.hidden, "walking does not end it")
	var slow: int = p.move_at - w.tick
	check(slow >= int(round(plain / Data.HIDE_SPEED)) - 1 and slow > plain, "walking hidden is slower (%d against %d)" % [slow, plain])
	# A potion does not end it.
	p.inventory["red_potion"] = 1
	w.use_item(p, "red_potion")
	check(p.hidden, "a potion does not end it")
	# The time running out ends it and starts the rest.
	run(w, Data.HIDE_MIN_TICKS + 2)
	check(not p.hidden and not p.effects.has("hidden"), "after 5 seconds it ends")
	p.sta = p.max_sta
	check(not w.try_hide(p), "no hiding during the rest")
	run(w, Data.HIDE_REST_TICKS + 1)
	check(_hide_now(w, p), "and hiding again after the rest")
	# At the cap: 15 seconds.
	p.hidden = false
	p.effects.erase("hidden")
	p.skills["hiding"] = Combat.SKILL_CAP
	check(_hide_now(w, p), "hidden at the cap")
	left = int(p.effects["hidden"]) - w.tick
	check(left == Data.HIDE_MAX_TICKS, "15 seconds at the cap (%d ticks)" % left)
	# An attack ends it, as an ambush; the rest starts.
	var prey = w.spawn_npc("wolf", p.pos + Vector2i(1, 0))
	prey.max_hp = 1000
	prey.hp = 1000
	p.heading = Vector2i(1, 0)
	p.attack_at = 0
	w.try_attack(p)
	check(not p.hidden and not p.effects.has("hidden"), "an attack ends it")
	p.sta = p.max_sta
	check(not w.try_hide(p) and p.hide_ready - w.tick > Data.HIDE_TRY_TICKS, "and starts the rest")
	# Being hit ends it.
	p.hide_ready = 0
	p.hidden = false
	check(_hide_now(w, p), "hidden again")
	w._damage(p, 1, prey)
	check(not p.hidden and not p.effects.has("hidden"), "being hit ends it")
	# Veil is unchanged: a hit does not end it.
	p.hide_ready = 0
	p.mana = p.max_mana
	w.apply_effect(p, "veiled", 100, 0, p)
	p.hidden = true
	w._damage(p, 1, prey)
	check(p.hidden, "Veil survives a hit")
