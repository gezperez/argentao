extends SceneTree
## Plays a new character of each class through the Isle's kill quests, in
## order, keeping it between fights, and prints how each quest went
## (docs/BALANCE.md step B0).
##
##   godot --headless --path . --script res://tools/journey.gd
##   JOURNEY_CLASSES=warrior,mage JOURNEY_RUNS=20 godot --headless --path . --script res://tools/journey.gd
##   JOURNEY_SET=wolf.max_hit=90 godot --headless --path . --script res://tools/journey.gd
##   JOURNEY_UNTIL=pack godot --headless --path . --script res://tools/journey.gd
##   JOURNEY_HUNT_GAP=0 JOURNEY_POTIONS=5 godot --headless --path . --script res://tools/journey.gd
##
## JOURNEY_HUNT_GAP replaces HUNT_GAP (0: hunt to the quest creature's own
## level); JOURNEY_POTIONS replaces the number of red potions bought up to
## (by default POTIONS_WANTED).
## JOURNEY_UNTIL stops each run after that quest (quick when tuning an
## early quest).
## JOURNEY_SET changes a creature's number for this run only, on each body
## the tool spawns (creature.field=value, comma-separated), so a number can
## be tried, or the tool proven able to fail, without touching sim/data.gd
## (broodmother.abilities=venom_2 sets her ability list).
## A quest abandoned after MAX_TRIES deaths shows "gave up": its deaths are
## then a floor, not a measure, and the next quests start without its reward.
##
## One world per run, on an empty floor, as tools/balance.gd builds it at its
## first tier: level 1, every skill 0, the class's own gear and potions. The
## fights use balance.gd's duel() bot, copied. Experience, levels, practice,
## skills, gold, loot and potions carry over; between two fights the
## character rests to full. A death costs nothing (the Isle): the character
## is put back on its feet and meets a fresh creature of the same kind. When
## a quest's count is reached its experience, gold and item are granted.
## Within a kill quest it does not rest between kills (only WALK_TICKS of
## regeneration), and a creature of CROWDS comes as Greywood's map gathers it. Before
## each quest and each hunting fight, and after each death (it wakes in
## town), it sells its loot and buys red potions up to POTIONS_WANTED (20),
## as far as its gold goes.
##
## Hunting (owner, 2026-12-01): before a quest whose creature is more than
## HUNT_GAP levels above the character, it hunts Isle creatures of its own
## level (the highest level not above its own, from WorldSpec's Isle areas
## and their dungeons, no bosses, no creatures that shoot) one at a time
## until it is HUNT_GAP below. The "hunted" and "h.deaths" columns are the
## kills and deaths of that hunt, before the quest's own row.
##
## What it cannot see: packs, walking, bad luck beyond the seeds. The robot
## is the last word.

const World = preload("res://sim/world.gd")
const GameMap = preload("res://sim/game_map.gd")
const Data = preload("res://sim/data.gd")
const Combat = preload("res://sim/combat.gd")
const WorldSpec = preload("res://sim/world_spec.gd")
## Shares balance.gd's scroll buying and spell choice (static functions).
const Balance = preload("res://tools/balance.gd")

## The Isle's kill quests in the order they are given (docs/BALANCE.md 1).
const QUEST_LINE := ["shore", "wolves", "pack", "bandits", "brood"]
## A fight that has not ended after this many ticks counts as a death.
const FIGHT_TICKS := 6000
## Never more attempts than this at one quest (a wall, not a loop).
const MAX_TRIES := 10
const NEVER := 1 << 60
## Red potions it buys up to, gold allowing (a player's sensible stock;
## the game has no limit on one stack).
const POTIONS_WANTED := 20
## Within a kill quest there is no rest between kills (BALANCE B3, agreed
## 2026-12-02): only the regeneration of the walk to the next creature.
const WALK_TICKS := 200
## Where a quest's creature lives in a crowd (BALANCE B3, as the robot meets
## Greywood). Each fight starts at one of its spawn points on `map`, drawn
## at random; the others of its kind within its aggro range of that point
## join, each when the last is at half health, and an `archer` within that
## range shoots from 5 tiles. Lowering the creature's aggro (the owner's
## choice, 2026-12-02) brings fewer. Each time the character sets out (first,
## and after waking from a death) it meets one `on_the_way` creature first.
const CROWDS := {"bandit": {"map": "greywood", "archer": "bandit_archer", "on_the_way": "spider"}}
## Spawn points read from maps/<map>.json, by template (filled on first use).
var _spawns := {}
## Hunt before a quest whose creature is more than this many levels up.
const HUNT_GAP := 2
## Never more hunting fights than this before one quest.
const MAX_HUNT := 600


