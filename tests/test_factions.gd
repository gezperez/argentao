extends "res://tests/base.gd"
const Armies = preload("res://sim/armies.gd")
const Entity = preload("res://sim/entity.gd")
## The sides' law, changing sides, armies, war between characters, faction events.

const TESTS: Array[String] = [
	"test_faction_law",
	"test_change_sides",
	"test_armies",
	"test_war",
	"test_level_floor_and_cities",
	"test_host_adventurers_hunt_each_other",
	"test_old_save_points_become_kills",
	"test_events",
	"test_events_h2",
]


## docs/FACTIONS.md 2-3 and 5.1: who fights whom, the law in towns, and
## faction points.
func test_faction_law() -> void:
	# A citizen of the Concord in Thornhold: the guards are friends.
	var w = shipped_world()
	var p = w.player
	p.side = "concord"
	w.travel("thornhold", w.zones["thornhold"]["map"].spawn)
	var guard = null
	for id in w.entities:
		if w.entities[id].template == "concord_guard":
			guard = w.entities[id]
	check(guard != null and not w.hostile_to(guard, p) and not w._can_harm(p, guard), "a Concord citizen and the guards leave each other be")
	check(not w.enemy_town(p) and w.serves(p), "and the town serves them")
	# An Unsworn in Thornhold: an enemy town.
	var u = shipped_world()
	var q = u.player
	q.side = "unsworn"
	q.max_hp = 100000
	q.hp = q.max_hp
	var home_before: String = q.home_zone
	u.travel("thornhold", u.zones["thornhold"]["map"].spawn)
	check(u.enemy_town(q) and not u.serves(q), "Thornhold will not serve an Unsworn")
	check(face_npc(u, "merchant") and not u.try_buy(q, "red_potion"), "its merchant refuses to sell")
	var g2 = null
	for id in u.entities:
		if u.entities[id].template == "concord_guard":
			g2 = u.entities[id]
	check(u.hostile_to(g2, q) and u._can_harm(q, g2), "its guards and the Unsworn are enemies")
	# Put the Unsworn next to a guard, inside the town: the guard attacks.
	u.occupancy.erase(q.pos)
	q.pos = u._free_near(g2.pos + Vector2i(1, 0))
	u.occupancy[q.pos] = q.id
	var hp: int = q.hp
	run(u, 200)
	check(q.hp < hp, "a guard fights an enemy even inside its own town")
	q.pos = u.map.spawn
	u.try_move(q, Vector2i(0, 1))
	check(q.home_zone == home_before, "an enemy town never becomes home")
	# A free town: nobody fights.
	var f = shipped_world()
	var r = f.player
	r.side = "unsworn"
	f.travel("elderwood", f.zones["elderwood"]["map"].spawn)
	var patrol = f.spawn_npc("concord_patrol", f.map.spawn + Vector2i(1, 0))
	check(f.peaceful(patrol, r) and not f.enemy_town(r), "in a free town even enemies keep the peace")
	# Soldiers pay no points or kills (FACTIONS 12): only characters count.
	var k = open_world()
	var hero = k.player
	hero.side = "host"
	hero.level = 15
	hero.newcomer = false
	kill_in_front(k, "concord_patrol")
	check(hero.army_kills == 0 and hero.ember_kills == 0, "a soldier's death counts for no kills")
	# Striking your own takes safe mode off, and makes a renegade (FACTIONS 11).
	hero.level = 26
	kill_in_front(k, "ember_raider")
	check(hero.side == "host", "with safe mode on, it will not strike its own")
	hero.safe_mode = false
	kill_in_front(k, "ember_raider")
	check(hero.side == "unsworn" and hero.former_side == "host", "safe mode off, striking its own makes it a renegade")
	var c = open_world()
	var cit = c.player
	cit.side = "concord"
	cit.level = 26
	cit.newcomer = false
	check(c._can_harm(cit, c.spawn_npc("ember_raider", Vector2i(12, 12))) and not c._can_harm(cit, c.spawn_npc("concord_patrol", Vector2i(14, 14))),
		"a Concord citizen may strike the Host, never the Concord")
	kill_in_front(c, "ember_raider")
	check(cit.army_kills == 0 and cit.ember_kills == 0, "and earns no points")
	cit.army_kills = 7
	cit.ember_kills = 9
	var text: String = JSON.stringify(c.save_state())
	var c2 = open_world()
	c2.load_state(JSON.parse_string(text))
	check(c2.player.army_kills == 7 and c2.player.ember_kills == 9, "the kill counters are saved")


