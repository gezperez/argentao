extends RefCounted
## One actor in the world: the player or a creature.

const Data = preload("res://sim/data.gd")
const Rules = preload("res://sim/link/rules.gd")
const Combat = preload("res://sim/combat.gd")
## Tiles per side of a senses bucket: equal to Senses.CELL (test_senses checks).
const CELL_TILES := 8
## Rings of buckets round a character whose sleepers it wakes (S3): two
## cover every creature's aggro range (test_dormant checks the widest).
const WAKE_RINGS := 2

var id := 0
var kind := "npc"
var template := ""
var class_id := "warrior"
var race_id := "human"
## attribute name -> value (players only)
var attrs := {}
## The attribute bonuses of the worn pieces as last applied to the stored
## numbers (Combat.refresh_worn). Not saved: worked out again from the
## equipment on load, since the saved numbers already include them.
var worn_applied := {}
## Spells known from before the Magic gates (docs/SPELLS.md S0) that the
## character's Magic does not reach: still castable. Worked out on load.
var grandfathered: Array = []
## Items a migrated rogue had to take off with a full bag (CLASSES C0c),
## for the world to set down on load. Not saved.
var spill: Array = []
## The tick a Homeward Gate opens (SPELLS S3), 0 when none is opening.
var gate_at := 0
## What a player has seen and is asked (SERVER SV2): the maps stood on (name
## -> true), the tiles seen (map name -> flags), an open question from a
## townsperson or the harbour master, and a team invitation ({"from",
## "until"}). Empty on creatures.
var visited := {}
var explored := {}
var ask := {}
var harbour_ask := {}
var invite := {}
## Events this player has heard and not yet been given (their link takes them).
var inbox: Array = []
## The next blow or shot readied by a warrior spell (SPELLS S4): "what"
## (eclipse, pierce), "left" blows, "until" the tick it lapses; {} when none.
var next_blow := {}
## Name of the map the entity is on.
var zone := ""
## The map whose town the character last walked into; it wakes there after
## dying. "" means the world's starting map.
var home_zone := ""
## A character who has not yet sailed from the Isle of First Light; capped at
## Data.ISLE_LEVEL_CAP until then. Creatures are never newcomers.
var newcomer := false
## Dead and walking as a ghost (IAO): sees everything, touches nothing,
## until a priest brings it back. Not alive, and on no tile anyone else needs.
var ghost := false
## The side the character follows (docs/FACTIONS.md): "concord" (everyone is
## born a citizen) or "unsworn" (chosen when leaving the Isle).
var side := "concord"
## A creature's side ("concord", "host"), from its template; "" for most.
var faction := ""
## Kills for life (FACTIONS 12.3): of characters of the Unsworn or the Host
## (the Dawn Guard's count), and of every character (the Ember Host's).
var army_kills := 0
var ember_kills := 0
## Changes of side so far, play ticks left before the pardon (-1: none asked),
## and Concord soldiers killed since renouncing (each lengthens the wait).
var side_changes := 0
## The army served ("dawn_guard", "ember_host" or ""), the rank in it, and
## the armies joined at least once (the joining experience is paid once).
var army := ""
var rank := 0
var armies_joined := {}
var pardon_left := -1
var concord_kills := 0
var display_name := ""
var color := "ffffff"

## Where it stands. Writing it keeps the zone's senses grid exact
## (docs/FIXES.md P7): the bucket follows the body.
var pos := Vector2i.ZERO:
	set(value):
		pos = value
		if _grid_ref != null:
			_regrid()
var prev_pos := Vector2i.ZERO
var heading := Vector2i(0, 1)
var home := Vector2i.ZERO
var moved_tick := -1000

var hostile := false
var vendor := false
var banker := false
var crafter := false
var family := ""
var boss := false
## Ticks between swings.
var attack_delay := 16
## For the bestiary feats: when the player first hit it, and whether it ever hurt them.
var first_blow_tick := -1
var hurt_player := false
## Alive or not. A dead body is in no bucket of the senses grid (P7).
var alive := true:
	set(value):
		alive = value
		if _grid_ref != null:
			_regrid()
## The tick a dead body comes back (docs/SPEED.md S2).
var respawn_at := 0
## The senses grid this body is filed in (a WeakRef to Senses' holder, so
## the grid and its bodies hold no cycle) and its bucket there, or -1. Not
## saved: the grid is a cache (docs/FIXES.md P7).
var _grid_ref: WeakRef = null
var cell := -1