func _init() -> void:
	var runs: int = int(OS.get_environment("JOURNEY_RUNS")) if OS.get_environment("JOURNEY_RUNS") != "" else 40
	var only: PackedStringArray = OS.get_environment("JOURNEY_CLASSES").split(",", false)
	var started: int = Time.get_ticks_msec()
	var until: String = OS.get_environment("JOURNEY_UNTIL")
	var line: Array = QUEST_LINE.duplicate()
	if line.has(until):
		line = line.slice(0, line.find(until) + 1)
	var pool: Array = hunt_pool()
	print("journey: %d runs per class, quests %s%s" % [runs, ", ".join(line),
		"  JOURNEY_SET " + OS.get_environment("JOURNEY_SET") if OS.get_environment("JOURNEY_SET") != "" else ""])
	print("hunting from: %s" % ", ".join(pool.map(func(t): return "%s %d" % [t, int(Data.NPCS[t]["level"])])))
	print("%-9s %-8s %6s %8s %5s %-7s %5s %7s %6s %6s %7s %6s %5s" % ["class", "quest", "hunted", "h.deaths", "lvl", "skill", "hit%", "hit by%", "swings", "taken", "potions", "deaths", "worst"])
	var summary: Array[String] = []
	for class_id in Data.CLASSES:
		if not only.is_empty() and not only.has(class_id):
			continue
		var rows: Array = []
		for q in line:
			rows.append({"hunted": 0.0, "hunt_deaths": 0.0, "level": 0.0, "skill": 0.0, "cap": 0.0, "hit": 0.0, "hit_by": 0.0, "swings": 0.0,
				"kills": 0, "taken": 0.0, "potions": 0.0, "deaths": 0.0, "worst": 0, "skill_key": "", "gave_up": 0})
		var total_deaths := 0.0
		var end_level := 0.0
		for r in range(runs):
			var out: Dictionary = journey(class_id, 7000 + r, rows, line, pool)
			total_deaths += float(out["deaths"])
			end_level += float(out["level"])
		for i in range(line.size()):
			var row: Dictionary = rows[i]
			var kills: int = maxi(1, int(row["kills"]))
			print("%-9s %-8s %6.1f %8.2f %5.1f %-7s %5d %7d %6.1f %5d%% %7.1f %6.2f %5d%s" % [
				class_id, line[i], row["hunted"] / runs, row["hunt_deaths"] / runs, row["level"] / runs,
				"%d/%d" % [int(round(row["skill"] / runs)), int(round(row["cap"] / runs))],
				int(round(row["hit"] / runs * 100.0)), int(round(row["hit_by"] / runs * 100.0)),
				row["swings"] / kills, int(round(row["taken"] / kills * 100.0)),
				row["potions"] / runs, row["deaths"] / runs, int(row["worst"]),
				"  (gave up %d)" % int(row["gave_up"]) if int(row["gave_up"]) > 0 else ""])
		summary.append("%-9s deaths %.2f a run, ends at level %.1f (skill: %s)" % [class_id, total_deaths / runs, end_level / runs, rows[0]["skill_key"]])
	print("")
	for s in summary:
		print(s)
	print("(%d ms)" % (Time.get_ticks_msec() - started))
	quit()