## docs/FACTIONS.md 6: renouncing the Concord and the pardon back.
## Renegades and safe mode (FACTIONS 11): nobody buys their way out; you
## turn renegade by striking your own with safe mode off, and come back by
## the pardon of the faction you left.
func test_change_sides() -> void:
	var w = shipped_world()
	var p = w.player
	p.newcomer = false
	p.side = "concord"
	p.level = 30
	w.travel("elderwood", w.zones["elderwood"]["map"].spawn)
	check(face_npc(w, "free_speaker"), "Eldergrove has a Free Speaker")
	w.talk(p)
	check(w.question().is_empty() and p.side == "concord", "the Free Speaker sells no way out")
	# Out in the field, a Concord patrol in front.
	var k = open_world()
	var h = k.player
	h.side = "concord"
	h.level = 30
	h.newcomer = false
	h.army = "dawn_guard"
	h.rank = 3
	var patrol = k.spawn_npc("concord_patrol", h.pos + Vector2i(1, 0))
	h.heading = Vector2i(1, 0)
	h.attack_at = 0
	k.try_attack(h)
	check(patrol.hp == patrol.max_hp and h.side == "concord" and h.safe_mode, "with safe mode on, nobody strikes their own")
	k.toggle_safe_mode(h)
	check(not h.safe_mode, "P turns safe mode off")
	for i in range(40):
		h.attack_at = 0
		h.sta = h.max_sta
		k.try_attack(h)
		if h.side == "unsworn":
			break
	check(h.side == "unsworn" and h.former_side == "concord" and h.army == "",
		"striking its own makes a renegade: out of the army")
	check(k.hostile_to(patrol, h) and k.enemies(patrol, h), "and the Concord's soldiers now fight it")
	# Killing soldiers of the faction left lengthens the pardon.
	h.concord_kills = 0
	h.level = 18
	kill_in_front(k, "concord_patrol")
	check(h.concord_kills == 1 and World.pardon_wait(h) == Data.PARDON_TICKS + Data.PARDON_PER_KILL, "each soldier of the faction left that it kills adds to the wait")
	# The pardon in Thornhold, for a renegade of the Concord.
	p.side = "unsworn"
	p.former_side = "concord"
	p.pardon_left = -1
	w.travel("thornhold", w.zones["thornhold"]["map"].spawn)
	check(face_npc(w, "pardoner"), "Thornhold has the Dawn Shrine")
	w.talk(p)
	check(w.question().get("speaker", "") == "Keeper", "the keeper offers the pardon")
	w.answer("yes")
	check(p.pardon_left == Data.PARDON_TICKS, "asking starts the wait (%d)" % p.pardon_left)
	w.talk(p)
	check(w.question()["options"][0][0] == "pay", "while waiting, paying to hasten it is offered")
	w.answer("later")
	p.pardon_left = 3
	run(w, 3)
	check(p.pardon_left == 0, "the wait runs with play time")
	w.talk(p)
	check(p.side == "concord" and p.home_zone == "thornhold" and p.former_side == "",
		"then the pardon: back to the Concord, Thornhold home")
	# A renegade of the Host asks in Cinderfall, not here.
	p.side = "unsworn"
	p.former_side = "host"
	p.pardon_left = -1
	w.talk(p)
	check(w.question().is_empty() and p.side == "unsworn", "the Dawn Shrine does not pardon a renegade of the Host")
	w.travel("cinderfall", w.zones["cinderfall"]["map"].spawn)
	check(face_npc(w, "ember_confessor"), "Cinderfall has its Ember Confessor")
	w.talk(p)
	check(w.question().get("speaker", "") == "Ember Confessor", "who offers the Host's pardon (PLAN problem 29: it once said Keeper)")
	var text: String = JSON.stringify(w.save_state())
	var w2 = shipped_world()
	w2.load_state(JSON.parse_string(text))
	check(w2.player.former_side == "host" and w2.player.side == "unsworn", "being a renegade is saved")


