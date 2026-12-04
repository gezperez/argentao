extends RefCounted
## The whole game simulation. No nodes, no rendering: it advances in fixed
## ticks and reports what happened through `events`, so it runs headless.

const Entity = preload("res://sim/entity.gd")
const WorldSpec = preload("res://sim/world_spec.gd")
const Outline = preload("res://sim/outline.gd")
const Tiles = preload("res://sim/tiles.gd")
const Recorder = preload("res://sim/recorder.gd")
const Data = preload("res://sim/data.gd")
const Combat = preload("res://sim/combat.gd")
const Adventurers = preload("res://sim/adventurers.gd")
const Sessions = preload("res://sim/sessions.gd")
const Events = preload("res://sim/events.gd")
const Bank = preload("res://sim/bank.gd")
const Armies = preload("res://sim/armies.gd")
const Quests = preload("res://sim/quests.gd")
const Travel = preload("res://sim/travel.gd")
const Crafts = preload("res://sim/crafts.gd")
const Towns = preload("res://sim/towns.gd")
const Senses = preload("res://sim/ai/senses.gd")
const Steer = preload("res://sim/ai/steer.gd")
const Memory = preload("res://sim/ai/memory.gd")
const Group = preload("res://sim/ai/group.gd")
const Reasoner = preload("res://sim/ai/reasoner.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const Dice = preload("res://sim/dice.gd")
const Rules = preload("res://sim/link/rules.gd")

const TICKS_PER_SECOND := Rules.TICKS_PER_SECOND
const ATTACK_DELAY := 16
const REGEN_INTERVAL := 40
const NPC_RESPAWN_TICKS := 20 * TICKS_PER_SECOND
const PLAYER_RESPAWN_TICKS := 3 * TICKS_PER_SECOND
const ADVENTURER_RESPAWN_TICKS := 30 * TICKS_PER_SECOND
## How long a teammate who could be raised stays a ghost (SPELLS S3).
const GHOST_WAIT_TICKS := 60 * TICKS_PER_SECOND
## How near a teammate who knows Revive must be for one to wait as a ghost.
const RAISER_REACH := 12
## A gate opens only this long after the last blow given or taken.
const GATE_CALM_TICKS := 10 * TICKS_PER_SECOND
const WANDER_RADIUS := 6
## Loot left on the ground disappears after five minutes.
const LOOT_TICKS := 300 * TICKS_PER_SECOND
## A kill's drop belongs to the killer this long; nobody else picks it up
## before then (so nobody steals your loot either).
const LOOT_OWNED_TICKS := 30 * TICKS_PER_SECOND
## The same victim pays points again only after this long.
const WAR_REPEAT_TICKS := 10 * 60 * TICKS_PER_SECOND
const GATHER_DELAY := 30
## Ticks between two consumables, so potions cannot be drunk all at once.
const ITEM_DELAY := 12
const ATTACK_STAMINA := 5
## IAO-style dungeon level requirement (WORLD.md 4.5): a dungeon floor can
## be entered from this many levels below its lowest creature level. Below
## that, the way down refuses with a message. Open edges never refuse.
const ENTRY_GAP := Rules.ENTRY_GAP
## Ticks between two "you need level N" messages while pushing at a door.
const REFUSE_MESSAGE_TICKS := TICKS_PER_SECOND * 2
## Creatures walk at least this slowly (ticks per tile). Characters take 3
## or 4, so a creature is always a little slower than you, as in IAO.
const CREATURE_MIN_MOVE_DELAY := 6
const GATHER_STAMINA := 3
## What can be worked on, by the tile the entity faces.
const GATHER := {
	Tiles.TREE: {"skill": "woodcutting", "tool": "hatchet", "item": "wood"},
	Tiles.PINE: {"skill": "woodcutting", "tool": "hatchet", "item": "wood"},
	Tiles.ORE: {"skill": "mining", "tool": "pickaxe", "item": "iron_ore"},
	# The mines below (PLAN 7.3b): a skill to start, a poorer chance per
	# swing, more stamina, and a rest before the face gives again (ticks).
	Tiles.BRONZE_ORE: {"skill": "mining", "tool": "pickaxe", "item": "bronze_ore", "min": 0, "chance": 0.30, "stamina": 4, "rest": 20 * 20},
	Tiles.SILVER_ORE: {"skill": "mining", "tool": "pickaxe", "item": "silver_ore", "min": 30, "chance": 0.15, "stamina": 6, "rest": 60 * 20},
	Tiles.GOLD_ORE: {"skill": "mining", "tool": "pickaxe", "item": "gold_ore", "min": 60, "chance": 0.07, "stamina": 8, "rest": 180 * 20},
	# Herbalism (PLAN 7.3): a patch gives a herb (Data.HERBS), then rests.
	Tiles.HERB: {"skill": "herbalism", "tool": "sickle", "item": "herb", "chance": 0.45, "stamina": 2, "rest": 45 * 20},
	Tiles.WATER: {"skill": "fishing", "tool": "fishing_rod", "item": "raw_fish"},
}
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]

var map
## Every map in the game, by name. Only the zone the player is in is simulated;
## `map`, `entities`, `occupancy` and `ground` always point at that zone.
var zones := {}
var start_zone := ""
## The first player's records, kept as world fields for the offline game and
## the tests; each player holds their own on their body (Entity.visited,
## explored, ask, harbour_ask, invite: SERVER SV2).
var visited: Dictionary:
	get: return player.visited if player != null else _no_record
	set(v):
		if player != null:
			player.visited = v
var _no_record := {}
var _refused_tick := -1000
## The Isle harbour master's open question: {"step": "side"} or
## {"step": "town", "side": ...}, or empty.
var harbour_ask: Dictionary:
	get: return player.harbour_ask if player != null else _no_record
	set(v):
		if player != null:
			player.harbour_ask = v
## Another open question from a townsperson: {"kind": "renounce" | "pardon"}.
var ask: Dictionary:
	get: return player.ask if player != null else _no_record
	set(v):
		if player != null:
			player.ask = v
## Teams (docs/AI.md T1): records by id (sim/ai/group.gd), the next id, and
## which zone each entity is in (entity id -> zone name), to find a member
## anywhere: w.entities only holds the zone in use.
var groups := {}
var _next_group := 1
var where := {}
## An adventurer's invitation to the player (docs/AI.md T3): {"from": id,
## "until": tick}, or empty. Y accepts (accept_invite); it lapses by itself.
var invite: Dictionary:
	get: return player.invite if player != null else _no_record
	set(v):
		if player != null:
			player.invite = v
## Ids a load renumbered (saved id -> new id), for the teams' records.
var _renamed := {}
## The dice in use: the zone in use's own (SERVER SV3), the world's own for
## what is not in a zone (the finish phase: sessions, events). A zone's dice
## is made from the world's seed and the zone's name, kept on its record and
## saved with it, so what happens in a zone does not depend on the order the
## zones ran in.
var rng := RandomNumberGenerator.new()
var world_dice := RandomNumberGenerator.new()
## The C++ Space (docs/ENGINE.md E3): find_path, has_los and the towns' flow
## fields run there when the extension is built (tools/build_native.sh) and
## ARGENTAO_NATIVE is not "0"; otherwise null, and GDScript does them, to the
## same answers (tests, tools/native_test.sh).
static var native_on: bool = ClassDB.class_exists("ArgentaoSpace") and OS.get_environment("ARGENTAO_NATIVE") != "0"
## The senses grid in C++ too (docs/ENGINE.md E3), when ARGENTAO_NATIVE_GRID=1.
## Off by default: while bodies live in GDScript every move is mirrored across
## the boundary, and the bench shows no gain; it pays once bodies live in C++ (E2).
static var native_grid: bool = native_on and OS.get_environment("ARGENTAO_NATIVE_GRID") == "1"
var _space = ClassDB.instantiate("ArgentaoSpace") if native_on else null
var _grid_ids := 0
## Per map name: [the map, its rev, exits, safe_rect, native id] as last handed to _space.
var _space_maps := {}
var _space_last_map = null
var _space_last_rev := -1
var _space_last_exits := -1
var _space_last_id := 0
var tick := 0
var entities := {}
var occupancy := {}
## Loot piles: Vector2i -> {"items": {id: count}, "gold": int, "expires": tick}.
var ground := {}
## Which tiles of each map the character has seen: map name -> PackedByteArray
## of width * height flags. Drives the minimap and the map screen.
var explored: Dictionary:
	get: return player.explored if player != null else _no_record
	set(v):
		if player != null:
			player.explored = v
## The first player (the offline game's one), and every player by id.
var player = null
var players := {}
## Drained by the view each frame. Each event is a Dictionary with a "type".
var events: Array = []
## Whether events of zones other than the player's are built at all
## (docs/SPEED.md S1). The game sets it false: the view shows only the
## player's zone. Tests and tools keep it true.
var far_events := true
## The server's interest box for positioned events (docs/SCALE.md 13): half
## sizes in tiles beyond which a player does not hear a `REACH_EVENTS` event.
## (0, 0) delivers them to every player of the zone, as the offline game does.
var event_reach := Vector2i.ZERO
const REACH_EVENTS := ["hit", "miss", "block", "stab", "shot", "spell", "heal", "cure", "effect_end", "ability", "hide", "meditate", "mount", "boat", "gather", "technique"]
var _next_id := 1
var seed_value := 0
## Sessions (docs/PEOPLE.md 7.6): off in most tests, on in the game. The
## hour (0-24) and weekend come from your computer's clock (the view sets
## them); the roster holds every character, online or not.
var sessions := false
## Faction events (FACTIONS 7): on in the game, off in most tests.
var events_on := false
## No adventurers at all (the play-test robot's checks of your own mechanics).
var no_adventurers := false
var hour := 20.0
var weekend := false
var online_peak: int = Sessions.PEAK
var roster := {}
## The faction event under way ({} when none) and when the next starts.
var event := {}
var next_event := -1
## Lookups built from the roster (not saved).
var roster_index := {}
## Time spent per kind of mind, in microseconds, when profiling.
var profile := false
## Counts kept for tests and the debug overlay ("pvp_kills").
var stats := {}
var prof := {}


func _init(seed_in: int, game_map) -> void:
	seed_value = seed_in
	world_dice.seed = hash("world|%d" % seed_in)
	map = game_map
	start_zone = game_map.name
	zones[game_map.name] = {"map": map, "entities": entities, "occupancy": occupancy, "ground": ground, "events": [], "outbox": []}
	# The first zone keeps the plain seed: a world of one zone rolls as it
	# always did (tests seed `rng` after construction).
	var first := RandomNumberGenerator.new()
	first.seed = seed_in
	zones[game_map.name]["rng"] = first
	rng = first


# --- zones -----------------------------------------------------------------

## Registers another map and fills it with its creatures.
func add_zone(game_map) -> void:
	var current: String = map.name
	zones[game_map.name] = {"map": game_map, "entities": {}, "occupancy": {}, "ground": {}, "events": [], "outbox": []}
	_use_zone(game_map.name)
	populate()
	_use_zone(current)


func _use_zone(zone_name: String) -> void:
	var z: Dictionary = zones[zone_name]
	map = z["map"]
	entities = z["entities"]
	occupancy = z["occupancy"]
	ground = z["ground"]
	rng = Outline.zone_rng(self, z)
	if not z.has("outbox"):
		z["events"] = []
		z["outbox"] = []
	# The zone's own clock and step (docs/SPEED.md S5): "whose turn is it"
	# goes by ztick; durations stay on tick.
	ztick = int(z.get("steps", tick))
	_zone_step = Data.FAR_EVERY if int(z.get("tier", 0)) == 1 else 1
	# A sleeping far zone wakes when anything needs it (S7c).
	z["used_at"] = tick
	if z.has("dormant"):
		_wake_zone(zone_name)
		ztick = int(z.get("steps", tick))


## Moves a player's registration (the first by default) to another zone
## without placing them. Leaves that zone in use.
func _switch_zone(zone_name: String, who = null) -> void:
	var p = who if who != null else player
	# The zone the player is in is the one in use when they move.
	if p.zone != map.name and zones.has(p.zone):
		_use_zone(p.zone)
	if occupancy.get(p.pos, -1) == p.id:
		occupancy.erase(p.pos)
	if entities.get(p.id) == p:
		_watch(zones[map.name], p, -1)
	entities.erase(p.id)
	_use_zone(zone_name)
	if entities.get(p.id) != p:
		_watch(zones[map.name], p, 1)
	entities[p.id] = p
	p.zone = zone_name
	_pz_dirty = true
	where[p.id] = zone_name


## Sends a player (the first by default) to a tile on another map (or the
## nearest free one). Leaves the zone they arrive in in use.
func travel(zone_name: String, at: Vector2i, who = null) -> bool:
	var p = who if who != null else player
	if p == null or not zones.has(zone_name):
		return false
	# In the middle of a tick the body stays where it is until every zone has
	# run, then it arrives (in the zone order): it never acts twice in a tick
	# (ENGINE 7.4 T2), and no zone changes another's bodies.
	if _ticking:
		zones[p.zone]["outbox"].append({"k": "travel", "body": p, "zone": zone_name, "at": at})
		return true
	return _travel_now(zone_name, at, p)


func _travel_now(zone_name: String, at: Vector2i, p) -> bool:
	if p.mounted != "" and zones[zone_name]["map"].kind == "floor":
		dismount(p, "You leave your horse at the entrance.")
	_switch_zone(zone_name, p)
	var dest: Vector2i = at
	# Arriving on water (out to sea, or along the sea): aboard your ship.
	var afloat: bool = map.get_tile(at) == Tiles.WATER and not occupancy.has(at) and _boat_of(p, map.biome == "sea") != ""
	p.sailing = afloat
	if not is_walkable(dest) and not afloat:
		dest = _free_near(at)
		if dest.x < 0:
			dest = at
	p.pos = dest
	p.prev_pos = dest
	if not p.ghost:
		occupancy[dest] = p.id
	Senses.touch(self, p, true)
	reveal(p)
	var first: bool = not p.visited.has(map.name)
	p.visited[map.name] = true
	_emit("travel", {"text": "You enter %s." % place_name(map), "zone": map.name, "first": first})
	return true


## The level a dungeon floor asks for: its lowest creature level less
## ENTRY_GAP, never below 1.
static func entry_level(m) -> int:
	return Rules.entry_level(m)


## Refuses a way down into a dungeon floor the character is too low for,
## with a message (not every tick). Returns true when it refused.
func _refuse_entry(exit: Dictionary) -> bool:
	if not exit.get("kind", "gate") in ["entrance", "down"] or not zones.has(exit["to"]):
		return false
	var there = zones[exit["to"]]["map"]
	var need: int = entry_level(there)
	if player.level >= need:
		return false
	if tick - _refused_tick >= REFUSE_MESSAGE_TICKS:
		_refused_tick = tick
		_emit("refused", {"to_zone": exit["to"], "text": "You must be level %d to enter %s." % [need, place_name(there)]})
	return true


## How a map is named to the player: "Valemoor", "the Old Cellars, floor 2".
static func place_name(m) -> String:
	if m.kind == "floor":
		return "%s, floor %d" % [m.title, m.floor]
	return m.title


# --- setup -----------------------------------------------------------------

## A character as the rules make one at level 1: the class and race give
## health, mana, stamina, hits, starting gear; every skill starts at 0.
## Shared by the player and adventurers (docs/PEOPLE.md 3.1).
func _new_character(kind: String, class_id: String, race_id: String, char_name: String):
	var c: Dictionary = Data.CLASSES[class_id]
	var e = Entity.new()
	e.kind = kind
	e.class_id = class_id
	e.race_id = race_id
	e.zone = map.name
	e.display_name = char_name.strip_edges() if char_name.strip_edges() != "" else c["name"]
	e.color = c["color"]
	for key in Data.ATTRIBUTES:
		e.attrs[key] = Data.BASE_ATTRIBUTE + int(Data.RACES[race_id]["mods"].get(key, 0))
	var con: int = e.attrs["constitution"] - Data.BASE_ATTRIBUTE
	var wit: int = e.attrs["intelligence"] - Data.BASE_ATTRIBUTE
	e.max_hp = maxi(20, int(c["hp"]) + con * 4)
	e.hp_gain = maxi(2, int(c["hp_gain"]) + con / 2)
	if int(c["mana"]) > 0:
		e.max_mana = maxi(10, int(c["mana"]) + wit * 5)
		e.mana_gain = maxi(1, int(c["mana_gain"]) + wit / 2)
	else:
		e.max_mana = 0
		e.mana_gain = 0
	e.max_sta = 60 + e.attrs["constitution"] * 2
	e.hp = e.max_hp
	e.mana = e.max_mana
	e.sta = e.max_sta
	e.min_hit = c["min_hit"]
	e.max_hit = c["max_hit"]
	e.armor = 0
	e.skills = {}
	for key in Data.SKILL_LABELS:
		e.skills[key] = 0
	e.skill_base = e.skills.duplicate()
	e.inventory = c["inventory"].duplicate()
	e.equipment = c["equipment"].duplicate()
	e.gold = 30
	e.move_delay = c["move_delay"]
	e.attack_delay = c.get("attack_delay", ATTACK_DELAY)
	for i in range(Data.HOTBAR_SLOTS):
		e.hotbar.append({})
	return e


## Creates the player. Every skill starts at 0 and is earned by use.
func spawn_player(at: Vector2i, class_id: String = "warrior", race_id: String = "human", char_name: String = "", faction: String = "concord"):
	var e = _new_character("player", class_id, race_id, char_name)
	# Concord or Host, chosen at creation (FACTIONS 11).
	e.side = faction if Data.SIDE_HOMES.has(faction) else "concord"
	# Every new character starts on the Isle of First Light (docs/WORLD.md 2.1).
	e.newcomer = true
	e.home = at
	# The first quick slots hold the potions the class starts with.
	var next_slot := 0
	for item_id in ["red_potion", "blue_potion"]:
		if e.inventory.has(item_id):
			e.hotbar[next_slot] = {"kind": "item", "id": item_id}
		next_slot += 1
	_place(e, at)
	player = e
	players[e.id] = e
	_pz_dirty = true
	e.visited[map.name] = true
	reveal(e)
	return e


## Adds another player on a tile of any zone: the same character the first
## one is (SERVER SV2). The zone in use is left as it was.
func add_player(zone_name: String, at: Vector2i, class_id: String = "warrior", race_id: String = "human", char_name: String = "", faction: String = "concord"):
	var home: String = map.name
	_use_zone(zone_name)
	var e = _new_character("player", class_id, race_id, char_name)
	e.side = faction if Data.SIDE_HOMES.has(faction) else "concord"
	e.newcomer = true
	e.home = at
	var next_slot := 0
	for item_id in ["red_potion", "blue_potion"]:
		if e.inventory.has(item_id):
			e.hotbar[next_slot] = {"kind": "item", "id": item_id}
		next_slot += 1
	_place(e, at)
	players[e.id] = e
	_pz_dirty = true
	if player == null:
		player = e
	e.visited[map.name] = true
	reveal(e)
	_use_zone(home)
	return e


## A player leaves (logs out): the body goes from its zone, the world carries
## on. Returns the character as saved data. `player` becomes the next one by
## id, or null when nobody is left.
func remove_player(id: int) -> Dictionary:
	var e = players.get(id)
	if e == null:
		return {}
	if e.group >= 0 and groups.has(e.group):
		Group.leave(self, e, "left")
	var saved: Dictionary = e.to_dict(tick)
	_use_zone(e.zone)
	if occupancy.get(e.pos, -1) == e.id:
		occupancy.erase(e.pos)
	if entities.get(e.id) == e:
		_watch(zones[map.name], e, -1)
	entities.erase(e.id)
	where.erase(e.id)
	players.erase(id)
	_pz_dirty = true
	if player == e:
		player = null
		var ids: Array = players.keys()
		ids.sort()
		if not ids.is_empty():
			player = players[ids[0]]
	_settle_zone()
	return saved


## The zone in use goes back to the first player's (or the start's): where a
## step leaves it.
func _settle_zone() -> void:
	_use_zone(player.zone if player != null and zones.has(player.zone) else map.name)


## Creates an adventurer from a description made by Adventurers.describe
## (docs/PEOPLE.md 3.1): a character of its class, race and level, with skills,
## gear, potions and gold to match, and a personality.
func spawn_adventurer(spec: Dictionary, at: Vector2i):
	var e = _new_character("adventurer", spec["class"], spec["race"], spec["name"])
	Adventurers.outfit(e, spec, rng)
	e.home = at
	_place(e, at)
	return e


func spawn_npc(template: String, at: Vector2i):
	var t: Dictionary = Data.NPCS[template]
	var e = Entity.new()
	e.kind = "npc"
	e.template = template
	e.display_name = t["name"]
	e.color = t["color"]
	var skin: Dictionary = Data.REGION_SKINS.get(map.landmass, {}).get(template, {})
	if not skin.is_empty():
		e.display_name = skin["name"]
		e.tint = skin["tint"]
	e.max_hp = t["hp"]
	e.hp = t["hp"]
	e.min_hit = t["min_hit"]
	e.max_hit = t["max_hit"]
	e.armor = t["armor"]
	e.skills = {"melee": t["melee"], "evasion": t["evasion"], "magic": 0}
	e.move_delay = maxi(int(t["move_delay"]), CREATURE_MIN_MOVE_DELAY) if int(t["move_delay"]) > 0 else 0
	e.aggro_range = t["aggro"]
	e.xp_reward = t["xp"]
	e.gold_min = t["gold"][0]
	e.gold_max = t["gold"][1]
	e.hostile = t["hostile"]
	e.vendor = t.get("vendor", false)
	e.banker = t.get("banker", false)
	e.crafter = t.get("crafter", false)
	e.level = t.get("level", 1)
	e.family = t.get("family", "")
	e.boss = t.get("boss", false)
	e.faction = t.get("side", "")
	e.abilities = t.get("abilities", []).duplicate()
	e.attack_delay = int(t.get("attack_delay", Data.CREATURE_ATTACK_NORMAL))
	e.control = float(t.get("control", Data.BOSS_EFFECT_SHARE if e.boss else 1.0))
	e.shrug = float(t.get("shrug", 0.0))
	e.ward = int(t.get("ward", 0))
	e.regen = int(t.get("regen", 0))
	e.home = at
	_place(e, at)
	return e


func populate() -> void:
	# What keeps its spot first (bosses, people, soldiers), then the creatures
	# that take random spots (TWEAKS R4), so none stands on a lair or a post.
	var random_ones: Array = []
	for s in map.spawns:
		if s["template"] != "adventurer" and random_spawns and spawns_anywhere(s["template"]):
			random_ones.append(s)
			continue
		if not is_walkable(s["pos"]):
			continue
		if s["template"] == "adventurer":
			# With sessions on, adventurers log in from the roster instead;
			# in a world without other people (the robot's), none at all.
			if sessions or no_adventurers:
				continue
			# Adventurers of the place's levels (docs/PEOPLE.md P2).
			spawn_adventurer(Adventurers.describe(rng, map.levels, map.landmass), s["pos"])
		else:
			spawn_npc(s["template"], s["pos"])
	# The same kinds in the same shares, creature_factor times as many, rounded
	# up per kind: a kind with n spots in the file is made ceil(n * f) times,
	# spread over its spots (the j-th is made (j+1)*total/n - j*total/n times).
	var spots_of := {}
	for s in random_ones:
		if not map.is_blocked(s["pos"]):
			spots_of[s["template"]] = int(spots_of.get(s["template"], 0)) + 1
	var seen_of := {}
	for s in random_ones:
		# The file's spot only has to be a real one; another creature may well
		# stand on it by now.
		if map.is_blocked(s["pos"]):
			continue
		var n: int = spots_of[s["template"]]
		var total: int = int(ceil(float(n) * creature_factor - 0.000001))
		var j: int = int(seen_of.get(s["template"], 0))
		seen_of[s["template"]] = j + 1
		for k in range(((j + 1) * total) / n - (j * total) / n):
			var drawn: Vector2i = _random_spot()
			if drawn.x < 0:
				drawn = _free_near(s["pos"])
			if drawn.x >= 0:
				spawn_npc(s["template"], drawn)


# --- random creature spots (docs/TWEAKS.md R4) -------------------------------

## Whether creatures appear at random spots (when a map is filled and when
## one comes back); off, they keep the spots of the map file.
var random_spawns := true
## How many creatures a map gets for each one its file lists (owner,
## 2026-12-03: spread over the whole map, so more of them, at most 1.5;
## TWEAKS R4), rounded up per kind. Bosses stay one, on their lair. Only
## with random_spawns.
var creature_factor := 1.5
## No random spot this close (Chebyshev) to a player or to a way out.
const RANDOM_SPAWN_CLEARANCE := 6
## Draws tried for a free spot before giving up (a respawn tries again in a second).
const RANDOM_SPAWN_TRIES := 12
## Per map name: [map, rev, exits, safe_rect, tiles] (see _spawn_tiles_of).
var _spawn_tiles := {}


## A creature that takes a random spot: a hostile one that is neither a
## boss (bosses keep their lair) nor a mini-boss ("lair"), nor a soldier.
## Townsfolk, vendors, guards and caravans are not hostile creatures.
static func spawns_anywhere(template: String) -> bool:
	var t: Dictionary = Data.NPCS.get(template, {})
	return bool(t.get("hostile", false)) and not bool(t.get("boss", false)) and not bool(t.get("lair", false)) \
		and str(t.get("side", "")) == "" and not bool(t.get("townsfolk", false))


## The tiles of a map where a creature may appear, in reading order: not
## blocked (water, trees, rock, props), not safe ground, not within
## RANDOM_SPAWN_CLEARANCE of an exit, and in the largest walkable area (4-way
## connected, safe ground closed to creatures), so nothing appears inside a
## closed pocket.
func _spawn_tiles_of(m) -> Array:
	var entry: Array = _spawn_tiles.get(m.name, [])
	if not entry.is_empty() and entry[0] == m and entry[1] == m.rev and entry[2] == m.exits.size() and entry[3] == m.safe_rect:
		return entry[4]
	var w: int = m.width
	var h: int = m.height
	var open := PackedByteArray()
	open.resize(w * h)
	for y in range(h):
		for x in range(w):
			var p := Vector2i(x, y)
			open[y * w + x] = 0 if m.is_blocked(p) or m.is_safe(p) else 1
	var label := PackedInt32Array()
	label.resize(w * h)
	var best := 0
	var best_size := 0
	var next_label := 0
	for start in range(w * h):
		if open[start] == 0 or label[start] != 0:
			continue
		next_label += 1
		var size := 0
		var stack: Array[int] = [start]
		label[start] = next_label
		while not stack.is_empty():
			var i: int = stack.pop_back()
			size += 1
			var x: int = i % w
			var y: int = i / w
			if x > 0 and open[i - 1] == 1 and label[i - 1] == 0:
				label[i - 1] = next_label
				stack.append(i - 1)
			if x < w - 1 and open[i + 1] == 1 and label[i + 1] == 0:
				label[i + 1] = next_label
				stack.append(i + 1)
			if y > 0 and open[i - w] == 1 and label[i - w] == 0:
				label[i - w] = next_label
				stack.append(i - w)
			if y < h - 1 and open[i + w] == 1 and label[i + w] == 0:
				label[i + w] = next_label
				stack.append(i + w)
		if size > best_size:
			best_size = size
			best = next_label
	var tiles: Array = []
	if best > 0:
		var near_exit := PackedByteArray()
		near_exit.resize(w * h)
		for at in m.exits:
			for y in range(maxi(0, at.y - RANDOM_SPAWN_CLEARANCE), mini(h, at.y + RANDOM_SPAWN_CLEARANCE + 1)):
				for x in range(maxi(0, at.x - RANDOM_SPAWN_CLEARANCE), mini(w, at.x + RANDOM_SPAWN_CLEARANCE + 1)):
					near_exit[y * w + x] = 1
		for i in range(w * h):
			if label[i] == best and near_exit[i] == 0:
				tiles.append(Vector2i(i % w, i / w))
	_spawn_tiles[m.name] = [m, m.rev, m.exits.size(), m.safe_rect, tiles]
	return tiles