## One run: a new character through the whole quest line. Adds into `rows`
## and returns {"deaths", "level"} (deaths of the hunts too).
func journey(class_id: String, seed_value: int, rows: Array, line: Array, pool: Array) -> Dictionary:
	var w = World.new(seed_value, GameMap.new(18, 16))
	# The quests are the Isle's: a death there costs nothing.
	w.map.landmass = "isle"
	var p = build(w, class_id)
	# Anyone may buy as many potions as they want (owner, 2026-12-02): it
	# stocks up to POTIONS_WANTED, as far as its gold goes.
	var start_potions: int = POTIONS_WANTED
	if OS.get_environment("JOURNEY_POTIONS") != "":
		start_potions = int(OS.get_environment("JOURNEY_POTIONS"))
	var gap: int = int(OS.get_environment("JOURNEY_HUNT_GAP")) if OS.get_environment("JOURNEY_HUNT_GAP") != "" else HUNT_GAP
	var deaths := 0
	for i in range(line.size()):
		var qid: String = line[i]
		var q: Dictionary = Data.QUESTS[qid]
		var row: Dictionary = rows[i]
		var h: Vector2i = hunt(w, p, int(Data.NPCS[q["target"]]["level"]) - gap, pool, start_potions)
		row["hunted"] += h.x
		row["hunt_deaths"] += h.y
		deaths += h.y
		buy_potions(w, p, start_potions)
		var key: String = main_skill(p)
		row["skill_key"] = key
		row["level"] += p.level
		row["skill"] += int(p.skills.get(key, 0))
		row["cap"] += Combat.skill_cap(p, key)
		var kills := 0
		var died := 0
		var tries := 0
		var first := true
		# Full only for the quest's first fight and after a death (it wakes
		# in town); between kills, the walk's regeneration and no more.
		var fresh := true
		while kills < int(q["count"]):
			if tries >= MAX_TRIES:
				row["gave_up"] += 1
				break
			tries += 1
			var crowd: Dictionary = CROWDS.get(q["target"], {})
			if fresh:
				rest(p)
				# The walk out meets a creature of the way first.
				if crowd.has("on_the_way"):
					var way = spawn_near(w, p, crowd["on_the_way"])
					if way != null:
						var fw: Dictionary = fight(w, p, way)
						row["potions"] += int(fw["potions"])
						for foe in fw["foes"]:
							if foe.alive:
								retire(w, foe)
							else:
								pick_up(w, p, foe.pos)
								foe.respawn_at = NEVER
						if not fw["won"]:
							died += 1
							revive(w, p)
							buy_potions(w, p, start_potions)
							continue
					walk(w, p)
			else:
				walk(w, p)
			fresh = false
			var npc = spawn_near(w, p, q["target"])
			if npc == null:
				push_error("journey: no room to spawn %s" % q["target"])
				break
			if first:
				row["hit"] += Combat.shot_chance(p, npc) if Combat.is_ranged(p) else Combat.hit_chance(p, npc)
				row["hit_by"] += Combat.hit_chance(npc, p)
				first = false
			var extra := 0
			var archer: String = ""
			if crowd.has("map"):
				var near: Vector2i = crowd_at(w, crowd, q["target"], int(npc.aggro_range))
				extra = mini(near.x, int(q["count"]) - kills - 1)
				if near.y > 0:
					archer = crowd["archer"]
			var f: Dictionary = fight(w, p, npc, q["target"] if extra > 0 else "", extra, archer)
			row["potions"] += int(f["potions"])
			var fell := 0
			for foe in f["foes"]:
				if foe.alive:
					retire(w, foe)
					continue
				fell += 1
				pick_up(w, p, foe.pos)
				# Dead creatures stay dead: the next one is spawned fresh.
				foe.respawn_at = NEVER
			kills += fell
			if f["won"]:
				row["kills"] += fell
				row["swings"] += int(f["swings"])
				row["taken"] += float(f["taken"]) / float(f["full"])
			else:
				died += 1
				fresh = true
				revive(w, p)
				# It wakes in town, by the merchant: it restocks with the
				# gold it has before trying again.
				buy_potions(w, p, start_potions)
		row["deaths"] += died
		row["worst"] = maxi(int(row["worst"]), died)
		deaths += died
		if kills >= int(q["count"]):
			hand_in(w, p, qid)
	return {"deaths": deaths, "level": p.level}


## Who stands near a spawn point of `template` on the crowd's map, drawn at
## random: (others of its kind, archers) within `aggro` tiles of it.
func crowd_at(w, crowd: Dictionary, template: String, aggro: int) -> Vector2i:
	var map_id: String = crowd["map"]
	if not _spawns.has(map_id):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://maps/%s.json" % map_id))
		var by := {}
		for sp in parsed.get("spawns", []):
			var t: String = str(sp.get("template", ""))
			if not by.has(t):
				by[t] = []
			by[t].append(Vector2i(int(sp["pos"][0]), int(sp["pos"][1])))
		_spawns[map_id] = by
	var own: Array = _spawns[map_id].get(template, [])
	if own.is_empty():
		return Vector2i.ZERO
	var at: Vector2i = own[w.rng.randi_range(0, own.size() - 1)]
	var near := Vector2i.ZERO
	for q in own:
		if q != at and maxi(absi(q.x - at.x), absi(q.y - at.y)) <= aggro:
			near.x += 1
	for q in _spawns[map_id].get(crowd.get("archer", ""), []):
		if maxi(absi(q.x - at.x), absi(q.y - at.y)) <= aggro:
			near.y += 1
	return near