## docs/FACTIONS.md 12.4: the Dawn Guard and the Ember Host, by kills.
func test_armies() -> void:
	var w = shipped_world("warrior")
	var p = w.player
	p.newcomer = false
	p.side = "concord"
	p.army_kills = 299
	p.level = 34
	p.quests["crypt"] = {"state": "done", "progress": 1}
	# The Marshal keeps Thornhold's Keep (docs/MAPS.md 8).
	w.travel("thornhold_keep", w.zones["thornhold_keep"]["map"].spawn)
	check(face_npc(w, "marshal") and w.talk(p) and w.question().is_empty(), "below level 35 the Marshal turns you away")
	p.level = 35
	w.talk(p)
	check(w.question().is_empty(), "with 299 kills too")
	p.army_kills = 300
	w.talk(p)
	check(w.question().get("text", "").contains("Sworn Blade"), "at 35 with 300 kills he offers a place, as Sworn Blade")
	var xp_before: int = total_xp(p)
	check(w.answer("yes") and p.army == "dawn_guard" and p.rank == 1, "joined the Dawn Guard at rank 1")
	check(Armies.army_title(p) == "Sworn Blade of the Dawn Guard", "titled %s" % Armies.army_title(p))
	check(int(p.inventory.get("dawn_sword_1", 0)) == 1 and int(p.inventory.get("dawn_plate_1", 0)) == 1, "with the sword and plate of the first tier")
	check(total_xp(p) >= xp_before + Data.JOIN_XP, "and the joining experience")
	p.level = 45
	check(w.equip(p, "dawn_sword_1") and w.equip(p, "dawn_plate_1"), "a member can wear them")
	# Rank follows the kills by itself (owner, 2026-12-03): 600 is rank 4.
	p.army_kills = 400
	Armies.sync_rank(w, p)
	check(p.rank == 2, "400 kills are rank 2 with no visit to the Marshal")
	p.army_kills = 600
	Armies.sync_rank(w, p)
	check(p.rank == 4 and Armies.army_title(p).begins_with("Lieutenant"), "600 kills are rank 4 at once")
	check(int(p.inventory.get("dawn_sword_2", 0)) == 0, "the new gear waits for the recruiter")
	face_npc(w, "marshal")
	w.talk(p)
	check(w.answer("gear") and int(p.inventory.get("dawn_sword_2", 0)) == 1, "at rank 4 the second-tier sword comes")
	check(not p.equipment.values().has("dawn_sword_1") and int(p.inventory.get("dawn_sword_1", 0)) == 0, "and replaces the first")
	p.army_kills = 5000
	Armies.sync_rank(w, p)
	check(p.rank == Data.MAX_RANK and Data.MAX_RANK == 10, "ten ranks, no more")
	# Faction gear is not lost on death, nor worn by outsiders.
	w.travel("barrow_hills", w.zones["barrow_hills"]["map"].spawn)
	w._kill(p, p)
	check(p.equipment.values().has("dawn_plate_1") and int(p.inventory.get("dawn_sword_2", 0)) == 1, "faction gear stays on death")
	w.resurrect(p)
	var other = shipped_world("warrior").player
	other.level = 50
	other.inventory["dawn_sword_1"] = 1
	check(not Combat.army_allows(other, "dawn_sword_1"), "an outsider cannot wear it")
	# Leaving the Dawn Guard is free; the gear stays but comes off.
	w.travel("thornhold_keep", w.zones["thornhold_keep"]["map"].spawn)
	face_npc(w, "marshal")
	p.gold = 10
	w.talk(p)
	check(w.answer("leave") and p.army == "" and p.side == "concord" and p.gold == 10, "leaving the Dawn Guard is free; still a citizen")
	check(not p.equipment.values().has("dawn_plate_1") and int(p.inventory.get("dawn_plate_1", 0)) == 1, "the gear comes off and stays in the bag")
	check(not w.equip(p, "dawn_plate_1"), "and cannot be worn outside the army")
	check(p.army_kills == 5000, "the kills stay")
	var xp_rejoin: int = total_xp(p)
	w.talk(p)
	w.answer("yes")
	check(p.army == "dawn_guard" and p.rank == 10 and total_xp(p) == xp_rejoin, "rejoining is at the rank the kills give, with no joining experience twice (%d)" % (total_xp(p) - xp_rejoin))
	# The Ember Host: an Unsworn, level 35, 500 kills of any character.
	var h = shipped_world("gladiator")
	var q = h.player
	q.newcomer = false
	q.side = "concord"
	q.level = 35
	q.ember_kills = 500
	h.travel("cinderfall", h.zones["cinderfall"]["map"].spawn)
	check(face_npc(h, "warlord"), "Cinderfall has the Warlord")
	h.talk(q)
	check(h.question().is_empty(), "a Concord cannot join the Host")
	q.side = "unsworn"
	q.ember_kills = 499
	h.talk(q)
	check(h.question().is_empty(), "nor an Unsworn with 499 kills")
	q.ember_kills = 500
	h.talk(q)
	check(h.answer("yes") and q.army == "ember_host" and q.side == "host" and q.rank == 1 and int(q.inventory.get("ember_knuckles_1", 0)) == 1, "an Unsworn gladiator with 500 kills joins the Host, gets its knuckles")
	q.gold = 100
	h.talk(q)
	check(not h.answer("leave") and q.army == "ember_host", "leaving the Host costs %d gold" % Data.RENOUNCE_GOLD)
	q.gold = Data.RENOUNCE_GOLD + 5
	h.talk(q)
	check(h.answer("leave") and q.army == "" and q.side == "unsworn" and q.former_side == "concord" and q.gold == 5, "paid, you leave and are Unsworn again, with the way back to the Concord")
	check(q.ember_kills == 500, "the kills stay")
	# A full bag holds a joining back.
	var f = shipped_world("warrior")
	var r = f.player
	r.newcomer = false
	r.level = 35
	r.army_kills = 300
	r.quests["crypt"] = {"state": "done", "progress": 1}
	for i in range(Data.MAX_STACKS):
		r.inventory["filler_%d" % i] = 1
	f.travel("thornhold", f.zones["thornhold"]["map"].spawn)
	face_npc(f, "marshal")
	f.talk(r)
	check(not f.answer("yes") and r.army == "", "no room in the bag: no joining yet")
	check(int(Data.NPCS["ember_general"]["respawn"]) == 24000, "and a general returns only after twenty minutes")