var level := 1
var xp := 0
var gold := 0
var max_hp := 1
var hp := 1
var max_mana := 0
var mana := 0
var max_sta := 0
var sta := 0
## Hundredths of a stamina point earned and not yet paid (Survival speeds the regeneration, docs/TWEAKS.md R8); below 100, saved with the body.
var sta_carry := 0
var min_hit := 1
var max_hit := 1
var armor := 0
var hp_gain := 10
var mana_gain := 5
var skills := {"melee": 0, "evasion": 0, "magic": 0}
var inventory := {}
## slot name -> item id
var equipment := {}
## Items and gold kept in the town vault. They are safe from death.
var bank := {}
var bank_gold := 0
## quest id -> {"state": "active" | "done", "progress": int}
var quests := {}
## creature id -> {"kills": int, "rank": int, "fast": bool, "clean": bool, "spree": bool, "recent": [ticks]}
var bestiary := {}
## Quick slots, fired by the number keys. Each is {} (empty) or
## {"kind": "item" | "spell", "id": String}.
var hotbar: Array = []
## Spells learned from scrolls (docs/AI.md H2), on top of the class's.
var learned: Array = []
## When each warrior technique is ready again (docs/AI.md H3): spell id
## to tick. Techniques keep their own cooldowns, apart from cast_at.
var spell_ready := {}
## Status effects: effect name -> ticks left (see Data.EFFECTS).
var effects := {}
## Damage per second of each damage-over-time effect, and who caused it
## (entity id), for the effects that have one.
var effect_power := {}
var effect_source := {}
## Creature abilities (ids in Data.CREATURE_SPELLS), the share of control
## effects it takes (1.0 full, 0.4 short), its chance to shrug one off, and
## the flat damage it takes off each spell.
var abilities: Array = []
var control := 1.0
var shrug := 0.0
var ward := 0
## Ability id -> the tick it can be used again.
var ability_ready := {}
## A gaze being gathered: {"ability", "target", "at"} or empty.
var gaze := {}
## Set by a pounce: the creature's next landed blow cannot be blocked.
var sure_blow := false
## Health a creature regains every second (snow trolls), 0 for most.
var regen := 0
## A strike from the sky being gathered: {"ability", "at", "centre"} or empty.
var rain := {}
## Threat on this fighter, by entity id (docs/PEOPLE.md 6.2), and the one it
## is fighting now (-1: none).
var threat := {}
## What an adventurer saw at its last decision (sim/ai/senses.gd look()).
## Not saved: refilled at each decision.
var percept := {}
var target_id := -1
## Attack tokens held on this character, by attacker id: {"kind", "until"}
## (PEOPLE 6.3). Only characters hand them out.
var tokens := {}
## The character who struck this creature first and so owns the fight
## (IAO's claim, PEOPLE 6.4); -1 when unclaimed.
var claimed_by := -1
## An adventurer's personality (0-1: boldness, greed, loyalty), wealth, the
## kit it restocks after a death, what it is doing, where it means to loot,
## and the tick it may next speak (docs/PEOPLE.md 3.1, 4).
var bold := 0.5
var greedy := 0.5
var loyal := 0.5
var rich := false
var kit := {}
var activity := ""
## The reasoner's state (docs/AI.md 3.3): what won the last decision
## ("why") and whatever an action keeps. Saved whole.
var mind := {}
var loot_at := Vector2i(-1, -1)
var speak_ready := 0
## Town errands (docs/PEOPLE.md 5): the spot it is going to ("merchant",
## "fountain"...), the tile, until when it stays, when it joined the spot's
## queue (-1: not queued), how long it has been blocked, errands finished.
var errand := ""
var goal := Vector2i(-1, -1)
var wait_until := 0
var booked := -1
var blocked_ticks := 0
## Steering (docs/AI.md A2, sim/ai/steer.gd): the rest of the route a
## search found (tiles, next first, at most 8), the goal it led to, the tick
## before which it does not search again, and failed searches in a row.
var path: Array = []
var path_goal := Vector2i(-1, -1)
var path_wait := 0
var path_fails := 0
var errands_done := 0
## Sessions (PEOPLE 7.6): its roster record, when its session ends, and
## when it vanishes while logging out in the field (-1: not set).
var record := -1
## P5: victims of war by id -> tick (points once in a while per victim).
var war_kills := {}
## Phase H: reputation per side ("concord", "host"), and a soldier kept to
## a post (an event's squad).
var reputation := {}
var guard_post := false
## What it carries for an event ("relic"), or "".
var carrying := ""
## A creature dressed for its region (Data.REGION_SKINS): a colour laid
## over its sprite, "" for none. Set from the map it is made on.
var tint := ""
## New skills' states (PLAN 7.9): meditating, hidden, the hidden first
## blow under way, when it last fought, and when it may try hiding again.
var meditating := false
var hidden := false
var ambush := false
var last_fight := -100000
var hide_ready := 0
## The horse it rides (an item id), or "" on foot (PLAN 7.10).
var mounted := ""
## In a boat on the water (PLAN 7.10 M2).
var sailing := false
## Safe mode (IAO's seguro, FACTIONS 11): on, no striking your own faction.
## The faction a renegade left (for the pardon), or "".
var safe_mode := true
var former_side := ""
## Chosen at creation: looks (art later) and the city of origin.
var gender := "male"
var head := 0
var origin := ""
## Its team (docs/AI.md T1): the id of a record in World.groups, -1 alone;
## who it last struck and when (a team's focus); how willing it is to team
## up (0 to 1, adventurers). An old save's party (its leader's id) is kept
## in _legacy_party until World turns it into a team.
var group := -1
var last_hit := -1
var last_hit_tick := -100000
var sociable := 0.5
var _legacy_party := -1
## An NPC's kind for the zone loop (FIXES P2), worked out on its first tick:
## 1 townsfolk, 2 a caravan, 3 a creature or soldier, 0 not yet known. Not
## saved: it follows from the template.
var npc_role := 0
## A fighter's remembered attack spell and line of sight (FIXES P4): the
## spell for a key of level * 100 + spells learned, worked out again when
## it changes (not saved: it follows from them); whether the target
## fight_seen_id was in sight at the last look, every 4 ticks (saved: it
## decides shots between looks, so a loaded world must have it).
var fight_spell := ""
var fight_spell_key := -1
var fight_seen := true
var fight_seen_id := -1
var session_end := -1
var logout_at := -1
## Each skill's value when the character was made (class plus creation
## points). Skill caps climb from here to 100 at the highest level.
var skill_base := {}
## Practice earned toward each skill's next point (see Data.PRACTICE_*).
var practice := {}

