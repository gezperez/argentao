extends SceneTree
## The zone shadow (docs/ENGINE.md E7a): a small creature-only scene runs in GDScript; the save at tick WARM goes to the C++ zone
## step (engine/build/zone_shadow), which runs the same ticks over its own rows; the two dumps of the creature zone are compared.
## The proof of E7 from here on: dump equality, not recorded answers.
##   SCENE   creatures (default): wolves, rats and deer wandering in a zone nobody is near; tier 0.
##           watched: a player stands still in a far corner of the zone (watchers 1: the senses grid answers; nobody is within reach).
##           adventurers: the watched zone with ADV (3) adventurers of levels 1 to LEVEL (5) standing at PX,PY among the creatures; they reflex, decide and act.
##           hunted: the watched zone with the player standing among the creatures at PX,PY (PLAYER_HP hit points): they target, chase and strike it.
##           soldiers: the watched zone with two camps of soldiers (Concord and Host guards) GAP (14) tiles apart, SOLDIERS (4) of each side, SOLDIER_HP (0: full) hit points to start with, CAMP_A and CAMP_B the templates (concord_guard, host_guard): they choose targets and walk at each other.
##           far: the same zone two exits from the player (tier 1: its step comes every FAR_EVERY ticks).
##   SLEEP   0: creatures never fall asleep, so they all wander (default 1).
##   RANDOM  0: creatures come back near their homes, not at random spots (default 1, the game's).
##   KILLS   every Nth tick a creature is struck dead by nothing (killer = itself) and comes back after its respawn time; 0: none (default 0).
##   WARM    ticks run before the save (default 60). TICKS ticks compared (default 400). SEED (default 5).
##   OUT     the folder for the files (default /tmp/zone_shadow). Prints "zone shadow: same" or the first lines that differ.
##   godot --headless --path . --script res://tools/zone_shadow.gd

const World = preload("res://sim/world.gd")
const GameMap = preload("res://sim/game_map.gd")
const Dump = preload("res://sim/dump.gd")
const Tiles = preload("res://sim/tiles.gd")
const Adventurers = preload("res://sim/adventurers.gd")
const Armies = preload("res://sim/armies.gd")


func _env(name: String, fallback: String) -> String:
	return OS.get_environment(name) if OS.get_environment(name) != "" else fallback