## P5 (docs/PEOPLE.md 6.6): characters at war, courage, points, parties.
func test_war() -> void:
	var w = open_world()
	var c1 = adventurer_at(w, Vector2i(10, 10), "warrior", 30, "concord")
	var c2 = adventurer_at(w, Vector2i(12, 10), "warrior", 30, "concord")
	var u1 = adventurer_at(w, Vector2i(10, 12), "warrior", 30, "unsworn")
	var u2 = adventurer_at(w, Vector2i(12, 12), "warrior", 30, "unsworn")
	check(not w._can_harm(c1, c2) and w._can_harm(c1, u1), "the Concord strikes only the other side")
	check(w._can_harm(u1, c1) and w._can_harm(u1, u2), "the Unsworn strike anyone")
	w.map.landmass = "isle"
	check(not w._can_harm(u1, c1), "nobody fights other characters on the Isle")
	w.map.landmass = ""
	# Struck by an Unsworn, a Concord adventurer turns on it.
	w._damage(c1, 5, u1)
	w.tick = (w.tick / Data.DECISION_TICKS + 1) * Data.DECISION_TICKS - c1.id % Data.DECISION_TICKS
	Reasoner.think(w, c1)
	check(c1.target_id == u1.id and c1.activity == "fight", "struck by an enemy, it fights back")
	# Courage: a lone weak Unsworn leaves three strong Concord knights alone;
	# a strong bold one goes for a lone weak Concord.
	var k = open_world()
	k.occupancy.erase(k.player.pos)
	k.player.pos = Vector2i(19, 0)
	k.occupancy[k.player.pos] = k.player.id
	var weak = adventurer_at(k, Vector2i(5, 15), "warrior", 15, "unsworn", {"bold": 0.0})
	for i in range(3):
		adventurer_at(k, Vector2i(9 + i, 15), "warrior", 40, "concord")
	check(Inputs.brave_enough(k, weak, Senses.look(k, weak), 1.0) == null, "a lone weak Unsworn does not charge three Concord knights")
	var b = open_world()
	b.occupancy.erase(b.player.pos)
	b.player.pos = Vector2i(1, 1)
	b.occupancy[b.player.pos] = b.player.id
	var brute = adventurer_at(b, Vector2i(5, 15), "warrior", 40, "unsworn", {"bold": 1.0})
	var lone = adventurer_at(b, Vector2i(9, 15), "warrior", 20, "concord")
	check(Inputs.brave_enough(b, brute, Senses.look(b, brute), 1.0) == lone, "a strong bold one goes for a lone weak Concord")
	# Kills of characters (FACTIONS 12.3): every one counts for the Ember counter,
	# those of the Unsworn and the Host for the army's; once in a while per victim;
	# none for one 10 or more levels below.
	var p = open_world()
	var killer = adventurer_at(p, Vector2i(5, 5), "warrior", 30, "host")
	var victim = adventurer_at(p, Vector2i(6, 5), "warrior", 30, "concord")
	p._kill(victim, killer)
	check(killer.ember_kills == 1 and killer.army_kills == 0, "killing a Concord counts for the Ember counter only")
	victim.alive = true
	victim.hp = victim.max_hp
	p._kill(victim, killer)
	check(killer.ember_kills == 1, "the same victim counts nothing again so soon")
	var small = adventurer_at(p, Vector2i(8, 5), "warrior", 20, "concord")
	p._kill(small, killer)
	check(killer.ember_kills == 1, "nor does one 10 levels below")
	var edge = adventurer_at(p, Vector2i(9, 5), "warrior", 21, "concord")
	p._kill(edge, killer)
	check(killer.ember_kills == 2, "but one 9 levels below does")
	var kin = adventurer_at(p, Vector2i(10, 5), "warrior", 30, "unsworn")
	p._kill(kin, killer)
	check(killer.army_kills == 1 and killer.ember_kills == 3, "an Unsworn counts for both")
	# Parties: friends log in together and keep together.
	var s = session_world(300, 21.0)
	var leaders := {}
	var members: Array = []
	for e in online_bodies(s):
		if e.group >= 0 and int(s.groups[e.group]["leader"]) != e.id:
			members.append(e)
	check(members.size() >= 5, "friends log in together as parties (%d members)" % members.size())
	for t in range(400):
		s.step()
	var close := 0
	var counted := 0
	for e in members:
		var z: String = s.roster["chars"][e.record]["zone"]
		var l = s.body_by_id(int(s.groups[e.group]["leader"])) if s.groups.has(e.group) else null
		if l != null and l.alive and e.alive and s.zones[z]["entities"].has(e.id):
			counted += 1
			if World.distance(l.pos, e.pos) <= 8:
				close += 1
	check(counted > 0 and close * 10 >= counted * 7, "and keep close to their leader (%d of %d)" % [close, counted])
	var soldiers := 0
	for c in s.roster["chars"]:
		if str(c["spec"].get("army", "")) != "":
			soldiers += 1
	check(soldiers > 20, "some of them serve in the armies (%d)" % soldiers)
	# The Marches: two sides meet and fight on their own.
	var m = MapLoader.load_file("res://maps/the_marches.json")
	var mw = World.new(3, m)
	mw.spawn_player(m.spawn, "warrior")
	var field := Vector2i(-1, -1)
	for y in range(10, m.height - 10, 3):
		for x in range(10, m.width - 10, 3):
			var t := Vector2i(x, y)
			if field.x < 0 and not m.is_blocked(t) and not m.is_safe(t) and World.distance(t, m.spawn) > 20:
				field = t
	for i in range(3):
		adventurer_at(mw, mw._free_near(field + Vector2i(i, 0)), "warrior", 30, "concord", {"bold": 1.0})
		adventurer_at(mw, mw._free_near(field + Vector2i(i, 3)), "warrior", 30, "unsworn", {"bold": 1.0})
	for t in range(2400):
		mw.step()
		if int(mw.stats.get("pvp_kills", 0)) > 0:
			break
	check(int(mw.stats.get("pvp_kills", 0)) > 0, "in the Marches the two sides fight to the death on their own")