var move_delay := 6
## Timers are the tick each one comes due (docs/SPEED.md S2): ready means
## `w.tick >= move_at`. Saved as ticks left, under the old names.
var move_at := 0
## A creature that finds its target at a diagonal waits until this tick
## before stepping round to face it (-1: not waiting). Not saved.
var flank_until := -1
var attack_at := 0
var cast_at := 0
var item_at := 0
## The last tick this body's turn came in its zone's loop (World._due). Not saved.
var last_turn := -1
## How many decisions it has made (docs/SPEED.md S5's test that nobody
## starves). Not saved.
var decisions := 0

var aggro_range := 0
var xp_reward := 0
var gold_min := 0
var gold_max := 0


## Effects as ticks left (the save's form), from the ticks they end at.
func _effects_left(now: int) -> Dictionary:
	var left := {}
	for k in effects:
		left[k] = maxi(0, int(effects[k]) - now)
	return left


## `now`: the world's tick, for the timers kept as ticks left.
func to_dict(now: int = 0) -> Dictionary:
	return {
		"display_name": display_name, "class_id": class_id, "zone": zone, "home_zone": home_zone, "newcomer": newcomer, "ghost": ghost, "side": side, "army_kills": army_kills, "ember_kills": ember_kills, "side_changes": side_changes, "army": army, "rank": rank, "armies_joined": armies_joined.duplicate(), "pardon_left": pardon_left, "concord_kills": concord_kills, "war_kills": war_kills.duplicate(), "reputation": reputation.duplicate(), "carrying": carrying, "safe_mode": safe_mode, "former_side": former_side, "meditating": meditating, "hidden": hidden, "last_fight": last_fight, "hide_ready": hide_ready, "mounted": mounted, "sailing": sailing, "gender": gender, "head": head, "origin": origin,
		"group": group, "last_hit": last_hit, "last_hit_tick": last_hit_tick,
		"race_id": race_id, "attrs": attrs.duplicate(), "max_sta": max_sta, "sta": sta, "sta_carry": sta_carry,
		"hp_gain": hp_gain, "mana_gain": mana_gain,
		"pos": [pos.x, pos.y],
		"level": level, "xp": xp, "gold": gold,
		"max_hp": max_hp, "hp": hp, "max_mana": max_mana, "mana": mana,
		"min_hit": min_hit, "max_hit": max_hit, "armor": armor,
		"skills": skills.duplicate(), "inventory": inventory.duplicate(),
		"equipment": equipment.duplicate(),
		"bank": bank.duplicate(), "bank_gold": bank_gold,
		"quests": quests.duplicate(true), "bestiary": bestiary.duplicate(true), "hotbar": hotbar.duplicate(true),
		"effects": _effects_left(now), "effect_power": effect_power.duplicate(), "skill_base": skill_base.duplicate(), "practice": practice.duplicate(),
		"tokens": tokens.duplicate(true),
		"learned": learned.duplicate(), "spell_ready": spell_ready.duplicate(),
		# Saved since spells became scrolls (docs/ITEMS.md I7).
		"scrolls": true,
		# A gate opening (SPELLS S3): the ticks left.
		"gate_in": maxi(0, gate_at - now) if gate_at > 0 else 0,
		# A readied blow (SPELLS S4): its kind, the blows left, the ticks left.
		"next_blow": {"what": next_blow["what"], "left": next_blow["left"], "in": int(next_blow["until"]) - now, "ticks": int(next_blow.get("ticks", 0))} if not next_blow.is_empty() else {},
	}