## A free random spot for a creature of the zone in use, or (-1, -1) when
## RANDOM_SPAWN_TRIES draws all land on someone or near a player. One draw
## of the world's dice (the zone's own, in outline) per try.
func _random_spot() -> Vector2i:
	var tiles: Array = _spawn_tiles_of(map)
	if tiles.is_empty():
		return Vector2i(-1, -1)
	if Recorder.respawning:
		Recorder.spot_tiles = tiles.size()
	for i in range(RANDOM_SPAWN_TRIES):
		var at: Vector2i = tiles[Dice.between(rng, 0, tiles.size() - 1)]
		if occupancy.has(at):
			if Recorder.respawning:
				Recorder.spots.append("%d,%d,1,0" % [at.x, at.y])
			continue
		var near := false
		for e in entities.values():
			if e.kind == "player" and distance(e.pos, at) <= RANDOM_SPAWN_CLEARANCE:
				near = true
				break
		if Recorder.respawning:
			Recorder.spots.append("%d,%d,0,%d" % [at.x, at.y, 1 if near else 0])
		if not near:
			return at
	return Vector2i(-1, -1)


func _place(e, at: Vector2i) -> void:
	e.id = _next_id
	_next_id += 1
	e.pos = at
	e.prev_pos = at
	entities[e.id] = e
	_watch(zones[map.name], e, 1)
	occupancy[at] = e.id
	where[e.id] = map.name
	Senses.touch(self, e, true)


## Watchers (FIXES P3): bodies that could see or be seen by another, the
## player, adventurers, soldiers and caravans (kind != "npc" or a faction;
## exactly Senses.anyone_near's test), dead ones too (they may come back).
## Each zone record keeps their number in "watchers"; a zone with none is
## quiet: no grid rebuild, its creatures idle at once. Every place a body
## enters or leaves a zone's entities calls this, with the zone's record.
static func is_watcher(e) -> bool:
	return e.kind != "npc" or e.faction != ""


static func _watch(z: Dictionary, e, delta: int) -> void:
	# A body came or went: the zone changed (S7c).
	z["dirty"] = true
	if is_watcher(e):
		z["watchers"] = int(z.get("watchers", 0)) + delta


## Counts a zone's watchers afresh (after a load).
func _count_watchers(z: Dictionary) -> void:
	var n := 0
	for id in z["entities"]:
		if is_watcher(z["entities"][id]):
			n += 1
	z["watchers"] = n


## The zone an entity is in, or "" (docs/AI.md T1).
func zone_of(id: int) -> String:
	if where.has(id):
		return str(where[id])
	return map.name if entities.has(id) else ""


## An entity in any zone, or null (docs/AI.md T1). Not body_of, which takes
## a roster index.
func body_by_id(id: int):
	if where.has(id) and zones.has(where[id]):
		var e = bodies_of(where[id]).get(id)
		if e != null:
			return e
	return entities.get(id)


# --- exploration -----------------------------------------------------------

func _seen(who = null) -> PackedByteArray:
	var p = who if who != null else player
	if not p.explored.has(map.name) or p.explored[map.name].size() != map.width * map.height:
		var blank := PackedByteArray()
		blank.resize(map.width * map.height)
		p.explored[map.name] = blank
	return p.explored[map.name]


## Marks everything within sight of a player (the first by default, in the
## zone in use) as seen. Returns how many tiles were new.
func reveal(who = null) -> int:
	var p = who if who != null else player
	if p == null:
		return 0
	var seen: PackedByteArray = _seen(p)
	var fresh := 0
	for y in range(maxi(0, p.pos.y - Data.SIGHT), mini(map.height, p.pos.y + Data.SIGHT + 1)):
		for x in range(maxi(0, p.pos.x - Data.SIGHT), mini(map.width, p.pos.x + Data.SIGHT + 1)):
			var i: int = y * map.width + x
			if seen[i] == 0:
				seen[i] = 1
				fresh += 1
	p.explored[map.name] = seen
	return fresh


func is_explored(p: Vector2i, who = null) -> bool:
	return map.in_bounds(p) and _seen(who)[p.y * map.width + p.x] == 1


## How much of the current map has been seen, from 0 to 1.
func explored_share(who = null) -> float:
	return float(_seen(who).count(1)) / float(maxi(1, map.width * map.height))


# --- quick slots -----------------------------------------------------------

## Puts an item or spell on a quick slot. An item or spell already on another
## slot moves; an unknown one is refused.
func set_hot(e, index: int, kind: String, id: String) -> bool:
	if index < 0 or index >= e.hotbar.size():
		return false
	if kind == "item" and not Data.ITEMS.has(id):
		return false
	if kind == "spell" and not (Data.SPELLS.has(id) and knows(e, id)):
		return false
	if kind != "item" and kind != "spell":
		return false
	for i in range(e.hotbar.size()):
		if e.hotbar[i].get("kind", "") == kind and e.hotbar[i].get("id", "") == id:
			e.hotbar[i] = {}
	e.hotbar[index] = {"kind": kind, "id": id}
	return true


func clear_hot(e, index: int) -> bool:
	if index < 0 or index >= e.hotbar.size() or e.hotbar[index].is_empty():
		return false
	e.hotbar[index] = {}
	return true


func first_free_hot(e) -> int:
	for i in range(e.hotbar.size()):
		if e.hotbar[i].is_empty():
			return i
	return -1


# --- queries ---------------------------------------------------------------

func entity_at(p: Vector2i):
	if occupancy.has(p):
		return entities[occupancy[p]]
	return null


func is_walkable(p: Vector2i) -> bool:
	return not map.is_blocked(p) and not occupancy.has(p)


static func distance(a: Vector2i, b: Vector2i) -> int:
	return Rules.distance(a, b)


## An adventurer says something fitting (docs/PEOPLE.md 4.3), at most once
## every Data.SPEAK_EVERY ticks.
func speak(e, situation: String) -> void:
	if (e.kind != "adventurer" and not Towns.is_townsfolk(self, e)) or tick < e.speak_ready or not Data.SPEECH.has(situation):
		return
	var lines: Array = Data.SPEECH[situation]
	var dice_before: int = rng.state
	var pick: int = Dice.between(rng, 0, lines.size() - 1)
	if Recorder.collecting:
		Recorder.react_full("speak", [e.id, 0 if situation == "level" else 1, pick], dice_before, rng.state)
	var line: String = str(lines[pick]).replace("{side}", str(Data.SIDE_WORDS.get(e.side, "Luck")))
	e.speak_ready = tick + Data.SPEAK_EVERY
	_emit("speech", {"pos": e.pos, "id": e.id, "name": e.display_name, "text": line})


## A message for the player only: adventurers following the same rules do
## not fill the console with "You..." lines.
func _tell(e, text: String) -> void:
	if e.kind == "player":
		_emit("info", {"text": text, "to_player": e.id})


## What an attacker strikes with, for the "weapon" field of hit, miss and
## block events (docs/SERVER.md 8.7): a character or adventurer by the family
## of the wielded weapon, "blade" (sword, dagger, knife, axe), "blunt" (mace),
## "bow", "staff", "fists" (knuckles or nothing in hand); a creature by its
## bestiary family ("beast", "undead", "serpent"...) or "creature" when it has
## none. Not part of any rule: only the events read it.
func weapon_kind(e) -> String:
	if e == null:
		return ""
	if not is_character(e):
		return e.family if e.family != "" else "creature"
	if not e.equipment.has("weapon"):
		return "fists"
	match str(Data.ITEMS[e.equipment["weapon"]].get("family", "")):
		"sword", "dagger", "knife", "axe":
			return "blade"
		"mace":
			return "blunt"
		"bow":
			return "bow"
		"staff":
			return "staff"
		"knuckles":
			return "fists"
	return "blade"


## Every event carries the zone it happened in; the view shows only those
## from the player's zone (the rest of the world runs on regardless).
## Events (SERVER SV2): an event goes to the players who can hear it, each
## into their own `inbox` (what a link hands to its screen): the players in
## the zone it happened in, everyone for a global one, or only the player
## named in "to_player". `events` keeps what the first player hears, as before.
func _emit(type: String, data: Dictionary = {}) -> void:
	var zone: String = str(data.get("zone", map.name))
	var global: bool = data.get("global", false)
	if not far_events and not players.is_empty() and not global and not _zone_has_player(zone):
		return
	data["type"] = type
	data["zone"] = zone
	# The tick it happened on: a 10 Hz send batches the events of two ticks
	# (docs/SCALE.md S3) and the client spaces them by this.
	if not data.has("tick"):
		data["tick"] = tick
	# During a tick the zone in use keeps its own list; the world's `events`
	# is made from them, in zone order, once every zone has run (SERVER SV3).
	if _ticking:
		zones[map.name]["events"].append(data)
	else:
		events.append(data)
	if data.has("to_player"):
		var target = players.get(int(data["to_player"]))
		if target != null:
			_hear_from(target, data)
		return
	var reach: bool = event_reach.x > 0 and not global and REACH_EVENTS.has(type)
	for id in players:
		var pl = players[id]
		if global or pl.zone == zone:
			if reach and not _event_reaches(pl, data):
				continue
			_hear_from(pl, data)


## Whether a positioned event happened inside `pl`'s box (`event_reach`).
func _event_reaches(pl, data: Dictionary) -> bool:
	var seen := false
	for key in ["pos", "from", "to"]:
		var at = data.get(key)
		if at is Vector2i:
			seen = true
			if absi(at.x - pl.pos.x) <= event_reach.x and absi(at.y - pl.pos.y) <= event_reach.y:
				return true
	return not seen


## Delivers an event to a player; during a tick, one for a player of another
## zone waits in the zone's outbox (a zone writes to its own things only).
func _hear_from(pl, data: Dictionary) -> void:
	if _ticking and pl.zone != map.name:
		zones[map.name]["outbox"].append({"k": "hear", "player": pl.id, "data": data})
	else:
		_hear(pl, data)


func _hear(pl, data: Dictionary) -> void:
	pl.inbox.append(data)
	if pl.inbox.size() > 400:
		pl.inbox.pop_front()


## Players per zone, worked out again when one moves (SERVER SV2).
var _pz := {}
var _pz_dirty := true


func _zone_has_player(zone_name: String) -> bool:
	if _pz_dirty:
		_pz = {}
		for id in players:
			_pz[players[id].zone] = true
		_pz_dirty = false
	return _pz.has(zone_name)


## Whether an event of the zone in use would be kept (docs/SPEED.md S1):
## lets the busiest emits (hits, misses, heals, shots, spells, effects)
## skip building their dictionary and text when nobody will read them.
func _heard() -> bool:
	return far_events or players.is_empty() or _zone_has_player(map.name)


# --- status effects --------------------------------------------------------

func has_effect(e, effect: String) -> bool:
	return e.effects.has(effect)


## True when one of the entity's effects stops it doing this action.
func _blocked(e, action: String) -> bool:
	for effect in e.effects:
		if Data.EFFECTS[effect]["blocks"].has(action):
			return true
	return false


## Puts an effect on an entity for a number of ticks. Harmful effects are
## shortened by the target's control share (bosses take half by default) and
## can be shrugged off; a steadied creature cannot be paralysed; a longer run
## of the same effect is not cut short. Damage-over-time effects carry a
## power (damage per second) that adds up to `stacks` times. Returns whether
## it took hold.
func apply_effect(e, effect: String, ticks: int, power: int = 0, source = null, stacks: int = 1) -> bool:
	if not Recorder.on:
		return _apply_effect(e, effect, ticks, power, source, stacks)
	var before: String = Recorder.effect_state(self, e)
	var dice: int = rng.state
	var ok: bool = _apply_effect(e, effect, ticks, power, source, stacks)
	Recorder.effect_line("effect", dice, self, e, before, "%s,%d,%d,%d,%d" % [effect, ticks, power, source.id if source != null else -1, stacks], "1" if ok else "0")
	return ok


func _apply_effect(e, effect: String, ticks: int, power: int, source, stacks: int) -> bool:
	if not e.alive or not Data.EFFECTS.has(effect):
		return false
	wake(e)
	if effect == "paralysed" and has_effect(e, "steadied"):
		return false
	var info: Dictionary = Data.EFFECTS[effect]
	var lasts: int = ticks
	if info.get("harmful", false):
		if e.shrug > 0.0 and Dice.unit(rng) < e.shrug:
			_emit("shrug", {"pos": e.pos, "effect": effect, "target": e.display_name, "on_player": e.kind == "player", "target_id": e.id})
			return false
		lasts = maxi(1, int(ticks * e.control))
	if info.get("dot", false):
		var current: int = int(e.effect_power.get(effect, 0)) if e.effects.has(effect) else 0
		e.effect_power[effect] = mini(current + power, power * stacks) if stacks > 1 else maxi(current, power)
		if source != null:
			e.effect_source[effect] = source.id
		e.effects[effect] = maxi(int(e.effects.get(effect, 0)), _due(e, lasts))
	else:
		if int(e.effects.get(effect, -1)) >= _due(e, lasts):
			return false
		e.effects[effect] = _due(e, lasts)
		# An effect that changes a number (a ward's armour, SPELLS S2) keeps
		# the strongest power on it.
		if power > 0:
			e.effect_power[effect] = maxi(int(e.effect_power.get(effect, 0)), power)
	if _heard():
		_emit("effect", {
			"pos": e.pos, "effect": effect, "ticks": lasts,
			"target": e.display_name, "on_player": e.kind == "player", "target_id": e.id,
			"by_player": source != null and source.kind == "player", "source_id": source.id if source != null else -1,
		})
	return true


func _tick_effects(e, seconds: int) -> void:
	if not Recorder.on:
		_tick_effects_rules(e, seconds)
		return
	var before: String = Recorder.effect_state(self, e)
	var srcs: String = Recorder.sources_state(self, e)
	var dice: int = rng.state
	_tick_effects_rules(e, seconds)
	Recorder.effect_line("expire", dice, self, e, before, "%d" % seconds, "", srcs)


func _tick_effects_rules(e, seconds: int) -> void:
	for effect in e.effects.keys():
		if not e.alive:
			return
		var info: Dictionary = Data.EFFECTS[effect]
		# Good effects that mend (the cook's stew): health back each second.
		if int(info.get("regen", 0)) > 0 and seconds > 0:
			e.hp = mini(e.max_hp, e.hp + int(info["regen"]) * seconds)
		# Poison and bleeding bite once a second.
		if info.get("dot", false):
			for k in seconds:
				var source = entities.get(int(e.effect_source.get(effect, -1)), e)
				_damage(e, maxi(1, int(e.effect_power.get(effect, 1))), source if source != null else e)
				if not e.alive:
					return
		# Each effect holds the tick it ends at (docs/SPEED.md S2).
		if tick < int(e.effects[effect]):
			continue
		e.effects.erase(effect)
		e.effect_power.erase(effect)
		e.effect_source.erase(effect)
		if _heard():
			_emit("effect_end", {"pos": e.pos, "effect": effect, "target": e.display_name, "on_player": e.kind == "player", "target_id": e.id})
		if effect == "paralysed":
			e.effects["steadied"] = _due(e, Data.STEADIED_TICKS)
		# A Veil's time out: seen again (SPELLS S3).
		if effect == "veiled" and e.hidden:
			e.hidden = false
			_emit("hide", {"pos": e.pos, "id": e.id, "on": false})
		# A hide's time out (TWEAKS R7): seen again, then the rest.
		if effect == "hidden" and e.hidden:
			e.hidden = false
			e.hide_ready = maxi(e.hide_ready, tick + Data.HIDE_REST_TICKS)
			_emit("hide", {"pos": e.pos, "id": e.id, "on": false})


## The tick a timer of `n` ticks set now on `e` comes due (docs/SPEED.md
## S2). Set on a body whose turn this tick has not come yet, a countdown
## once ran one tick sooner (its turn counted it down this very tick):
## the same here, so the world stays the same.
func _due(e, n: int) -> int:
	return tick + n - (1 if _turns_open and e.last_turn < tick else 0)


## A chance of `p` a tick, over the ticks one step of the zone in use
## covers (docs/SPEED.md S5): `p` itself where the zone runs every tick.
func per_step(p: float) -> float:
	if _zone_step <= 1:
		return p
	return 1.0 - pow(1.0 - p, _zone_step)


## The tick a body that has just acted may act again (docs/SPEED.md S5).
## In a far zone a body that became ready during this step (`old_at` within
## it) is acting late: its next wait counts from when it became ready, so
## far fights run at the same pace. One that was ready before the step (it
## waited by choice: roaming, a decision) would have acted somewhere within
## the step's ticks: it counts from their middle. Where a zone runs every
## tick this is _due.
func _after(e, old_at: int, n: int, step: bool = false) -> int:
	if _zone_step <= 1:
		return _due(e, n)
	if old_at > tick - _zone_step:
		return old_at + n
	# Ready before this step: a blow, spell or item was held back by the
	# zone's step (counted from the step's first tick, as for a late one);
	# a step taken after waiting by choice counts from the step's middle.
	if step:
		return tick - (_zone_step - 1) / 2 + n
	return tick - _zone_step + 1 + n


## Ticks left before `e` may "move", "attack", "cast" or "item" again (for
## the view: quick slots, bars, the swing).
func cooldown_left(e, which: String) -> int:
	match which:
		"move": return maxi(0, e.move_at - tick)
		"attack": return maxi(0, e.attack_at - tick)
		"cast": return maxi(0, e.cast_at - tick)
		"item": return maxi(0, e.item_at - tick)
	return 0


## Ticks left of an effect on `e` (0 if none).
func effect_left(e, effect: String) -> int:
	return maxi(0, int(e.effects.get(effect, tick)) - tick)


## How much longer cooldowns run for an entity: slowed makes them longer,
## a fury makes attacks quicker.
func _cooldown_scale(e, attacking: bool) -> float:
	var k := 1.0
	for effect in e.effects:
		k *= float(Data.EFFECTS[effect].get("slow", 1.0))
		if attacking:
			k *= float(Data.EFFECTS[effect].get("haste", 1.0))
	return k


# --- actions ---------------------------------------------------------------

## Turns the entity and, if the tile is free, steps onto it.
func try_move(e: Entity, dir: Vector2i) -> bool:
	if (not e.alive and not e.ghost) or tick < e.move_at or e.move_delay <= 0:
		return false
	if e.ghost:
		return _ghost_move(e, dir)
	if _blocked(e, "move"):
		return false
	e.heading = dir
	var target: Vector2i = e.pos + dir
	# Carrying the Relic: no towns, no going underground (FACTIONS 7).
	if e.carrying != "" and (map.is_safe(target) or (map.exits.has(target) and str(map.exits[target].get("kind", "gate")) != "gate")):
		if e.kind == "player" and tick - _refused_tick >= REFUSE_MESSAGE_TICKS:
			_refused_tick = tick
			_emit("info", {"text": "Not with the Relic: bring it to just outside a town of your side."})
		return false
	# Boats (PLAN 7.10 M2): with one in the bag, water is a road; land
	# again leaves the boat at the shore.
	# Out at sea only a ship will do (PLAN 7.10 M3).
	var vessel: String = _boat_of(e, map.biome == "sea") if is_character(e) else ""
	var by_boat: bool = is_character(e) and map.get_tile(target) == Tiles.WATER and map.in_bounds(target) and not occupancy.has(target) and vessel != ""
	if by_boat:
		if not e.sailing:
			if e.mounted != "":
				dismount(e, "You leave your horse on the shore.")
			e.sailing = true
			_tell(e, "You push off in your %s." % str(Data.ITEMS[vessel]["name"]).to_lower())
			_emit("boat", {"pos": e.pos, "id": e.id, "on": true})
		occupancy.erase(e.pos)
		e.prev_pos = e.pos
		e.pos = target
		occupancy[target] = e.id
		var stroke: float = float(Data.ITEMS[vessel].get("speed", 1.0)) * (1.0 - mini(int(e.skills.get("navigation", 0)), Combat.SKILL_CAP) * 0.003)
		e.move_at = _after(e, e.move_at, maxi(1, int(round(e.move_delay * _cooldown_scale(e, false) * stroke))), true)
		e.moved_tick = tick
		Combat.try_raise(rng, e, "navigation", true)
		if e.kind == "player":
			reveal(e)
			# Sailing over an edge or onto a dock (PLAN 7.10 M3).
			if map.exits.has(target):
				var by_sea: Dictionary = map.exits[target]
				travel(by_sea["to"], by_sea["at"], e)
		return true
	# Everyone blocks everyone (TWEAKS R6): nobody swaps places, towns and
	# teammates included; ghosts alone pass through.
	if not is_walkable(target):
		return false
	if e.kind == "player" and map.exits.has(target) and _refuse_entry(map.exits[target]):
		return false
	# A dock leads out to sea, with a ship (PLAN 7.10 M3).
	if e.kind == "player" and map.exits.has(target) and str(map.exits[target].get("kind", "")) == "dock" and map.biome != "sea":
		if _boat_of(e, true) == "":
			if tick - _refused_tick >= REFUSE_MESSAGE_TICKS:
				_refused_tick = tick
				_emit("info", {"text": "The open sea wants a ship: the shipwright sells them."})
			return false
	# Creatures keep out of towns; soldiers keep to their own side's towns.
	if e.kind == "npc" and map.is_safe(target) and (e.hostile or (e.faction != "" and map.side != e.faction)):
		return false
	# Creatures never stand on a way out, or they could trap the player.
	if e.kind == "npc" and map.exits.has(target):
		return false
	if e.sailing:
		e.sailing = false
		_tell(e, "You pull the boat up on the shore.")
		_emit("boat", {"pos": e.pos, "id": e.id, "on": false})
	occupancy.erase(e.pos)
	e.prev_pos = e.pos
	e.pos = target
	occupancy[target] = e.id
	var step_ticks: int = int(round(e.move_delay * _cooldown_scale(e, false)))
	if e.mounted != "":
		step_ticks = maxi(1, int(round(step_ticks * float(Data.ITEMS[e.mounted].get("speed", 1.0)))))
	# Walking hidden is slower (TWEAKS R7).
	if e.hidden and e.effects.has("hidden"):
		step_ticks = maxi(1, int(round(step_ticks / Data.HIDE_SPEED)))
	e.move_at = _after(e, e.move_at, step_ticks, true)
	if e.mounted != "":
		Combat.try_raise(rng, e, "riding", true)
		# Nobody rides into a town (PLAN 7.10).
		if map.is_safe(target):
			dismount(e, "You dismount at the edge of town.")
	if e.meditating or e.gate_at > 0:
		_still_broken(e, "move")
	e.moved_tick = tick
	_push_ghost(e)
	if e.kind == "player":
		reveal(e)
		# A newcomer walking out of town into the world beyond the training
		# grounds leaves its beginner days behind (PLAN 7.3a).
		if e.newcomer and not map.beginner() and not map.is_safe(target) and map.kind == "area":
			e.newcomer = false
			_emit("info", {"text": "You leave the training grounds behind. From here on, dying costs you, and other characters may fight you."})
		# Walking into a town makes it the place to wake after dying, unless
		# it belongs to the other side.
		if map.is_safe(target) and map.town != "" and not enemy_town(e):
			e.home_zone = map.name
		if map.exits.has(target):
			var exit: Dictionary = map.exits[target]
			travel(exit["to"], exit["at"], e)
	return true


## A ghost walks where it likes among the living's free tiles, and through
## every way out, but takes up no tile: the living walk over it.
func _ghost_move(e, dir: Vector2i) -> bool:
	e.heading = dir
	var target: Vector2i = e.pos + dir
	if not is_walkable(target):
		return false
	if map.exits.has(target) and _refuse_entry(map.exits[target]):
		return false
	e.prev_pos = e.pos
	e.pos = target
	e.move_at = _after(e, e.move_at, e.move_delay, true)
	e.moved_tick = tick
	reveal(e)
	if map.exits.has(target):
		var exit: Dictionary = map.exits[target]
		travel(exit["to"], exit["at"], e)
	return true


## Someone stepped onto the tile where the player's ghost stands: the ghost
## is moved to the tile they came from, as IAO does ("te corre").
func _push_ghost(mover) -> void:
	var p = player
	if p == null or not p.ghost or mover == p or p.zone != map.name or p.pos != mover.pos:
		return
	p.prev_pos = p.pos
	p.pos = mover.prev_pos
	p.moved_tick = tick
	_emit("info", {"text": "Something living passes through you."})


## IAO's way back: a ghost standing beside a priest or healer (any of the
## eight tiles round them) right-clicks them and lives again.
func touch_priest(e, at: Vector2i) -> bool:
	if not e.ghost:
		return false
	var npc = entity_at(at)
	if npc == null or npc.kind != "npc" or not npc.alive or not Data.NPCS[npc.template].get("healer", false):
		return false
	if distance(e.pos, npc.pos) > 1:
		_emit("info", {"text": "Stand beside the %s." % npc.display_name.to_lower()})
		return false
	_emit("talk", {"text": "%s: Come back to the living." % npc.display_name})
	return resurrect(e)


## A priest brings a ghost back to life where it stands (or the nearest free
## tile), with full health.
func resurrect(e, share: float = 1.0) -> bool:
	if not e.ghost:
		return false
	var at: Vector2i = e.pos if is_walkable(e.pos) else _free_near(e.pos)
	if at.x < 0:
		return false
	e.ghost = false
	e.alive = true
	# A priest gives back everything; Revive (SPELLS S3) a share.
	e.hp = maxi(1, int(e.max_hp * share))
	e.mana = int(e.max_mana * share)
	e.sta = int(e.max_sta * share)
	# An adventurer's body waited among its zone's dead: out of that list.
	if e.kind == "adventurer":
		var z: Dictionary = zones[map.name]
		z.get("dead", {}).erase(e.id)
		_asleep_of(z).erase(e.id)
		e.respawn_at = 0
	e.effects.clear()
	e.effect_power.clear()
	e.pos = at
	e.prev_pos = at
	occupancy[at] = e.id
	Senses.touch(self, e, true)
	if _heard():
		_emit("heal", {"pos": at, "amount": e.hp})
	if e.kind == "player":
		_emit("info", {"text": "You live again."})
	return true