## Phase H1 (docs/FACTIONS.md 7-8): the event clock, the Border, reputation.
## FACTIONS 12.8 step 2: a player under level 10 is safe from every character
## (creatures still strike), and nobody fights a person inside a city.
func test_level_floor_and_cities() -> void:
	var w = open_world()
	var a = w.player
	var young = w.add_player("overworld", Vector2i(6, 5), "warrior", "human", "Young", "host")
	a.level = 20
	young.level = 9
	a.safe_mode = false
	check(not w._can_harm(a, young), "a player under level 10 cannot be harmed by a player")
	young.level = 9
	var adv = null
	for id in w.entities:
		if w.entities[id].kind == "adventurer":
			adv = w.entities[id]
			break
	if adv != null:
		adv.level = 20
		adv.side = "host"
		check(not w._can_harm(adv, young), "nor by an adventurer")
	young.level = 10
	check(w._can_harm(a, young) and w._can_harm(young, a), "at level 10 they may fight")
	var troll = null
	for id in w.entities:
		var e = w.entities[id]
		if e.kind == "npc" and e.hostile and e.faction == "":
			troll = e
			break
	young.level = 5
	if troll != null:
		check(w._can_harm(troll, young) or not troll.hostile, "creatures still can")
	# A city: rivals of two sides do not fight inside it.
	var t = shipped_world()
	var p = t.player
	p.side = "concord"
	p.level = 20
	p.safe_mode = false
	t.travel("thornhold", t.zones["thornhold"]["map"].spawn)
	var spot: Vector2i = t.zones["thornhold"]["map"].spawn + Vector2i(1, 0)
	var q = t.add_player("thornhold", spot, "warrior", "human", "Rival", "host")
	q.level = 20
	check(t.map.is_safe(p.pos) and World.enemies(p, q) and t.peaceful(p, q), "in a city rivals of two sides are at peace")


## FACTIONS 12.8 follow-up (PEOPLE): Host adventurers hunt each other, but not
## in a city, not a teammate, and a player under level 10 is still safe.
func test_host_adventurers_hunt_each_other() -> void:
	var w = open_world()
	var a = adventurer_at(w, Vector2i(8, 8), "warrior", 40, "host", {"bold": 0.5, "greedy": 0.2})
	var b = adventurer_at(w, Vector2i(9, 8), "warrior", 20, "host")
	check(w._can_harm(a, b) and w._can_harm(b, a), "one Host adventurer may strike another in the open")
	var friend_of_a = adventurer_at(w, Vector2i(8, 9), "warrior", 20, "host")
	Group.form(w, a, friend_of_a)
	check(Group.mates(a, friend_of_a) and not w._can_harm(a, friend_of_a), "a teammate is never struck")
	var young = w.add_player("overworld", Vector2i(10, 8), "warrior", "human", "Young", "host")
	young.level = 9
	check(not w._can_harm(a, young), "but never a player under level 10")
	young.level = 10
	check(w._can_harm(a, young), "at level 10 it may")
	# The courage rule: a Host member needs no greed to pick on its own, but
	# only when clearly the stronger.
	var seen := {"allies": 0, "hostiles": 1, "enemies": [b]}
	check(Inputs.brave_enough(w, a, seen, 1.0) == b, "a strong, not greedy Host adventurer goes for a weak Host one")
	var peer = adventurer_at(w, Vector2i(11, 8), "warrior", 40, "host")
	check(Inputs.brave_enough(w, a, {"allies": 0, "hostiles": 1, "enemies": [peer]}, 1.0) == null, "but not for an equal")
	var kin = adventurer_at(w, Vector2i(12, 8), "warrior", 20, "concord")
	var cw = adventurer_at(w, Vector2i(13, 8), "warrior", 40, "concord", {"greedy": 0.2})
	check(Inputs.brave_enough(w, cw, {"allies": 0, "hostiles": 1, "enemies": [kin]}, 1.0) == null, "a Concord one has no one of its side to pick on")
	# Not in a city.
	var t = shipped_world()
	t.travel("thornhold", t.zones["thornhold"]["map"].spawn)
	var s1: Vector2i = t.zones["thornhold"]["map"].spawn
	var h1 = adventurer_at(t, s1 + Vector2i(1, 0), "warrior", 40, "host")
	var h2 = adventurer_at(t, s1 + Vector2i(2, 0), "warrior", 20, "host")
	check(t.map.is_safe(h1.pos) and t.peaceful(h1, h2), "in a city they are at peace")
	# A Host kill of a Host adventurer counts for the army and the Ember counter.
	var killer = adventurer_at(w, Vector2i(3, 3), "warrior", 40, "host")
	var prey = adventurer_at(w, Vector2i(4, 3), "warrior", 35, "host")
	w._kill(prey, killer)
	check(killer.army_kills == 1 and killer.ember_kills == 1 and killer.side == "host", "its kill counts and it does not turn renegade")