## A creature or townsperson as it stands now, for the world save (its
## template gives the rest).
func to_npc_dict(now: int = 0) -> Dictionary:
	return {
		"id": id, "template": template, "pos": [pos.x, pos.y], "home": [home.x, home.y],
		"heading": [heading.x, heading.y], "hp": hp, "alive": alive, "respawn_in": maxi(0, respawn_at - now),
		# Signed: "ready 2 ticks ago" is -2. A far zone's acting-late rule
		# reads that history (docs/SPEED.md S5); old saves, never below 0,
		# load the same.
		"move_cd": move_at - now, "attack_cd": attack_at - now, "cast_cd": cast_at - now,
		"item_cd": item_at - now, "mana": mana, "sta": sta, "sta_carry": sta_carry,
		"effects": _effects_left(now), "effect_power": effect_power.duplicate(), "effect_source": effect_source.duplicate(),
		"ability_ready": ability_ready.duplicate(), "flank_until": flank_until, "sure_blow": sure_blow,
		"first_blow_tick": first_blow_tick, "hurt_player": hurt_player,
		"gaze": _vec_dict(gaze), "rain": _vec_dict(rain),
		"threat": threat.duplicate(), "target_id": target_id, "tokens": tokens.duplicate(true), "claimed_by": claimed_by,
		"errand": errand, "goal": [goal.x, goal.y], "wait_until": wait_until, "booked": booked,
		"blocked_ticks": blocked_ticks, "errands_done": errands_done, "activity": activity, "speak_ready": speak_ready,
		"guard_post": guard_post,
		"path": _path_list(), "path_goal": [path_goal.x, path_goal.y], "path_wait": path_wait, "path_fails": path_fails,
		"fight_seen": fight_seen, "fight_seen_id": fight_seen_id,
	}


## An adventurer: the character as the player saves it, plus its mind.
func to_adventurer_dict(now: int = 0) -> Dictionary:
	var d: Dictionary = to_npc_dict(now)
	d["character"] = to_dict(now)
	d["mind"] = {"bold": bold, "greedy": greedy, "loyal": loyal, "rich": rich, "kit": kit.duplicate(true),
		"activity": activity, "loot_at": [loot_at.x, loot_at.y], "speak_ready": speak_ready,
		"record": record, "session_end": session_end, "logout_at": logout_at, "sociable": sociable,
		"state": mind.duplicate(true)}
	return d


func load_mind(m: Dictionary) -> void:
	bold = float(m.get("bold", 0.5))
	greedy = float(m.get("greedy", 0.5))
	loyal = float(m.get("loyal", 0.5))
	rich = bool(m.get("rich", false))
	kit = {}
	var k = m.get("kit", {})
	if typeof(k) == TYPE_DICTIONARY and k.has("equipment"):
		var eq := {}
		for slot in k["equipment"]:
			eq[str(slot)] = str(k["equipment"][slot])
		kit = {"equipment": eq, "red": int(k.get("red", 0)), "blue": int(k.get("blue", 0)), "arrows": int(k.get("arrows", 0))}
	activity = str(m.get("activity", ""))
	var la = m.get("loot_at", [-1, -1])
	loot_at = Vector2i(int(la[0]), int(la[1]))
	speak_ready = int(m.get("speak_ready", 0))
	record = int(m.get("record", -1))
	session_end = int(m.get("session_end", -1))
	logout_at = int(m.get("logout_at", -1))
	sociable = float(m.get("sociable", 0.5))
	_legacy_party = int(m.get("party", -1))
	mind = _restored(m.get("state", {}))


## A saved mind as it was: whole numbers back to ints (saves bring floats
## back), keys and strings as they are.
static func _restored(v):
	if typeof(v) == TYPE_DICTIONARY:
		var out := {}
		for k in v:
			out[str(k)] = _restored(v[k])
		return out
	if typeof(v) == TYPE_ARRAY:
		var arr: Array = []
		for x in v:
			arr.append(_restored(x))
		return arr
	if typeof(v) == TYPE_FLOAT and v == floorf(v):
		return int(v)
	return v


func _path_list() -> Array:
	var out: Array = []
	for step in path:
		out.append([step.x, step.y])
	return out