## Swings at the tile the entity is facing.
func try_attack(e) -> bool:
	if not e.alive or tick < e.attack_at:
		return false
	if _blocked(e, "attack"):
		return false
	if is_character(e) and Combat.is_ranged(e):
		e.attack_at = _after(e, e.attack_at, ATTACK_DELAY / 2)
		_emit("info", {"text": "A bow is no use up close. Click a target to shoot."})
		return false
	e.attack_at = _after(e, e.attack_at, int(round(e.attack_delay * _cooldown_scale(e, true))))
	if is_character(e):
		if e.sta < ATTACK_STAMINA:
			if e.kind == "player":
				_emit("info", {"text": "You are too tired to fight."})
			return false
		e.sta -= ATTACK_STAMINA
		Combat.try_raise(rng, e, "survival", true, true)  # R8b: effort, a quarter of a blow
	_act_breaks_stillness(e)
	var target = entity_at(e.pos + e.heading)
	if target != null and target.alive and e.kind == "player" and target.kind == "npc" and _claimed_by_other(target, e):
		_tell(e, "That one is %s's fight." % (entities[target.claimed_by].display_name if entities.has(target.claimed_by) else "someone else"))
		return true
	if target == null or not target.alive or not _can_harm(e, target):
		if target != null and target.alive and e.kind == "player" and e.safe_mode and _own_kind(e, target):
			_tell(e, "Safe mode is on: you will not strike your own. Press P to turn it off.")
		return true
	if peaceful(e, target):
		if e.kind == "player":
			_emit("info", {"text": "You cannot fight inside the town."})
		return true
	var dmg: int = Combat.roll_melee(rng, e, target)
	if is_character(e):
		Combat.try_raise(rng, e, "brawling" if Combat.is_unarmed(e) else "melee", dmg >= 0)
	# Every blow aimed at a character trains its Tactics; a dodge teaches most.
	if is_character(target):
		Combat.try_raise(rng, target, "evasion", dmg < 0)
	if dmg < 0:
		if _heard():
			_emit("miss", {"pos": target.pos, "attacker": e.display_name, "target": target.display_name, "weapon": weapon_kind(e)})
		return true
	# A blow that would land can still be stopped on a shield. Every blow
	# taken with a shield up trains the Shields skill.
	var guard: float = 0.0 if e.sure_blow else Combat.block_chance(target)
	e.sure_blow = false
	if guard > 0.0:
		var stopped: bool = Dice.unit(rng) < guard
		Combat.try_raise(rng, target, "defense", stopped)
		if stopped:
			_emit("block", {"pos": target.pos, "weapon": weapon_kind(e)})
			return true
	var deep: float = Combat.stab_chance(e)
	if deep > 0.0:
		var stabbed: bool = Dice.unit(rng) < deep
		# Every blow with a stabbing weapon trains Stabbing (PLAN 7.9).
		Combat.try_raise(rng, e, "stabbing", stabbed)
		if stabbed:
			dmg = int(dmg * Data.STAB_MULTIPLIER * float(Data.CLASSES.get(e.class_id, {}).get("mods", {}).get("stab_damage", 1.0)))
			_emit("stab", {"pos": target.pos})
	_damage(target, dmg, e, false, weapon_kind(e))
	var stun: float = Combat.paralyse_chance(e)
	# Blessed Edge (SPELLS S5): the next blow that lands disarms its target.
	if is_character(e) and next_blow_is(e, "disarm") and target.alive:
		var disarm_ticks: int = int(e.next_blow.get("ticks", 60))
		_spend_next_blow(e)
		apply_effect(target, "disarmed", disarm_ticks, 0, e)
	# Eclipse Fist (SPELLS S4): the next fist blow that lands surely paralyses.
	if is_character(e) and Combat.is_unarmed(e) and next_blow_is(e, "eclipse"):
		_spend_next_blow(e)
		stun = 1.0
	if stun > 0.0 and target.alive and Dice.unit(rng) < stun:
		apply_effect(target, "paralysed", Data.PARALYSE_TICKS, 0, e)
	# A creature's on-hit abilities: venom, rending, rooting.
	if e.kind == "npc" and target.alive:
		for ability in e.abilities:
			var sp: Dictionary = Data.CREATURE_SPELLS[ability]
			if sp["kind"] == "on_hit" and Dice.unit(rng) < float(sp["chance"]):
				apply_effect(target, sp["effect"], int(sp["ticks"]), int(sp.get("power", 0)), e, int(sp.get("stacks", 1)))
	return true


## A fresh id for a zone's native grid.
func next_grid_id() -> int:
	_grid_ids += 1
	return _grid_ids


## The native id of the zone in use, its map handed to the C++ Space first
## when it is new or changed (rev, exits, safe ground).
func _space_zone() -> int:
	var m = map
	if m == _space_last_map and m.rev == _space_last_rev and m.exits.size() == _space_last_exits:
		return _space_last_id
	var entry: Array = _space_maps.get(m.name, [])
	if entry.is_empty() or entry[0] != m or entry[1] != m.rev or entry[2] != m.exits.size() or entry[3] != m.safe_rect:
		var id: int = entry[4] if not entry.is_empty() else _space_maps.size() + 1
		_space.set_map(id, m.width, m.height, m.native_flags())
		entry = [m, m.rev, m.exits.size(), m.safe_rect, id]
		_space_maps[m.name] = entry
	_space_last_map = m
	_space_last_rev = m.rev
	_space_last_exits = m.exits.size()
	_space_last_id = entry[4]
	return _space_last_id


## True when nothing solid stands on the straight line between two tiles.
func has_los(a: Vector2i, b: Vector2i) -> bool:
	if _space != null:
		return _space.has_los(_space_zone(), a, b)
	var steps: int = maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in range(1, steps):
		var t: float = float(i) / float(steps)
		var p := Vector2i(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t)))
		if map.blocks_sight(p):
			return false
	return true


## Looses an arrow at the creature on a tile. Needs a bow in hand and ammo.
func try_shoot(e, target_pos: Vector2i) -> bool:
	if not e.alive or tick < e.attack_at or not Combat.is_ranged(e):
		return false
	if _blocked(e, "shoot"):
		return false
	var bow: Dictionary = Data.ITEMS[e.equipment["weapon"]]
	var target = entity_at(target_pos)
	if target == null or not target.alive or not _can_harm(e, target):
		return false
	var ammo_id: String = bow["ammo"]
	if int(e.inventory.get(ammo_id, 0)) <= 0:
		_tell(e, "You are out of %ss." % Data.ITEMS[ammo_id]["name"].to_lower())
		return false
	if distance(e.pos, target.pos) > Combat.reach(e, int(bow["range"])):
		_tell(e, "Too far away.")
		return false
	if not has_los(e.pos, target.pos):
		_tell(e, "You cannot see the target.")
		return false
	if peaceful(e, target):
		_tell(e, "You cannot fight inside the town.")
		return false
	if e.sta < ATTACK_STAMINA:
		_tell(e, "You are too tired to fight.")
		return false
	e.sta -= ATTACK_STAMINA
	Combat.try_raise(rng, e, "survival", true, true)  # R8b: effort, a quarter of a blow
	# Bows follow the same speed rules as blows: Frenzy hastens, slowed slows.
	e.attack_at = _after(e, e.attack_at, int(round(ATTACK_DELAY * _cooldown_scale(e, true))))
	_act_breaks_stillness(e)
	_take(e, ammo_id)
	var d: Vector2i = target.pos - e.pos
	e.heading = Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
	if _heard():
		_emit("shot", {"from": e.pos, "pos": target.pos})
	# Piercing Shot (SPELLS S4): the next shot that lands ignores armour.
	var pierce: bool = is_character(e) and next_blow_is(e, "pierce")
	var dmg: int = Combat.roll_shot(rng, e, target, ammo_id, pierce)
	if pierce and dmg >= 0:
		_spend_next_blow(e)
	Combat.try_raise(rng, e, "archery", dmg >= 0)
	if dmg < 0:
		if _heard():
			_emit("miss", {"pos": target.pos, "attacker": e.display_name, "target": target.display_name, "weapon": weapon_kind(e)})
		return true
	if _shield_stops(target, e):
		return true
	_damage(target, dmg, e, false, weapon_kind(e))
	return true


## A shot or a throw that would land can be stopped on a shield too (TWEAKS
## R3): the same chance, the same training of Shields and the same "block"
## event as a melee blow. Spells pass a shield. Rolls the dice only when the
## target has a shield up.
func _shield_stops(target, attacker = null) -> bool:
	var guard: float = Combat.block_chance(target)
	if guard <= 0.0:
		return false
	var before: int = rng.state
	var stopped: bool = Dice.unit(rng) < guard
	if Recorder.on:
		Recorder.shield(before, rng, target, guard, stopped)
	Combat.try_raise(rng, target, "defense", stopped)
	if stopped:
		_emit("block", {"pos": target.pos, "weapon": weapon_kind(attacker)})
	return stopped


## Characters cast from Data.SPELLS, creatures from Data.CREATURE_SPELLS;
## neither can use the other's (docs/CREATURES.md 3.2).
## The kinds of spell the engine casts (docs/SPELLS.md 3.5), one function
## each in try_cast.
const SPELL_KINDS: Array[String] = ["bolt", "heal", "cure", "ward", "hold", "area", "revive", "veil", "gate", "blow", "aura"]


## Casts a spell (docs/SPELLS.md S0): first what every spell shares (alive,
## known, gate, hold rule, cooldown, price), then its kind's own work, which
## checks its target and spends the price.
func try_cast(e, spell_id: String, target_pos: Vector2i) -> bool:
	if not Recorder.on:
		return _try_cast(e, spell_id, target_pos)
	var book: Dictionary = Data.SPELLS if is_character(e) else Data.CREATURE_SPELLS
	if not book.has(spell_id):
		return _try_cast(e, spell_id, target_pos)
	var spell: Dictionary = book[spell_id]
	var kind: String = str(spell.get("kind", "" if is_character(e) else "bolt"))
	if not kind in ["bolt", "heal", "cure", "hold", "ward", "aura", "veil", "area", "revive", "gate", "blow"]:
		return _try_cast(e, spell_id, target_pos)
	var dice_before: int = rng.state
	var before: String = Recorder.cast_body(self, e, spell_id)
	Recorder.cast_start(spell_id)
	var ok: bool = _try_cast(e, spell_id, target_pos)
	Recorder.cast_line(self, dice_before, spell_id, before, ok, e)
	return ok


func _try_cast(e, spell_id: String, target_pos: Vector2i) -> bool:
	var book: Dictionary = Data.SPELLS if is_character(e) else Data.CREATURE_SPELLS
	if not e.alive or not book.has(spell_id):
		return false
	var spell: Dictionary = book[spell_id]
	if not is_character(e):
		# Creatures: their bolts only, on the shared cooldown.
		if tick < e.cast_at or not _may_cast_held(e, spell) or spell.get("kind", "bolt") != "bolt":
			return false
		return _cast_bolt(e, spell_id, spell, target_pos)
	if not knows(e, spell_id):
		_tell(e, "A %s cannot cast %s." % [Data.CLASSES[e.class_id]["name"], spell["name"]])
		return false
	if not Combat.meets_gate(e, spell_id):
		_tell(e, "You need %s to cast %s." % [Combat.gate_text(spell), spell["name"]])
		return false
	if not _may_cast_held(e, spell):
		return false
	# A cooldown of its own (warrior spells, AI.md H3), or the shared one.
	if spell.get("own_cooldown", false):
		if tick < int(e.spell_ready.get(spell_id, 0)):
			_tell(e, "Not ready yet.")
			return false
	elif tick < e.cast_at:
		return false
	# Health and stamina (warrior spells), or mana.
	if spell.has("sta"):
		return _cast_technique(e, spell_id, spell, target_pos)
	if e.mana < Combat.spell_cost(e, spell):
		_tell(e, "Not enough mana.")
		return false
	match str(spell.get("kind", "")):
		"bolt":
			return _cast_bolt(e, spell_id, spell, target_pos)
		"heal":
			return _cast_heal(e, spell_id, spell, target_pos)
		"cure":
			return _cast_cure(e, spell_id, spell, target_pos)
		"hold":
			return _cast_hold(e, spell_id, spell, target_pos)
		"ward":
			return _cast_ward(e, spell_id, spell, target_pos)
		"area":
			return _cast_area(e, spell_id, spell, target_pos)
		"revive":
			return _cast_revive(e, spell_id, spell, target_pos)
		"veil":
			return _cast_veil(e, spell_id, spell)
		"gate":
			return _cast_gate(e, spell_id, spell)
		"aura":
			return _cast_aura(e, spell_id, spell)
	return false


## Pays a mana spell: its cost, and the shared cooldown or its own.
func _pay_spell(e, spell_id: String, spell: Dictionary) -> void:
	if is_character(e):
		e.mana = maxi(0, e.mana - Combat.spell_cost(e, spell))
	else:
		e.mana = maxi(0, e.mana - int(spell.get("mana", 0)))
	if spell.get("own_cooldown", false):
		e.spell_ready[spell_id] = tick + int(spell["cooldown"])
	else:
		e.cast_at = _after(e, e.cast_at, int(spell["cooldown"]))


## "heal": on a friend in reach and sight, else the caster (H1).
func _cast_heal(e, spell_id: String, spell: Dictionary, target_pos: Vector2i) -> bool:
	var mended = _friendly_target(e, spell, target_pos)
	if mended == null:
		return false
	Recorder.cast_target(self, e, mended)
	var amount: int
	if spell.has("heal_pct"):
		# A share of the one healed's health (Font of Life, SPELLS S5).
		amount = maxi(1, int(mended.max_hp) * int(spell["heal_pct"]) / 100)
	else:
		var heal: Vector2i = Combat.spell_range(e, spell, "heal_min", "heal_max")
		amount = Dice.between(rng, heal.x, heal.y)
	_pay_spell(e, spell_id, spell)
	_act_breaks_stillness(e)
	_mend(e, mended, amount)
	Combat.try_raise(rng, e, "magic")
	return true


## The target of a spell aimed at a foe: one the caster may harm, in range
## and sight, not in a town's peace; null (with a word to the player) if not.
func _foe_target(e, spell: Dictionary, target_pos: Vector2i):
	var target = entity_at(target_pos)
	if target == null or not target.alive or not _can_harm(e, target):
		return null
	if distance(e.pos, target.pos) > Combat.reach(e, int(spell["range"])):
		if e.kind == "player":
			_tell(e, "Too far away.")
		return null
	if peaceful(e, target):
		if e.kind == "player":
			_tell(e, "You cannot fight inside the town.")
		return null
	if not has_los(e.pos, target.pos):
		if e.kind == "player":
			_tell(e, "You cannot see the target.")
		return null
	return target


## A cast's effect on `t`: the nested apply_effect, written down as a reaction while recording.
func _cast_effect(e, t, effect: String, ticks: int, power: int) -> void:
	if not Recorder.on:
		apply_effect(t, effect, ticks, power, e)
		return
	Recorder.cast_mark(self, e)
	var before_fx: int = rng.state
	apply_effect(t, effect, ticks, power, e)
	Recorder.cast_react("effect", [t.id, effect, ticks, power], before_fx, rng.state)


## "hold" (SPELLS S1): a control effect on one foe, through apply_effect,
## so creatures' control shares, bosses' shorter holds and the paralysis
## rule (no new paralysis while steadied) apply as for every other.
func _cast_hold(e, spell_id: String, spell: Dictionary, target_pos: Vector2i) -> bool:
	var target = _foe_target(e, spell, target_pos)
	if target == null:
		return false
	Recorder.cast_target(self, e, target)
	_pay_spell(e, spell_id, spell)
	_act_breaks_stillness(e)
	Combat.try_raise(rng, e, "magic")
	if _heard():
		_emit("spell", {"from": e.pos, "pos": target.pos, "spell": spell_id})
	_cast_effect(e, target, str(spell["effect"]), int(spell["ticks"]), int(spell.get("power", 0)))
	# A hold is a hostile act: struck with no blow, and some threat.
	var before_hit: int = rng.state
	_damage(target, 0, e, true)
	Recorder.cast_react("damage", [target.id, 0, 1 if target.alive else 0], before_hit, rng.state)
	if target.kind == "npc" or (target.kind == "adventurer" and is_character(e)):
		target.threat[e.id] = int(target.threat.get(e.id, 0)) + int(spell.get("mana", 0)) * 100
		Recorder.cast_react("threat_add", [target.id, e.id, int(spell.get("mana", 0)) * 100], rng.state, rng.state)
	return true


## "ward" (SPELLS S2): a helpful effect on a friend within reach and sight,
## else on the caster.
func _cast_ward(e, spell_id: String, spell: Dictionary, target_pos: Vector2i) -> bool:
	var t = _friendly_target(e, spell, target_pos)
	if t == null:
		return false
	Recorder.cast_target(self, e, t)
	_pay_spell(e, spell_id, spell)
	_act_breaks_stillness(e)
	Combat.try_raise(rng, e, "magic")
	if _heard():
		_emit("spell", {"from": e.pos, "pos": t.pos, "spell": spell_id})
	if spell.has("effect"):
		_cast_effect(e, t, str(spell["effect"]), int(spell["ticks"]), int(spell.get("power", 0)))
	# Several at once (Oathguard, SPELLS S5): [effect, ticks, power] each.
	for each in spell.get("effects", []):
		_cast_effect(e, t, str(each[0]), int(each[1]), int(each[2]))
	# The next blow readied (Blessed Edge, SPELLS S5).
	if spell.has("next_blow"):
		e.next_blow = {"what": str(spell["next_blow"]), "left": 1, "until": tick + int(spell["ticks"]), "ticks": int(spell.get("blow_ticks", 0))}
		Recorder.cast_react("next_blow", [e.id, str(spell["next_blow"]), tick + int(spell["ticks"]), int(spell.get("blow_ticks", 0))], rng.state, rng.state)
	return true


## "aura" (SPELLS S5): the spell's effect on every teammate within reach,
## the caster included; alone, on the caster only.
func _cast_aura(e, spell_id: String, spell: Dictionary) -> bool:
	_pay_spell(e, spell_id, spell)
	_act_breaks_stillness(e)
	Combat.try_raise(rng, e, "magic")
	if _heard():
		_emit("spell", {"from": e.pos, "pos": e.pos, "spell": spell_id})
	var touched: Array = [e]
	if e.group >= 0 and groups.has(e.group):
		for mid in groups[e.group]["members"]:
			var m = body_by_id(int(mid))
			if m != null and m != e and m.alive and m.zone == e.zone and distance(m.pos, e.pos) <= int(spell.get("reach", 5)):
				touched.append(m)
	for t in touched:
		_cast_effect(e, t, str(spell["effect"]), int(spell["ticks"]), int(spell.get("power", 0)))
	return true


## "area" (SPELLS S2): a point in reach and sight; every foe the caster may
## harm within "radius" of it takes the spell as a bolt, each resisting on
## its own and each turning on the caster. Never friends or teammates.
func _cast_area(e, spell_id: String, spell: Dictionary, target_pos: Vector2i) -> bool:
	if distance(e.pos, target_pos) > Combat.reach(e, int(spell["range"])):
		if e.kind == "player":
			_tell(e, "Too far away.")
		return false
	if not has_los(e.pos, target_pos):
		if e.kind == "player":
			_tell(e, "You cannot see there.")
		return false
	var struck: Array = []
	for id in entities:
		var t = entities[id]
		if t == e or not t.alive or distance(t.pos, target_pos) > int(spell["radius"]):
			continue
		if not _can_harm(e, t) or peaceful(e, t) or friend(e, t) or Group.mates(e, t):
			continue
		struck.append(t)
	Recorder.cast_area(self, struck)
	_pay_spell(e, spell_id, spell)
	_act_breaks_stillness(e)
	Combat.try_raise(rng, e, "magic")
	if _heard():
		_emit("spell", {"from": e.pos, "pos": target_pos, "spell": spell_id})
	for t in struck:
		var power: Vector2i = Combat.spell_range(e, spell, "min", "max")
		var raw: int = Dice.between(rng, power.x, power.y)
		var dmg: int = Combat.resist(rng, t, raw) if is_character(t) else maxi(1, raw - Combat.absorb(rng, t) / 2 - t.ward)
		Recorder.cast_mark(self, e)
		Recorder.cast_mark_area(self, t)
		var before_hit: int = rng.state
		_damage(t, dmg, e)
		Recorder.cast_react("damage", [t.id, dmg, 1 if t.alive else 0], before_hit, rng.state)
		if spell.has("effect") and t.alive and Dice.unit(rng) < float(spell.get("effect_chance", 1.0)):
			var before_fx: int = rng.state
			apply_effect(t, spell["effect"], int(spell["effect_ticks"]), int(spell.get("effect_power", 0)), e)
			Recorder.cast_react("effect", [t.id, spell["effect"], int(spell["effect_ticks"]), int(spell.get("effect_power", 0))], before_fx, rng.state)
	return true


## "revive" (SPELLS S3): raises the ghost nearest the tile aimed at, a
## teammate or one not of the other side, within reach and sight, at the
## spell's share of health, through the priest's own code (resurrect).
func _cast_revive(e, spell_id: String, spell: Dictionary, target_pos: Vector2i) -> bool:
	var ghost = _ghost_near(e, target_pos, int(spell.get("reach", 6)))
	if ghost == null:
		if e.kind == "player":
			_tell(e, "There is no ghost of a friend there.")
		return false
	Recorder.cast_target(self, e, ghost)
	_pay_spell(e, spell_id, spell)
	_act_breaks_stillness(e)
	Combat.try_raise(rng, e, "magic")
	if _heard():
		_emit("spell", {"from": e.pos, "pos": ghost.pos, "spell": spell_id})
	Recorder.cast_mark(self, e)
	Recorder.cast_react("resurrect", [ghost.id, float(spell.get("share", 0.25))], rng.state, rng.state)
	resurrect(ghost, float(spell.get("share", 0.25)))
	if ghost.kind == "player" and e != ghost:
		_emit("info", {"text": "%s brings you back." % e.display_name})
	return true


## The ghost a Revive may raise: nearest to `at`, within `reach` of the
## caster and in its sight, a teammate or one not of the other side.
func _ghost_near(e, at: Vector2i, reach: int):
	var best = null
	for id in entities:
		var g = entities[id]
		if not g.ghost or g == e or not is_character(g):
			continue
		if distance(e.pos, g.pos) > reach or not has_los(e.pos, g.pos):
			continue
		if not Group.mates(e, g) and enemies(e, g):
			continue
		if best == null or distance(g.pos, at) < distance(best.pos, at):
			best = g
	return best


## A living teammate within RAISER_REACH of a dying adventurer who knows
## Revive and could cast it, when the adventurer is the player's teammate.
func _raiser_near(e):
	if e.group < 0 or not groups.has(e.group) or Group.players_in(self, groups[e.group]).is_empty():
		return null
	for mid in groups[e.group]["members"]:
		var m = body_by_id(int(mid))
		if m == null or m == e or not m.alive or distance(m.pos, e.pos) > RAISER_REACH:
			continue
		if knows(m, "revive") and Combat.meets_gate(m, "revive"):
			return m
	return null


## "veil" (SPELLS S3): hidden for the spell's time, through walking and
## blows taken; the caster's own attack or harmful spell ends it, and so
## does its time running out (_tick_effects).
func _cast_veil(e, spell_id: String, spell: Dictionary) -> bool:
	_pay_spell(e, spell_id, spell)
	_act_breaks_stillness(e)
	Combat.try_raise(rng, e, "magic")
	_cast_effect(e, e, str(spell["effect"]), int(spell["ticks"]), 0)
	e.hidden = true
	Recorder.cast_react("hide", [e.id], rng.state, rng.state)
	_emit("hide", {"pos": e.pos, "id": e.id, "on": true})
	_tell(e, "You fade from sight.")
	return true


## "gate" (SPELLS S3): after the spell's wait standing still, home. Refused
## in a fight, as a ghost, or carrying the Relic; only the player travels.
func _cast_gate(e, spell_id: String, spell: Dictionary) -> bool:
	if e.kind != "player" or e.ghost:
		return false
	if e.carrying == "relic":
		_tell(e, "The Relic will not pass through a gate.")
		return false
	if tick - e.last_fight < GATE_CALM_TICKS:
		_tell(e, "You cannot open a gate in a fight.")
		return false
	_pay_spell(e, spell_id, spell)
	_act_breaks_stillness(e)
	Combat.try_raise(rng, e, "magic")
	e.gate_at = tick + int(spell["wait"])
	_tell(e, "A gate begins to open. Stand still.")
	return true


## A gate in the opening closes when its caster moves, acts or is struck.
func _gate_closes(e) -> void:
	if e.gate_at > 0:
		e.gate_at = 0
		_tell(e, "The gate closes.")


## The gate opens: home to the home town's gate tile.
func _gate_home(e) -> void:
	e.gate_at = 0
	var home: String = e.home_zone if zones.has(e.home_zone) else start_zone
	travel(home, zones[home]["map"].spawn, e)


## "bolt": damage to one target the caster may harm, in range and sight;
## some carry an effect.
func _cast_bolt(e, spell_id: String, spell: Dictionary, target_pos: Vector2i) -> bool:
	var target = _foe_target(e, spell, target_pos)
	if target == null:
		return false
	Recorder.cast_target(self, e, target)
	_pay_spell(e, spell_id, spell)
	_act_breaks_stillness(e)
	var power: Vector2i = Combat.spell_range(e, spell, "min", "max")
	var raw: int = Dice.between(rng, power.x, power.y)
	var dmg: int
	if spell.get("physical", false):
		dmg = maxi(1, raw - Combat.absorb(rng, target))
	elif is_character(target):
		dmg = Combat.resist(rng, target, raw)
	else:
		dmg = maxi(1, raw - Combat.absorb(rng, target) / 2 - target.ward)
	Combat.try_raise(rng, e, "magic")
	if _heard():
		_emit("shot" if spell.get("physical", false) else "spell", {"from": e.pos, "pos": target.pos, "spell": spell_id})
	Recorder.cast_mark(self, e)
	var before_hit: int = rng.state
	_damage(target, dmg, e)
	Recorder.cast_react("damage", [target.id, dmg, 1 if target.alive else 0], before_hit, rng.state)
	# Some creature bolts also chill or stun.
	if spell.has("effect") and target.alive and Dice.unit(rng) < float(spell.get("effect_chance", 1.0)):
		var before_fx: int = rng.state
		apply_effect(target, spell["effect"], int(spell["effect_ticks"]), int(spell.get("effect_power", 0)), e)
		Recorder.cast_react("effect", [target.id, spell["effect"], int(spell["effect_ticks"]), int(spell.get("effect_power", 0))], before_fx, rng.state)
	return true


## The spells a character may cast (docs/AI.md H2): its class's, then
## those it has learned from scrolls.
func spells_of(e) -> Array:
	var out: Array = Data.CLASSES[e.class_id]["spells"].duplicate()
	for id in e.learned:
		if not out.has(id):
			out.append(id)
	return out


func knows(e, spell_id: String) -> bool:
	return Data.CLASSES[e.class_id]["spells"].has(spell_id) or e.learned.has(spell_id)


## Whether a hold lets `e` cast `spell` (H2): nothing that blocks casting,
## or the spell works through holds and cures every one that does.
func _may_cast_held(e, spell: Dictionary) -> bool:
	for effect in e.effects:
		if Data.EFFECTS[effect]["blocks"].has("cast"):
			if not spell.get("through_hold", false) or not spell.get("cures", []).has(effect):
				return false
	return true


## Ends each of `effects` that `target` has, as running out would
## (paralysis leaves it steadied, so it cannot be paralysed again at once).
## Returns how many ended.
func cure(target, effects: Array) -> int:
	var ended := 0
	for effect in effects:
		if not target.effects.has(effect):
			continue
		target.effects.erase(effect)
		target.effect_power.erase(effect)
		target.effect_source.erase(effect)
		if _heard():
			_emit("effect_end", {"pos": target.pos, "effect": effect, "target": target.display_name, "on_player": target.kind == "player", "target_id": target.id})
		if effect == "paralysed":
			target.effects["steadied"] = _due(target, Data.STEADIED_TICKS)
		ended += 1
	return ended