## FACTIONS 12 step 3: a save from before the kill counters (faction points, ranks
## up to 15) loads: a member keeps its rank (the counter is set to what it asks,
## rank clamped to 10), anyone else starts at 0, the points are dropped.
func test_old_save_points_become_kills() -> void:
	var w = shipped_world()
	var p = w.player
	var old: Dictionary = p.to_dict()
	old.erase("army_kills")
	old.erase("ember_kills")
	old["points"] = {"concord": 4500, "host": 20}
	old["army"] = "dawn_guard"
	old["rank"] = 5
	var e = Entity.new()
	e.from_dict(old)
	check(e.army_kills == 700 and e.ember_kills == 0 and e.rank == 5, "a Dawn Guard rank 5 gets 700 army kills, keeping its rank (%d)" % e.army_kills)
	check(Armies.rank_for_kills(e, "dawn_guard") == 5, "which is the rank those kills give")
	old["army"] = "ember_host"
	old["rank"] = 15
	e = Entity.new()
	e.from_dict(old)
	check(e.rank == 10 and e.ember_kills == 1400 and e.army_kills == 0, "an Ember rank 15 clamps to 10: 1,400 Ember kills")
	old["army"] = ""
	old["rank"] = 0
	e = Entity.new()
	e.from_dict(old)
	check(e.army_kills == 0 and e.ember_kills == 0 and not e.to_dict().has("points"), "a civilian starts at 0, and the points are gone")
	old["army_kills"] = 12
	old["ember_kills"] = 34
	e = Entity.new()
	e.from_dict(old)
	check(e.army_kills == 12 and e.ember_kills == 34, "a new save keeps its counters")