## Restores what to_npc_dict saved onto a creature freshly made from its template.
func from_npc_dict(d: Dictionary, now: int = 0) -> void:
	pos = Vector2i(int(d["pos"][0]), int(d["pos"][1]))
	prev_pos = pos
	home = Vector2i(int(d["home"][0]), int(d["home"][1]))
	heading = Vector2i(int(d.get("heading", [0, 1])[0]), int(d.get("heading", [0, 1])[1]))
	hp = int(d.get("hp", hp))
	alive = bool(d.get("alive", true))
	# Saved as ticks left (old saves too): due that many ticks from now.
	respawn_at = now + int(d.get("respawn_in", 0))
	move_at = now + int(d.get("move_cd", 0))
	attack_at = now + int(d.get("attack_cd", 0))
	cast_at = now + int(d.get("cast_cd", 0))
	item_at = now + int(d.get("item_cd", 0))
	mana = int(d.get("mana", mana))
	sta = int(d.get("sta", sta))
	sta_carry = int(d.get("sta_carry", sta_carry))
	effects = {}
	for key in d.get("effects", {}):
		if Data.EFFECTS.has(str(key)):
			effects[str(key)] = now + int(d["effects"][key])
	effect_power = {}
	for key in d.get("effect_power", {}):
		effect_power[str(key)] = int(d["effect_power"][key])
	effect_source = {}
	for key in d.get("effect_source", {}):
		effect_source[str(key)] = int(d["effect_source"][key])
	ability_ready = {}
	for key in d.get("ability_ready", {}):
		ability_ready[str(key)] = int(d["ability_ready"][key])
	flank_until = int(d.get("flank_until", -1))
	sure_blow = bool(d.get("sure_blow", false))
	first_blow_tick = int(d.get("first_blow_tick", -1))
	hurt_player = bool(d.get("hurt_player", false))
	gaze = _dict_vec(d.get("gaze", {}))
	rain = _dict_vec(d.get("rain", {}))
	guard_post = bool(d.get("guard_post", false))
	errand = str(d.get("errand", ""))
	var g = d.get("goal", [-1, -1])
	goal = Vector2i(int(g[0]), int(g[1]))
	wait_until = int(d.get("wait_until", 0))
	booked = int(d.get("booked", -1))
	blocked_ticks = int(d.get("blocked_ticks", 0))
	path = []
	for step in d.get("path", []):
		path.append(Vector2i(int(step[0]), int(step[1])))
	var pg = d.get("path_goal", [-1, -1])
	path_goal = Vector2i(int(pg[0]), int(pg[1]))
	path_wait = int(d.get("path_wait", 0))
	path_fails = int(d.get("path_fails", 0))
	fight_seen = bool(d.get("fight_seen", true))
	fight_seen_id = int(d.get("fight_seen_id", -1))
	errands_done = int(d.get("errands_done", 0))
	activity = str(d.get("activity", activity))
	speak_ready = int(d.get("speak_ready", speak_ready))
	_load_fight(d)


## Threat, target, tokens and claim: the state of a fight, kept by id (JSON
## turns the keys into text and the numbers into floats).
func _load_fight(d: Dictionary) -> void:
	threat = {}
	for key in d.get("threat", {}):
		threat[int(key)] = int(d["threat"][key])
	target_id = int(d.get("target_id", -1))
	tokens = {}
	for key in d.get("tokens", {}):
		var tk: Dictionary = d["tokens"][key]
		tokens[int(key)] = {"kind": str(tk.get("kind", "melee")), "until": int(tk.get("until", 0))}
	claimed_by = int(d.get("claimed_by", -1))


## Vector2i values in a small dictionary, to and from JSON-friendly lists.
static func _vec_dict(src: Dictionary) -> Dictionary:
	var out := {}
	for key in src:
		var v = src[key]
		out[key] = [v.x, v.y] if typeof(v) == TYPE_VECTOR2I else v
	return out


static func _dict_vec(src) -> Dictionary:
	var out := {}
	if typeof(src) != TYPE_DICTIONARY:
		return out
	for key in src:
		var v = src[key]
		if key == "centre" and typeof(v) == TYPE_ARRAY:
			out[key] = Vector2i(int(v[0]), int(v[1]))
		elif typeof(v) == TYPE_FLOAT:
			out[key] = int(v)
		else:
			out[key] = v
	return out