## A mana spell that cures (H2): on a friend in reach and sight, else the
## caster. Refused, spending nothing, when there is nothing to cure and
## (for one that also heals) nothing to heal.
func _cast_cure(e, spell_id: String, spell: Dictionary, target_pos: Vector2i) -> bool:
	var t = _friendly_target(e, spell, target_pos)
	if t == null:
		return false
	Recorder.cast_target(self, e, t)
	var cures: Array = spell["cures"]
	var ails := false
	for effect in cures:
		if t.effects.has(effect):
			ails = true
	if not ails and (not spell.has("heal_min") or t.hp >= t.max_hp):
		_tell(e, "Nothing to cure.")
		return false
	_pay_spell(e, spell_id, spell)
	_act_breaks_stillness(e)
	cure(t, cures)
	if spell.has("heal_min"):
		var heal: Vector2i = Combat.spell_range(e, spell, "heal_min", "heal_max")
		_mend(e, t, Dice.between(rng, heal.x, heal.y))
	Combat.try_raise(rng, e, "magic")
	_emit("cure", {"pos": t.pos, "from": e.pos, "spell": spell_id})
	return true


## A warrior's technique (H3): on itself, paid in health and stamina; it
## never kills its user. No Magic practice, so no dice.
func _cast_technique(e, spell_id: String, spell: Dictionary, target_pos: Vector2i = Vector2i(-1, -1)) -> bool:
	# A hold (Pin, SPELLS S4): its target first, a creature only.
	var target = null
	if spell.get("kind", "") == "hold":
		target = _foe_target(e, spell, target_pos)
		if target == null:
			return false
		Recorder.cast_target(self, e, target)
		if spell.get("creatures_only", false) and target.kind != "npc":
			_tell(e, "%s works only on creatures." % spell["name"])
			return false
	if spell.has("heal_pct") and e.hp >= e.max_hp:
		_tell(e, "You are not hurt.")
		return false
	if spell.has("cures"):
		var ails := false
		for effect in spell["cures"]:
			if e.effects.has(effect):
				ails = true
		if not ails:
			_tell(e, "Nothing to shake off.")
			return false
	if target == null and spell.has("effect") and has_effect(e, str(spell["effect"])):
		_tell(e, "%s is already running." % spell["name"])
		return false
	# Some cost stamina only (a spell that heals must not cost health).
	var hp_cost: int = maxi(1, e.max_hp * int(spell["hp_pct"]) / 100) if int(spell.get("hp_pct", 0)) > 0 else 0
	if hp_cost > 0 and e.hp <= hp_cost:
		_tell(e, "You are too hurt.")
		return false
	if e.sta < int(spell["sta"]):
		_tell(e, "You are too tired.")
		return false
	e.hp -= hp_cost
	e.sta -= int(spell["sta"])
	Combat.try_raise(rng, e, "survival", true, true)  # R8b: effort, a quarter of a blow
	e.spell_ready[spell_id] = tick + int(spell["cooldown"])
	_act_breaks_stillness(e)
	if spell.has("cures"):
		cure(e, spell["cures"])
	if target != null:
		_cast_effect(e, target, str(spell["effect"]), int(spell["ticks"]), 0)
		var before_hit: int = rng.state
		_damage(target, 0, e, true)
		Recorder.cast_react("damage", [target.id, 0, 1 if target.alive else 0], before_hit, rng.state)
	elif spell.has("effect"):
		_cast_effect(e, e, str(spell["effect"]), int(spell["ticks"]), 0)
	if spell.has("heal_pct"):
		_mend(e, e, maxi(1, e.max_hp * int(spell["heal_pct"]) / 100))
	if spell.has("next_blow"):
		e.next_blow = {"what": str(spell["next_blow"]), "left": 1, "until": tick + int(spell["ticks"])}
		Recorder.cast_react("next_blow", [e.id, str(spell["next_blow"]), tick + int(spell["ticks"])], rng.state, rng.state)
	_emit("technique", {"pos": e.pos, "spell": spell_id, "hp": hp_cost})
	return true


## Whether `e`'s next blow or shot is readied as `what` (SPELLS S4) and
## still in time; a stale one is dropped.
func next_blow_is(e, what: String) -> bool:
	if e.next_blow.is_empty():
		return false
	if tick > int(e.next_blow.get("until", 0)) or int(e.next_blow.get("left", 0)) <= 0:
		e.next_blow = {}
		return false
	return str(e.next_blow.get("what", "")) == what


## A readied blow spent.
func _spend_next_blow(e) -> void:
	e.next_blow["left"] = int(e.next_blow.get("left", 1)) - 1
	if int(e.next_blow["left"]) <= 0:
		e.next_blow = {}


## Someone `a` may help with a spell (docs/AI.md H1): itself, or a living
## character of the same side, the Ember Host and renegades counting as one
## (owner, 2026-12-01: they may also team up). The Concord helps only the
## Concord. Never a ghost, the dead or a creature.
func friend(a, b) -> bool:
	if b == null or not b.alive or b.ghost or not is_character(b):
		return false
	if a == b or a.side == b.side:
		return true
	return a.side in ["host", "unsworn"] and b.side in ["host", "unsworn"]


## Whom a friendly spell cast at `target_pos` lands on: a friend standing
## there (other than the caster) within the spell's reach and in sight;
## otherwise the caster. null when that friend is out of reach or sight
## (the cast is refused).
func _friendly_target(e, spell: Dictionary, target_pos: Vector2i):
	var t = entity_at(target_pos)
	if t == null or t == e or not spell.get("friendly", false) or not friend(e, t):
		return e
	if distance(e.pos, t.pos) > int(spell.get("reach", 6)):
		_tell(e, "Too far away.")
		return null
	if not has_los(e.pos, t.pos):
		_tell(e, "You cannot see them.")
		return null
	return t


## Heals `t` by `amount`, cast by `e`. Healing another draws the threat of
## whoever is fighting it onto the healer (H1).
func _mend(e, t, amount: int) -> void:
	t.hp = mini(t.max_hp, t.hp + amount)
	if _heard():
		_emit("heal", {"pos": t.pos, "amount": amount, "from": e.pos})
	if t == e:
		return
	Memory.note(t, e.id, 15)
	var drawn: int = amount * 100 * Data.THREAT_HEAL_PCT / 100
	Recorder.cast_react("memory_note", [t.id, e.id, 15], rng.state, rng.state)
	Recorder.cast_react("threat_drawn", [e.id, t.id, drawn], rng.state, rng.state)
	for id in entities:
		var c = entities[id]
		if c.kind == "npc" and c.alive and c.threat.has(t.id):
			c.threat[e.id] = int(c.threat.get(e.id, 0)) + drawn
	if t.kind == "player":
		_tell(t, "%s mends you (+%d)." % [e.display_name, amount])


func use_item(e, item_id: String) -> bool:
	if not Recorder.on:
		return _use_item(e, item_id)
	var dice_before: int = rng.state
	var before: String = Recorder.use_state(self, e)
	var ok: bool = _use_item(e, item_id)
	Recorder.use_line(self, dice_before, item_id, before, ok, e)
	return ok


func _use_item(e, item_id: String) -> bool:
	if not e.alive or int(e.inventory.get(item_id, 0)) <= 0 or not Data.ITEMS.has(item_id):
		return false
	var item: Dictionary = Data.ITEMS[item_id]
	# Gear is worn and thrown weapons are thrown (R), not used up here.
	if item.has("slot") or item.get("throw", false) or tick < e.item_at:
		return false
	if item.has("teaches"):
		return _read_scroll(e, item_id, item)
	e.item_at = _after(e, e.item_at, ITEM_DELAY)
	_take(e, item_id)
	if item.has("heal"):
		e.hp = mini(e.max_hp, e.hp + int(item["heal"]))
		if _heard():
			_emit("heal", {"pos": e.pos, "amount": item["heal"]})
	if item.has("mana"):
		e.mana = mini(e.max_mana, e.mana + int(item["mana"]))
		_tell(e, "You recover %d mana." % int(item["mana"]))
	if item.has("stamina"):
		e.sta = mini(e.max_sta, e.sta + int(item["stamina"]))
	for cured in item.get("cures", []):
		if e.effects.has(cured):
			e.effects.erase(cured)
			e.effect_power.erase(cured)
			_tell(e, "The %s is gone." % str(Data.EFFECTS[cured]["name"]).to_lower())
	if item.has("effect"):
		apply_effect(e, str(item["effect"]), int(item.get("effect_ticks", 600)))
		_tell(e, "You feel %s." % str(Data.EFFECTS[str(item["effect"])]["name"]).to_lower())
	return true


## Reading a scroll teaches its spell (H2), and uses the scroll up. Refused,
## keeping it, for a class the spell's "who" leaves out (ITEMS I7, SPELLS
## S0), a class with no mana, under the spell's gate, or when it is known.
func _read_scroll(e, item_id: String, item: Dictionary) -> bool:
	var spell_id: String = item["teaches"]
	var spell: Dictionary = Data.SPELLS[spell_id]
	if not Combat.spell_classes(spell_id).has(e.class_id):
		_tell(e, "A %s cannot learn this." % str(Data.CLASSES[e.class_id]["name"]).to_lower())
		return false
	if int(Data.CLASSES[e.class_id]["mana_gain"]) == 0:
		_tell(e, "You have no gift for magic.")
		return false
	if not Combat.meets_gate(e, spell_id):
		_tell(e, "You need %s to learn %s." % [Combat.gate_text(spell), spell["name"]])
		return false
	if knows(e, spell_id):
		_tell(e, "You know %s already." % spell["name"])
		return false
	e.item_at = _after(e, e.item_at, ITEM_DELAY)
	e.learned.append(spell_id)
	_take(e, item_id)
	_tell(e, "You learn %s." % spell["name"])
	return true


## Buys one item from the vendor the entity is facing.
func try_buy(e, item_id: String) -> bool:
	if not serves(e):
		return false
	var target = entity_at(e.pos + e.heading)
	if target == null or not target.vendor or not Data.ITEMS.has(item_id):
		_emit("info", {"text": "There is nobody to trade with here."})
		return false
	if not shop_list(e).has(item_id):
		_emit("info", {"text": "This merchant does not sell that."})
		return false
	var item: Dictionary = Data.ITEMS[item_id]
	var count: int = int(item.get("bundle", 1))
	var price: int = Combat.buy_price(e, item_id) * count
	if e.gold < price:
		_emit("info", {"text": "You need %d gold for a %s." % [price, item["name"]]})
		return false
	if not add_item(e, item_id, count):
		_emit("info", {"text": "Your bag is full."})
		return false
	e.gold -= price
	_emit("info", {"text": "You buy a %s for %d gold." % [item["name"], price]})
	return true


## Sells one item to the vendor the entity is facing, for about half its price.
func try_sell(e, item_id: String) -> bool:
	if not serves(e):
		return false
	if not facing_vendor(e) or int(e.inventory.get(item_id, 0)) <= 0:
		return false
	var item: Dictionary = Data.ITEMS[item_id]
	if item.get("no_sell", false):
		_emit("info", {"text": "The merchant does not buy those."})
		return false
	var value: int = Combat.sell_price(e, item_id)
	_take(e, item_id)
	e.gold += value
	_emit("info", {"text": "You sell a %s for %d gold." % [item["name"], value]})
	return true


func facing_vendor(e) -> bool:
	var target = entity_at(e.pos + e.heading)
	return target != null and target.alive and target.vendor


## Adds to the bag. Fails when a new stack is needed and the bag is full.
func add_item(e, item_id: String, count: int = 1) -> bool:
	if not e.inventory.has(item_id) and e.inventory.size() >= Data.MAX_STACKS:
		return false
	e.inventory[item_id] = int(e.inventory.get(item_id, 0)) + count
	return true


func _take(e, item_id: String) -> void:
	var left: int = int(e.inventory.get(item_id, 0)) - 1
	if left > 0:
		e.inventory[item_id] = left
	else:
		e.inventory.erase(item_id)


# --- gathering and crafting ------------------------------------------------

## Works the tile the entity faces: chops a tree, mines a rock or fishes.
func try_gather(e) -> bool:
	return Crafts.try_gather(self, e)


func facing_crafter(e) -> bool:
	return Crafts.facing_crafter(self, e)


## Forges an item at the smith the entity is facing.
func craft(e, item_id: String) -> bool:
	return Crafts.craft(self, e, item_id)


## The trade of the artisan the character faces ("" when none).
func crafter_trade(e) -> String:
	return Crafts.crafter_trade(self, e)


# --- bestiary --------------------------------------------------------------

func _record_kill(killer, creature) -> int:
	return Quests._record_kill(self, killer, creature)


# --- quests ----------------------------------------------------------------

## True when the character the entity faces still has a quest to give or collect.
func has_quest_for(e) -> bool:
	return Quests.has_quest_for(self, e)


func quest_progress(e, qid: String) -> int:
	return Quests.quest_progress(self, e, qid)


## Talks to the character the entity faces: takes, checks or hands in a quest.
func talk(e) -> bool:
	return Quests.talk(self, e)


## Gold the healer asks to mend a character: one per two points of health
## missing (docs/WORLD.md 2.4).
static func heal_price(e) -> int:
	return Quests.heal_price(e)


## What the vendor the character faces sells: its own list (a stable
## master's horses), or this town's merchant list.
func shop_list(e = null) -> Array:
	return Quests.shop_list(self, e)


## The land ships go by (docs/MAPS.md 8): a walled city's districts lie on
## the land round the city (the area whose "city" gates lead into them),
## so Thornhold's harbour is a Mainland harbour. Other landmasses as they are.
static var _sea_lands := {}
static func sea_land(landmass: String) -> String:
	if not landmass.begins_with("city_"):
		return landmass
	if not _sea_lands.has(landmass):
		_sea_lands[landmass] = landmass
		for id in WorldSpec.AREAS:
			var a: Dictionary = WorldSpec.AREAS[id]
			for side in a.get("city", {}):
				if str(WorldSpec.AREAS.get(str(a["city"][side]), {}).get("landmass", "")) == landmass:
					_sea_lands[landmass] = str(a.get("landmass", landmass))
	return str(_sea_lands[landmass])


# --- harbours and ships (sim/travel.gd) -------------------------------------

## Harbours on the other landmass, in the order of the world spec.
func harbours_abroad() -> Array:
	return Travel.harbours_abroad(self)


## Sails to `zone_name` (a harbour town on another landmass), landing at its
## town centre. The first voyage from the Isle ends the newcomer's cap.
func sail(zone_name: String, who = null) -> bool:
	return Travel.sail(self, zone_name, who)


## The harbour master: takes the character to the other landmass. (The
## Isle's harbour master asks for a side and a home town first: Phase C,
## docs/FACTIONS.md 4.)
func _harbour(e, npc) -> bool:
	return Travel._harbour(self, e, npc)


## The harbour master's open question: {"text", "options": [[id, label]]},
## or empty when none is open.
func harbour_question(e = null) -> Dictionary:
	return Travel.harbour_question(self, e)


## Answers the open harbour question with an option id. Choosing a side
## leads to the town question; choosing a town sets the side and sails.
## "later" closes it; the question is asked again next time.
func answer_harbour(option: String, e = null) -> bool:
	return Travel.answer_harbour(self, option, e)


# --- talk, questions and answers (sim/quests.gd) -----------------------------

## Whatever question is open, from the harbour master or anyone else:
## {"speaker", "text", "options": [[id, label]]}, or empty.
func question(e = null) -> Dictionary:
	return Quests.question(self, e)


## Answers the open question. "later" always closes it.
func answer(option: String, e = null) -> bool:
	return Quests.answer(self, option, e)


static func _play_time(ticks: int) -> String:
	return Rules.play_time(ticks)


## Where a renegade who left `side` asks its pardon (the keeper that
## pardons that side, in its town).
static func pardon_place(side: String) -> String:
	return "at the Ember Confessor in Cinderfall" if side == "host" else "at the Dawn Shrine in Thornhold"


## Who speaks for the pardon of `side`.
static func pardon_keeper(side: String) -> String:
	return "Ember Confessor" if side == "host" else "Keeper"


# --- the player's team (docs/AI.md T5; the rules are in sim/ai/group.gd) ---

## Wait here (true) or Follow me (false) for the whole team. False when the
## player is in no team.
func set_team_hold(on: bool, e = null) -> bool:
	return Group.set_team_hold(self, on, e)


## Where each member in the player's zone was told to wait (FIXES F3), or
## forgotten on Follow me: e.mind["hold_at"].
func _mark_hold(g: Dictionary, on: bool) -> void:
	Group._mark_hold(self, g, on)


## Leave the team. The rest stay together if two or more are left.
func leave_team(e = null) -> bool:
	return Group.leave_team(self, e)


## The player's team for the team window, leader first: one Dictionary per
## member (name, level, class, health, mana, zone when elsewhere, leader,
## is the player). Empty when the player is in no team.
func team_rows(e = null) -> Array:
	return Group.team_rows(self, e)


## The living adventurer on a tile next to `e` (not at a diagonal), a
## teammate first, then the lower id; null if none.
func _adventurer_beside(e):
	return Group._adventurer_beside(self, e)


## Y: takes up an adventurer's invitation (docs/AI.md T3): the player leads
## a new team, or the adventurer joins the player's. False when there is
## none, it lapsed, or the one who asked is gone or taken.
func accept_invite(e = null) -> bool:
	return Group.accept_invite(self, e)


# --- armies (docs/FACTIONS.md 5) ---------------------------------------------

static func npc_name_for(army_id: String) -> String:
	return Armies.npc_name_for(army_id)


static func rank_title(army_id: String, r: int) -> String:
	return Armies.rank_title(army_id, r)


## The rank a character's kills give in an army (0: not enough).
static func rank_for_kills(e, army_id: String) -> int:
	return Armies.rank_for_kills(e, army_id)


## Talking to an army's recruiter: join, ask for promotion, collect gear or leave.
func _recruiter(e, npc, army_id: String) -> bool:
	return Armies._recruiter(self, e, npc, army_id)


## The faction gear a member is owed and does not hold: the armour and the
## weapon of the highest tier its rank allows.
static func gear_due(e) -> Array:
	return Armies.gear_due(e)


## Hands over owed gear; a new tier replaces the old one. Needs bag room.
func hand_gear(e) -> bool:
	return Armies.hand_gear(self, e)


func join_army(e, army_id: String) -> bool:
	return Armies.join_army(self, e, army_id)


## Leaving the Dawn Guard is free; leaving the Ember Host costs the renounce
## price and makes you Unsworn (FACTIONS 12.6). The gear cannot be worn.
func leave_army(e) -> bool:
	return Armies.leave_army(self, e)


## The wait for a pardon: PARDON_TICKS, plus PARDON_PER_KILL for each Concord
## soldier killed since renouncing, capped.
static func pardon_wait(e) -> int:
	return Armies.pardon_wait(e)


## Changing side: the change counts.
static func _change_side(e, to: String) -> void:
	e.side_changes += 1
	e.side = to


## Concord to Unsworn, at the Free Speaker in Eldergrove.
func renounce(e) -> bool:
	return Armies.renounce(self, e)


func pay_pardon(e) -> bool:
	return Armies.pay_pardon(self, e)


## A renegade back to the faction it left, once the wait is over (FACTIONS
## 11): its old wallet is still there; its army rank is not.
func pardon(e) -> bool:
	return Armies.pardon(self, e)


## Striking your own faction turns you renegade (FACTIONS 11): out of the
## faction and its army, its wallet left behind; its guards turn on you and
## its towns will not serve you. The way back is a pardon.
func _turn_renegade(e) -> void:
	Armies._turn_renegade(self, e)


# --- the quest tracker and the bestiary (sim/quests.gd) ---------------------

## The nearest priest or healer: in this zone if there is one, otherwise
## the first zone on this landmass that has one. {"zone", "pos"} or empty.
func nearest_priest(e = null) -> Dictionary:
	return Quests.nearest_priest(self, e)


## The quest the card follows: the last one taken that is still open.
func tracked_quest(e) -> String:
	return Quests.tracked_quest(self, e)


## Where a quest sends the character next: the creature or person it
## names, the ore for a fetch, or back to whoever gave it once done.
func quest_goal(e, qid: String) -> Dictionary:
	return Quests.quest_goal(self, e, qid)


## The tile in the current map to head for to reach zone `goal`: the nearest
## way out on the shortest route there, or the harbour master when only a
## ship gets there. (-1, -1) when there is no way.
## `from`: where to measure from (the player's tile unless given).
func way_toward(goal: String, from: Vector2i = Vector2i(-99999, -99999)) -> Vector2i:
	return Quests.way_toward(self, goal, from)


func _count_kill(e, template: String) -> void:
	Quests._count_kill(self, e, template)


# --- ground loot -----------------------------------------------------------

## Adds items and/or gold to the pile on a tile and refreshes its lifetime.
func drop_on_ground(at: Vector2i, item_id: String, count: int, gold: int) -> void:
	if (item_id == "" or count <= 0) and gold <= 0:
		return
	if Recorder.collecting:
		Recorder.deposits.append("%s,%d,%d" % [item_id if count > 0 else "", count if item_id != "" else 0, maxi(gold, 0)])
	if not ground.has(at):
		Senses.piles_changed(self)
	var pile: Dictionary = ground.get(at, {"items": {}, "gold": 0})
	if item_id != "" and count > 0:
		pile["items"][item_id] = int(pile["items"].get(item_id, 0)) + count
	pile["gold"] = int(pile["gold"]) + maxi(gold, 0)
	# A death bag stays until picked up; other piles fade after a while.
	pile["expires"] = -1 if pile.get("bag", false) else tick + LOOT_TICKS
	ground[at] = pile


## The piles whose time is up are gone.
func _sweep_ground() -> void:
	var before: String = Recorder.ground_state(self) if Recorder.on else ""
	var changed := false
	for at in ground.keys():
		if int(ground[at]["expires"]) >= 0 and int(ground[at]["expires"]) <= tick:
			ground.erase(at)
			changed = true
	if changed and Recorder.on:
		Recorder.sweep_line(self, before)


## True when the pile at `at` is still someone else's kill.
func loot_owned_by_other(e, at: Vector2i) -> bool:
	var pile: Dictionary = ground.get(at, {})
	var other: bool = int(pile.get("owner", -1)) >= 0 and int(pile["owner"]) != e.id and tick < int(pile.get("owned_until", 0))
	if Recorder.on and pile.has("owner"):
		Recorder.owned_line(self, e, at, other)
	return other


## Picks up everything on the entity's own tile. Items that do not fit stay.
func try_pickup(e) -> bool:
	if not e.alive or not ground.has(e.pos):
		return false
	if loot_owned_by_other(e, e.pos):
		_tell(e, "That is someone else's kill; leave it to them for now.")
		return false
	var pile: Dictionary = ground[e.pos]
	var got: Array[String] = []
	if int(pile["gold"]) > 0:
		e.gold += int(pile["gold"])
		got.append("%d gold" % int(pile["gold"]))
		pile["gold"] = 0
	var left_behind := false
	for item_id in pile["items"].keys():
		var count: int = int(pile["items"][item_id])
		if add_item(e, item_id, count):
			pile["items"].erase(item_id)
			var label: String = Data.ITEMS[item_id]["name"]
			got.append(label if count == 1 else "%s x%d" % [label, count])
		else:
			left_behind = true
	if pile["items"].is_empty():
		ground.erase(e.pos)
	if not got.is_empty():
		_tell(e, "You pick up: %s." % ", ".join(got))
	if left_behind:
		_tell(e, "Your bag is full.")
	return not got.is_empty()


# --- bank ------------------------------------------------------------------
## The rules are in sim/bank.gd; these forward to it (docs/SPLIT.md W1).

func facing_banker(e) -> bool:
	return Bank.facing_banker(self, e)


## Moves one item from the bag into the vault.
func deposit(e, item_id: String) -> bool:
	return Bank.deposit(self, e, item_id)


## Moves one item from the vault into the bag.
func withdraw(e, item_id: String) -> bool:
	return Bank.withdraw(self, e, item_id)


func deposit_gold(e, amount: int) -> bool:
	return Bank.deposit_gold(self, e, amount)


func withdraw_gold(e, amount: int) -> bool:
	return Bank.withdraw_gold(self, e, amount)


# --- items worn and used ---------------------------------------------------

## Uses a consumable or equips a piece of gear, whichever the item is.
func activate_item(e, item_id: String) -> bool:
	if not Data.ITEMS.has(item_id):
		return false
	if Data.ITEMS[item_id].has("slot"):
		return equip(e, item_id)
	return use_item(e, item_id)


func equip(e, item_id: String) -> bool:
	if not e.alive or int(e.inventory.get(item_id, 0)) <= 0:
		return false
	var item: Dictionary = Data.ITEMS[item_id]
	if not item.has("slot"):
		return false
	if not Combat.can_use(e, item_id):
		_tell(e, "A %s cannot use a %s." % [Data.CLASSES[e.class_id]["name"], item["name"].to_lower()])
		return false
	if not Combat.army_allows(e, item_id):
		_emit("info", {"text": "Only %s of %s may wear the %s." % [
			Data.RANKS[item["army"]][int(item["rank"]) - 1] + "s and above", Data.ARMIES[item["army"]]["name"], item["name"]]})
		return false
	if is_character(e) and e.level < int(item.get("level", 1)):
		_tell(e, "You need level %d to use a %s." % [int(item["level"]), item["name"].to_lower()])
		return false
	var slot: String = item["slot"]
	var old: String = e.equipment.get(slot, "")
	_take(e, item_id)
	if old != "" and not add_item(e, old):
		add_item(e, item_id)
		_tell(e, "Your bag is full.")
		return false
	e.equipment[slot] = item_id
	Combat.refresh_worn(e)
	_tell(e, "You equip the %s." % item["name"])
	return true


func unequip(e, slot: String) -> bool:
	if not e.alive or not e.equipment.has(slot):
		return false
	var item_id: String = e.equipment[slot]
	if not add_item(e, item_id):
		_tell(e, "Your bag is full.")
		return false
	e.equipment.erase(slot)
	Combat.refresh_worn(e)
	_tell(e, "You remove the %s." % Data.ITEMS[item_id]["name"])
	return true


# --- who may harm whom (the law, below) ------------------------------------

func _can_harm(a, b) -> bool:
	if a.id == b.id:
		return false
	var ca: bool = is_character(a)
	var cb: bool = is_character(b)
	if ca and cb:
		# Characters at war (P5, PEOPLE 6.6): never on the Isle nor as a
		# ghost; the Concord only strikes the other side; the Unsworn and the
		# Host strike anyone. Towns keep their law (`peaceful`).
		if a.ghost or b.ghost or map.beginner():
			return false
		# A player under level 10 is safe from every character, on any map
		# (FACTIONS 12.8, SERVER.md 6.7); creatures still strike.
		if b.kind == "player" and b.level < Rules.PLAYER_FLOOR:
			return false
		# Safe mode off: you may strike anyone, your own included (and become
		# a renegade for it, FACTIONS 11).
		if a.kind == "player" and not a.safe_mode:
			return true
		# Teammates never (docs/AI.md T1).
		if Group.mates(a, b):
			return false
		var ga: String = side_group(a.side)
		var gb: String = side_group(b.side)
		if ga == "renegade":
			return true
		# The Ember Host's adventurers hunt each other too: its rank is built
		# on kills of anyone (FACTIONS 12.3), so a Host adventurer strikes
		# any character that is not a teammate. A Host player is still
		# bound by safe mode, as before.
		if ga == "host" and a.kind == "adventurer":
			return gb != ""
		return gb != "" and gb != ga
	if not ca and not cb:
		# Soldiers of opposite sides fight each other; creatures do not.
		return a.faction != "" and b.faction != "" and enemies(a, b)
	var npc = b if ca else a
	var pc = a if ca else b
	# IAO's claim: a creature someone of your side is fighting is theirs.
	if ca and npc.faction == "" and _claimed_by_other(npc, pc):
		return false
	if npc.faction != "":
		# Soldiers fight the other side only. An Unsworn may still strike a
		# soldier of the Host, its own side, out in the open (FACTIONS 2).
		return enemies(npc, pc) or (ca and pc.kind == "player" and not pc.safe_mode)
	return npc.hostile