func test_events() -> void:
	var w = marches_world()
	Events.tick(w)
	check(w.event.is_empty() and w.next_event >= Events.EVERY_MIN and w.next_event <= Events.EVERY_MAX, "the clock sets the first event 20-30 minutes ahead")
	w.tick = w.next_event
	Events.tick(w)
	check(str(w.event.get("kind", "")) == "border", "and starts the Border when the time comes")
	var r: Rect2i = Events.rect_of(w)
	var open := true
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if m_blocked(w, Vector2i(x, y)):
				open = false
	check(r.size == Vector2i(6, 6) and open, "the crossing is a 6x6 patch of open ground")
	var squad_ok: bool = w.event["squad"].size() == Events.SQUAD
	for id in w.event["squad"]:
		var sq = w.entities.get(int(id))
		squad_ok = squad_ok and sq != null and sq.faction == "host" and sq.guard_post
	check(squad_ok, "an enemy squad of the Host is posted on it")
	clear_squad(w)
	# Holding it alone for 180 s wins it and pays.
	var p = w.player
	place(w, p, r.position + Vector2i(2, 2))
	for i in range(Events.BORDER_HOLD - 1):
		Events.tick(w)
	check(not w.event.is_empty() and int(w.event["progress"]["concord"]) == Events.BORDER_HOLD - 1, "each second alone inside counts for your side")
	Events.tick(w)
	check(w.event.is_empty() and int(p.reputation.get("concord", 0)) == Events.BORDER_REPUTATION,
		"held for three minutes: 150 points and 50 reputation")
	check(not w.entities.has(-1) and w.next_event > w.tick, "and the next event is set")
	# Both sides inside: it freezes.
	w.tick = w.next_event
	Events.tick(w)
	clear_squad(w)
	r = Events.rect_of(w)
	place(w, p, r.position)
	var foe = w.spawn_npc("ember_soldier", r.position + Vector2i(3, 3))
	for i in range(10):
		Events.tick(w)
	check(int(w.event["progress"]["concord"]) == 0 and int(w.event["progress"]["host"]) == 0, "with both sides inside, nobody gains")
	w.occupancy.erase(foe.pos)
	w.entities.erase(foe.id)
	# An Unsworn cannot take part (DECISIONS 48, FIXES problem 27): alone at
	# the crossing it counts for nobody, and beside one side it changes nothing.
	p.side = "unsworn"
	place(w, p, r.position + Vector2i(1, 1))
	for i in range(10):
		Events.tick(w)
	check(not w.event.is_empty() and int(w.event["progress"]["concord"]) == 0 and int(w.event["progress"]["host"]) == 0 and not w.event["progress"].has("renegade"),
		"a lone Unsworn at the crossing counts for nobody")
	var friend = adventurer_at(w, r.position + Vector2i(4, 4), "warrior", 10, "concord", {"sociable": 0.0})
	for i in range(10):
		Events.tick(w)
	check(int(w.event["progress"]["concord"]) == 10 and int(w.event["progress"]["host"]) == 0, "and beside a Concord soldier it neither helps nor blocks (%d)" % int(w.event["progress"]["concord"]))
	w.occupancy.erase(friend.pos)
	w.entities.erase(friend.id)
	p.side = "concord"
	w.event["progress"]["concord"] = 0
	# Run out of time: nothing paid.
	place(w, p, r.position - Vector2i(3, 3))
	w.tick = int(w.event["ends"])
	Events.tick(w)
	check(w.event.is_empty(), "if nobody holds it in time, it ends with nothing paid")
	# Reputation: better prices, lost by hurting your own side.
	var q = open_world()
	var buyer = q.player
	buyer.side = "concord"
	var base_buy: int = Combat.buy_price(buyer, "red_potion")
	var base_sell: int = Combat.sell_price(buyer, "iron_helm")
	buyer.reputation["concord"] = Data.REPUTATION_FULL
	check(Combat.buy_price(buyer, "red_potion") < base_buy and Combat.sell_price(buyer, "iron_helm") > base_sell,
		"a full reputation buys cheaper and sells dearer (%d->%d, %d->%d)" % [base_buy, Combat.buy_price(buyer, "red_potion"), base_sell, Combat.sell_price(buyer, "iron_helm")])
	buyer.side = "host"
	buyer.reputation = {"host": 100}
	var own = q.spawn_npc("ember_soldier", buyer.pos + Vector2i(1, 0))
	q._damage(own, 1, buyer)
	check(int(buyer.reputation["host"]) == 95 and buyer.side == "unsworn", "striking a soldier of your own side costs 5 reputation (and makes a renegade)")
	buyer.side = "host"
	Events.change_reputation(q, buyer, 5000)
	check(int(buyer.reputation["host"]) == 195, "an event gives at most 100 at once")
	# Adventurers answer the call.
	var a_w = marches_world()
	a_w.tick = a_w.next_event if a_w.next_event > 0 else 0
	Events.start(a_w, "border")
	clear_squad(a_w)
	r = Events.rect_of(a_w)
	var loyal = adventurer_at(a_w, a_w._free_near(r.position + Vector2i(-8, 0)), "warrior", 30, "concord", {"loyal": 1.0})
	for t in range(1200):
		a_w.step()
		if r.has_point(loyal.pos):
			break
	check(loyal.activity == "event" and r.has_point(loyal.pos), "a loyal adventurer in the Marches walks into the crossing")
	# The event is saved with the world.
	var data: Dictionary = JSON.parse_string(JSON.stringify(a_w.save_state()))
	var b_w = marches_world()
	b_w.load_state(data)
	check(str(b_w.event.get("kind", "")) == "border" and Events.rect_of(b_w) == r and int(b_w.event["ends"]) == int(a_w.event["ends"]), "an event under way is saved and loaded")