func _init() -> void:
	var scene: String = _env("SCENE", "creatures")
	var warm: int = int(_env("WARM", "3"))
	var ticks: int = int(_env("TICKS", "400"))
	var out: String = _env("OUT", "/tmp/zone_shadow")
	DirAccess.make_dir_recursive_absolute(out)
	var home = GameMap.new(12, 12)
	home.name = "z0"
	home.spawn = Vector2i(2, 2)
	var w = World.new(int(_env("SEED", "5")), home)
	w.spawn_player(Vector2i(2, 2), "warrior")
	var wide: bool = scene == "watched" or scene == "soldiers" or scene == "hunted" or scene == "adventurers"
	var field = GameMap.new(64 if wide else 36, 40 if wide else 28)
	field.name = "z1"
	field.spawn = Vector2i(2, 2)
	# Some trees and a pond, so bodies meet walls.
	for i in range(40):
		field.set_tile(Vector2i(6 + (i * 7) % 24, 4 + (i * 11) % 20), Tiles.TREE)
	for y in range(10, 14):
		for x in range(14, 20):
			field.set_tile(Vector2i(x, y), Tiles.WATER)
	if scene == "far":
		var hop = GameMap.new(8, 8)
		hop.name = "hop"
		hop.spawn = Vector2i(2, 2)
		home.exits[Vector2i(10, 10)] = {"to": "hop", "at": hop.spawn, "kind": "gate"}
		hop.exits[Vector2i(1, 1)] = {"to": "z0", "at": home.spawn, "kind": "gate"}
		hop.exits[Vector2i(6, 6)] = {"to": "z1", "at": field.spawn, "kind": "gate"}
		field.exits[Vector2i(1, 1)] = {"to": "hop", "at": hop.spawn, "kind": "gate"}
		w.add_zone(hop)
	else:
		home.exits[Vector2i(10, 10)] = {"to": "z1", "at": field.spawn, "kind": "gate"}
		field.exits[Vector2i(1, 1)] = {"to": "z0", "at": home.spawn, "kind": "gate"}
	w.add_zone(field)
	w._use_zone("z1")
	var kinds: Array = ["wolf", "rat", "boar", "skeleton", "spider", "bandit", "beetle"]
	if scene == "hunted":
		kinds = ["wolf", "rat", "skeleton", "beetle"]  # no abilities: a creature's own abilities and effects on a character are not built
	elif scene == "adventurers":
		kinds = ["wolf", "rat", "skeleton", "beetle", "spider", "bandit"]  # venom and a rending blow (bleeding) are built
	if _env("KINDS", "") != "":
		kinds = Array(_env("KINDS", "").split(","))  # kinds named by the run (the ones with effects on a body)
	for i in range(int(_env("CREATURES", "30"))):
		var at: Vector2i = w._free_near(Vector2i(8 + (i * 5) % 22, 6 + (i * 3) % 16))
		if at.x >= 0:
			var e = w.spawn_npc(kinds[i % kinds.size()], at)
			# Hurt ones stay awake (a creature rests only at full health) and mend as the zone steps.
			if e != null and i % 5 == 0:
				e.hp = maxi(1, e.max_hp / 3)
	if scene == "soldiers":
		var gap: int = int(_env("GAP", "14"))
		for k in range(int(_env("SOLDIERS", "4"))):
			var left: Vector2i = w._free_near(Vector2i(20, 12 + k * 3))
			var right: Vector2i = w._free_near(Vector2i(20 + gap, 12 + k * 3))
			var frail: int = int(_env("SOLDIER_HP", "0"))
			for pair in [[_env("CAMP_A", "concord_guard"), left], [_env("CAMP_B", "host_guard"), right]]:
				if pair[1].x >= 0:
					var sol = w.spawn_npc(pair[0], pair[1])
					if frail > 0 and sol != null:
						sol.hp = frail  # hurt, not weaker: the save keeps hp, not max_hp
	if scene == "adventurers":
		# ADV adventurers (level band 1 to LEVEL) among the creatures, standing about the middle of the field.
		var arng := RandomNumberGenerator.new()
		arng.seed = int(_env("SEED", "5"))
		for k in range(int(_env("ADV", "3"))):
			var spot: Vector2i = w._free_near(Vector2i(int(_env("PX", "20")) + k * 2, int(_env("PY", "14")) + (k % 2) * 3))
			if spot.x >= 0:
				var desc: Dictionary = Adventurers.describe(arng, Vector2i(1, int(_env("LEVEL", "5"))), "mainland")
				# CLASSES=warrior,hunter keeps to those classes (the casters' fights are not built yet): draw again until one fits.
				var allowed: PackedStringArray = _env("CLASSES", "").split(",", false)
				var tries := 0
				while not allowed.is_empty() and not (str(desc.get("class_id", desc.get("class", ""))) in allowed) and tries < 200:
					desc = Adventurers.describe(arng, Vector2i(1, int(_env("LEVEL", "5"))), "mainland")
					tries += 1
				var adv = w.spawn_adventurer(desc, spot)
				# ADV_SIDES=concord,host gives the adventurers those sides in turn (a Host adventurer strikes a Concord one).
				var sides: PackedStringArray = _env("ADV_SIDES", "").split(",", false)
				if adv != null and not sides.is_empty():
					adv.side = sides[k % sides.size()]
				if adv != null and _env("SOCIABLE", "") != "":
					adv.sociable = float(_env("SOCIABLE", "0.5"))  # SOCIABLE=0.9: it asks anyone to team up
				if adv != null and _env("ARMY", "") != "":
					adv.army = _env("ARMY", "")  # ARMY=dawn_guard ARMY_KILLS=295: a member of an army close to its next rank
					adv.army_kills = int(_env("ARMY_KILLS", "0"))
					adv.ember_kills = int(_env("ARMY_KILLS", "0"))
					adv.rank = Armies.rank_for_kills(adv, adv.army)
				if adv != null and _env("MAGIC", "") != "":
					adv.skills["magic"] = int(_env("MAGIC", "0"))  # MAGIC=100: the gates of the high spells (an aura, a ward) are open
				if adv != null and _env("LEARN", "") != "":
					for sp_id in _env("LEARN", "").split(",", false):
						if not adv.learned.has(sp_id):
							adv.learned.append(sp_id)  # LEARN=hallowed_ground,second_skin: spells a scroll teaches
				if adv != null and _env("ADV_HP", "0") != "0":
					adv.max_hp = int(_env("ADV_HP", "0"))
					adv.hp = adv.max_hp
		# ADV_SOLDIERS=n ADV_CAMP=host_guard: n soldiers of that camp a few tiles from the adventurers (they strike each other).
		for k in range(int(_env("ADV_SOLDIERS", "0"))):
			var sol_at: Vector2i = w._free_near(Vector2i(int(_env("PX", "20")) + 6 + k * 2, int(_env("PY", "14")) + (k % 3) * 2))
			if sol_at.x >= 0:
				w.spawn_npc(_env("ADV_CAMP", "host_guard"), sol_at)
	w._use_zone("z0")
	if (scene == "watched" or scene == "soldiers" or scene == "adventurers") and _env("AWAY", "0") != "1":  # AWAY=1: the player stays at home, the zone has nobody to watch it
		w.travel("z1", Vector2i(61, 37))
	if scene == "hunted":
		# The player stands among the creatures (PX, PY), tough enough to live through the run (hit points are saved, with max_hp).
		w.travel("z1", Vector2i(int(_env("PX", "20")), int(_env("PY", "14"))))
		var pl = w.player
		pl.max_hp = int(_env("PLAYER_HP", "3000"))
		pl.hp = pl.max_hp
	w.sleeping = _env("SLEEP", "1") == "1"
	w.random_spawns = _env("RANDOM", "1") == "1"
	for i in range(warm):
		w.events.clear()
		w.step()
	var decided: Dictionary = {}  # decisions made before the save (the save does not keep the count: both engines count from the save)
	for id in w.zones["z1"]["entities"]:
		decided[id] = w.zones["z1"]["entities"][id].decisions
	var save: Dictionary = w.save_state()
	var s := FileAccess.open(out + "/save.json", FileAccess.WRITE)
	s.store_string(JSON.stringify(save, "", false))
	s.close()
	var z: Dictionary = w.zones["z1"]
	var spec := FileAccess.open(out + "/spec.txt", FileAccess.WRITE)
	spec.store_line("zone z1")
	spec.store_line("size %d %d" % [field.width, field.height])
	spec.store_line("flags %s" % field.native_flags().hex_encode())
	spec.store_line("side %s" % (field.side if field.side != "" else "-"))
	spec.store_line("tier %d" % int(z.get("tier", 0)))
	spec.store_line("levels %d %d" % [field.levels.x, field.levels.y])
	spec.store_line("quiet %d" % (1 if int(z.get("watchers", 0)) == 0 else 0))
	spec.store_line("player %d" % (1 if w._zone_has_player("z1") else 0))
	w.set_ladder(int(_env("LADDER", "0")))  # LADDER=1..3: the overload ladder A (docs/SCALE.md 18.12) for the whole run: a zone with no player decides, searches and sweeps less
	spec.store_line("sleeping %d" % (1 if w.sleeping else 0))
	spec.store_line("ladder %d" % w.ladder_level)
	spec.store_line("random %d" % (1 if w.random_spawns else 0))
	var ran := PackedStringArray()
	var kill_every: int = int(_env("KILLS", "0"))
	var ids: Array = w.zones["z1"]["entities"].keys().filter(func(id): return w.zones["z1"]["entities"][id].kind == "npc")
	var n_kills := 0
	for i in range(ticks):
		w.events.clear()
		var before: int = int(z.get("steps", -1))
		w.step()
		if int(w.zones["z1"].get("steps", -1)) != before:
			ran.append(str(w.tick))
		if kill_every > 0 and i % kill_every == kill_every - 1:
			var victim = w.zones["z1"]["entities"].get(ids[(n_kills * 7) % ids.size()])
			n_kills += 1
			if victim != null and victim.alive:
				w._use_zone("z1")
				w._kill(victim, victim)
				w._use_zone("z0")
				spec.store_line("kill %d %d" % [w.tick, victim.id])
	spec.store_line("run %s" % " ".join(ran))
	spec.close()
	var lines := PackedStringArray()
	for line in Dump.tick_lines(w):
		if line.begins_with("zone z1 ") or line.contains(" z1 ") and line.begins_with("body "):
			lines.append(line)
	# The piles the kills left on the ground, in the form of the load dump's extra lines.
	var zg: Dictionary = w.zones["z1"]
	for at in zg["ground"]:
		var pile: Dictionary = zg["ground"][at]
		var line := "pile z1 %d,%d gold %d expires %d bag %d owner %d until %d items" % [at.x, at.y, int(pile["gold"]),
			int(pile["expires"]), 1 if pile.get("bag", false) else 0, int(pile.get("owner", -1)), int(pile.get("owned_until", 0))]
		for item in pile["items"]:
			line += " %s:%d" % [item, int(pile["items"][item])]
		lines.append(line)
	# What the dump does not hold (docs/ENGINE.md E7a): per body its heading, home, respawn tick (the dead's: a living body's is not kept), claim, whether it rests, and (when it
	# moved during the run, since neither engine keeps them across a save) where it came from and when; then the dead list in order.
	var saved_tick: int = w.tick - ticks
	var rested: Dictionary = zg.get("asleep", {})
	var ids2: Array = zg["entities"].keys()
	ids2.sort()
	for id in ids2:
		var e = zg["entities"][id]
		var moved: bool = e.moved_tick > saved_tick
		var threat := PackedStringArray()
		for t in e.threat:
			threat.append("%d:%d" % [t, int(e.threat[t])])
		var path := PackedStringArray()
		for p in e.path:
			path.append("%d,%d" % [p.x, p.y])
		var who := ""
		if e.kind == "npc":
			who = " hurt %d" % (1 if e.hurt_player else 0)
		else:
			var pairs := func(d: Dictionary) -> String:
				var keys: Array = d.keys()
				keys.sort()
				var items := PackedStringArray()
				for k in keys:
					items.append("%s:%d" % [str(k), int(d[k])])
				return ",".join(items) if not items.is_empty() else "-"
			var _people := func(ent) -> String:
				var pp: Dictionary = ent.mind.get("people", {})
				var ks: Array = []
				for k in pp.keys():
					ks.append(int(k))
				ks.sort()
				var parts := PackedStringArray()
				for k in ks:
					parts.append("%d:%d" % [k, int(pp[str(k)])])
				return ",".join(parts) if not parts.is_empty() else "-"
			var tk := PackedStringArray()
			var tkeys: Array = e.tokens.keys()
			tkeys.sort()
			for k in tkeys:
				tk.append("%d:%s:%d" % [k, e.tokens[k]["kind"], int(e.tokens[k]["until"])])
			who = " skills %s practice %s last_fight %d%s tokens %s" % [pairs.call(e.skills), pairs.call(e.practice), e.last_fight, (" speak %d xp %d gold %d hit %d@%d people %s died %s" % [e.speak_ready, e.xp, e.gold, e.last_hit, e.last_hit_tick, _people.call(e), ("%s/%d/%d" % [e.mind["died_at"]["zone"], int(e.mind["died_at"]["level"]), int(e.mind["died_at"]["tick"])]) if e.mind.has("died_at") else "-"]) if e.kind == "adventurer" else "", ",".join(tk) if not tk.is_empty() else "-"]
		var fx := PackedStringArray()
		for name in e.effects:
			fx.append("%s:%d:%d:%d" % [name, int(e.effects[name]), int(e.effect_power.get(name, 0)), int(e.effect_source.get(name, -1))])
		if e.kind == "adventurer":  # the team it is in and the notes of its mind that the team rules keep
			var asked := PackedStringArray()
			for k in e.mind.get("asked", {}):
				asked.append("%s:%d" % [str(k), int(e.mind["asked"][k])])
			who += " group %d tm %s/%s/%s/%s/%s asked %s asked_at %s" % [e.group, str(e.mind.get("gone_since", "-")), str(e.mind.get("band_since", "-")), "1" if e.mind.get("team_resting", false) else "0",
				str(e.mind.get("short_since", "-")), str(e.mind.get("potions_said", "-")), ",".join(asked) if not asked.is_empty() else "-", str(e.mind.get("asked_at", "-"))]
			var wk := PackedStringArray()
			var wkeys: Array = e.war_kills.keys()
			wkeys.sort()
			for k in wkeys:
				wk.append("%d:%d" % [int(k), int(e.war_kills[k])])
			who += " carry %d side %s army %s former %s pardon %d safe %d rank %d war %d/%d/%d/%s" % [e.sta_carry, e.side if e.side != "" else "-", e.army if e.army != "" else "-", e.former_side if e.former_side != "" else "-", e.pardon_left, 1 if e.safe_mode else 0, e.rank, e.army_kills, e.ember_kills, e.concord_kills, ",".join(wk) if not wk.is_empty() else "-"]
			var sr := PackedStringArray()
			var srk: Array = e.spell_ready.keys()
			srk.sort()
			for k in srk:
				sr.append("%s:%d" % [str(k), int(e.spell_ready[k])])
			who += " sr %s nb %s" % [",".join(sr) if not sr.is_empty() else "-", ("%s/%d/%d/%d" % [str(e.next_blow["what"]), int(e.next_blow["left"]), int(e.next_blow["until"]), int(e.next_blow.get("ticks", 0))]) if not e.next_blow.is_empty() else "-"]
		lines.append("row %d heading %d,%d home %s respawn %s claim %d rest %d moved %s faction %s decisions %d flank %d blocked %d threat %s steer %d/%d/%d,%d/%s" % [e.id, e.heading.x, e.heading.y, "%d,%d" % [e.home.x, e.home.y] if e.kind == "npc" else "-",
			(str(e.respawn_at) if not e.alive else "-"), e.claimed_by, 1 if rested.has(id) else 0, "%d,%d@%d" % [e.prev_pos.x, e.prev_pos.y, e.moved_tick] if moved else "-",
			e.faction if e.faction != "" else "-", e.decisions - int(decided.get(id, 0)), e.flank_until, e.blocked_ticks, ",".join(threat) if not threat.is_empty() else "-",
			e.path_wait, e.path_fails, e.path_goal.x, e.path_goal.y, ";".join(path) if not path.is_empty() else "-"]
			+ " fx " + (",".join(fx) if not fx.is_empty() else "-") + who)
	var gids: Array = w.groups.keys()
	gids.sort()
	for gid in gids:
		var g: Dictionary = w.groups[gid]
		var gd = g.get("guard")
		lines.append("team %d leader %d members %s intent %s focus %d anchor %d,%d zone %s hold %d formed %d guard %s" % [int(g["id"]), int(g["leader"]),
			",".join(PackedStringArray(g["members"].map(func(m): return str(m)))), str(g["intent"]), int(g["focus"]), int(g["anchor"][0]), int(g["anchor"][1]), str(g["anchor_zone"]),
			1 if g["hold"] else 0, int(g["formed"]), "-" if gd == null else "%d,%d,%d,%d,%d,%s" % [int(gd["at"][0]), int(gd["at"][1]), int(gd["safe"][0]), int(gd["safe"][1]), int(gd["until"]), str(gd["zone"])]])
	lines.append("dead %s" % ",".join(PackedStringArray(zg.get("dead", {}).keys().map(func(i): return str(i)))))
	var d := FileAccess.open(out + "/gd_dump.txt", FileAccess.WRITE)
	d.store_string("\n".join(lines) + "\n")
	d.close()
	print("zone shadow: scene %s, saved at tick %d, %d ticks (the zone ran %d times, tier %d), %d kills, %d lines" % [scene, w.tick - ticks, ticks, ran.size(), int(z.get("tier", 0)), n_kills, lines.size()])
	quit()