## The creatures a character can hunt on the Isle: those of its areas and
## their dungeons' floors, without bosses or creatures that shoot, by level.
func hunt_pool() -> Array:
	var found := {}
	for area_id in WorldSpec.AREAS:
		var a: Dictionary = WorldSpec.AREAS[area_id]
		if a.get("landmass", "") != "isle":
			continue
		for c in a.get("creatures", []):
			found[c[0]] = true
		if WorldSpec.DUNGEONS.has(a.get("dungeon", "")):
			for f in WorldSpec.DUNGEONS[a["dungeon"]]["floors"]:
				for t in f.get("creatures", []):
					found[t] = true
	var pool: Array = []
	for t in found:
		var n: Dictionary = Data.NPCS.get(t, {})
		if n.is_empty() or not n.get("hostile", false) or n.get("boss", false) or n.has("casts"):
			continue
		pool.append(t)
	pool.sort_custom(func(a, b): return int(Data.NPCS[a]["level"]) < int(Data.NPCS[b]["level"]) or (int(Data.NPCS[a]["level"]) == int(Data.NPCS[b]["level"]) and a < b))
	return pool


## Hunts until the character's level reaches `target`: each fight is against
## the highest-level creature of the pool not above the character's level
## (the first such in name order). Returns (kills, deaths).
func hunt(w, p, target: int, pool: Array, potions: int) -> Vector2i:
	var kills := 0
	var died := 0
	var fights := 0
	while p.level < target and fights < MAX_HUNT:
		fights += 1
		var prey: String = pool[0]
		for t in pool:
			if int(Data.NPCS[t]["level"]) <= p.level and int(Data.NPCS[t]["level"]) > int(Data.NPCS[prey]["level"]):
				prey = t
		buy_potions(w, p, potions)
		rest(p)
		var npc = spawn_near(w, p, prey)
		if npc == null:
			break
		var f: Dictionary = fight(w, p, npc)
		if f["won"]:
			kills += 1
			pick_up(w, p, npc.pos)
			npc.respawn_at = NEVER
		else:
			died += 1
			revive(w, p)
			retire(w, npc)
	return Vector2i(kills, died)


## As balance.gd's build() at its first tier, but with the class's own
## starting bag (it keeps its potions; arrows are topped up, never bought).
func build(w, class_id: String):
	var p = w.spawn_player(Vector2i(4, 8), class_id)
	Combat.grant_xp(p, 0)
	p.inventory["arrow"] = 400
	p.hp = p.max_hp
	p.mana = p.max_mana
	return p


## The skill the character fights with: its bow, its fists, a caster's
## spells, otherwise its blade.
func main_skill(p) -> String:
	if Combat.is_ranged(p):
		return "archery"
	if Combat.is_unarmed(p):
		return "brawling"
	if Data.CLASSES[p.class_id]["role"] == "back":
		for id in Data.CLASSES[p.class_id]["spells"]:
			if Data.SPELLS[id].has("range") and Data.SPELLS[id].has("mana"):
				return "magic"
	return "melee"


## The walk to the next creature of a quest: WALK_TICKS of the world's own
## regeneration, poison and all, and no more.
func walk(w, p) -> void:
	for i in range(WALK_TICKS):
		w.step()
	p.inventory["arrow"] = maxi(int(p.inventory.get("arrow", 0)), 400)


## A rest between two fights: full health, mana and stamina, nothing lingering.
func rest(p) -> void:
	p.hp = p.max_hp
	p.mana = p.max_mana
	p.sta = p.max_sta
	p.effects.clear()
	p.effect_power.clear()
	p.effect_source.clear()
	p.inventory["arrow"] = maxi(int(p.inventory.get("arrow", 0)), 400)