# --- sides and the law (docs/FACTIONS.md) ------------------------------------

## "concord" or "host" (the Unsworn count with the Host), or "".
static func side_group(side_id: String) -> String:
	return Rules.side_group(side_id)


static func _group_of(e) -> String:
	return Rules.group_of(e)


## Whether two entities are on opposite sides.
static func enemies(a, b) -> bool:
	return Rules.enemies(a, b)


## Whether a creature means to attack `target`: beasts always, soldiers
## only the other side.
func hostile_to(e, target) -> bool:
	if e.kind != "npc" or not e.alive or target == null or target == e or not target.alive:
		return false
	if e.faction != "":
		return enemies(e, target)
	# Creatures fight characters, not each other nor soldiers.
	return e.hostile and is_character(target)


## A town of the other side: its guards fight you and nobody serves you.
func enemy_town(e) -> bool:
	return map.side in ["concord", "host"] and side_group(e.side) != map.side


## No fighting where either stands in a town, except a side's town where
## its own people and their enemies meet (FACTIONS 3).
func peaceful(a, b) -> bool:
	if not (map.is_safe(a.pos) or map.is_safe(b.pos)):
		return false
	# Inside a city nobody fights a person, whatever the side (FACTIONS 12.1).
	if is_character(a) and is_character(b):
		return true
	if map.side in ["concord", "host"]:
		return not enemies(a, b)
	return true


## Whether the townsfolk here will deal with the character; says why not.
func serves(e) -> bool:
	if e.ghost:
		_emit("info", {"text": "The living cannot hear you. Find a priest."})
		return false
	if enemy_town(e):
		_emit("info", {"text": "\"We don't deal with your kind here.\""})
		return false
	return true


## `no_hit`: a hostile act with no blow (a hold, SPELLS S1): every rule of
## being struck applies, but no hit is shown.
func _damage(target, dmg: int, source, no_hit := false, weapon := "") -> void:
	var rec_t := ""
	var rec_s := ""
	var rec_dice := 0
	var rec_dmg := dmg
	var rec_owner := false
	if Recorder.on:
		rec_t = Recorder.effect_state(self, target)
		rec_s = Recorder.effect_state(self, source) if source != target else ""
		rec_dice = rng.state
		var claimant = entities.get(target.claimed_by)
		rec_owner = claimant != null and claimant.alive
	wake(target)
	if source != target:
		# The first blow from hiding hits harder (PLAN 7.9).
		if source.ambush and dmg > 0:
			dmg = int(dmg * Data.AMBUSH_MULTIPLIER)
			_tell(source, "You strike from hiding!")
		source.ambush = false
		source.last_fight = tick
		target.last_fight = tick
		if target.meditating or (target.hidden and not target.effects.has("veiled")) or target.gate_at > 0:
			_still_broken(target, "hit")
	if source.kind == "player" and target.kind == "npc" and target.first_blow_tick < 0:
		target.first_blow_tick = tick
	if target.kind == "player" and source.kind == "npc":
		source.hurt_player = true
	if source != target:
		# Threat on the one hit (PEOPLE 6.2), and the first character to strike
		# a creature claims it (6.4).
		# Striking a soldier of your own side costs reputation (FACTIONS 8)
		# and, for one of a faction, makes a renegade (FACTIONS 11).
		if is_character(source) and target.faction != "" and side_group(target.faction) == side_group(source.side):
			if Recorder.on:
				Recorder.react("reputation", [source.id, -5], rng.state)
			Events.change_reputation(self, source, -5)
			if Recorder.on:
				Recorder.react("renegade", [source.id], rng.state)
			_turn_renegade(source)
		elif is_character(source) and is_character(target) and source.side == "concord" and target.side == "concord":
			if Recorder.on:
				Recorder.react("renegade", [source.id], rng.state)
			_turn_renegade(source)
		# Striking a teammate (the player, safe mode off): put out of the
		# team, and every member remembers it (docs/AI.md T1).
		if is_character(source) and Group.mates(source, target):
			if Recorder.on:
				Recorder.react("betrayal", [source.id, target.id], rng.state)
			var g = groups.get(source.group)
			Group.leave(self, source, "betrayal")
			if g != null:
				Group.say(self, target, "team_leave_betrayal")
				for id in g["members"]:
					var m = body_by_id(int(id))
					if m != null and m != target:
						Memory.note(m, source.id, -60)
		if is_character(source):
			source.last_hit = target.id
			source.last_hit_tick = tick
		if target.kind == "npc" or (target.kind == "adventurer" and is_character(source)):
			target.threat[source.id] = int(target.threat.get(source.id, 0)) + dmg * 100
		# A character striking an adventurer is remembered (AI A4b).
		if target.kind == "adventurer" and is_character(source):
			if Recorder.on:
				Recorder.react("memory_note", [target.id, source.id, -60], rng.state)
			Memory.note(target, source.id, -60)
		if is_character(source) and target.kind == "npc" and target.faction == "":
			var owner = entities.get(target.claimed_by)
			if owner == null or not owner.alive:
				target.claimed_by = source.id
	target.hp -= dmg
	if _heard() and not no_hit:
		_emit("hit", {
			"pos": target.pos, "amount": dmg,
			"attacker": source.display_name, "target": target.display_name,
			"on_player": target.kind == "player", "target_id": target.id,
			"weapon": weapon,
		})
	if Recorder.on:
		Recorder.damage_line(self, rec_t, rec_s, rec_dice, rec_dmg, no_hit, rec_owner, target, source)
	if target.hp <= 0:
		_kill(target, source)


func _kill(target, killer) -> void:
	if not Recorder.on or target.kind != "npc" or Recorder.collecting:
		_kill_rules(target, killer)
		return
	# A creature's death is recorded whole (docs/ENGINE.md E4b): the bodies
	# before and after, the ground it left and the reactions in order.
	Recorder.collecting = true
	Recorder.deposits = PackedStringArray()
	Recorder.found = PackedStringArray()
	Recorder.pile_owner = -1
	Recorder.owned_until = 0
	var dice_before: int = rng.state
	var pile_before: String = Recorder.pile_state(self, target.pos)
	var dz: Dictionary = zones[map.name]
	var dead_before := "%d,%d" % [dz.get("dead", {}).size(), int(dz.get("dead_next", 1 << 60))]
	var before_t: String = Recorder.effect_state(self, target)
	var same: bool = killer == target
	var before_k: String = "-" if same else Recorder.kill_state(killer)
	var team: Array = []
	if is_character(killer) and killer.group >= 0 and groups.has(killer.group):
		for mid in groups[killer.group]["members"]:
			var m = entities.get(int(mid))
			if m != null and m != killer and m.alive and distance(m.pos, target.pos) <= Data.TEAM_XP_RANGE:
				team.append(m)
	var before_team: Array = []
	for m in team:
		before_team.append(Recorder.kill_state(m))
	var drops: Array = []
	for drop in Data.NPCS[target.template].get("drops", []):
		drops.append([drop[0], drop[1], 1 if str(Data.ITEMS[drop[0]].get("line", "")) in ["signature", "boss"] else 0])
	var creature := JSON.stringify({"respawn": int(Data.NPCS[target.template].get("respawn", NPC_RESPAWN_TICKS)),
		"gold_min": target.gold_min, "gold_max": target.gold_max, "xp": int(target.xp_reward), "drops": drops,
		"bag": ground.has(target.pos) and ground[target.pos].get("bag", false), "faction": target.faction})
	_kill_rules(target, killer)
	Recorder.collecting = false
	var after_team: Array = []
	for m in team:
		after_team.append(Recorder.kill_state(m))
	Recorder.kill_line(self, dice_before, creature, before_t, before_k, "[" + ",".join(PackedStringArray(before_team)) + "]",
		target, "-" if same else Recorder.kill_state(killer), "[" + ",".join(PackedStringArray(after_team)) + "]", pile_before, dead_before)


func _kill_rules(target, killer) -> void:
	target.effects.clear()
	target.effect_power.clear()
	target.effect_source.clear()
	target.gaze = {}
	target.rain = {}
	target.hp = 0
	target.alive = false
	occupancy.erase(target.pos)
	# A carrier drops the Relic where it falls.
	if target.carrying == "relic":
		Events.drop_relic(self, target)
	# Characters killed by characters: the war's points (P5).
	if is_character(target) and is_character(killer) and killer != target:
		_war_points(killer, target)
	if target.kind == "adventurer":
		_adventurer_dies(target, killer)
		return
	if target.mounted != "":
		target.mounted = ""
	target.sailing = false
	if target.kind == "player":
		# Your team guards your bag, then waits for you (docs/AI.md T4).
		if target.group >= 0:
			Group.leader_died(self, target)
		# The player's wait runs in step_begin, from the next tick.
		target.respawn_at = tick + PLAYER_RESPAWN_TICKS
		# Dying on the Isle of First Light costs nothing (IAO's island).
		if map.beginner():
			_emit("death", {"pos": target.pos, "text": "You died. On the Isle of First Light you lose nothing." if map.landmass == "isle" else "You died. In the training grounds you lose nothing."})
			return
		# Off the Isle you walk as a ghost until a priest raises you (IAO).
		target.ghost = true
		target.respawn_at = 0
		# In a free town or one of your side's, nothing is lost. Anywhere else
		# everything carried and worn that is not permanent lies in a bag
		# where you fell, until you come back for it. Gold is never lost
		# (IAO, docs/FACTIONS.md 3).
		if map.is_safe(target.pos) and not enemy_town(target):
			_emit("death", {"pos": target.pos, "text": "You died, but in town you lose nothing. You are a ghost: find a priest."})
			return
		# A Warding Knot in the bag (docs/ITEMS.md I8) saves everything, gold
		# included, once: one breaks and nothing drops.
		for item_id in target.inventory.keys():
			if Data.ITEMS.get(item_id, {}).get("saves_on_death", false):
				_take(target, item_id)
				_emit("death", {"pos": target.pos, "text": "You died. Your %s breaks: you keep everything. You are a ghost: find a priest." % Data.ITEMS[item_id]["name"]})
				return
		var dropped := 0
		for item_id in target.inventory.keys():
			if Data.ITEMS.get(item_id, {}).get("permanent", false):
				continue
			drop_on_ground(target.pos, item_id, int(target.inventory[item_id]), 0)
			dropped += int(target.inventory[item_id])
			target.inventory.erase(item_id)
		for slot in target.equipment.keys():
			var worn: String = target.equipment[slot]
			if Data.ITEMS.get(worn, {}).get("permanent", false):
				continue
			drop_on_ground(target.pos, worn, 1, 0)
			dropped += 1
			target.equipment.erase(slot)
		Combat.refresh_worn(target)
		var gold_line := "your gold is safe"
		if target.gold > 0 and target.gold < Data.GOLD_KEPT_FROM:
			gold_line = "with your %d gold" % target.gold
			drop_on_ground(target.pos, "", 0, target.gold)
			target.gold = 0
		elif target.gold >= Data.GOLD_KEPT_FROM:
			gold_line = "your purse of %d gold is kept" % target.gold
		if ground.has(target.pos):
			ground[target.pos]["bag"] = true
			ground[target.pos]["expires"] = -1
		_emit("death", {"pos": target.pos, "text": "You died. %d things you carried lie in a bag where you fell, %s. You are a ghost: find a priest." % [dropped, gold_line]})
		return
	target.respawn_at = _due(target, int(Data.NPCS[target.template].get("respawn", NPC_RESPAWN_TICKS)))
	_rest_dead(target)
	var gold: int = Dice.between(rng, target.gold_min, target.gold_max)
	# Luck (PLAN 7.9): a little more gold and likelier drops for the killer.
	var luck: int = mini(int(killer.skills.get("luck", 0)), Combat.SKILL_CAP) if is_character(killer) else 0
	gold = int(round(gold * (1.0 + luck * Data.LUCK_GOLD)))
	# Read before the lines below clear them.
	if Recorder.collecting:
		Recorder.note("remember_kill", [target.id, killer.id], rng.state)
	_remember_kill(target, killer)
	target.threat.clear()
	target.target_id = -1
	target.tokens.clear()
	target.claimed_by = -1
	var earned: int = Combat.kill_xp(killer, target) if is_character(killer) else int(target.xp_reward)
	# A team shares a kill evenly (docs/AI.md T2): the killer and every
	# teammate alive here within TEAM_XP_RANGE of the creature; the killer
	# keeps the remainder. No bonus: the creature gives what it always gives.
	var sharers: Array = [killer]
	if is_character(killer) and killer.group >= 0 and groups.has(killer.group):
		for mid in groups[killer.group]["members"]:
			var m = entities.get(int(mid))
			if m != null and m != killer and m.alive and distance(m.pos, target.pos) <= Data.TEAM_XP_RANGE:
				sharers.append(m)
	var share: int = earned / sharers.size()
	earned = share + earned % sharers.size()
	var rec_earned: int = earned
	var text: String = "You killed the %s (+%d xp)." % [target.display_name, earned] if killer.kind == "player" \
		else "The %s falls to %s." % [target.display_name, killer.display_name if is_character(killer) else "the " + killer.display_name]
	var dropped: bool = gold > 0
	drop_on_ground(target.pos, "", 0, gold)
	var found: Array = []
	for drop in Data.NPCS[target.template].get("drops", []):
		if Dice.unit(rng) < float(drop[1]) * (1.0 + luck * Data.LUCK_DROPS):
			drop_on_ground(target.pos, drop[0], 1, 0)
			dropped = true
			if str(Data.ITEMS[drop[0]].get("line", "")) in ["signature", "boss"]:
				found.append(drop[0])
				if Recorder.collecting:
					Recorder.found.append(drop[0])
	if is_character(killer):
		Combat.try_raise(rng, killer, "luck", dropped)
	if dropped:
		text += " It left something on the ground."
		if ground.has(target.pos) and not ground[target.pos].get("bag", false):
			if Recorder.collecting:
				Recorder.pile_owner = killer.id
				Recorder.owned_until = tick + LOOT_OWNED_TICKS
			ground[target.pos]["owner"] = killer.id
			ground[target.pos]["owned_until"] = tick + LOOT_OWNED_TICKS
	_emit("death", {"pos": target.pos, "text": text})
	if killer.kind == "player":
		if Recorder.collecting:
			Recorder.note("count_kill", [killer.id, target.id], rng.state)
			Recorder.note("record_kill", [killer.id, target.id], rng.state)
		_count_kill(killer, target.template)
		earned += _record_kill(killer, target)
		# Found gear is named in the bestiary from its first drop (ITEMS I5).
		var entry: Dictionary = killer.bestiary[target.template]
		for item_id in found:
			if not entry.has("found"):
				entry["found"] = []
			if not entry["found"].has(item_id):
				entry["found"].append(item_id)
		if target.faction != "":
			if Recorder.collecting:
				Recorder.note("faction_points", [killer.id, target.id], rng.state)
			_faction_points(killer, target)
			if side_group(target.faction) == side_group(killer.side):
				if Recorder.collecting:
					Recorder.note("reputation", [killer.id, -25], rng.state)
				Events.change_reputation(self, killer, -25)
			if killer.side == "unsworn" and killer.former_side != "" and side_group(target.faction) == side_group(killer.former_side):
				killer.concord_kills += 1
				if killer.pardon_left > 0:
					killer.pardon_left = mini(Data.PARDON_MAX_TICKS, killer.pardon_left + Data.PARDON_PER_KILL)
	if not is_character(killer):
		return
	if Recorder.collecting and killer.kind == "player":
		Recorder.note("grant_xp", [killer.id, rec_earned], rng.state)
	var levels: int = Combat.grant_xp(killer, earned)
	# The teammates' shares: the level line for whoever levels, and for the
	# player a word of the kill and its quest (no extra dice: no kill line).
	for i in range(1, sharers.size()):
		var m = sharers[i]
		var up: int = Combat.grant_xp(m, share)
		if m.kind == "player":
			_emit("info", {"text": "%s killed the %s (+%d xp)." % [killer.display_name, target.display_name, share]})
			if Recorder.collecting:
				Recorder.note("count_kill", [m.id, target.id], rng.state)
			_count_kill(m, target.template)
			if up > 0:
				_emit("level", {"pos": m.pos, "text": "You reached level %d!" % m.level})
		elif up > 0:
			speak(m, "level")
	if killer.kind == "adventurer":
		if levels > 0:
			speak(killer, "level")
		elif Dice.unit(rng) < 0.15:
			speak(killer, "kill")
		return
	if levels > 0:
		_emit("level", {"pos": killer.pos, "text": "You reached level %d!" % killer.level})


## What the characters near a creature's death remember of each other (AI
## A4b): two friends who both had threat on it (100, one point of damage,
## not the 50 of standing near) +10 each way; the one it was attacking, if
## under 30% health and saved by someone else, +25 for the killer; the one
## who had claimed it, -20 for someone else's kill.
func _remember_kill(target, killer) -> void:
	var fought: Array = []
	for id in target.threat:
		var c = entities.get(int(id))
		if c != null and is_character(c) and int(target.threat[id]) >= 100:
			fought.append(c)
	fought.sort_custom(func(a, b): return a.id < b.id)
	for i in range(fought.size()):
		for j in range(i + 1, fought.size()):
			if friend(fought[i], fought[j]):
				Memory.note(fought[i], fought[j].id, 10)
				Memory.note(fought[j], fought[i].id, 10)
	if not is_character(killer):
		return
	var victim = entities.get(target.target_id) if target.target_id >= 0 else null
	if victim != null and victim != killer and victim.alive and victim.hp * 10 < victim.max_hp * 3:
		Memory.note(victim, killer.id, 25)
	var owner = entities.get(target.claimed_by) if target.claimed_by >= 0 else null
	if owner != null and owner != killer:
		Memory.note(owner, killer.id, -20)


## An adventurer's death (docs/PEOPLE.md 6.7): out in the open it drops all
## it carries and wears but permanent gear, and its purse if under 10,000
## gold, in a bag where it fell. It comes back at its camp after a while,
## restocked from its bank (P2 stands in for the ghost's walk to a priest).
func _adventurer_dies(e, killer = null) -> void:
	speak(e, "died")
	# The level that killed it (docs/FIXES.md F5): its own when nothing else
	# did (a fall, its own spell).
	var level: int = killer.level if killer != null and killer != e else e.level
	e.mind["died_at"] = {"zone": map.name, "level": level, "tick": tick}
	e.respawn_at = _due(e, ADVENTURER_RESPAWN_TICKS)
	# The player's teammate with a living teammate near who knows Revive
	# (SPELLS S3) stays a ghost a while, to be raised; then home as ever.
	if _raiser_near(e) != null:
		e.ghost = true
		e.respawn_at = _due(e, GHOST_WAIT_TICKS)
	_rest_dead(e)
	e.activity = ""
	e.target_id = -1
	if map.is_safe(e.pos) and not enemy_town(e):
		return
	for item_id in e.inventory.keys():
		if not Data.ITEMS.get(item_id, {}).get("permanent", false):
			drop_on_ground(e.pos, item_id, int(e.inventory[item_id]), 0)
			e.inventory.erase(item_id)
	for slot in e.equipment.keys():
		if not Data.ITEMS.get(e.equipment[slot], {}).get("permanent", false):
			drop_on_ground(e.pos, e.equipment[slot], 1, 0)
			e.equipment.erase(slot)
	Combat.refresh_worn(e)
	if e.gold > 0 and e.gold < Data.GOLD_KEPT_FROM:
		drop_on_ground(e.pos, "", 0, e.gold)
		e.gold = 0
	if ground.has(e.pos):
		ground[e.pos]["bag"] = true
		ground[e.pos]["expires"] = -1
	_emit("death", {"pos": e.pos, "text": "%s has died." % e.display_name})


## A soldier's death pays no faction points since FACTIONS 12.
func _faction_points(killer, victim) -> void:
	Armies._faction_points(self, killer, victim)


## A character killed by a character counts in the killer's kill counters
## (FACTIONS 12.3, `Rules.kill_counts`).
func _war_points(killer, victim) -> void:
	Armies._war_points(self, killer, victim)


# --- tick ------------------------------------------------------------------

## One tick of the whole world (docs/PEOPLE.md, Phase M): every zone runs,
## not only the player's, with the same rules, so a fight left behind goes on
## without you and is where you left it when you come back. The world stops
## only when the game is closed.
func step() -> void:
	var t_step: int = Time.get_ticks_usec() if profile else 0
	_step()
	if profile:
		prof["step"] = int(prof.get("step", 0)) + Time.get_ticks_usec() - t_step
		prof["steps"] = int(prof.get("steps", 0)) + 1


func _step() -> void:
	step_begin()
	step_some(-1)


## A tick in parts (the game spreads one tick's zones over the frames until
## the next, so no frame carries the whole world). Tests use step(), which
## runs the same parts in the same order at once.
var _pending: Array = []
## Zone name -> microseconds one step of it takes, a running average (a far zone steps every few ticks).
var zone_us := {}
## A tick is running between step_begin and the end of its zones: what a zone
## does to the world beyond itself waits in its `outbox` (SERVER SV3).
var _ticking := false
## The zones that ran in this tick, in order.
var _ran: Array = []


## What the zones that ran this tick left for the world, applied in the order
## they ran: their events join `events`, events for players of other zones are
## delivered, bodies that crossed an exit arrive (SERVER SV3).
func _apply_outboxes() -> void:
	for zone_name in _ran:
		var z = zones.get(zone_name)
		if z == null:
			continue
		events.append_array(z["events"])
		z["events"] = []
		var box: Array = z["outbox"]
		z["outbox"] = []
		for it in box:
			match str(it["k"]):
				"hear":
					var pl = players.get(int(it["player"]))
					if pl != null:
						_hear(pl, it["data"])
				"travel":
					var body = it["body"]
					if body.alive or body.ghost:
						_travel_now(str(it["zone"]), it["at"], body)
	_ran = []


func mid_tick() -> bool:
	return not _pending.is_empty()


func step_begin() -> void:
	if mid_tick():
		step_some(-1)
	tick += 1
	_turns_open = true
	# Each player's own settling, in order of id (SERVER SV2): the pardon's
	# wait counts play time, a respawn can change zone so it is settled before
	# the loop (a zone step cannot move a body to a zone the order was worked
	# out without: that waits for SV3's queue), a ghost waits for a priest,
	# and the Homeward Gate takes its caster home when the count is out.
	var ids: Array = players.keys()
	ids.sort()
	for id in ids:
		var pl = players[id]
		if pl.pardon_left > 0:
			pl.pardon_left -= 1
			if pl.pardon_left == 0:
				_emit("info", {"text": "Your pardon is ready %s." % pardon_place(pl.former_side), "to": pl.id})
		if not pl.alive and not pl.ghost:
			if map.name != pl.zone:
				_use_zone(pl.zone)
			_tick_respawn(pl)
		if pl.gate_at > 0 and tick >= pl.gate_at:
			if map.name != pl.zone:
				_use_zone(pl.zone)
			_gate_home(pl)
	_settle_zone()
	_ran = []
	_pending = _zone_order()
	_ticking = true


## The zones the players are in, in order of player id, each once.
func player_zones() -> Array:
	var out: Array = []
	var ids: Array = players.keys()
	ids.sort()
	for id in ids:
		var z: String = players[id].zone
		if zones.has(z) and not out.has(z):
			out.append(z)
	return out


## The tick's zones, the players' first, then the zones their exits lead
## to, then the rest in their usual order (docs/SPEED.md S1): a key press
## waits for no other zone. With nobody connected there are no first zones:
## every zone is far (and in outline, when that is on).
func _zone_order() -> Array:
	if not Recorder.on or not Recorder.zorder_wanted(tick):
		return _zone_order_rules()
	var before_key: String = _tier_key
	var before_far := {}
	for z in zones:
		before_far[z] = int(zones[z].get("far_since", -1))
	var inputs: String = Recorder.zorder_in(self)
	var order: Array = _zone_order_rules()
	Recorder.zorder_line(self, inputs, before_key, order, before_far)
	return order


func _zone_order_rules() -> Array:
	var order: Array = []
	if players.is_empty() and not zones.has(map.name):
		return zones.keys()
	_work_tiers()
	var seen := {}
	var homes: Array = player_zones()
	for z in homes:
		seen[z] = true
		order.append(z)
	for z in homes:
		for at in zones[z]["map"].exits:
			var to: String = str(zones[z]["map"].exits[at]["to"])
			if zones.has(to) and not seen.has(to):
				seen[to] = true
				order.append(to)
	# The rest: near ones every tick, far ones (tier 1) every FAR_EVERY ticks,
	# a quarter of them each tick, by their place in a fixed list (S5).
	for i in _far_order.size():
		var z: String = _far_order[i]
		if seen.has(z) or not zones.has(z):
			continue
		var tier: int = int(zones[z].get("tier", 0))
		if tier == 2 or (tier == 1 and (tick + i) % Data.FAR_EVERY != 0):
			continue
		order.append(z)
	return order


## Each zone's tier (docs/SPEED.md S5): 0 within NEAR_EXITS exits of any
## player's zone, 1 for the rest. Worked out again when a player changes
## zone or zones are added. With `far` off, every zone is tier 0.
func _work_tiers() -> void:
	var homes: Array = player_zones()
	var held: Array = Events.zones_of(self) if events_on else []
	var key: String = "%s|%d|%s|%s|%s" % [",".join(homes), zones.size(), ",".join(held), far_zones, outline_on]
	if key == _tier_key:
		return
	_tier_key = key
	_tier_zone = homes[0] if not homes.is_empty() else ""
	_tier_n = zones.size()
	_far_order = zones.keys()
	var dist := {}
	var frontier: Array = []
	for hz in homes:
		dist[hz] = 0
		frontier.append(hz)
	while not frontier.is_empty():
		var z: String = frontier.pop_front()
		if int(dist[z]) >= Data.OUTLINE_EXITS:
			continue
		for at in zones[z]["map"].exits:
			var to: String = str(zones[z]["map"].exits[at]["to"])
			if zones.has(to) and not dist.has(to):
				dist[to] = int(dist[z]) + 1
				frontier.append(to)
	var home: String = map.name
	for z in zones:
		var d: int = int(dist.get(z, 1 << 20))
		var tier := 0
		if far_zones and d > Data.NEAR_EXITS:
			tier = 1
		if outline_on and d >= Data.OUTLINE_EXITS and not held.has(z):
			tier = 2
		var was = zones[z].get("tier")
		zones[z]["tier"] = tier
		# In outline from its first tiers (S7b): caught up from now on.
		if tier == 2 and not zones[z].has("as_of"):
			zones[z]["as_of"] = tick
			zones[z]["due"] = tick + Outline.MAX_STALE
		# Far since when (S7c: a zone far for sleep_after ticks may sleep).
		if tier == 2 and (was == null or int(was) != 2):
			zones[z]["far_since"] = tick
		# Into outline and out of it (S7); a zone's first tiers are no change.
		if was != null and (int(was) == 2) != (tier == 2):
			if Recorder.zo_on:
				Recorder.zo_changes[z] = 1 if tier == 2 else 2
			_use_zone(z)
			if tier == 2:
				Outline.enter(self)
			else:
				Outline.catch_up(self, tick)
				Outline.leave(self)
	_use_zone(home)
	if zones.has(map.name):
		_zone_step = Data.FAR_EVERY if int(zones[map.name].get("tier", 0)) == 1 else 1