## Accepts data that went through JSON, where every number is a float.
func from_dict(d: Dictionary, now: int = 0) -> void:
	display_name = str(d.get("display_name", display_name))
	class_id = str(d.get("class_id", class_id))
	# The rogue is gone (CLASSES C0c): a saved one comes back an assassin.
	var was_rogue: bool = class_id == "rogue"
	if was_rogue:
		class_id = "assassin"
	# The wanderer is gone too (CLASSES C0d): a saved one comes back a warrior.
	var was_wanderer: bool = class_id == "wanderer"
	if was_wanderer:
		class_id = "warrior"
	zone = str(d.get("zone", zone))
	home_zone = str(d.get("home_zone", ""))
	newcomer = bool(d.get("newcomer", false))
	ghost = bool(d.get("ghost", false))
	side = str(d.get("side", "concord"))
	side_changes = int(d.get("side_changes", 0))
	army = str(d.get("army", ""))
	rank = mini(int(d.get("rank", 0)), Data.MAX_RANK)
	armies_joined = {}
	var joined = d.get("armies_joined", {})
	if typeof(joined) == TYPE_DICTIONARY:
		for key in joined:
			armies_joined[str(key)] = true
	pardon_left = int(d.get("pardon_left", -1))
	concord_kills = int(d.get("concord_kills", 0))
	carrying = str(d.get("carrying", ""))
	safe_mode = bool(d.get("safe_mode", true))
	former_side = str(d.get("former_side", ""))
	meditating = bool(d.get("meditating", false))
	hidden = bool(d.get("hidden", false))
	last_fight = int(d.get("last_fight", -100000))
	hide_ready = int(d.get("hide_ready", 0))
	mounted = str(d.get("mounted", ""))
	sailing = bool(d.get("sailing", false))
	gender = str(d.get("gender", "male"))
	head = int(d.get("head", 0))
	origin = str(d.get("origin", ""))
	group = int(d.get("group", -1))
	last_hit = int(d.get("last_hit", -1))
	last_hit_tick = int(d.get("last_hit_tick", -100000))
	reputation = {}
	var rp = d.get("reputation", {})
	if typeof(rp) == TYPE_DICTIONARY:
		for k in rp:
			reputation[str(k)] = int(rp[k])
	war_kills = {}
	var wk = d.get("war_kills", {})
	if typeof(wk) == TYPE_DICTIONARY:
		for k in wk:
			war_kills[int(k)] = int(wk[k])
	# FACTIONS 12 replaced the faction points by two kill counters. An older
	# save has neither: a member keeps its rank (the counter is set to what
	# that rank asks), anyone else starts at 0; the old points are dropped.
	army_kills = int(d.get("army_kills", 0))
	ember_kills = int(d.get("ember_kills", 0))
	if not d.has("army_kills") and not d.has("ember_kills") and army != "" and Data.ARMIES.has(army):
		var from_rank: int = Rules.ARMY_START[army] + (maxi(rank, 1) - 1) * Rules.RANK_EVERY
		if str(Data.ARMIES[army]["counter"]) == "army_kills":
			army_kills = from_rank
		else:
			ember_kills = from_rank
	hp_gain = int(d.get("hp_gain", hp_gain))
	mana_gain = int(d.get("mana_gain", mana_gain))
	var p = d.get("pos", [pos.x, pos.y])
	pos = Vector2i(int(p[0]), int(p[1]))
	prev_pos = pos
	level = int(d.get("level", level))
	xp = int(d.get("xp", xp))
	gold = int(d.get("gold", gold))
	max_hp = int(d.get("max_hp", max_hp))
	hp = int(d.get("hp", hp))
	max_mana = int(d.get("max_mana", max_mana))
	mana = int(d.get("mana", mana))
	min_hit = int(d.get("min_hit", min_hit))
	max_hit = int(d.get("max_hit", max_hit))
	armor = int(d.get("armor", armor))
	var s = d.get("skills", {})
	for key in s:
		skills[str(key)] = int(s[key])
	# Items no longer in the game (the Antidote, docs/FIXES.md F9) are
	# dropped from an old save: from the bag, the vault, what is worn and
	# the quick slots.
	inventory = {}
	var inv = d.get("inventory", {})
	for key in inv:
		if Data.ITEMS.has(str(key)):
			inventory[str(key)] = int(inv[key])
	equipment = {}
	var eq = d.get("equipment", {})
	for key in eq:
		if Data.ITEMS.has(str(eq[key])):
			equipment[str(key)] = str(eq[key])
	worn_applied = {}
	for key in equipment:
		var bonus: Dictionary = Data.ITEMS.get(equipment[key], {}).get("attrs", {})
		for a in bonus:
			worn_applied[a] = int(worn_applied.get(a, 0)) + int(bonus[a])
	bank = {}
	var vault = d.get("bank", {})
	for key in vault:
		if Data.ITEMS.has(str(key)):
			bank[str(key)] = int(vault[key])
	bank_gold = int(d.get("bank_gold", 0))
	quests = {}
	var log = d.get("quests", {})
	for key in log:
		quests[str(key)] = {"state": str(log[key]["state"]), "progress": int(log[key]["progress"])}
	race_id = str(d.get("race_id", race_id))
	var saved_attrs = d.get("attrs", {})
	for key in saved_attrs:
		attrs[str(key)] = int(saved_attrs[key])
	max_sta = int(d.get("max_sta", max_sta))
	# A class that gained mana after the save was made (the assassin, CLASSES
	# C0b): its mana worked out as at creation and on every level since.
	var c: Dictionary = Data.CLASSES.get(class_id, {})
	if not c.is_empty() and int(c["mana"]) > 0 and max_mana <= 0:
		var wit: int = int(attrs.get("intelligence", Data.BASE_ATTRIBUTE)) + int(worn_applied.get("intelligence", 0))
		mana_gain = Combat._mana_gain(c, wit)
		max_mana = Combat._mana_base(c, wit) + mana_gain * maxi(0, level - 1)
		mana = max_mana
	sta = int(d.get("sta", max_sta))
	sta_carry = int(d.get("sta_carry", 0))
	bestiary = {}
	var book = d.get("bestiary", {})
	for key in book:
		var entry = book[key]
		var recent: Array = []
		for t in entry.get("recent", []):
			recent.append(int(t))
		bestiary[str(key)] = {
			"kills": int(entry.get("kills", 0)), "rank": int(entry.get("rank", 0)),
			"fast": bool(entry.get("fast", false)), "clean": bool(entry.get("clean", false)),
			"spree": bool(entry.get("spree", false)), "recent": recent,
		}
		# Found gear named in the bestiary (docs/ITEMS.md I5); only items
		# that still exist.
		var found: Array = []
		for item_id in entry.get("found", []):
			if Data.ITEMS.has(str(item_id)):
				found.append(str(item_id))
		if not found.is_empty():
			bestiary[str(key)]["found"] = found
	gate_at = now + int(d["gate_in"]) if int(d.get("gate_in", 0)) > 0 else 0
	var nb: Dictionary = d.get("next_blow", {})
	next_blow = {"what": str(nb["what"]), "left": int(nb.get("left", 1)), "until": now + int(nb.get("in", 0)), "ticks": int(nb.get("ticks", 0))} if nb.has("what") else {}
	learned = []
	for id in d.get("learned", []):
		if Data.SPELLS.has(str(id)):
			learned.append(str(id))
	# A save from before scrolls (docs/ITEMS.md I7): the character keeps every
	# spell its class gave it then, up to its level.
	if not d.has("scrolls"):
		for id in Data.SPELLS_BEFORE_SCROLLS.get(class_id, []):
			if level >= int(Data.SPELL_LEVELS_BEFORE_MAGIC.get(id, 1)) and not learned.has(id) and not Data.CLASSES.get(class_id, {}).get("spells", []).has(id):
				learned.append(id)
	# Spells known but above the Magic gate (SPELLS S0) stay castable.
	grandfathered = []
	for id in Data.CLASSES.get(class_id, {}).get("spells", []) + learned:
		var spell: Dictionary = Data.SPELLS.get(id, {})
		if spell.has("magic") and int(skills.get("magic", 0)) < int(spell["magic"]) and not grandfathered.has(id):
			grandfathered.append(id)
	spell_ready = {}
	for key in d.get("spell_ready", {}):
		spell_ready[str(key)] = int(d["spell_ready"][key])
	if d.has("hotbar"):
		hotbar = []
		for slot in d["hotbar"]:
			if typeof(slot) == TYPE_DICTIONARY and slot.has("kind") and slot.has("id") \
					and (str(slot["kind"]) != "item" or Data.ITEMS.has(str(slot["id"]))):
				hotbar.append({"kind": str(slot["kind"]), "id": str(slot["id"])})
			else:
				hotbar.append({})
	effects = {}
	var active = d.get("effects", {})
	for key in active:
		if Data.EFFECTS.has(str(key)):
			effects[str(key)] = now + int(active[key])
	effect_power = {}
	var powers = d.get("effect_power", {})
	if typeof(powers) == TYPE_DICTIONARY:
		for key in powers:
			effect_power[str(key)] = int(powers[key])
	tokens = {}
	for key in d.get("tokens", {}):
		var tk: Dictionary = d["tokens"][key]
		tokens[int(key)] = {"kind": str(tk.get("kind", "melee")), "until": int(tk.get("until", 0))}
	skill_base = {}
	var bases = d.get("skill_base", null)
	if typeof(bases) == TYPE_DICTIONARY:
		for key in bases:
			skill_base[str(key)] = int(bases[key])
	else:
		# A save from before skill caps: treat today's values as the start.
		for key in skills:
			skill_base[str(key)] = int(skills[key])
	practice = {}
	var earned = d.get("practice", {})
	for key in earned:
		practice[str(key)] = int(earned[key])
	if was_rogue:
		_settle_as("assassin")
	if was_wanderer:
		# What it could cast as a wanderer it keeps; the rest follows the warrior's tables.
		for id in ["spark"] + (["mend"] if not d.has("scrolls") else []):
			if Data.SPELLS.has(id) and not learned.has(id):
				learned.append(id)
		_settle_as("warrior", true)