## At the merchant: sells all the bag holds but potions and arrows (hides,
## meat, spare gear, as the robot does), then buys red potions with the gold
## in hand, up to `upto` in the bag.
func buy_potions(w, p, upto: int) -> void:
	for item_id in p.inventory.keys():
		if item_id in ["red_potion", "blue_potion", "arrow"] or not Data.ITEMS[item_id].has("price"):
			continue
		p.gold += Combat.sell_price(p, item_id) * int(p.inventory[item_id])
		p.inventory.erase(item_id)
	var price: int = int(Data.ITEMS["red_potion"]["price"])
	while int(p.inventory.get("red_potion", 0)) < upto and p.gold >= price:
		p.gold -= price
		p.inventory["red_potion"] = int(p.inventory.get("red_potion", 0)) + 1
	# What is left buys the scrolls of fighting spells it may learn
	# (BALANCE, after SPELLS S1-S3), cheapest first. JOURNEY_SCROLLS=0: none.
	if OS.get_environment("JOURNEY_SCROLLS") != "0":
		p.gold -= Balance.learn_scrolls(w, p, p.gold)


## A creature three steps from the character, on a free tile of the floor;
## if none is free (a bow backed into a corner), the first free tile 3 to 6
## steps away.
func spawn_near(w, p, template: String, from_r: int = 3):
	var offsets: Array = [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3), Vector2i(2, 2), Vector2i(-2, -2)] if from_r == 3 else []
	for r in range(from_r, from_r + 4):
		for x in range(-r, r + 1):
			for y in [r - absi(x), absi(x) - r]:
				offsets.append(Vector2i(x, y))
	for d in offsets:
		var at: Vector2i = p.pos + d
		if at.x < 1 or at.y < 1 or at.x >= w.map.width - 1 or at.y >= w.map.height - 1:
			continue
		if not w.is_walkable(at) or w.occupancy.has(at):
			continue
		var npc = w.spawn_npc(template, at)
		for pair in OS.get_environment("JOURNEY_SET").split(",", false):
			var kv: PackedStringArray = pair.split("=")
			var who: PackedStringArray = kv[0].split(".")
			if who[0] != template:
				continue
			# Attack and Evasion live in the creature's skills; abilities
			# are a list joined by "+" (abilities=venom_2, or empty).
			if who[1] == "abilities":
				npc.abilities = Array(kv[1].split("+", false))
			elif npc.skills.has(who[1]):
				npc.skills[who[1]] = int(kv[1])
			elif who[1] in npc:
				npc.set(who[1], int(kv[1]))
				if who[1] == "max_hp":
					npc.hp = int(kv[1])
			else:
				push_error("journey: a creature has no %s" % who[1])
		return npc
	return null