## Steps the tick's remaining zones until `budget_us` microseconds are used
## (-1: all of them), then finishes the tick when none are left. Always
## leaves the player's zone in use. True when the tick is complete.
func step_some(budget_us: int) -> bool:
	var home_zone: String = map.name
	var start: int = Time.get_ticks_usec()
	while not _pending.is_empty():
		var zone_name: String = _pending.pop_front()
		if zones.has(zone_name):
			var tz: int = Time.get_ticks_usec()
			_use_zone(zone_name)
			_ran.append(zone_name)
			_step_zone()
			var dz: int = Time.get_ticks_usec() - tz
			# Always kept (two clock reads a zone step): what the server's load line shows per zone, a running average of its steps.
			zone_us[zone_name] = (int(zone_us[zone_name]) * 7 + dz) / 8 if zone_us.has(zone_name) else dz
			if profile:
				# The player's zone on its own line (docs/SPEED.md S0): it must
				# stay under 2 ms a tick.
				if _zone_has_player(zone_name):
					prof["zone_player"] = int(prof.get("zone_player", 0)) + dz
				if dz > int(prof.get("zone_max", 0)):
					prof["zone_max"] = dz
					prof["zone_max_name"] = zone_name
		if budget_us >= 0 and Time.get_ticks_usec() - start >= budget_us:
			break
	if _pending.is_empty():
		# Every body has had its turn: what follows runs "after" them all.
		_turns_open = false
		_ticking = false
		_apply_outboxes()
		# Zones in outline do not run (S7b): each is caught up when due (a
		# session there ends, or it has waited MAX_STALE).
		rng = world_dice
		var t_outline: int = Time.get_ticks_usec() if profile else 0
		for oz in _far_order:
			if zones.has(oz) and int(zones[oz].get("tier", 0)) == 2 and tick >= int(zones[oz].get("due", 0)):
				_use_zone(oz)
				Outline.catch_up(self, tick)
		# Far zones left alone a while sleep as their records (S7c).
		if dormant_zones and tick % SLEEP_CHECK == 0:
			for oz in _far_order:
				if zones.has(oz) and _may_sleep_zone(oz):
					_sleep_zone(oz)
		if profile:
			prof["outline"] = int(prof.get("outline", 0)) + Time.get_ticks_usec() - t_outline
		var tc: int = Time.get_ticks_usec() if profile else 0
		if sessions and tick % Sessions.CHECK_TICKS == 0:
			Sessions.check(self)
		if events_on and tick % TICKS_PER_SECOND == 0:
			Events.tick(self)
		# An unanswered invitation lapses: a no, not held against anyone (T3).
		for pl in players.values():
			if not pl.invite.is_empty() and tick >= int(pl.invite["until"]):
				pl.invite = {}
		# Each team's blackboard, in its leader's zone (docs/AI.md T1).
		var t_teams: int = Time.get_ticks_usec() if profile else 0
		for gid in groups.keys():
			var g = groups.get(gid)
			var lz: String = zone_of(int(g["leader"])) if g != null else ""
			if lz == "" or not zones.has(lz):
				continue
			# Only when the leader's zone ran this tick, by its own clock (S5).
			if int(zones[lz].get("last", -1)) != tick:
				continue
			_use_zone(lz)
			if (ztick + int(gid)) % decision_steps() == 0:
				Group.update(self, g)
		if profile:
			prof["teams"] = int(prof.get("teams", 0)) + Time.get_ticks_usec() - t_teams
		if profile:
			prof["finish_max"] = maxi(int(prof.get("finish_max", 0)), Time.get_ticks_usec() - tc)
	_use_zone(player.zone if player != null and zones.has(player.zone) else home_zone)
	return _pending.is_empty()


## Scratch list for _choose_target's look around (not saved).
var _near: Array = []
## Path searches the zone in use may still make this tick (Steer.toward);
## reset at the top of each zone's tick.
var searches_left: int = 0
## The overload ladder's level (Data.LADDER; docs/SCALE.md 18.12): an INPUT, set by `set_ladder` between ticks by whoever measures
## the load (the server's controller, a replay), never worked out inside a step. 0 is the rules as they were.
var ladder_level := 0
## Per zone, this step's `amb` (decision_steps reads it): zone name -> int. Not saved: worked out at the top of each step.
var _amb := {}
## Whether this step swept the ground (the recorder's `env_n` output; docs/SCALE.md 18.12).
var _env_swept := false
## decision_steps() for the zone in use, worked out at the top of its step.
var _zone_decision_steps: int = Data.DECISION_TICKS
## The zone in use has no watcher (FIXES P3), worked out at the top of its tick.
var _zone_quiet := false
## The zone in use's own step count (docs/SPEED.md S5), for "whose turn is
## it" tests; and how many ticks one of its steps covers (1, or FAR_EVERY
## for a far zone).
var ztick := 0
var _zone_step := 1
## Whether zones far from the player run less often (S5). Off only to
## compare with a world where every zone runs every tick (tests).
var far_zones := true
## Whether zones OUTLINE_EXITS or more exits away run in outline (S7, S7b).
## On since 2026-12-02 (test_outline_same_lives within its limits); tests
## that need full rules everywhere turn it off.
var outline_on := true
var _tier_zone := ""
var _tier_n := -1
var _tier_key := ""
var _far_order: Array = []
## Whether far zones left alone sleep as their records (S7c). Off only to
## compare with a world that keeps every zone whole (tests).
var dormant_zones := true
## A zone sleeps once in outline this many ticks (five minutes, the plan's
## figure; tests make it shorter) and untouched SLEEP_IDLE ticks; checked
## every SLEEP_CHECK ticks.
var sleep_after := 5 * 60 * TICKS_PER_SECOND
const SLEEP_IDLE := 20 * TICKS_PER_SECOND
const SLEEP_CHECK := 5 * TICKS_PER_SECOND
## Whether idle creatures fall asleep (docs/SPEED.md S3). Off only to
## compare with a world where every body is awake (tests).
var sleeping := true
## From step_begin until every zone of the tick has run: bodies may still
## have their turn to come (World._due). Not saved.
var _turns_open := false


## The intent inbox (docs/SCALE.md 18.13): zone name -> Array of {seq, pid, name, args}. Empty between ticks, never saved.
var inbox := {}
var _intent_seq := 0


## A player's intent, waiting in the inbox of the zone they are in.
func queue_intent(pid: int, name: String, args: Array) -> void:
	var p = players.get(pid)
	var zone: String = p.zone if p != null else ""
	if not inbox.has(zone):
		inbox[zone] = []
	_intent_seq += 1
	inbox[zone].append({"seq": _intent_seq, "pid": pid, "name": name, "args": args})


## Applies every waiting intent, all zones merged by seq, each with the zone in use set to the player's. Returns how many.
func drain_intents() -> int:
	if inbox.is_empty():
		return 0
	var all: Array = []
	for zone in inbox:
		all.append_array(inbox[zone])
	inbox.clear()
	all.sort_custom(func(a, b): return int(a["seq"]) < int(b["seq"]))
	for it in all:
		var p = players.get(int(it["pid"]))
		var res := "gone"
		var zone := ""
		if p != null:
			zone = p.zone
			if map.name != p.zone and zones.has(p.zone):
				_use_zone(p.zone)
			res = apply_intent(p, str(it["name"]), it["args"])
			_settle_zone()
		if Recorder.on:
			Recorder.intent_line(self, int(it["seq"]), int(it["pid"]), zone, str(it["name"]), it["args"], res)
	return all.size()


## One intent of a player (what `LocalLink._apply` was): the rule call, and its result as `ok` or a refusal code (18.13).
func apply_intent(p, name: String, a: Array) -> String:
	var ok := true
	match name:
		"move": ok = try_move(p, a[0])
		"attack": ok = try_attack(p)
		"shoot": ok = try_shoot(p, a[0])
		"throw_item": ok = try_throw(p, a[0], a[1])
		"cast": ok = try_cast(p, a[0], a[1])
		"use_item": ok = activate_item(p, a[0])
		"gather": ok = try_gather(p)
		"pickup":
			ok = try_pickup(p)
			if not ok:
				_hear(p, {"type": "info", "text": "There is nothing here to pick up.", "zone": p.zone})
		"talk":
			ok = talk(p)
			if not ok:
				_hear(p, {"type": "info", "text": "There is nobody to talk to here.", "zone": p.zone})
		"hide": ok = try_hide(p)
		"meditate": ok = try_meditate(p)
		"ride": ok = try_ride(p)
		"buy": ok = try_buy(p, a[0])
		"sell": ok = try_sell(p, a[0])
		"craft": ok = craft(p, a[0])
		"deposit": ok = deposit(p, a[0])
		"withdraw": ok = withdraw(p, a[0])
		"deposit_gold": ok = deposit_gold(p, a[0])
		"withdraw_gold": ok = withdraw_gold(p, a[0])
		"equip": ok = equip(p, a[0])
		"unequip": ok = unequip(p, a[0])
		"set_hot":
			ok = set_hot(p, a[0], a[1], a[2])
			if ok:
				var label: String = Data.ITEMS[a[2]]["name"] if a[1] == "item" else Data.SPELLS[a[2]]["name"]
				_hear(p, {"type": "info", "text": "%s is on quick slot %d." % [label, (int(a[0]) + 1) % 10], "zone": p.zone})
		"clear_hot": ok = clear_hot(p, a[0])
		"answer": ok = answer(a[0], p)
		"toggle_safe_mode": toggle_safe_mode(p)
		"accept_invite": ok = accept_invite(p)
		"leave_team": ok = leave_team(p)
		"set_team_hold": ok = set_team_hold(a[0], p)
		"touch_priest": ok = touch_priest(p, a[0])
		"say": pass
		_:
			push_error("World: unknown intent " + name)
			return "unknown"
	return "ok" if ok else "no"


## Sets the overload ladder's level (0 to 3) for the ticks that follow; written to the recording as an input when it changes.
func set_ladder(level: int) -> void:
	level = clampi(level, 0, Data.LADDER.size() - 1)
	if level == ladder_level:
		return
	ladder_level = level
	if Recorder.on:
		Recorder.ladder_line(self, level)


## The ladder's row for the zone in use: level 0's unless the zone has no player and is not in outline.
func _ladder_row(tier: int) -> Dictionary:
	if ladder_level == 0 or tier == 2 or _zone_has_player(map.name):
		return Data.LADDER[0]
	return Data.LADDER[ladder_level]


## One tick of the zone in use.
func _step_zone() -> void:
	var lrow: Dictionary = _ladder_row(int(zones[map.name].get("tier", 0)))
	_amb[map.name] = int(lrow["amb"])
	searches_left = int(lrow["scap"])
	# The zone's own clock (docs/SPEED.md S5): one more step of it.
	var zr: Dictionary = zones[map.name]
	var zc_in := ""
	if Recorder.on and Recorder.zclock_wanted(tick):
		zc_in = Recorder.zclock_in(self, zr)
	# It runs: it changes (S7c).
	zr["dirty"] = true
	zr["steps"] = int(zr.get("steps", tick - 1)) + 1
	ztick = int(zr["steps"])
	_zone_step = Data.FAR_EVERY if int(zr.get("tier", 0)) == 1 else 1
	_zone_decision_steps = decision_steps()
	# No watcher here (FIXES P3): nothing can look at anything, so no grid
	# rebuild (Senses.grid still fills on demand if something asks).
	_zone_quiet = int(zones[map.name].get("watchers", 0)) == 0
	# Who stands where, once per zone per tick (docs/AI.md A1).
	var t_sense: int = Time.get_ticks_usec() if profile else 0
	if not _zone_quiet:
		Senses.rebuild(self)
	if profile:
		prof["senses"] = int(prof.get("senses", 0)) + Time.get_ticks_usec() - t_sense
	# Once-a-second work runs when a boundary was crossed since this zone
	# last ran (docs/SPEED.md S2): the same as "tick % N == 0" while every
	# zone runs every tick, and right when a zone runs less often (S5).
	var z: Dictionary = zones[map.name]
	var last: int = int(z.get("last", tick - 1))
	z["last"] = tick
	# How many boundaries each period crossed since then: one step of a far
	# zone can cover several ticks (S5); the work is done once per boundary.
	var seconds: int = tick / TICKS_PER_SECOND - last / TICKS_PER_SECOND
	var second_tick: bool = seconds > 0
	_env_swept = false
	if second_tick:
		var envp: int = int(lrow["envp"])
		if envp <= 1:
			z.erase("env_last")
			_env_swept = true
			_sweep_ground()
		else:
			# Ground sweeps once per `envp` seconds' boundary since the zone's last one (docs/SCALE.md 18.12).
			var el: int = int(z.get("env_last", last))
			if tick / (TICKS_PER_SECOND * envp) > el / (TICKS_PER_SECOND * envp):
				z["env_last"] = tick
				_env_swept = true
				_sweep_ground()
	var here: Dictionary = entities
	# Sleeping bodies are skipped; the dead wait in their list until due (S3).
	var asleep: Dictionary = _asleep_of(z)
	_respawn_due(z)
	# The tick's timers, once (FIXES P2), not per body.
	var sta_n: int = tick / (REGEN_INTERVAL / 4) - last / (REGEN_INTERVAL / 4)
	var regen_n: int = tick / REGEN_INTERVAL - last / REGEN_INTERVAL
	if zc_in != "":
		Recorder.zclock_line(self, zc_in, last, seconds, second_tick, sta_n, regen_n)
	# values() is a copy, like keys(): bodies that leave during the loop
	# (a logout, a zone change, the player's respawn at home) are only ever
	# the one being stepped; events that remove others run after the zones.
	for e: Entity in here.values():
		if asleep.has(e.id):
			continue
		# Timers are "ready at tick N" (docs/SPEED.md S2): nothing counts down
		# here. A body acts once a tick: a change of zone waits for the end of
		# the tick (the outbox), so none is stepped twice (ENGINE 7.4 T2).
		e.last_turn = tick
		if not e.alive:
			if e.kind != "player":
				_tick_respawn(e)
			continue
		if not e.effects.is_empty():
			_tick_effects(e, seconds)
		_upkeep(e, sta_n, regen_n, seconds, second_tick, last)
		var t0: int = Time.get_ticks_usec() if profile else 0
		var what := ""
		if e.kind == "npc":
			# Its kind, worked out once and kept on the body (FIXES P2):
			# 1 townsfolk, 2 a caravan (Events moves it), 3 a creature or soldier.
			if e.npc_role == 0:
				e.npc_role = 1 if Towns.is_townsfolk(self, e) else (2 if e.template in ["caravan", "host_caravan"] else 3)
			if e.npc_role == 1:
				Reasoner.think(self, e)
				what = "townsfolk"
			elif e.npc_role == 2:
				pass
			else:
				_creature_dispatch(e, asleep)
				what = "creatures"
		elif e.kind == "adventurer":
			Reasoner.think(self, e)
			what = "adventurers"
		if profile and what != "":
			prof[what] = int(prof.get(what, 0)) + Time.get_ticks_usec() - t0


## One body's regeneration, survival and meditation for this step (docs/ENGINE.md E7a). Recorded as an `upkeep` line.
func _upkeep(e, sta_n: int, regen_n: int, seconds: int, second_tick: bool, last: int) -> void:
	if not Recorder.on or not Recorder.upkeep_wanted(e):
		_upkeep_rules(e, sta_n, regen_n, seconds, second_tick)
		return
	var before: String = Recorder.upkeep_body(e)
	Recorder.upkeep_start()
	_upkeep_rules(e, sta_n, regen_n, seconds, second_tick)
	Recorder.upkeep_line(self, last, before, e)


func _upkeep_rules(e, sta_n: int, regen_n: int, seconds: int, second_tick: bool) -> void:
	for k in sta_n:
		var back: int = 4 if e.effects.has("well_fed") else 2
		if is_character(e):
			# Survival speeds it (R8): the base amount times (100 + Survival) percent, the hundredths kept in the carry.
			e.sta_carry += back * (100 + mini(int(e.skills.get("survival", 0)), Combat.SKILL_CAP) * Data.SURVIVAL_STA_REGEN_PCT)
			back = e.sta_carry / 100
			e.sta_carry -= back * 100
		e.sta = mini(e.max_sta, e.sta + back)
	for k in regen_n:
		e.hp = mini(e.max_hp, e.hp + 1)
		e.mana = mini(e.max_mana, e.mana + 2)
		# Survival (PLAN 7.9): out of a fight, the body mends faster.
		if is_character(e) and tick - e.last_fight >= Data.CALM_TICKS and (e.hp < e.max_hp or e.sta < e.max_sta):
			e.hp = mini(e.max_hp, e.hp + Combat.survival_gain(e, e.max_hp))
			e.sta = mini(e.max_sta, e.sta + Combat.survival_gain(e, e.max_sta))
	if e.meditating:
		for k in seconds:
			if e.meditating:
				_meditate_second(e)
	if e.regen > 0 and second_tick:
		e.hp = mini(e.max_hp, e.hp + e.regen * seconds)


## A creature's or soldier's tick (docs/ENGINE.md E5e): asleep, idling or thinking.
func _creature_dispatch(e, asleep: Dictionary) -> void:
	if not Recorder.on or not Recorder.idle_wanted(e):
		_creature_dispatch_rules(e, asleep)
		return
	var dice_before: int = rng.state
	var before: String = Recorder.idle_body(self, e)
	Recorder.idle_start()
	var outcome: String = _creature_dispatch_rules(e, asleep)
	Recorder.idle_line(self, dice_before, before, outcome)


func _creature_dispatch_rules(e, asleep: Dictionary) -> String:
	if sleeping and e.faction == "" and not e.guard_post and (ztick + e.id) % _zone_decision_steps == 0 \
			and _may_sleep(e) and (_zone_quiet or not _anyone_near(e)):
		# Nothing to do and nobody near: asleep until something wakes it
		# (S3). It stands where it is.
		asleep[e.id] = true
		return "sleep"
	if _dormant(e):
		_idle(e)
		return "idle"
	# Straight to the creatures' walk: this branch already knows the kind
	# (Reasoner.think would ask again, every creature, every tick).
	Reasoner.think_creature(self, e)
	return "think"


## Senses.anyone_near, its answer written down when an idle line is recorded.
func _anyone_near(e) -> bool:
	var near: bool = Senses.anyone_near(self, e)
	Recorder.idle_near(near)
	return near


func _tick_respawn(e) -> void:
	if not Recorder.on or tick < e.respawn_at:
		_tick_respawn_rules(e)
		return
	var origin: Vector2i = map.spawn if e.kind == "player" else e.home
	var mode: int = (1 if e.kind == "npc" and random_spawns and spawns_anywhere(e.template) else 0) \
		| (2 if e.kind == "player" and map.name != (e.home_zone if zones.has(e.home_zone) else start_zone) else 0)
	var dice_before: int = rng.state
	var before: String = Recorder.respawn_state(e)
	var win: String = Recorder.window(self, origin)
	Recorder.respawning = true
	Recorder.spots = PackedStringArray()
	Recorder.spot_tiles = 0
	Recorder.rreact = PackedStringArray()
	_tick_respawn_rules(e)
	Recorder.respawning = false
	Recorder.respawn_line(self, dice_before, mode, origin, win, before, e, ";".join(Recorder.rreact))


func _tick_respawn_rules(e) -> void:
	if tick < e.respawn_at:
		return
	var home: String = e.home_zone if zones.has(e.home_zone) else start_zone
	if e.kind == "player" and map.name != home:
		if Recorder.respawning:
			Recorder.rreact.append("switch_zone:%d" % e.id)
		_switch_zone(home, e)
	var at: Vector2i
	if e.kind == "npc" and random_spawns and spawns_anywhere(e.template):
		# TWEAKS R4: back at a random spot, which becomes its home.
		at = _random_spot()
		if at.x >= 0:
			e.home = at
	else:
		at = _free_near(map.spawn if e.kind == "player" else e.home)
	if at.x < 0:
		e.respawn_at = tick + TICKS_PER_SECOND
		return
	e.alive = true
	e.ghost = false
	e.effects.clear()
	e.ability_ready.clear()
	e.gaze = {}
	e.first_blow_tick = -1
	e.hurt_player = false
	e.hp = e.max_hp
	e.mana = e.max_mana
	e.sta = e.max_sta
	e.pos = at
	e.prev_pos = at
	e.move_at = 0
	e.attack_at = 0
	e.cast_at = 0
	occupancy[at] = e.id
	if Recorder.respawning:
		Recorder.rreact.append("senses_touch:%d" % e.id)
	Senses.touch(self, e, true)
	if e.kind == "adventurer":
		if Recorder.respawning:
			Recorder.rreact.append("restock:%d" % e.id)
		Adventurers.restock(e)
	if e.kind == "player":
		var where: String = map.town if map.town != "" else map.title
		_emit("info", {"text": "You wake up in %s." % where, "to": e.id})


## Nearest walkable tile to `origin`, or (-1, -1) if none within 5 tiles.
func _free_near(origin: Vector2i) -> Vector2i:
	for r in range(0, 6):
		for y in range(origin.y - r, origin.y + r + 1):
			for x in range(origin.x - r, origin.x + r + 1):
				var p := Vector2i(x, y)
				if distance(p, origin) == r and is_walkable(p):
					return p
	return Vector2i(-1, -1)


## Nothing to do this tick (docs/AI.md A3): no grudge, no target, no
## ability under way, no post to keep, and either not its decision tick or
## nobody it could fight near. Exact: whenever this is true, _ai would
## only have wandered.
func _dormant(e) -> bool:
	if not e.threat.is_empty() or e.target_id >= 0:
		return false
	if not e.gaze.is_empty() or not e.rain.is_empty() or e.guard_post:
		return false
	# Nobody in the zone it could fight (FIXES P3): nothing to look for.
	if _zone_quiet:
		return true
	# Between its decisions it does not look round at all (_choose_target
	# adds threat for whoever is near only at a decision), so it only
	# wanders: no need to look at the grid either.
	if (ztick + e.id) % _zone_decision_steps != 0:
		return true
	return not _anyone_near(e)


## Wakes `e` if it sleeps (docs/SPEED.md S3). `e` is of the zone in use.
func wake(e) -> void:
	var asleep = zones[map.name].get("asleep")
	if asleep != null:
		asleep.erase(e.id)


## Whether a creature has nothing on it that needs its turn: no target,
## grudge, effect, gaze or rain, rested, every timer ready (S3).
func _may_sleep(e) -> bool:
	# Not on loot: a sleeper never moves, and would keep a pile from everyone
	# (PLAN problem 28: a rat asleep on a kill's loot).
	if ground.has(e.pos):
		return false
	return e.target_id < 0 and e.threat.is_empty() and e.effects.is_empty() and e.gaze.is_empty() and e.rain.is_empty() \
		and e.hp >= e.max_hp and e.mana >= e.max_mana and e.sta >= e.max_sta \
		and tick >= e.move_at and tick >= e.attack_at and tick >= e.cast_at and tick >= e.item_at


## Ids in increasing order (a save's form of a set).
static func _sorted_ids(ids: Array) -> Array:
	var out: Array = ids.duplicate()
	out.sort()
	return out


## The dead of the zone in use whose respawn tick has come come back (S3).
func _respawn_due(z: Dictionary) -> void:
	var dead: Dictionary = z.get("dead", {})
	if dead.is_empty() or tick < int(z.get("dead_next", 0)):
		return
	if not Recorder.on:
		_respawn_due_rules(z)
		return
	# Recorded whole: the list and each body's outcome (its respawn is a line of its own).
	var ids: Array = dead.keys()
	var asleep_b: Dictionary = _asleep_of(z)
	var before: Array = []
	for id in ids:
		var b = entities.get(id)
		before.append("%d,%d,%d" % [id, 0 if b == null else (2 if b.alive else 1), 1 if asleep_b.has(id) else 0])
	var next_before: int = int(z.get("dead_next", 0))
	_respawn_due_rules(z)
	var after: Array = []
	for id in ids:
		var b = entities.get(id)
		after.append("%d,%d,%d,%d,%d" % [id, 1 if dead.has(id) else 0, 1 if asleep_b.has(id) else 0, 0 if b == null else b.respawn_at, 1 if b != null and b.alive else 0])
	Recorder.lines.append("due|%d|%s|%d|%s|%d" % [tick, ";".join(PackedStringArray(before)), next_before, ";".join(PackedStringArray(after)), int(z.get("dead_next", 0))])


func _respawn_due_rules(z: Dictionary) -> void:
	var dead: Dictionary = z.get("dead", {})
	var asleep: Dictionary = _asleep_of(z)
	var next := 1 << 60
	for id in dead.keys():
		var b = entities.get(id)
		if b == null or b.alive:
			dead.erase(id)
			asleep.erase(id)
			continue
		_tick_respawn(b)
		if b.alive:
			dead.erase(id)
			asleep.erase(id)
		else:
			next = mini(next, b.respawn_at)
	z["dead_next"] = next


## A dead creature or adventurer waits in its zone's list, out of the loop,
## until its respawn tick (S3).
func _rest_dead(e) -> void:
	var z: Dictionary = zones[map.name]
	if not z.has("dead"):
		z["dead"] = {}
	z["dead"][e.id] = true
	_asleep_of(z)[e.id] = true
	z["dead_next"] = mini(int(z.get("dead_next", 1 << 60)), e.respawn_at)


## The zone's set of sleeping ids, made on first use (Senses' grid keeps
## the same dictionary, to wake creatures round a character that moves).
func _asleep_of(z: Dictionary) -> Dictionary:
	if not z.has("asleep"):
		z["asleep"] = {}
	return z["asleep"]


## One zone as the save keeps it (docs/SPEED.md S7c): its bodies, ground,
## order, sleepers, clocks and dice. A dormant zone's part is the record it
## is kept as while far.
func zone_part(zone_name: String) -> Dictionary:
	var z: Dictionary = zones[zone_name]
	if z.has("dormant"):
		return JSON.parse_string(z["dormant"])
	var dump: Array = []
	for id in z["entities"]:
		var e = z["entities"][id]
		if e.kind == "adventurer":
			dump.append(e.to_adventurer_dict(tick))
		elif e.kind != "player":
			dump.append(e.to_npc_dict(tick))
	var piles: Array = []
	for at in z["ground"]:
		var pile: Dictionary = z["ground"][at]
		piles.append({"pos": [at.x, at.y], "items": pile["items"].duplicate(), "gold": int(pile["gold"]),
			"expires": int(pile["expires"]), "bag": pile.get("bag", false),
			"owner": int(pile.get("owner", -1)), "owned_until": int(pile.get("owned_until", 0))})
	# The order things act in each tick, the player included, so a loaded
	# world goes on exactly as the saved one would have.
	var faces: Array = []
	for at in z.get("worked", {}):
		faces.append([at.x, at.y, int(z["worked"][at])])
	var part := {"entities": dump, "ground": piles, "order": z["entities"].keys(), "worked": faces,
		# Who sleeps (S3), so a loaded world goes on exactly as the saved one.
		# (sorted: only membership counts), and the dead in the order they
		# are tried for respawning.
		"asleep": _sorted_ids(z.get("asleep", {}).keys().filter(func(id): return z["entities"].has(id) and z["entities"][id].alive)),
		"dead": z.get("dead", {}).keys().filter(func(id): return z["entities"].has(id)),
		# The zone's own clock (S5): its steps and the tick it last ran
		# (none for a zone that never ran: in outline from the start).
		"steps": int(z.get("steps", -1)), "last": int(z.get("last", -1)),
		# In outline (S7b): the tick it is caught up to, when it is due,
		# its own dice. A far zone is saved as of its last catch-up.
		"as_of": int(z.get("as_of", -1)), "due": int(z.get("due", -1)),
		"rng": str(z["rng"].state) if z.has("rng") else "",
		# The tick its timers (kept as ticks left) were written at: a zone
		# file may be older than the rest of a folder save (S7c).
		"saved_at": tick}
	# The ground sweep's own clock, only while the overload ladder slowed it (docs/SCALE.md 18.12; absent: it ran at `last`).
	if z.has("env_last"):
		part["env_last"] = int(z["env_last"])
	return part