## Phase H2 (docs/FACTIONS.md 7): the Relic and the Caravan.
func test_events_h2() -> void:
	# The Relic: dug up, carried, hunted, dropped, delivered.
	var w = bare_world(["the_marches", "thornhold_moor", "thornhold", "cinderfall"])
	check(Events.start(w, "relic") and str(w.event["zone"]) == "the_marches", "the Relic is buried in open country")
	var at := Vector2i(int(w.event["at"][0]), int(w.event["at"][1]))
	var p = w.player
	place(w, p, w._free_near(at + Vector2i(-1, 0)))
	p.heading = at - p.pos
	var digs := 0
	while p.carrying == "" and digs < 20:
		p.attack_at = 0
		p.sta = p.max_sta
		w.try_gather(p)
		digs += 1
	check(p.carrying == "relic" and digs == Events.RELIC_DIG_HITS, "it takes eight digs to bring it up (%d)" % digs)
	var hunters := 0
	for id in w.event["squad"]:
		var s = w.entities.get(int(id))
		if s != null and s.faction == "host" and int(s.threat.get(p.id, 0)) > 0:
			hunters += 1
	check(hunters == Events.RELIC_SQUAD, "a Host squad comes after the carrier")
	check(not w.sail("saltmere"), "no ship takes the Relic aboard")
	# Onto Thornhold's moor (the city is walled, docs/MAPS.md 8): the squad
	# follows; the city gate stays shut to it.
	var drop: Dictionary = Events.relic_drop(w, "concord")
	check(str(drop.get("zone", "")) == "thornhold_moor", "Thornhold's Relic is brought to the moor outside its gate (%s)" % str(drop))
	var moor: String = str(drop["zone"])
	w.travel(moor, drop["at"] + Vector2i(0, 12))
	Events.tick(w)
	check(str(w.event["squad_zone"]) == moor and w.zones[moor]["entities"].has(int(w.event["squad"][0])), "the squad follows the carrier into the next area")
	var city_gate := Vector2i(-1, -1)
	for g in w.map.exits:
		if str(w.map.exits[g]["kind"]) == "city" and str(w.map.exits[g]["to"]) == "thornhold":
			city_gate = g
	var into: Vector2i = city_gate - drop["at"]
	place(w, p, drop["at"])
	p.move_at = 0
	check(w.distance(city_gate, drop["at"]) == 1 and not w.try_move(p, Vector2i(signi(into.x), signi(into.y))) and p.zone == moor, "a carrier cannot walk into a town")
	# Falling drops it where it fell; one dig picks it up again.
	var fell: Vector2i = p.pos
	w._kill(p, w.zones[moor]["entities"][int(w.event["squad"][0])])
	check(p.carrying == "" and int(w.event["carrier"]) == -1 and str(w.event["zone"]) == moor and Vector2i(int(w.event["at"][0]), int(w.event["at"][1])) == fell and int(w.event["hits"]) == 1,
		"its carrier falls and the Relic lies there, one dig from being taken")
	var b = adventurer_at(w, w._free_near(fell + Vector2i(1, 0)), "warrior", 30, "concord")
	b.heading = fell - b.pos
	w.try_gather(b)
	check(b.carrying == "relic", "and someone else picks it up")
	place(w, b, drop["at"])
	Events.tick(w)
	check(w.event.is_empty() and b.carrying == "" and int(b.reputation.get("concord", 0)) == Events.RELIC_REPUTATION,
		"brought just outside Thornhold: 200 points and 60 reputation")
	# The Caravan: rolls from Saltmere onto Thornhold's moor and to the city
	# gate into the High Square (docs/MAPS.md 8).
	var c = bare_world(["saltmere", "thornhold_moor", "thornhold"])
	check(Events.start(c, "caravan"), "the Caravan sets out from Saltmere")
	var cv = Events.caravan(c)
	check(cv != null and cv.faction == "concord" and c.event["escort"].size() == Events.ESCORT and c.event["ambush"].size() >= 3,
		"with an escort of three, and ambushers waiting on the road")
	for id in c.event["ambush"]:
		var a = c.zones["saltmere"]["entities"].get(int(id))
		if a != null:
			c.zones["saltmere"]["occupancy"].erase(a.pos)
			c.zones["saltmere"]["entities"].erase(a.id)
	var crossed := false
	var arrived := false
	for t in range(900):
		Events.tick(c)
		if not c.event.is_empty() and str(c.event["zone"]) == "thornhold_moor":
			crossed = true
		if c.event.is_empty():
			arrived = true
			break
	check(crossed and arrived, "it crosses into Thornhold's area and reaches the town (%s, %s)" % [crossed, arrived])
	# The Host's road: Cinderfall to its fort, Ashgate, on the Cinder Coast.
	var hc = bare_world(["cinderfall", "cinder_coast"])
	hc.player.side = "host"
	check(Events.start_caravan(hc, "host") and Events.caravan(hc).faction == "host", "the Host has a caravan of its own")
	for id in hc.event["ambush"]:
		var a2 = hc.zones["cinderfall"]["entities"].get(int(id))
		check(a2 == null or a2.faction == "concord", "waylaid by Concord soldiers")
		if a2 != null:
			hc.zones["cinderfall"]["occupancy"].erase(a2.pos)
			hc.zones["cinderfall"]["entities"].erase(a2.id)
	var reached := false
	for t in range(1200):
		hc.tick += 1
		Events.tick(hc)
		if hc.event.is_empty():
			reached = true
			break
	check(reached and hc.zones["cinder_coast"]["map"].town == "Ashgate" and hc.zones["cinder_coast"]["map"].side == "host", "and it reaches the fort of Ashgate")
	# Ambushed: whoever of the Host side was there shares the spoils.
	var d = bare_world(["saltmere", "thornhold_moor", "thornhold"])
	d.player.side = "host"
	Events.start(d, "caravan")
	var wagon = Events.caravan(d)
	d._use_zone("saltmere")
	var raider = adventurer_at(d, d._free_near(wagon.pos + Vector2i(0, -3)), "warrior", 30, "host")
	Events.tick(d)
	d._kill(wagon, raider)
	Events.tick(d)
	check(d.event.is_empty() and int(raider.reputation.get("host", 0)) == Events.CARAVAN_REPUTATION,
		"plundered: the Host side who were there get 150 points and 40 reputation")
	check(not d.zones["saltmere"]["entities"].has(wagon.id), "and the wreck is cleared away")