## What a rogue from an old save, now an assassin (CLASSES C0c), may not
## use comes off into the bag; what the bag cannot hold waits in `spill`
## for the world to set down where it stands (World.load_state). Its mana
## is worked out again as the assassin's.
func _settle_as_assassin() -> void:
	_settle_as("assassin")


## What a body from an old save, now of class `cid`, may not use comes off (see `_settle_as_assassin`); `health` also works its health
## out again as the class's (a wanderer made a warrior: CLASSES C0d), keeping the fraction it had.
func _settle_as(cid: String, health: bool = false) -> void:
	var lists: Dictionary = Data.CLASSES[cid]["gear"]
	for slot in equipment.keys():
		var item: Dictionary = Data.ITEMS.get(equipment[slot], {})
		if lists.get(slot, []).has(item.get("family", "")):
			continue
		var id: String = equipment[slot]
		equipment.erase(slot)
		if inventory.has(id) or inventory.size() < Data.MAX_STACKS or kind != "player":
			inventory[id] = int(inventory.get(id, 0)) + 1
		else:
			spill.append(id)
	worn_applied = Combat.worn_attrs(self)
	var c: Dictionary = Data.CLASSES[cid]
	var con: int = int(attrs.get("constitution", Data.BASE_ATTRIBUTE)) + int(worn_applied.get("constitution", 0))
	var wit: int = int(attrs.get("intelligence", Data.BASE_ATTRIBUTE)) + int(worn_applied.get("intelligence", 0))
	if health:
		var share: float = float(hp) / float(maxi(1, max_hp))
		hp_gain = Combat._hp_gain(c, con)
		max_hp = Combat._hp_base(c, con) + hp_gain * maxi(0, level - 1)
		hp = clampi(int(round(share * max_hp)), 1 if hp > 0 else 0, max_hp)
		max_sta = 60 + con * 2
		sta = mini(sta, max_sta)
	if int(c["mana"]) > 0:
		mana_gain = Combat._mana_gain(c, wit)
		max_mana = Combat._mana_base(c, wit) + mana_gain * maxi(0, level - 1)
		mana = mini(mana, max_mana) if mana > 0 else max_mana
	else:
		mana_gain = 0
		max_mana = 0
		mana = 0