## Whether a far zone may sleep (S7c): in outline for sleep_after ticks,
## not the one in use, untouched for SLEEP_IDLE ticks (woken for a catch-up
## or a look at its bodies), and its map exactly its file's (tests build
## and change maps of their own), so waking can load it again.
func _may_sleep_zone(zn: String) -> bool:
	var z: Dictionary = zones[zn]
	if z.has("dormant") or int(z.get("tier", 0)) != 2 or zn == map.name:
		return false
	if _zone_has_player(zn):
		return false
	if tick - int(z.get("far_since", tick)) < sleep_after or tick - int(z.get("used_at", -SLEEP_IDLE)) < SLEEP_IDLE:
		return false
	return _same_as_file(z["map"])


## The fingerprint of a map's tiles and props.
static func _map_print(m) -> int:
	return hash([m.cells, m.width, m.height, var_to_str(m.props)])


## True when `m` is its file in res://maps/ unchanged (cached per name).
static var _file_prints := {}
func _same_as_file(m) -> bool:
	if not _file_prints.has(m.name):
		var f = MapLoader.load_zone(m.name)
		_file_prints[m.name] = _map_print(f) if f != null else 0
	return int(_file_prints[m.name]) != 0 and _map_print(m) == int(_file_prints[m.name])


## Puts a far zone to sleep (S7c): its bodies, ground and clocks become the
## record a save keeps (zone_part), its map's tiles are let go, and `where`
## still says where each body is. _use_zone wakes it.
func _sleep_zone(zn: String) -> void:
	var z: Dictionary = zones[zn]
	z["dormant"] = JSON.stringify(zone_part(zn))
	z["entities"] = {}
	z["occupancy"] = {}
	z["ground"] = {}
	for key in ["asleep", "dead", "dead_next", "grid", "queues", "spots", "worked", "rng"]:
		z.erase(key)
	var m = z["map"]
	m.cells = PackedInt32Array()
	m.props = {}
	m._prop_solid = {}
	m._prop_tiles = {}
	m.rev += 1


## A zone's bodies, waking it first if it sleeps (S7c); the zone in use
## stays in use.
func bodies_of(zn: String) -> Dictionary:
	var z: Dictionary = zones[zn]
	if z.has("dormant"):
		var keep: Array = [map, entities, occupancy, ground, ztick, _zone_step]
		map = z["map"]
		entities = z["entities"]
		occupancy = z["occupancy"]
		ground = z["ground"]
		z["used_at"] = tick
		_wake_zone(zn)
		map = keep[0]
		entities = keep[1]
		occupancy = keep[2]
		ground = keep[3]
		ztick = keep[4]
		_zone_step = keep[5]
	return z["entities"]


## Wakes a sleeping zone (S7c), with it in use: its map's tiles from its
## file, then its bodies from its record, as a load does. Takes no id, no
## dice and no change mark from the world.
func _wake_zone(zn: String) -> void:
	var z: Dictionary = zones[zn]
	var part: Dictionary = JSON.parse_string(z["dormant"])
	z.erase("dormant")
	var f = MapLoader.load_zone(zn)
	map.cells = f.cells
	map.props = f.props
	map._prop_solid = f._prop_solid
	map._prop_tiles = f._prop_tiles
	map.rev += 1
	var dirty: bool = z.get("dirty", true)
	var first_free: int = _next_id
	var renamed: Dictionary = _renamed
	_renamed = {}
	_load_zone_part(zn, part, -1)
	_renamed = renamed
	# Placing made each body with a fresh id first: those ids go back.
	for id in range(first_free, _next_id):
		where.erase(id)
	_next_id = first_free
	for id in entities:
		where[id] = zn
	_count_watchers(z)
	z["dirty"] = dirty


## Every zone goes in the next save (S7c: after a save that failed).
func mark_all_changed() -> void:
	for zn in zones:
		zones[zn]["dirty"] = true


## The zone `e` is in has changed (S7c): its next save writes it.
func touched(e) -> void:
	var zn: String = zone_of(e.id)
	if zones.has(zn):
		zones[zn]["dirty"] = true


## The S3 safety check (docs/SPEED.md S3): every sleeping body of every
## zone is one that may sleep: a creature, alive, with no target, grudge,
## effect, gaze or rain, at full health, mana and stamina, every timer
## ready, and no character within its aggro range by true distance.
## Returns what is wrong ("" lines), empty when all is well.
func check_awake() -> Array:
	var wrong: Array = []
	for zn in zones:
		var z: Dictionary = zones[zn]
		var asleep: Dictionary = z.get("asleep", {})
		for id in asleep:
			var e = z["entities"].get(id)
			if e == null:
				continue
			if not e.alive:
				if not z.get("dead", {}).has(id):
					wrong.append("%s: %d dead and asleep but not waiting to come back" % [zn, id])
				continue
			var why := ""
			if e.kind != "npc" or e.faction != "" or e.guard_post:
				why = "not a creature"
			elif e.target_id >= 0 or not e.threat.is_empty():
				why = "a target or a grudge"
			elif not e.effects.is_empty() or not e.gaze.is_empty() or not e.rain.is_empty():
				why = "an effect, gaze or rain"
			elif e.hp < e.max_hp or e.mana < e.max_mana or e.sta < e.max_sta:
				why = "not rested"
			elif tick < e.move_at or tick < e.attack_at or tick < e.cast_at or tick < e.item_at:
				why = "a timer running"
			else:
				for c in z["entities"].values():
					if c.alive and is_character(c) and not c.ghost and maxi(absi(c.pos.x - e.pos.x), absi(c.pos.y - e.pos.y)) <= e.aggro_range:
						why = "%s %d within reach" % [c.kind, c.id]
						break
			if why != "":
				wrong.append("%s: %s %d asleep with %s" % [zn, e.template, id, why])
	return wrong


## A dormant creature or soldier wanders: once a second, with chance 0.45,
## a step in a random direction within WANDER_RADIUS of home (what the 3% a
## tick of creature_wander.gd comes to over a second, with twenty times fewer
## dice).
func _idle(e) -> void:
	if (ztick + e.id) % maxi(1, TICKS_PER_SECOND / _zone_step) != 0 or tick < e.move_at or not (e.hostile or e.faction != ""):
		return
	if Dice.unit(rng) < 0.45:
		var wander: Vector2i = DIRS[Dice.between(rng, 0, 3)]
		if distance(e.pos + wander, e.home) <= WANDER_RADIUS:
			if Recorder.idling:
				var before: int = rng.state
				var ok: bool = try_move(e, wander)
				Recorder.idle_react("move", [e.id, wander.x, wander.y, 1 if ok else 0], before, rng.state)
			else:
				try_move(e, wander)


# --- who fights whom (docs/PEOPLE.md 6) ----------------------------------------

## Whether a creature belongs to another character of the same side, who is
## still fighting it and not in trouble (below half health they may be
## helped).
func _claimed_by_other(creature, pc) -> bool:
	if creature.claimed_by < 0 or creature.claimed_by == pc.id:
		return false
	var owner = entities.get(creature.claimed_by)
	if owner == null or not owner.alive or distance(owner.pos, creature.pos) > 12:
		return false
	if enemies(owner, pc) or Group.mates(owner, pc):
		return false
	return owner.hp * 2 >= owner.max_hp


## A player, or (later) an adventurer: someone with a side, skills and gear.
static func is_character(e) -> bool:
	return Rules.is_character(e)


## Whether `t` may be fought by `e` here: alive, in this zone, an enemy of it,
## and not sheltered by a town (a side's soldiers fight in their own town).
func _valid_target(e, t) -> bool:
	if t == null:
		return false
	var ok := false
	# Hidden: lost track of (PLAN 7.9).
	if t != e and t.alive and entities.has(t.id) and not t.hidden and hostile_to(e, t):
		ok = not map.is_safe(t.pos) or (e.faction != "" and map.side == e.faction)
	if Recorder.targeting:
		Recorder.tt_valid(t.id, ok)
	return ok


## The fighter's target, from its threat table (PEOPLE 6.2). Every
## DECISION_TICKS it adds a little threat for whoever stands in its aggro
## range, lets old threat fade, and switches only when another clearly
## passes the current target.
func _choose_target(e: Entity):
	if not Recorder.on:
		return _choose_target_rules(e)
	var before: String = Recorder.target_state(e)
	Recorder.tt_start(ztick, decision_steps())
	var t = _choose_target_rules(e)
	Recorder.target_line(self, before, e, t)
	return t


func _choose_target_rules(e: Entity):
	var current: Entity = entities.get(e.target_id) if e.target_id >= 0 else null
	if e.target_id >= 0:
		Recorder.tt_exists(e.target_id, current != null)
	if current != null and not _valid_target(e, current):
		current = null
	# Decide only every DECISION_TICKS (staggered by id), or at once when hit
	# with no target yet.
	var deciding: bool = (ztick + e.id) % decision_steps() == 0 or (current == null and not e.threat.is_empty())
	if not deciding:
		return current
	e.decisions += 1
	for id in e.threat.keys():
		var t: Entity = entities.get(id)
		Recorder.tt_exists(id, t != null)
		if t != null:
			Recorder.tt_dist(id, distance(e.pos, t.pos))
		if t == null or not _valid_target(e, t) or distance(e.pos, t.pos) > e.aggro_range + 6:
			e.threat.erase(id)
		else:
			e.threat[id] = int(e.threat[id]) * Data.THREAT_DECAY_PCT / 100
	# The zone's possible targets: characters and soldiers there when the
	# zone's tick began (creatures are never anyone's target but a
	# character's). In ascending id order, so equal threat falls to the
	# lower id.
	Senses.near(self, e.pos, e.aggro_range, Senses.CHARS | Senses.SOLDIERS, _near, false)
	_near.sort_custom(func(a, b): return a.id < b.id)
	Recorder.tt_near(_near, is_character)
	for t: Entity in _near:
		if t != e and _valid_target(e, t) and not ignores(e, t):
			e.threat[t.id] = int(e.threat.get(t.id, 0)) + Data.THREAT_NEAR
	var best: Entity = null
	var best_threat := 0
	for id in e.threat:
		if int(e.threat[id]) > best_threat:
			best = entities.get(id)
			best_threat = int(e.threat[id])
	if best == null:
		_set_target(e, null)
		return null
	if current != null and best != current:
		Recorder.tt_cur(distance(e.pos, current.pos))
		var margin: int = Data.THREAT_SWITCH_MELEE_PCT if distance(e.pos, current.pos) <= 1 else Data.THREAT_SWITCH_RANGED_PCT
		if best_threat * 100 < int(e.threat.get(current.id, 0)) * margin:
			best = current
	_set_target(e, best)
	return best


## A beast does not start a fight with a character far above it (docs/AI.md
## G1): not a soldier, not a boss, and the character at least
## AGGRO_LEVEL_GAP levels higher. It still fights back when struck, and
## stays a valid target and attacker: it only does not start.
func ignores(creature, character) -> bool:
	return creature.faction == "" and not creature.boss and is_character(character) \
		and character.level >= creature.level + Data.AGGRO_LEVEL_GAP


## How often minds in the zone in use decide (PEOPLE 7.2): every
## DECISION_TICKS where you are, twice that elsewhere. Everything still
## moves and fights every tick; only choices come less often out of sight.
## How many of the zone in use's own steps between two decisions of a body
## (docs/SPEED.md S5): 10 in the player's zone, 20 in the others; a far
## zone's step covers FAR_EVERY ticks, so 5 of them make the same 20 ticks.
func decision_steps() -> int:
	if _zone_has_player(map.name):
		return Data.DECISION_TICKS
	return maxi(1, Data.DECISION_TICKS * 2 * int(_amb.get(map.name, 1)) / _zone_step)


func _set_target(e, t) -> void:
	var new_id: int = t.id if t != null else -1
	if new_id == e.target_id:
		return
	# Hand back any token held on the old target.
	var old = entities.get(e.target_id) if e.target_id >= 0 else null
	if old != null:
		Recorder.tt_react("token_release", [e.target_id, e.id])
		old.tokens.erase(e.id)
	e.target_id = new_id


## Takes (or renews) one of a character's attack tokens (PEOPLE 6.3).
## Bosses need none; soldiers fighting soldiers need none.
func _take_token(e, t, kind: String) -> bool:
	if e.boss or not is_character(t):
		return true
	for id in t.tokens.keys():
		var held = entities.get(id)
		if held == null or not held.alive or int(t.tokens[id]["until"]) < tick:
			t.tokens.erase(id)
	if t.tokens.has(e.id):
		t.tokens[e.id]["until"] = tick + Data.TOKEN_TICKS
		return true
	var limit: int = Data.MELEE_TOKENS if kind == "melee" else Data.RANGED_TOKENS
	var used := 0
	for id in t.tokens:
		if t.tokens[id]["kind"] == kind:
			used += 1
	if used >= limit:
		return false
	t.tokens[e.id] = {"kind": kind, "until": tick + Data.TOKEN_TICKS}
	return true


## Fury, gaze and charge: the abilities a creature chooses to use, rather
## than ones that ride on its blows. Returns true when it spent its turn.
func _use_abilities(e, p) -> bool:
	return Reasoner.creature_abilities(self, e, p)


## Draws a target up to `steps` tiles toward `toward`, stopping at anything
## in the way, a town or a way out.
func _pull(target, toward: Vector2i, steps: int) -> void:
	for i in range(steps):
		var d: Vector2i = toward - target.pos
		if absi(d.x) + absi(d.y) <= 1:
			return
		var step := Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
		var to: Vector2i = target.pos + step
		if not is_walkable(to) or map.is_safe(to) or map.exits.has(to):
			return
		occupancy.erase(target.pos)
		target.prev_pos = target.pos
		target.pos = to
		occupancy[to] = target.id
		target.moved_tick = tick
		Senses.touch(self, target, false)


## Puts back every zone's creatures, people and piles from a version 2 save,
## in place of the freshly populated world.
func _load_world(state: Dictionary) -> void:
	var current: String = map.name
	_renamed = {}
	# A creature is first made with a fresh id (spawn_npc), then given its
	# saved one; that fresh id must not be one a loaded body already holds,
	# or the body is overwritten and lost.
	for zone_name in state["zones"]:
		for d in state["zones"][zone_name].get("entities", []):
			if typeof(d) == TYPE_DICTIONARY:
				_next_id = maxi(_next_id, int(d.get("id", 0)) + 1)
	tick = int(state.get("tick", tick))
	# Sleep is saved with each zone (S3); a save without it wakes everyone,
	# and the dead are found by the loop again.
	for zn in zones:
		_asleep_of(zones[zn]).clear()
		zones[zn].erase("dead")
		zones[zn].erase("dead_next")
	var top_id: int = player.id if player != null else -1
	for zone_name in state["zones"]:
		if not zones.has(zone_name):
			continue
		_use_zone(zone_name)
		top_id = maxi(top_id, _load_zone_part(zone_name, state["zones"][zone_name], int(state.get("player_id", -1))))
	_next_id = maxi(int(state.get("next_id", 0)), top_id + 1)
	var saved_event = state.get("event", {})
	event = saved_event if typeof(saved_event) == TYPE_DICTIONARY else {}
	next_event = int(state.get("next_event", -1))
	var saved_roster = state.get("roster", {})
	if typeof(saved_roster) == TYPE_DICTIONARY and saved_roster.has("chars"):
		roster = saved_roster
		for c in roster["chars"]:
			# The rogue is gone (CLASSES C0c): offline rogues are assassins.
			if typeof(c.get("spec")) == TYPE_DICTIONARY:
				c["spec"]["class"] = Data.class_now(str(c["spec"].get("class", "")))
			c["id"] = int(c["id"])
			c["player"] = int(c["player"])
		for p in roster["players"]:
			p["online"] = int(p["online"])
		roster["online"] = int(roster.get("online", 0))
	if state.has("rng"):
		world_dice.state = str(state["rng"]).to_int()
	_use_zone(current)


## Puts one zone's saved part (zone_part) back into the current zone: its
## bodies, order, sleepers, dead, clocks, dice and ground. Returns the
## highest id it placed.
func _load_zone_part(zone_name: String, part: Dictionary, player_id: int) -> int:
	var top_id := -1
	# Its timers count from when this zone was written (S7c).
	var base: int = int(part.get("saved_at", tick))
	for id in entities.keys():
		if entities[id] != player:
			occupancy.erase(entities[id].pos)
			entities.erase(id)
	for d in part.get("entities", []):
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var e = null
		if typeof(d.get("character")) == TYPE_DICTIONARY:
			var ch: Dictionary = d["character"]
			if not Data.CLASSES.has(Data.class_now(str(ch.get("class_id", "")))) or not Data.RACES.has(str(ch.get("race_id", ""))):
				continue
			e = _new_character("adventurer", Data.class_now(str(ch["class_id"])), str(ch["race_id"]), str(ch.get("display_name", "")))
			e.from_dict(ch, base)
			e.load_mind(d.get("mind", {}))
		elif Data.NPCS.has(str(d.get("template", ""))):
			e = spawn_npc(str(d["template"]), Vector2i(int(d["pos"][0]), int(d["pos"][1])))
			if e == null:
				continue
			occupancy.erase(e.pos)
			entities.erase(e.id)
		else:
			continue
		e.from_npc_dict(d, base)
		e.id = int(d.get("id", e.id))
		if player != null and e.id == player.id:
			_renamed[e.id] = _next_id
			e.id = _next_id
			_next_id += 1
		entities[e.id] = e
		top_id = maxi(top_id, e.id)
	var faces := {}
	for f in part.get("worked", []):
		faces[Vector2i(int(f[0]), int(f[1]))] = int(f[2])
	zones[zone_name]["worked"] = faces
	zones[zone_name].erase("queues")
	zones[zone_name].erase("spots")
	# Rebuilt once all are in: a dead creature may lie where a live one
	# stands, and placing it must not take the live one's tile.
	occupancy.clear()
	for id in entities:
		if entities[id].alive and not entities[id].ghost:
			occupancy[entities[id].pos] = id
	# Act in the saved order (the player's place in it included).
	var order = part.get("order", [])
	if typeof(order) == TYPE_ARRAY and not order.is_empty():
		var sorted := {}
		for raw in order:
			var id: int = int(raw)
			if player != null and id == player_id and entities.has(player.id):
				sorted[player.id] = player
			elif entities.has(id):
				sorted[id] = entities[id]
		for id in entities:
			if not sorted.has(id):
				sorted[id] = entities[id]
		entities.clear()
		for id in sorted:
			entities[id] = sorted[id]
	# In outline (S7b): its catch-up tick, due time and dice.
	if int(part.get("as_of", -1)) >= 0:
		zones[zone_name]["as_of"] = int(part["as_of"])
		zones[zone_name]["due"] = int(part.get("due", tick))
	if str(part.get("rng", "")) != "":
		Outline.zone_rng(self, zones[zone_name]).state = int(str(part["rng"]))
	# The zone's own clock (S5).
	if int(part.get("steps", -1)) >= 0:
		zones[zone_name]["steps"] = int(part["steps"])
		zones[zone_name]["last"] = int(part.get("last", tick))
		if int(part.get("env_last", -1)) >= 0:
			zones[zone_name]["env_last"] = int(part["env_last"])
	# The sleepers (S3), and the dead waiting in their list, in its order.
	for raw in part.get("asleep", []):
		var sid: int = int(_renamed.get(int(raw), int(raw)))
		var sb = entities.get(sid)
		if sb != null and sb.kind != "player" and sb.alive:
			_asleep_of(zones[zone_name])[sid] = true
	for raw in part.get("dead", []):
		var did: int = int(_renamed.get(int(raw), int(raw)))
		var db = entities.get(did)
		if db != null and db.kind != "player" and not db.alive:
			_rest_dead(db)
	ground.clear()
	for pile in part.get("ground", []):
		var items := {}
		for item_id in pile.get("items", {}):
			if Data.ITEMS.has(str(item_id)):
				items[str(item_id)] = int(pile["items"][item_id])
		ground[Vector2i(int(pile["pos"][0]), int(pile["pos"][1]))] = {"items": items, "gold": int(pile.get("gold", 0)),
			"expires": int(pile.get("expires", -1)), "bag": bool(pile.get("bag", false)),
			"owner": int(pile.get("owner", -1)), "owned_until": int(pile.get("owned_until", 0))}
	return top_id


## The patches of ground about to be struck: [{"centre", "radius", "left"}],
## for the view to mark them while they gather.
func marked_ground() -> Array:
	var marks: Array = []
	for id in entities:
		var e = entities[id]
		if e.alive and not e.rain.is_empty():
			var sp: Dictionary = Data.CREATURE_SPELLS[e.rain["ability"]]
			marks.append({"centre": e.rain["centre"], "radius": int(sp["radius"]), "left": int(e.rain["at"]) - tick})
	return marks


## The strike lands: everyone in the patch takes damage, less the further
## from its centre, and the effect.
func _rain_falls(e) -> void:
	var sp: Dictionary = Data.CREATURE_SPELLS[e.rain["ability"]]
	var centre: Vector2i = e.rain["centre"]
	e.rain = {}
	_emit("rain", {"pos": centre, "radius": int(sp["radius"]), "ability": sp["name"]})
	for id in entities.keys():
		var p = entities.get(id)
		if p == null or not p.alive or not hostile_to(e, p):
			continue
		var far: int = distance(p.pos, centre)
		if far > int(sp["radius"]):
			continue
		var raw: int = int(Dice.between(rng, int(sp["min"]), int(sp["max"])) * Combat.spell_scale(e) * (1.0 - float(sp["falloff"]) * far))
		var dmg: int = Combat.resist(rng, p, maxi(1, raw)) if is_character(p) else maxi(1, raw)
		_damage(p, dmg, e)
		if p.alive:
			apply_effect(p, sp["effect"], int(sp["ticks"]), int(sp.get("power", 0)), e)


## Leaps at a target 2 to `range` tiles away along a row or column, over
## open ground, landing next to it; its next blow cannot be blocked.
func _pounce(e, target, sp: Dictionary) -> bool:
	var d: Vector2i = target.pos - e.pos
	if d.x != 0 and d.y != 0:
		return false
	var far: int = absi(d.x) + absi(d.y)
	if far < 2 or far > Combat.reach(e, int(sp["range"])) or map.is_safe(target.pos):
		return false
	var step := Vector2i(signi(d.x), signi(d.y))
	var land: Vector2i = target.pos - step
	if not is_walkable(land) or map.is_safe(land) or map.exits.has(land) or not has_los(e.pos, target.pos):
		return false
	occupancy.erase(e.pos)
	e.prev_pos = e.pos
	e.pos = land
	occupancy[land] = e.id
	Senses.touch(self, e, false)
	e.heading = step
	e.moved_tick = tick
	e.move_at = _after(e, e.move_at, e.move_delay, true)
	e.sure_blow = true
	_emit("ability", {"mine": player != null and e.target_id == player.id, "mine_id": e.target_id, "pos": e.pos, "ability": "pounce", "text": "The %s pounces!" % e.display_name})
	return true


## Runs straight at a target 2 to `range` tiles away along a row or column,
## stops next to it, knocks it back a tile when there is room, and dazes it.
func _charge(e, target, sp: Dictionary) -> bool:
	var d: Vector2i = target.pos - e.pos
	if d.x != 0 and d.y != 0:
		return false
	var far: int = absi(d.x) + absi(d.y)
	if far < 2 or far > Combat.reach(e, int(sp["range"])):
		return false
	var step := Vector2i(signi(d.x), signi(d.y))
	var stop: Vector2i = target.pos - step
	for i in range(1, far):
		var t: Vector2i = e.pos + step * i
		if not is_walkable(t) or map.is_safe(t) or map.exits.has(t):
			return false
	if map.is_safe(target.pos):
		return false
	# Knock the target back a tile when there is room; the charger then
	# takes the tile it stood on, otherwise stops in front of it.
	var back: Vector2i = target.pos + step
	if is_walkable(back) and not map.is_safe(back) and not map.exits.has(back):
		stop = target.pos
		occupancy.erase(target.pos)
		target.prev_pos = target.pos
		target.pos = back
		occupancy[back] = target.id
		target.moved_tick = tick
		Senses.touch(self, target, false)
	occupancy.erase(e.pos)
	e.prev_pos = e.pos
	e.pos = stop
	occupancy[stop] = e.id
	Senses.touch(self, e, false)
	e.heading = step
	e.moved_tick = tick
	e.move_at = _after(e, e.move_at, e.move_delay, true)
	_emit("ability", {"mine": player != null and e.target_id == player.id, "mine_id": e.target_id, "pos": e.pos, "ability": "charge", "text": "The %s charges!" % e.display_name})
	apply_effect(target, sp["effect"], int(sp["ticks"]), 0, e)
	return true


## First step of the shortest walkable route from `e` to `goal`, searching at
## most `radius` tiles out. Returns Vector2i.ZERO when there is no route.
## The first step of find_path's route, or (0, 0) when there is none. For
## callers that search every step (World.walk_to); Steer keeps the route.
func path_step(e, goal: Vector2i, radius: int) -> Vector2i:
	var route: Array[Vector2i] = find_path(e, goal, radius)
	if route.is_empty():
		return Vector2i.ZERO
	return route[0] - e.pos