## The fight, with balance.gd's duel() bot, copied; its one change (owner,
## 2026-12-01) is that a bow keeps its distance. Returns
## {"won", "swings", "taken", "full", "potions"}.
func fight(w, p, npc, join: String = "", extra: int = 1, archer: String = "") -> Dictionary:
	# A creature of a crowd brings up to `extra` more, each when the last is at
	# half health, and maybe an archer from range; the bot fights the quest's
	# creatures first, then the archer.
	var foes: Array = [npc]
	var kind: String = npc.template
	if archer != "":
		var a = spawn_near(w, p, archer, 5)
		if a != null:
			foes.append(a)
	var joined := 0
	var last = npc
	var spells: Array = w.spells_of(p)
	var was: int = w.distance(p.pos, npc.pos)
	var full: float = float(p.max_hp)
	var taken := 0.0
	var last_hp: int = p.hp
	var swings := 0
	var potions := 0
	for t in range(FIGHT_TICKS):
		if p.hp < last_hp:
			taken += last_hp - p.hp
		last_hp = p.hp
		if not p.alive:
			return {"won": false, "swings": swings, "taken": taken, "full": full, "potions": potions, "foes": foes}
		if join != "" and joined < extra and last.hp * 2 <= last.max_hp:
			var more = spawn_near(w, p, join)
			if more != null:
				foes.append(more)
				last = more
				joined += 1
		npc = null
		for foe in foes:
			if foe.alive and foe.template == kind:
				npc = foe
				break
		if npc == null:
			for foe in foes:
				if foe.alive:
					npc = foe
					break
		if npc == null:
			return {"won": true, "swings": swings, "taken": taken, "full": full, "potions": potions, "foes": foes}
		var d: Vector2i = npc.pos - p.pos
		var adjacent: bool = absi(d.x) + absi(d.y) == 1
		if p.hp * 100 < p.max_hp * 40:
			if w.use_item(p, "red_potion"):
				potions += 1
			else:
				var heal: String = Balance.heal_to_cast(w, p)
				if heal != "":
					w.try_cast(p, heal, p.pos)
		# Warrior techniques by the adventurers' rule (docs/AI.md H3).
		if spells.has("break_free") and (p.effects.has("paralysed") or p.effects.has("rooted")):
			w.try_cast(p, "break_free", p.pos)
		var fighting: bool = adjacent or npc.target_id == p.id
		if spells.has("frenzy") and fighting and not p.effects.has("frenzy") and p.hp * 10 > p.max_hp * 7 \
				and p.sta * 10 > p.max_sta * 6 and npc.hp * 2 > npc.max_hp:
			w.try_cast(p, "frenzy", p.pos)
		# A creature far below the character does not start the fight
		# (docs/AI.md G1): walk up and strike first.
		# (BALANCE B3) and a creature that shoots from range is walked up to.
		var shoots: bool = Data.NPCS[npc.template].has("casts")
		if not adjacent and ((npc.target_id != p.id and w.ignores(npc, p)) or shoots) and not Combat.is_ranged(p) and w.tick >= p.move_at:
			var step := Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
			if not w.try_move(p, step):
				w.try_move(p, Vector2i(0, signi(d.y)) if step.x != 0 else Vector2i(signi(d.x), 0))
		var best: String = Balance.spell_to_cast(w, p, npc, was)
		if best != "":
			var self_cast: bool = ["ward", "aura", "blow"].has(str(Data.SPELLS[best].get("kind", "")))
			if w.try_cast(p, best, p.pos if self_cast else npc.pos) and not self_cast:
				swings += 1
		if Combat.is_ranged(p):
			# With a bow it keeps its distance (owner, 2026-12-01: the one
			# change to the copied bot): next to the creature, it steps away,
			# or aside if the way back is shut, before it shoots again.
			var stepped := false
			if adjacent and w.tick >= p.move_at:
				for step in [-d, Vector2i(d.y, d.x), Vector2i(-d.y, -d.x)]:
					if w.try_move(p, step):
						stepped = true
						break
			if not stepped and w.try_shoot(p, npc.pos):
				swings += 1
		else:
			if adjacent:
				p.heading = d
				if w.try_attack(p):
					swings += 1
		was = w.distance(p.pos, npc.pos)
		w.step()
	return {"won": false, "swings": swings, "taken": taken, "full": full, "potions": potions, "foes": foes}


## Takes the gold and items the creature left on its tile.
func pick_up(w, p, at: Vector2i) -> void:
	if not w.ground.has(at):
		return
	var pile: Dictionary = w.ground[at]
	p.gold += int(pile.get("gold", 0))
	for item_id in pile["items"].keys():
		w.add_item(p, item_id, int(pile["items"][item_id]))
	w.ground.erase(at)


## On the Isle a death costs nothing: back on its feet where it fell (or as
## near as there is room), before the world's own respawn would move it.
func revive(w, p) -> void:
	if p.alive:
		return
	var at: Vector2i = p.pos
	if w.occupancy.has(at):
		at = w._free_near(at)
	p.pos = at
	p.prev_pos = at
	p.alive = true
	p.ghost = false
	p.respawn_at = 0
	w.occupancy[at] = p.id


## The creature that won (or outlasted) the fight leaves: it never comes back.
func retire(w, npc) -> void:
	if not npc.alive:
		npc.respawn_at = NEVER
		return
	npc.alive = false
	npc.hp = 0
	npc.target_id = -1
	npc.threat.clear()
	w.occupancy.erase(npc.pos)
	npc.respawn_at = NEVER
	w._rest_dead(npc)


## Hands the quest in as World._finish_quest does: experience, gold, item.
func hand_in(w, p, qid: String) -> void:
	var q: Dictionary = Data.QUESTS[qid]
	p.gold += int(q.get("gold", 0))
	if q.has("item"):
		w.add_item(p, q["item"])
	Combat.grant_xp(p, int(q.get("xp", 0)))