## Files this body in the bucket its tile and kind belong to, or in none
## when dead or no longer in that grid's zone (docs/FIXES.md P7). Kept in
## step with Senses._fill, which does the same for a whole zone at once.
func _regrid() -> void:
	var holder = _grid_ref.get_ref()
	if holder == null:
		_grid_ref = null
		cell = -1
		return
	var g: Dictionary = holder.g
	var cells: Array = g["cells"]
	var i := -1
	var plane := -1
	if g["entities"].get(id) != self:
		_grid_ref = null
	elif alive:
		var cols: int = g["cols"]
		var rows: int = g["rows"]
		var slot := 0
		if kind == "npc":
			slot = 1 if faction != "" else (2 if hostile else 3)
		plane = slot
		i = slot * cols * rows + clampi(pos.y / CELL_TILES if pos.y >= 0 else 0, 0, rows - 1) * cols \
			+ clampi(pos.x / CELL_TILES if pos.x >= 0 else 0, 0, cols - 1)
	if (i >= 0 or cell >= 0) and g.has("ns"):
		g["ns"].grid_file(g["gid"], id, plane, pos.x, pos.y)
	if i == cell:
		return
	if cell >= 0 and cell < cells.size():
		cells[cell].erase(self)
	if i >= 0:
		cells[i].append(self)
		# A character or soldier moving into a new bucket wakes the creatures
		# round it (docs/SPEED.md S3): two rings cover every creature's aggro
		# range. Not when the grid is filled (cell -1): nothing moved then.
		if cell >= 0 and (kind != "npc" or faction != "") and not g["asleep"].is_empty():
			_wake_round(g, i)
	cell = i


## Wakes the sleeping creatures and beasts in the buckets within two rings
## of bucket `i` (S3).
func _wake_round(g: Dictionary, i: int) -> void:
	var cols: int = g["cols"]
	var rows: int = g["rows"]
	var plane: int = cols * rows
	var local: int = i % plane
	var cx: int = local % cols
	var cy: int = local / cols
	var asleep: Dictionary = g["asleep"]
	var cells: Array = g["cells"]
	for slot in [2, 3]:
		for y in range(maxi(0, cy - WAKE_RINGS), mini(rows - 1, cy + WAKE_RINGS) + 1):
			for x in range(maxi(0, cx - WAKE_RINGS), mini(cols - 1, cx + WAKE_RINGS) + 1):
				for c in cells[slot * plane + y * cols + x]:
					asleep.erase(c.id)