## The shortest route from `e` to `goal` within `radius` tiles (by
## distance), every tile of it from the first step to the goal; empty when
## there is none. Breadth-first, neighbours in DIRS order. It walks round
## walls and whoever stands in the way; creatures keep off safe ground and
## ways out. The goal itself may be occupied (it is the target).
## Reuses two arrays the size of the map on the zone record (not saved):
## which search last reached a tile, and from which direction.
func find_path(e: Entity, goal: Vector2i, radius: int) -> Array[Vector2i]:
	if profile:
		prof["n:path"] = int(prof.get("n:path", 0)) + 1
	if _space != null:
		var npc_walker: bool = e.kind == "npc"
		var found: Array[Vector2i] = _space.find_path(_space_zone(), e.pos, goal, radius, npc_walker and (e.hostile or (e.faction != "" and map.side != e.faction)), npc_walker, occupancy)
		if profile and found.is_empty() and map.in_bounds(e.pos):
			prof["n:path_failed"] = int(prof.get("n:path_failed", 0)) + 1
		return found
	var z: Dictionary = zones[map.name]
	var width: int = map.width
	var size: int = width * map.height
	var stamp: PackedInt32Array = z.get("path_stamp", PackedInt32Array())
	if stamp.size() != size:
		stamp = PackedInt32Array()
		stamp.resize(size)
		stamp.fill(0)
		var fresh_from := PackedInt32Array()
		fresh_from.resize(size)
		z["path_stamp"] = stamp
		z["path_from"] = fresh_from
		z["path_gen"] = 0
	var came: PackedInt32Array = z["path_from"]
	var gen: int = int(z["path_gen"]) + 1
	z["path_gen"] = gen
	var queue: PackedInt32Array = z.get("path_queue", PackedInt32Array())
	z["path_queue"] = queue
	queue.clear()
	var start: Vector2i = e.pos
	var route: Array[Vector2i] = []
	if not map.in_bounds(start):
		return route
	var avoid_safe: bool = e.kind == "npc" and (e.hostile or (e.faction != "" and map.side != e.faction))
	var npc: bool = e.kind == "npc"
	stamp[start.y * width + start.x] = gen
	queue.append(start.y * width + start.x)
	var head := 0
	while head < queue.size():
		var pi: int = queue[head]
		head += 1
		var p := Vector2i(pi % width, pi / width)
		for k in 4:
			var n: Vector2i = p + DIRS[k]
			if not map.in_bounds(n):
				continue
			var ni: int = n.y * width + n.x
			if stamp[ni] == gen or distance(n, start) > radius:
				continue
			if n == goal:
				route.append(n)
				var at: Vector2i = p
				while at != start:
					route.append(at)
					at -= DIRS[came[at.y * width + at.x]]
				route.reverse()
				return route
			if map.is_blocked(n) or occupancy.has(n) or (avoid_safe and map.is_safe(n)):
				continue
			if npc and map.exits.has(n):
				continue
			stamp[ni] = gen
			came[ni] = k
			queue.append(ni)
	if profile:
		prof["n:path_failed"] = int(prof.get("n:path_failed", 0)) + 1
	return route


# --- persistence -----------------------------------------------------------

## `changed_only` (docs/SPEED.md S7c): only the zones changed since the
## last save ("dirty"), for a save kept as a folder of one file per zone;
## the rest stay as they were written. Every zone written is marked clean.
func save_state(changed_only: bool = false) -> Dictionary:
	# Never half a tick in a save.
	if mid_tick():
		step_some(-1)
	var world_zones := {}
	for zone_name in zones:
		var z: Dictionary = zones[zone_name]
		if changed_only and not z.get("dirty", true):
			continue
		z["dirty"] = false
		world_zones[zone_name] = zone_part(zone_name)
	return _save_head(world_zones)


## Bodies that moved between zones, counted: a save taken in pieces
## (`save_pieces_*`) is only whole if none did meanwhile.
var zone_moves := 0


## The zones a save in pieces will copy: the changed ones, as `save_state`.
func save_zone_names(changed_only: bool = true) -> Array:
	var out: Array = []
	for zone_name in zones:
		if not changed_only or zones[zone_name].get("dirty", true):
			out.append(zone_name)
	return out


## One zone of a save in pieces, marked clean: what `save_state` makes of it.
func save_one_zone(zone_name: String) -> Dictionary:
	zones[zone_name]["dirty"] = false
	return zone_part(zone_name)


## The rest of a save: everything but the zones, as the world stands now.
## A save in pieces takes its zones first, a few at a time over frames, and
## this last, so the zone parts are the older ones a folder save already
## allows (S7c: each says when it was saved).
func save_head(world_zones: Dictionary) -> Dictionary:
	if mid_tick():
		step_some(-1)
	return _save_head(world_zones)


func _save_head(world_zones: Dictionary) -> Dictionary:
	var seen := {}
	for zone_name in explored:
		seen[zone_name] = Marshalls.raw_to_base64(explored[zone_name])
	# The whole world as it stands (Phase M): every creature and person in
	# every zone, every pile on the ground, the clock and the dice.
	# The dice's state is a 64-bit number: as text, so JSON keeps every digit.
	# A server's world has no first player at times (SV6): its players are in
	# their character files, and the world file keeps none of them.
	return {"version": 2, "player": player.to_dict(tick) if player != null else {}, "explored": seen, "visited": visited.keys(),
		"tick": tick, "rng": str(world_dice.state), "next_id": _next_id, "player_id": player.id if player != null else -1, "zones": world_zones,
		"roster": roster.duplicate(true), "event": event.duplicate(true), "next_event": next_event,
		"groups": groups.duplicate(true), "next_group": _next_group, "invite": invite.duplicate()}


## One player as a character file keeps them (SERVER SV4): the body, the
## tiles they have seen and the zones they have visited. Timers are ticks
## left, so the file reads the same on a world whose clock is elsewhere.
func player_save(p) -> Dictionary:
	var seen := {}
	for zone_name in p.explored:
		seen[zone_name] = Marshalls.raw_to_base64(p.explored[zone_name])
	return {"player": p.to_dict(tick), "explored": seen, "visited": p.visited.keys()}


## A new character as a file keeps them (SERVER SV5, the creation screen over
## the network): made in a zone, saved, and taken out again, so no body is
## left behind. Empty when the class, race or zone is unknown.
func character_new(zone_name: String, class_id: String, race_id: String, char_name: String, faction: String, gender: String, head: int, city: String = "") -> Dictionary:
	if not zones.has(zone_name) or not Data.CLASSES.has(class_id) or not Data.RACES.has(race_id):
		return {}
	# Everyone starts Concord, in a start city (FACTIONS 12.2): the `faction`
	# asked for is ignored (an old client may still send "host").
	if city != "" and not Data.start_cities().has(city):
		return {}
	var home: String = map.name
	_use_zone(zone_name)
	var at: Vector2i = _free_near(map.spawn)
	_use_zone(home)
	var e = add_player(zone_name, at, class_id, race_id, char_name, "concord")
	e.gender = gender
	e.head = head
	if city != "" and zones.has(city):
		e.origin = city
		travel(city, zones[city]["map"].spawn, e)
		e.home_zone = city
	var saved: Dictionary = player_save(e)
	remove_player(e.id)
	return saved


## A saved character comes into the world (a login): put back where they
## were, or at their zone's spawn when that tile is now blocked, or in the
## start zone when their zone is gone. A team they were in is gone. Returns
## the body, or null when the data is not a character.
func player_restore(data: Dictionary):
	var d = data.get("player")
	if typeof(d) != TYPE_DICTIONARY or not d.has("class_id"):
		return null
	var zone_name: String = str(d.get("zone", start_zone))
	if not zones.has(zone_name):
		zone_name = start_zone
	var at := Vector2i(2, 2)
	if d.has("pos"):
		at = Vector2i(int(d["pos"][0]), int(d["pos"][1]))
	var home: String = map.name
	_use_zone(zone_name)
	if not is_walkable(at) or occupancy.has(at):
		at = _free_near(at if is_walkable(at) else map.spawn)
	_use_zone(home)
	var e = add_player(zone_name, at, Data.class_now(str(d["class_id"])), str(d.get("race_id", "human")), str(d.get("display_name", "")), str(d.get("side", "concord")))
	_use_zone(zone_name)
	e.from_dict(d, tick)
	e.group = -1
	e.zone = zone_name
	e.pos = at
	e.prev_pos = at
	occupancy[at] = e.id
	e.alive = e.hp > 0 and not e.ghost
	if not e.alive and not e.ghost:
		e.hp = e.max_hp
		e.alive = true
	while e.hotbar.size() < Data.HOTBAR_SLOTS:
		e.hotbar.append({})
	e.visited = {}
	for zn in data.get("visited", []):
		if zones.has(str(zn)):
			e.visited[str(zn)] = true
	e.visited[zone_name] = true
	var seen = data.get("explored", {})
	if typeof(seen) == TYPE_DICTIONARY:
		for zn in seen:
			if zones.has(str(zn)):
				var flags: PackedByteArray = Marshalls.base64_to_raw(str(seen[zn]))
				var m = zones[str(zn)]["map"]
				if flags.size() == m.width * m.height:
					e.explored[str(zn)] = flags
	reveal(e)
	_pz_dirty = true
	_use_zone(home)
	return e


## A server's world file back in (SV6): the same as `load_state` for the
## world and its teams, with no player in it.
func load_world_state(state: Dictionary) -> bool:
	if typeof(state.get("zones")) != TYPE_DICTIONARY:
		return false
	tick = int(state.get("tick", tick))
	_load_world(state)
	_off_walls()
	_load_teams(state)
	# A team that had a player in it lost them (they come back by their
	# character files, alone): what is left of it stands only if two remain.
	for gid in groups.keys():
		var g: Dictionary = groups[gid]
		var members: Array = []
		for id in g["members"]:
			if body_by_id(int(id)) != null:
				members.append(int(id))
		if members.size() < 2:
			for id in members:
				body_by_id(id).group = -1
			groups.erase(gid)
		else:
			g["members"] = members
			if not members.has(int(g["leader"])):
				g["leader"] = members[0]
	_pz_dirty = true
	_settle_zone()
	return true


func load_state(state: Dictionary) -> bool:
	if not state.has("player") or typeof(state["player"]) != TYPE_DICTIONARY:
		return false
	occupancy.erase(player.pos)
	# The tick first: saved timers are kept as ticks left (docs/SPEED.md S2).
	tick = int(state.get("tick", tick))
	player.from_dict(state["player"], tick)
	if zones.has(player.zone) and player.zone != map.name:
		_switch_zone(player.zone)
	player.zone = map.name
	_pz_dirty = true
	if not is_walkable(player.pos):
		var at: Vector2i = _free_near(map.spawn)
		player.pos = at
		player.prev_pos = at
	player.alive = player.hp > 0 and not player.ghost
	if not player.alive and not player.ghost:
		player.hp = player.max_hp
		player.alive = true
	if player.alive:
		occupancy[player.pos] = player.id
	while player.hotbar.size() < Data.HOTBAR_SLOTS:
		player.hotbar.append({})
	var seen = state.get("explored", {})
	if typeof(seen) == TYPE_DICTIONARY:
		for zone_name in seen:
			if zones.has(zone_name):
				var flags: PackedByteArray = Marshalls.base64_to_raw(str(seen[zone_name]))
				var m = zones[zone_name]["map"]
				if flags.size() == m.width * m.height:
					explored[str(zone_name)] = flags
	var been = state.get("visited", [])
	if typeof(been) == TYPE_ARRAY:
		for zone_name in been:
			if zones.has(str(zone_name)):
				visited[str(zone_name)] = true
	visited[map.name] = true
	if typeof(state.get("zones")) == TYPE_DICTIONARY:
		_load_world(state)
		_off_walls()
	for bag in state.get("bags", []):
		if typeof(bag) != TYPE_DICTIONARY or not zones.has(str(bag.get("zone", ""))):
			continue
		var at := Vector2i(int(bag["pos"][0]), int(bag["pos"][1]))
		var items := {}
		for item_id in bag.get("items", {}):
			if Data.ITEMS.has(str(item_id)):
				items[str(item_id)] = int(bag["items"][item_id])
		zones[str(bag["zone"])]["ground"][at] = {"items": items, "gold": int(bag.get("gold", 0)), "expires": -1, "bag": true}
	# A rogue's gear its new class may not use, when the bag was full (C0c):
	# set down once the zones' ground is loaded and the player stands where
	# it will stay.
	for item_id in player.spill:
		drop_on_ground(player.pos, item_id, 1, 0)
	player.spill.clear()
	_load_teams(state)
	reveal()
	return true


## After a load: bodies saved on a tile that is now blocked (a map changed
## under the save: Thornhold's old moor tiles are the High Square's now,
## docs/MAPS.md 8) stand on a free tile near the zone's spawn instead, and
## a creature's home there too when its home is walled in.
func _off_walls() -> void:
	var current: String = map.name
	for zn in zones:
		var m = zones[zn]["map"]
		var stuck: Array = []
		for id in zones[zn]["entities"]:
			var e = zones[zn]["entities"][id]
			if e != player and m.is_blocked(e.pos):
				stuck.append(e)
		if stuck.is_empty():
			continue
		_use_zone(zn)
		for e in stuck:
			if occupancy.get(e.pos, -1) == e.id:
				occupancy.erase(e.pos)
			var at: Vector2i = _free_near(map.spawn)
			if at.x < 0:
				at = map.spawn
			e.pos = at
			e.prev_pos = at
			if map.is_blocked(e.home):
				e.home = at
			if e.alive and not e.ghost:
				occupancy[at] = e.id
			zones[zn]["dirty"] = true
	_use_zone(current)


## Teams after a load (docs/AI.md T1): where everyone is, the records with
## their ids as they are now (the player's id changes on load; a few others
## were renumbered), old saves' parties as teams, and memories of the
## player under its new id.
func _load_teams(state: Dictionary) -> void:
	where = {}
	for zone_name in zones:
		for id in zones[zone_name]["entities"]:
			where[int(id)] = zone_name
		# Loading makes and drops bodies on the way: count afresh (FIXES P3).
		_count_watchers(zones[zone_name])
	var old_pid: int = int(state.get("player_id", -1))
	var now_id := func(raw) -> int:
		var id: int = int(raw)
		if id == old_pid and player != null:
			return player.id
		return int(_renamed.get(id, id))
	groups = {}
	_next_group = int(state.get("next_group", 1))
	var saved = state.get("groups", {})
	if typeof(saved) == TYPE_DICTIONARY:
		for raw in saved:
			var g: Dictionary = saved[raw]
			var members: Array = []
			for m in g.get("members", []):
				members.append(now_id.call(m))
			var anchor: Array = g.get("anchor", [0, 0])
			groups[int(g["id"])] = {
				"id": int(g["id"]), "kind": str(g.get("kind", "team")), "leader": now_id.call(g["leader"]), "members": members,
				"intent": str(g.get("intent", "hunt")), "focus": now_id.call(g.get("focus", -1)) if int(g.get("focus", -1)) >= 0 else -1,
				"anchor": [int(anchor[0]), int(anchor[1])], "anchor_zone": str(g.get("anchor_zone", "")),
				"hold": bool(g.get("hold", false)), "formed": int(g.get("formed", 0)),
			}
			_next_group = maxi(_next_group, int(g["id"]) + 1)
	for zone_name in zones:
		for id in zones[zone_name]["entities"]:
			var e = zones[zone_name]["entities"][id]
			if e.group >= 0 and not groups.has(e.group):
				e.group = -1
			if e.kind == "adventurer" and old_pid >= 0 and player != null and old_pid != player.id:
				for key in ["people", "asked"]:
					var known: Dictionary = e.mind.get(key, {})
					if known.has(str(old_pid)):
						known[str(player.id)] = known[str(old_pid)]
						known.erase(str(old_pid))
	if player != null and player.group >= 0 and not groups.has(player.group):
		player.group = -1
	invite = {}
	var inv = state.get("invite", {})
	if typeof(inv) == TYPE_DICTIONARY and inv.has("from"):
		invite = {"from": now_id.call(inv["from"]), "until": int(inv.get("until", 0))}
	# An old save's parties (the leader's id on each member) become teams.
	for zone_name in zones:
		for id in zones[zone_name]["entities"].keys():
			var e = zones[zone_name]["entities"][id]
			if e.kind != "adventurer" or e._legacy_party < 0:
				continue
			var lead_id: int = now_id.call(e._legacy_party)
			e._legacy_party = -1
			if lead_id == e.id:
				continue
			var leader = body_by_id(lead_id)
			if leader == null or leader == e or e.group >= 0:
				continue
			if leader.group < 0:
				Group.form(self, leader, e)
			else:
				Group.join(self, leader.group, e)


# --- living towns (docs/PEOPLE.md 5, P3) ------------------------------------

func is_townsfolk(e) -> bool:
	return Towns.is_townsfolk(self, e)


## The town's spots in the zone in use, worked out once from where its folk
## stand: {"merchant": tile, "banker": tile, "healer": tile} (the tile in
## front of each, toward the square), "fountain", and lists of "gate" and
## "bench" tiles. Empty when the zone has no town.
func town_spots() -> Dictionary:
	return Towns.town_spots(self)


## Steps to `goal` over the whole map, worked out once per goal and zone (a
## breadth-first distance field ignoring who stands where), so many walkers
## share one search (docs/PEOPLE.md 4.2).
func flow(goal: Vector2i) -> PackedInt32Array:
	return Towns.flow(self, goal)


## How many steps from `p` to `goal` (-1: no way).
func steps_to(p: Vector2i, goal: Vector2i) -> int:
	return Towns.steps_to(self, p, goal)


## One step along the flow toward `goal`. Blocked for a second, it steps
## around (nobody swaps places, TWEAKS R6). True when it moved.
func walk_to(e, goal: Vector2i) -> bool:
	return Towns.walk_to(self, e, goal)


## The queue at a spot (merchant, banker, healer): ids in the order they
## joined. Rebuilt from the walkers themselves, so it needs no saving.
func spot_queue(kind: String) -> Array:
	return Towns.spot_queue(self, kind)


func book(e, kind: String) -> void:
	Towns.book(self, e, kind)


func unbook(e) -> void:
	Towns.unbook(self, e)


## Walks a queued errand: the first in line goes to the counter, the rest
## wait a couple of tiles off. True once it stands at the counter.
func walk_queue(e) -> bool:
	return Towns.walk_queue(self, e)


## An adventurer at the merchant's counter: sells what it picked up, buys
## potions and arrows back to what it carries out. Quiet: no "You..." lines.
func adventurer_shop(e) -> void:
	Towns.adventurer_shop(self, e)


## Gold above what it likes to carry goes to the bank.
func adventurer_bank(e) -> void:
	Towns.adventurer_bank(self, e)


# --- sessions (docs/PEOPLE.md 7.6, P4) ------------------------------------------

## Starts the roster and fills the world for the hour at once (a world just
## opened is already busy).
func start_sessions() -> void:
	sessions = true
	var current: String = map.name
	Sessions.check(self, true)
	_use_zone(current)


## The body of a roster character, or null when offline.
func body_of(idx: int):
	var c: Dictionary = roster["chars"][idx]
	if not c["online"] or not zones.has(str(c["zone"])):
		return null
	return bodies_of(str(c["zone"])).get(int(c["id"]))


func _adventurers_in_zone() -> int:
	var n := 0
	for id in entities:
		if entities[id].kind == "adventurer":
			n += 1
	return n


## A tile in the field to log in at for the first time: open ground away
## from the town, its gates and its ways out.
func _field_tile(r: RandomNumberGenerator) -> Vector2i:
	for t in range(60):
		var at := Vector2i(Dice.between(r, 3, map.width - 4), Dice.between(r, 3, map.height - 4))
		if is_walkable(at) and not map.is_safe(at) and not map.exits.has(at) and distance(at, map.spawn) >= 14:
			return at
	return _free_near(map.spawn)


## Gives a roster character a body where it logged out (or, the first time,
## in the field of its zone). False when its zone is full or there is no room.
func log_in(idx: int, length: int, r: RandomNumberGenerator) -> bool:
	var c: Dictionary = roster["chars"][idx]
	var zone: String = str(c["zone"])
	if not zones.has(zone) or c["online"]:
		return false
	var current: String = map.name
	_use_zone(zone)
	# A far zone is brought up to now before anyone joins it (S7b).
	if int(zones[zone].get("tier", 0)) == 2:
		Outline.catch_up(self, tick)
	var done := false
	var cap: int = Sessions.CAP_TOWN if map.town != "" else Sessions.CAP_FIELD
	if _adventurers_in_zone() < cap:
		var at := Vector2i(-1, -1)
		if int(c["pos"][0]) >= 0:
			at = _free_near(Vector2i(int(c["pos"][0]), int(c["pos"][1])))
			# Walled in: a map changed under the record (Thornhold's old moor
			# tiles are the High Square's now, docs/MAPS.md 8).
			if at.x < 0:
				at = _free_near(map.spawn)
		else:
			at = _field_tile(r)
		if at.x >= 0:
			var e = null
			if typeof(c["body"]) == TYPE_DICTIONARY:
				e = _adventurer_from_dict(c["body"])
				if e != null:
					e.id = int(c["id"])
					e.pos = at
					e.prev_pos = at
					entities[e.id] = e
					_watch(zones[map.name], e, 1)
					occupancy[at] = e.id
					Senses.touch(self, e, true)
			else:
				e = spawn_adventurer(c["spec"], at)
				c["id"] = e.id
			if e != null:
				# A fresh session (docs/AI.md T1): no team, no kept path, no
				# action under way; what it remembers stays. It notes where
				# it came in, to go back there if a team takes it elsewhere.
				e.group = -1
				e.path = []
				e.path_goal = Vector2i(-1, -1)
				e.path_wait = 0
				e.path_fails = 0
				e.last_hit = -1
				for key in ["why", "task", "last_seen", "next", "band_since", "gone_since", "go_home"]:
					e.mind.erase(key)
				e.mind["from"] = {"zone": zone, "pos": [at.x, at.y]}
				where[e.id] = zone
				e.record = idx
				e.session_end = tick + length
				e.logout_at = -1
				e.activity = ""
				e.target_id = -1
				c["online"] = true
				roster["players"][int(c["player"])]["online"] = idx
				roster["online"] = int(roster["online"]) + 1
				_emit("login", {"pos": at, "id": e.id, "name": e.display_name})
				done = true
	_use_zone(current)
	return done


## The body leaves the world; the record keeps it exactly as it was.
func log_out(e) -> void:
	var idx: int = e.record
	if idx < 0 or roster.is_empty() or idx >= roster["chars"].size():
		return
	# Out of its team before its body is stored (docs/AI.md T1).
	if e.group >= 0:
		Group.leave(self, e, "session")
	var go_home: bool = bool(e.mind.get("go_home", false))
	var came_from = e.mind.get("from")
	e.mind.erase("go_home")
	Towns.unbook(self, e)
	e.session_end = -1
	e.logout_at = -1
	e.activity = ""
	e.target_id = -1
	for id in entities:
		if entities[id].claimed_by == e.id:
			entities[id].claimed_by = -1
	var c: Dictionary = roster["chars"][idx]
	c["body"] = e.to_adventurer_dict(tick)
	c["zone"] = map.name
	c["pos"] = [e.pos.x, e.pos.y]
	# Left a team away from where it came in: it comes back there next time.
	if go_home and typeof(came_from) == TYPE_DICTIONARY and zones.has(str(came_from.get("zone", ""))):
		c["zone"] = str(came_from["zone"])
		c["pos"] = [int(came_from["pos"][0]), int(came_from["pos"][1])]
	c["id"] = e.id
	c["online"] = false
	roster["players"][int(c["player"])]["online"] = -1
	roster["online"] = int(roster["online"]) - 1
	if occupancy.get(e.pos, -1) == e.id:
		occupancy.erase(e.pos)
	if entities.get(e.id) == e:
		_watch(zones[map.name], e, -1)
	entities.erase(e.id)
	where.erase(e.id)
	_emit("logout", {"pos": e.pos, "id": e.id, "name": e.display_name})


## An adventurer from its saved dictionary (a save, or a roster record).
func _adventurer_from_dict(d: Dictionary):
	if typeof(d.get("character")) != TYPE_DICTIONARY:
		return null
	var ch: Dictionary = d["character"]
	# A rogue from an old save comes back an assassin (CLASSES C0c), a wanderer a warrior (C0d).
	var cls: String = str(ch.get("class_id", ""))
	if cls == "rogue":
		cls = "assassin"
	elif cls == "wanderer":
		cls = "warrior"
	if not Data.CLASSES.has(cls) or not Data.RACES.has(str(ch.get("race_id", ""))):
		return null
	var e = _new_character("adventurer", cls, str(ch["race_id"]), str(ch.get("display_name", "")))
	e.from_dict(ch, tick)
	e.load_mind(d.get("mind", {}))
	e.from_npc_dict(d, tick)
	return e


## Moves an entity to another zone, at the free tile nearest `at` there
## (an event's caravan, escort or hunting squad crossing an edge).
func move_to_zone(e, zone_name: String, at: Vector2i) -> void:
	if not zones.has(zone_name):
		return
	var current: String = map.name
	# A far zone is brought up to now before anyone joins it (S7b).
	if int(zones[zone_name].get("tier", 0)) == 2 and int(zones[zone_name].get("as_of", tick)) < tick:
		_use_zone(zone_name)
		Outline.catch_up(self, tick)
		_use_zone(current)
	var from: Dictionary = zones[current] if zones[current]["entities"].has(e.id) else {}
	for z in zones:
		if zones[z]["entities"].get(e.id) == e:
			from = zones[z]
	if not from.is_empty():
		if from["occupancy"].get(e.pos, -1) == e.id:
			from["occupancy"].erase(e.pos)
		_watch(from, e, -1)
		from["entities"].erase(e.id)
		zone_moves += 1
	_use_zone(zone_name)
	var spot: Vector2i = _free_near(at)
	if spot.x < 0:
		spot = at
	e.pos = spot
	e.prev_pos = spot
	e.home = spot
	if entities.get(e.id) != e:
		_watch(zones[map.name], e, 1)
	entities[e.id] = e
	occupancy[spot] = e.id
	where[e.id] = zone_name
	Senses.touch(self, e, true)
	_use_zone(current)


## Someone of the character's own faction: a character of its side or a
## soldier of its side's group.
func _own_kind(e, other) -> bool:
	var g: String = side_group(e.side)
	if g == "" or g == "renegade":
		return false
	if is_character(other):
		return side_group(other.side) == g
	return other.faction != "" and side_group(other.faction) == g


## Turns safe mode on or off (key P).
func toggle_safe_mode(e) -> void:
	e.safe_mode = not e.safe_mode
	_tell(e, "Safe mode on: you will not strike your own." if e.safe_mode else "Safe mode off: you can strike anyone, your own faction too. Doing so makes you a renegade.")


# --- meditation and hiding (PLAN 7.9) --------------------------------------

## F6: sit and meditate, or stand up. Only with mana to recover and no fight
## in the last few seconds.
func try_meditate(e) -> bool:
	return Crafts.try_meditate(self, e)


func _meditate_second(e) -> void:
	Crafts._meditate_second(self, e)


## O: one try at hiding. It may fail; every try trains the skill. Not in a
## fight's thick, not while carrying the Relic, and not too fast.
func try_hide(e) -> bool:
	return Crafts.try_hide(self, e)


## Attacking, shooting or casting: meditation ends; from hiding, the blow is
## an ambush (it hits harder) and gives you away.
func _act_breaks_stillness(e) -> void:
	Crafts._act_breaks_stillness(self, e)


func _still_broken(e, why: String) -> void:
	Crafts._still_broken(self, e, why)


# --- herbs and thrown weapons (PLAN 7.3, 7.9) ----------------------------------


## Throws a knife or an axe from the bag at whoever stands on `target_pos`:
## no bow needed, short range, its own skill (Throwing).
func try_throw(e, item_id: String, target_pos: Vector2i) -> bool:
	return Crafts.try_throw(self, e, item_id, target_pos)


# --- horses and tickets (PLAN 7.10) -------------------------------------------

## J: mount the best horse in the bag your level allows, or dismount. Not in
## a town, a dungeon, as a ghost, mid-fight, or while meditating or hidden.
func try_ride(e) -> bool:
	return Travel.try_ride(self, e)


func dismount(e, why: String) -> void:
	Travel.dismount(self, e, why)


## A passage's price between two landmasses, less your faction's reputation
## discount in its own towns.
func ticket_price(from_land: String, to_land: String, e) -> int:
	return Travel.ticket_price(self, from_land, to_land, e)


## The best boat a character carries and can handle (its level and
## Navigation), or ""; `ship_only` for the open sea (PLAN 7.10).
func _boat_of(e, ship_only: bool = false) -> String:
	return Travel._boat_of(self, e, ship_only)
