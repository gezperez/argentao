extends RefCounted
## The recording mode of docs/ENGINE.md 4.4: while `on`, the functions that
## decide a blow write their inputs and outputs as lines, so the C++ system can
## replay them and must give the same answers. Off in play: the cost is one
## flag test. Self-contained since E4 (the C++ side has no world to look in):
##
##   S|n|json          snapshot n: what the formulas read of one body
##   melee|dice before|a|d|chance|result|dice after
##   shot|dice before|a|d|chance|result|dice after|ammo|pierce
##   shield|dice before|d|chance|result(0/1)|dice after
##   effect|dice before|tick|turns open|dice after|args|result|state before|state after|{}|{}
##   expire|dice before|tick|turns open|dice after|seconds|-|state before|state after|sources before|sources after
##   damage|dice before|tick|turns open|dmg|owner alive|target before|source before or -|dice after|target after|source after or -|reactions
##
## `state` is effect_state(): the fields apply_effect and _tick_effects read
## and write (JSON). `args` is effect,ticks,power,source id,stacks. Lines of
## `expire` on a body with a poison or burn call _damage, which is E4b's next
## slice: the replay counts them and skips them.
##
## `a` and `d` are snapshot numbers; a snapshot line comes before the first
## line that uses it, and a body that changed gets a new one. The lines of
## the other kinds (damage, effect, use, cast) come with E4b and E4c.

const Data = preload("res://sim/data.gd")

static var on := false
static var lines := PackedStringArray()
static var _index := {}


## The recording is kept in files by family (docs/ENGINE.md E6): blows (E4: melee, shots, effects, damage, kills, the ground, casts...,
## with their `S` snapshots), creatures (E5: target, turn, steer, idle), adventurers (E6: decide, reflex, task, act) and groups.
const FAMILIES := ["blows", "creatures", "adventurers", "groups"]
const CREATURE_KINDS := ["target", "turn", "steer", "idle"]
const ADVENTURER_KINDS := ["decide", "reflex", "task", "logout", "act", "memory", "cap"]


static func family_of(line: String) -> String:
	var kind: String = line.substr(0, line.find("|"))
	if kind in CREATURE_KINDS:
		return "creatures"
	if kind in ADVENTURER_KINDS:
		return "adventurers"
	if kind == "group":
		return "groups"
	return "blows"


## Writes `dir`/blows.rec, creatures.rec, adventurers.rec and groups.rec (all four, empty ones too).
static func write_families(dir: String) -> Dictionary:
	var files := {}
	for fam in FAMILIES:
		files[fam] = FileAccess.open("%s/%s.rec" % [dir, fam], FileAccess.WRITE)
	for line in lines:
		files[family_of(line)].store_line(line)
	if all_acts or not lines.is_empty():
		files["adventurers"].store_line("act|k|%s" % act_k())
		files["blows"].store_line("upkeep|k|%s" % upkeep_k())
		files["blows"].store_line("zclock|k|%s" % zclock_k())
	for fam in FAMILIES:
		files[fam].close()
	return {}


static func clear() -> void:
	lines = PackedStringArray()
	_index = {}
	_ladder_k_written = false


## What the combat formulas read of a body (everything in sim/combat.gd that
## takes an attacker or a defender), as JSON text.
static func snapshot_of(e) -> String:
	return JSON.stringify({
		"kind": e.kind, "class": e.class_id, "race": e.race_id, "family": e.family, "level": e.level,
		"skills": e.skills, "attrs": e.attrs, "worn": e.worn_applied, "equipment": e.equipment,
		"effects": e.effects.keys(), "power": e.effect_power, "min_hit": e.min_hit, "max_hit": e.max_hit,
		"armor": e.armor, "mounted": e.mounted, "practice": e.practice,
	})


## The number of the body's snapshot, writing its line the first time.
static func snap(e) -> int:
	var text: String = snapshot_of(e)
	if _index.has(text):
		return _index[text]
	var n: int = _index.size()
	_index[text] = n
	lines.append("S|%d|%s" % [n, text])
	return n


## One blow: `before` is the dice state taken before the call.
static func blow(kind: String, before: int, rng: RandomNumberGenerator, attacker, defender, chance: float, result: int, extra := "") -> void:
	lines.append("%s|%d|%d|%d|%.6f|%d|%d%s" % [kind, before, snap(attacker), snap(defender), chance, result, rng.state, extra])


## One try at the shield (TWEAKS R3 for missiles, R2's race factor in the chance).
static func shield(before: int, rng: RandomNumberGenerator, defender, chance: float, stopped: bool) -> void:
	lines.append("shield|%d|%d|%.6f|%d|%d" % [before, snap(defender), chance, 1 if stopped else 0, rng.state])


## What the effect and damage rules read and write of a body, as JSON (E4b).
static func effect_state(w, e) -> String:
	var asleep = w.zones[w.map.name].get("asleep")
	return JSON.stringify(_state(e, asleep != null and asleep.has(e.id)))


static func _state(e, asleep: bool) -> Dictionary:
	return {
		"id": e.id, "kind": e.kind, "alive": e.alive, "hp": e.hp, "max_hp": e.max_hp, "hidden": e.hidden,
		"hide_ready": e.hide_ready, "shrug": e.shrug, "control": e.control, "last_turn": e.last_turn,
		"effects": e.effects, "power": e.effect_power, "source": e.effect_source, "asleep": asleep,
		"faction": e.faction, "side": e.side, "group": e.group, "ambush": e.ambush, "last_fight": e.last_fight,
		"meditating": e.meditating, "gate_at": e.gate_at, "first_blow_tick": e.first_blow_tick,
		"hurt_player": e.hurt_player, "last_hit": e.last_hit, "last_hit_tick": e.last_hit_tick,
		"threat": e.threat, "claimed_by": e.claimed_by,
	}


## The sources of a body's damage-over-time effects (other than itself) that
## are in the zone, and whoever claimed it: their state too, since a bite changes the biter.
static func sources_state(w, e) -> String:
	var out := {}
	var ids: Array = []
	for effect in e.effect_source:
		ids.append(int(e.effect_source[effect]))
	ids.append(e.claimed_by)
	for id in ids:
		var s = w.entities.get(id)
		if s != null and s != e:
			out[str(id)] = _state(s, false)
	return JSON.stringify(out)


static func effect_line(kind: String, dice_before: int, w, e, before: String, args: String, result: String, srcs_before := "{}") -> void:
	lines.append("%s|%d|%d|%d|%d|%s|%s|%s|%s|%s|%s" % [kind, dice_before, w.tick, 1 if w._turns_open else 0, w.rng.state, args, result, before, effect_state(w, e), srcs_before, sources_state(w, e) if kind == "expire" else "{}"])


## The reactions of a hit that are not combat's (reputation, renegade, a team
## broken by betrayal, memory): the world-level rules E7 ports. Written in the
## order they run, each with the dice before and after it (a reaction that
## draws dice moves the state): reaction text is `kind:args@before@after`.
static var _reactions := PackedStringArray()
static var _open := ""
static var _open_dice := 0


static func react(kind: String, args: Array, dice: int) -> void:
	_close(dice)
	_open = "%s:%s" % [kind, ",".join(PackedStringArray(args.map(func(a): return str(a))))]
	_open_dice = dice


static func _close(dice: int) -> void:
	if _open != "":
		_reactions.append("%s@%d@%d" % [_open, _open_dice, dice])
		_open = ""


## Written at the point _damage has taken the health and is about to call
## _kill: the states, the reactions and, last, the dice.
static func damage_line(w, before_t: String, before_s: String, dice_before: int, dmg: int, no_hit: bool, owner_alive: bool, target, source) -> void:
	_close(w.rng.state)
	var same: bool = target == source
	lines.append("damage|%d|%d|%d|%d|%d|%s|%s|%s|%s|%s|%s" % [dice_before, w.tick, 1 if w._turns_open else 0, dmg, 1 if owner_alive else 0,
		before_t, before_s if not same else "-", w.rng.state, effect_state(w, target), effect_state(w, source) if not same else "-", ";".join(_reactions)])
	_reactions = PackedStringArray()


## A reaction that ran its own dice (speak): written whole, with the dice before and after it.
static func react_full(kind: String, args: Array, before: int, after: int) -> void:
	_close(before)
	_reactions.append("%s:%s@%d@%d" % [kind, ",".join(PackedStringArray(args.map(func(a): return str(a)))), before, after])


## Set while a creature's _kill is being recorded: what the kill reads of a
## character (level, xp, gains, luck, practice, speech and pardon).
static var collecting := false
static var deposits := PackedStringArray()


static func kill_state(e) -> String:
	return JSON.stringify({
		"id": e.id, "kind": e.kind, "side": e.side, "former_side": e.former_side, "group": e.group,
		"level": e.level, "xp": e.xp, "hp": e.hp, "max_hp": e.max_hp, "hp_gain": e.hp_gain, "mana": e.mana,
		"max_mana": e.max_mana, "mana_gain": e.mana_gain, "sta": e.sta, "max_sta": e.max_sta,
		"min_hit": e.min_hit, "max_hit": e.max_hit, "newcomer": e.newcomer,
		"luck": int(e.skills.get("luck", 0)), "luck_base": int(e.skill_base.get("luck", 0)),
		"luck_practice": int(e.practice.get("luck", 0)), "speak_ready": e.speak_ready,
		"concord_kills": e.concord_kills, "pardon_left": e.pardon_left,
	})


## A reaction that draws no dice, written whole.
static func note(kind: String, args: Array, dice: int) -> void:
	react_full(kind, args, dice, dice)


static var found := PackedStringArray()
static var pile_owner := -1
static var owned_until := 0


## The line of a creature's death: `kill|dice before|tick|turns open|creature|target before|killer before or -|team before|dice after|
## result (respawn, owner, owned until, found items)|target after|killer after or -|team after|deposits|reactions`.
static func kill_line(w, dice_before: int, creature: String, before_t: String, before_k: String, before_team: String, target, after_k: String, after_team: String, pile_before: String, dead_before: String) -> void:
	_close(w.rng.state)
	var z: Dictionary = w.zones[w.map.name]
	lines.append("kill|%d|%d|%d|%s|%s|%s|%s|%d|%d,%d,%d,%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [dice_before, w.tick, 1 if w._turns_open else 0, creature, before_t, before_k,
		before_team, w.rng.state, target.respawn_at, pile_owner, owned_until, "+".join(found), effect_state(w, target), after_k, after_team,
		";".join(deposits), ";".join(_reactions), pile_before, pile_state(w, target.pos), dead_before,
		"%d,%d" % [z["dead"].size(), int(z.get("dead_next", -1))]])
	_reactions = PackedStringArray()


## A pile as the ground keeps it, or "-".
static func pile_state(w, at: Vector2i) -> String:
	if not w.ground.has(at):
		return "-"
	var p: Dictionary = w.ground[at]
	return JSON.stringify({"items": p["items"], "gold": p["gold"], "expires": p["expires"], "bag": p.get("bag", false),
		"owner": p.get("owner", -1), "owned_until": p.get("owned_until", 0)})


## Every pile in the order the ground keeps them.
static func ground_state(w) -> String:
	var out: Array = []
	for at in w.ground:
		var p: Dictionary = w.ground[at]
		out.append({"x": at.x, "y": at.y, "items": p["items"], "gold": p["gold"], "expires": p["expires"], "bag": p.get("bag", false),
			"owner": p.get("owner", -1), "owned_until": p.get("owned_until", 0)})
	return JSON.stringify(out)


static func sweep_line(w, before: String) -> void:
	lines.append("sweep|%d|%s|%s" % [w.tick, before, ground_state(w)])


static func owned_line(w, e, at: Vector2i, result: bool) -> void:
	lines.append("owned|%d|%d|%s|%d" % [w.tick, e.id, pile_state(w, at), 1 if result else 0])


## The respawn of a body: what it reads and writes of it.
static var respawning := false
static var rreact := PackedStringArray()
static var spots := PackedStringArray()
static var spot_tiles := 0


static func respawn_state(e) -> String:
	return JSON.stringify({
		"id": e.id, "kind": e.kind, "alive": e.alive, "ghost": e.ghost, "hp": e.hp, "max_hp": e.max_hp, "mana": e.mana,
		"max_mana": e.max_mana, "sta": e.sta, "max_sta": e.max_sta, "x": e.pos.x, "y": e.pos.y, "px": e.prev_pos.x, "py": e.prev_pos.y,
		"hx": e.home.x, "hy": e.home.y, "move_at": e.move_at, "attack_at": e.attack_at, "cast_at": e.cast_at,
		"first_blow_tick": e.first_blow_tick, "hurt_player": e.hurt_player, "respawn_at": e.respawn_at,
		"effects": e.effects, "ability_ready": e.ability_ready,
	})


## The walkable tiles round `origin` (radius 5, rows from the top) as text.
static func window(w, origin: Vector2i) -> String:
	var out := ""
	for y in range(origin.y - 5, origin.y + 6):
		for x in range(origin.x - 5, origin.x + 6):
			out += "1" if w.is_walkable(Vector2i(x, y)) else "0"
	return out


## `respawn|dice before|tick|anywhere|origin x|origin y|window|state before|dice after|state after|spots|reactions`
static func respawn_line(w, dice_before: int, mode: int, origin: Vector2i, win: String, before: String, e, reactions: String) -> void:
	lines.append("respawn|%d|%d|%d|%d|%d|%s|%s|%d|%s|%d:%s|%s" % [dice_before, w.tick, mode, origin.x, origin.y, win, before,
		w.rng.state, respawn_state(e), spot_tiles, ";".join(spots), reactions])


## What use_item reads and writes of a body: the effect state and the bag, the class and what it knows.
static func use_state(w, e) -> String:
	var asleep = w.zones[w.map.name].get("asleep")
	var d: Dictionary = _state(e, asleep != null and asleep.has(e.id))
	d["class"] = e.class_id
	d["level"] = e.level
	d["magic"] = int(e.skills.get("magic", 0))
	d["mana"] = e.mana
	d["max_mana"] = e.max_mana
	d["sta"] = e.sta
	d["max_sta"] = e.max_sta
	d["item_at"] = e.item_at
	d["learned"] = e.learned
	d["grandfathered"] = e.grandfathered
	d["inventory"] = e.inventory
	return JSON.stringify(d)


## `use|dice before|tick|turns open|zone step|item|state before|dice after|result|state after`
static func use_line(w, dice_before: int, item_id: String, before: String, ok: bool, e) -> void:
	lines.append("use|%d|%d|%d|%d|%s|%s|%d|%d|%s" % [dice_before, w.tick, 1 if w._turns_open else 0, w._zone_step, item_id, before, w.rng.state,
		1 if ok else 0, use_state(w, e)])


# --- spells (docs/ENGINE.md E4c) ---------------------------------------------

## Set while try_cast writes a cast line (bolt, heal and cure, so far).
static var casting := false
static var _cast_aim := "none"
static var _cast_t = null
static var _cast_target := "-"
static var _cast_marked := false
static var _cast_mark_caster := ""
static var _cast_mark_target := "-"
static var _cast_reacts := PackedStringArray()


## What a cast reads and writes of a body: the effect state, the snapshot the combat formulas read (under
## "snap") and the mana, cooldowns and spells.
static func cast_body(w, e, spell_id := "") -> String:
	var asleep = w.zones[w.map.name].get("asleep")
	var d: Dictionary = _state(e, asleep != null and asleep.has(e.id))
	var snap: Dictionary = JSON.parse_string(snapshot_of(e))
	# Only the skills a cast reads (Magic to cast, Resistance to be hit), to keep the lines short.
	snap["skills"] = {"magic": e.skills.get("magic", 0), "resistance": e.skills.get("resistance", 0), "survival": e.skills.get("survival", 0)}
	snap["attrs"] = {}
	d["snap"] = snap
	d["class"] = e.class_id
	d["mana"] = e.mana
	d["max_mana"] = e.max_mana
	d["cast_at"] = e.cast_at
	d["ward"] = e.ward
	d["spell_ready"] = e.spell_ready
	d["skill_base"] = {"magic": e.skill_base.get("magic", 0), "resistance": e.skill_base.get("resistance", 0), "survival": e.skill_base.get("survival", 0)}
	d["sta"] = e.sta
	d["max_sta"] = e.max_sta
	d["ghost"] = e.ghost
	d["carries_relic"] = e.carrying == "relic"
	d["learned"] = [spell_id] if e.learned.has(spell_id) else []
	d["grandfathered"] = [spell_id] if e.grandfathered.has(spell_id) else []
	return JSON.stringify(d)


static var _cast_spell := ""


static var _area_before := PackedStringArray()
static var _area_after := PackedStringArray()


static func cast_start(spell_id: String) -> void:
	_area_before = PackedStringArray()
	_area_after = PackedStringArray()
	casting = true
	_cast_spell = spell_id
	_cast_aim = "none"
	_cast_t = null
	_cast_target = "-"
	_cast_marked = false
	_cast_reacts = PackedStringArray()


## The aim landed on `t` (the caster itself, or another body).
static func cast_target(w, e, t) -> void:
	if not casting:
		return
	_cast_t = t
	_cast_aim = "self" if t == e else "other"
	if t != e:
		_cast_target = cast_body(w, t, _cast_spell)


## An area spell: the bodies it strikes, in order (their states before; each one's after is taken at its hit).
static func cast_area(w, struck: Array) -> void:
	if not casting:
		return
	_cast_aim = "area"
	for t in struck:
		_area_before.append(cast_body(w, t, _cast_spell))


static func cast_mark_area(w, t) -> void:
	if casting:
		_area_after.append(cast_body(w, t, _cast_spell))


## The states after the cast's own work, taken just before the first nested call (damage, effect).
static func cast_mark(w, e) -> void:
	if not casting or _cast_marked:
		return
	_cast_marked = true
	_cast_mark_caster = cast_body(w, e, _cast_spell)
	_cast_mark_target = cast_body(w, _cast_t, _cast_spell) if _cast_aim == "other" else "-"


static func cast_react(kind: String, args: Array, before: int, after: int) -> void:
	if casting:
		_cast_reacts.append("%s:%s@%d@%d" % [kind, ",".join(PackedStringArray(args.map(func(a): return str(a)))), before, after])


## `cast|dice before|tick|turns open|zone step|spell|aim|caster before|target before|dice after|result|caster after|target after|reactions`
static func cast_line(w, dice_before: int, spell_id: String, before: String, ok: bool, e) -> void:
	cast_mark(w, e)
	if _cast_aim == "area":
		_cast_target = "[" + ",".join(_area_before) + "]"
		_cast_mark_target = "[" + ",".join(_area_after) + "]"
	lines.append("cast|%d|%d|%d|%d|%s|%s|%s|%s|%d|%d|%s|%s|%s" % [dice_before, w.tick, 1 if w._turns_open else 0, w._zone_step, spell_id,
		_cast_aim, before, _cast_target, w.rng.state, 1 if ok else 0, _cast_mark_caster, _cast_mark_target, ";".join(_cast_reacts)])
	casting = false
	_cast_t = null


# --- creatures: the choice of a target (docs/ENGINE.md E5a) ---------------------

static var targeting := false
static var _tt := {}
static var _tt_reacts := PackedStringArray()


static func target_state(e) -> String:
	var threat: Array = []
	for id in e.threat:
		threat.append([int(id), int(e.threat[id])])
	return JSON.stringify({"id": e.id, "level": e.level, "aggro_range": e.aggro_range, "target_id": e.target_id, "decisions": e.decisions,
		"faction": e.faction, "boss": e.boss, "threat": threat})


static func tt_start(ztick: int, steps: int) -> void:
	targeting = true
	_tt = {"exists": {}, "valid": {}, "dist": {}, "near": [], "cur_dist": 0}
	_tt_ztick = ztick
	_tt_steps = steps
	_tt_reacts = PackedStringArray()


static var _tt_ztick := 0
static var _tt_steps := 1


static func tt_exists(id: int, there: bool) -> void:
	if targeting:
		_tt["exists"][str(id)] = there


static func tt_valid(id: int, ok: bool) -> void:
	if targeting:
		_tt["valid"][str(id)] = ok


static func tt_dist(id: int, d: int) -> void:
	if targeting:
		_tt["dist"][str(id)] = d


static func tt_near(list: Array, is_char: Callable) -> void:
	if targeting:
		for t in list:
			_tt["near"].append([t.id, t.level, is_char.call(t)])


static func tt_cur(d: int) -> void:
	if targeting:
		_tt["cur_dist"] = d


static func tt_react(kind: String, args: Array) -> void:
	if targeting:
		_tt_reacts.append("%s:%s" % [kind, ",".join(PackedStringArray(args.map(func(a): return str(a))))])


## `target|tick|ztick|steps|creature before|context|result id|creature after|reactions`
static func target_line(w, before: String, e, result) -> void:
	lines.append("target|%d|%d|%d|%s|%s|%d|%s|%s" % [w.tick, _tt_ztick, _tt_steps, before, JSON.stringify(_tt), result.id if result != null else -1,
		target_state(e), ";".join(_tt_reacts)])
	targeting = false


# --- creatures: the beast's turn (docs/ENGINE.md E5b) ------------------------------

static var turning := false
static var _turn_holders := {}
static var _turn_reacts := PackedStringArray()
static var _turn_marked := false
static var _turn_mark_e := ""
static var _turn_mark_t := ""
static var _turn_has_target := false
static var _turn_los := []
static var _turn_rally := []


static func turn_body(e) -> String:
	return JSON.stringify({"id": e.id, "pos": [e.pos.x, e.pos.y], "home": [e.home.x, e.home.y], "heading": [e.heading.x, e.heading.y],
		"aggro_range": e.aggro_range, "move_at": e.move_at, "move_delay": e.move_delay, "flank_until": e.flank_until, "cast_at": e.cast_at,
		"last_turn": e.last_turn, "hostile": e.hostile, "boss": e.boss, "guard_post": e.guard_post, "faction": e.faction,
		"casts": str(Data.NPCS[e.template].get("casts", "")), "abilities": e.abilities, "hp": e.hp, "max_hp": e.max_hp,
		"fury": e.effects.has("fury"), "ab": turn_ab(e)})


## What the abilities of a creature write: when each is ready, a gaze or a strike gathering.
static func turn_ab(e) -> Dictionary:
	var gaze = null
	if not e.gaze.is_empty():
		gaze = {"ability": e.gaze["ability"], "at": e.gaze["at"]}
	var rain = null
	if not e.rain.is_empty():
		rain = {"ability": e.rain["ability"], "at": e.rain["at"], "centre": [e.rain["centre"].x, e.rain["centre"].y]}
	return {"ready": e.ability_ready, "gaze": gaze, "rain": rain}


static func turn_target(w, t) -> String:
	if t == null:
		return "-"
	var tokens := {}
	for id in t.tokens:
		tokens[str(id)] = [t.tokens[id]["kind"], t.tokens[id]["until"]]
		var held = w.entities.get(id)
		_turn_holders[str(id)] = held != null and held.alive
	return JSON.stringify({"id": t.id, "pos": [t.pos.x, t.pos.y], "is_char": w.is_character(t), "tokens": tokens, "alive": t.alive})


static func turn_start(w, e, t) -> void:
	turning = true
	_turn_holders = {}
	_turn_reacts = PackedStringArray()
	_turn_marked = false
	_turn_has_target = t != null
	_turn_los = []
	_turn_rally = []


## What World.has_los answered, in the order it was asked.
static func turn_los(ok: bool) -> bool:
	if turning:
		_turn_los.append(1 if ok else 0)
	return ok


## The allies a rally reaches, in the order it gives the effect.
static func turn_rally(ids: Array) -> void:
	if turning:
		_turn_rally = ids


## The states after the turn's own work, before a nested call (blow, step, walk).
static func turn_mark(w, e, t) -> void:
	if not turning or _turn_marked:
		return
	_turn_marked = true
	_turn_mark_e = turn_body(e)
	_turn_mark_t = turn_target(w, t)


## A world call that did nothing (a charge that could not go): the states are not frozen yet.
static func turn_unmark() -> void:
	_turn_marked = false


static func turn_react(kind: String, args: Array, before: int, after: int) -> void:
	if turning:
		_turn_reacts.append("%s:%s@%d@%d" % [kind, ",".join(PackedStringArray(args.map(func(a): return str(a)))), before, after])


## `turn|dice before|tick|zone step|turns open|has target|creature before|target before|context|dice after|creature after|target after|reactions|abilities after`
static func turn_line(w, dice_before: int, before_e: String, before_t: String, e, t) -> void:
	turn_mark(w, e, t)
	lines.append("turn|%d|%d|%d|%d|%d|%s|%s|%s|%d|%s|%s|%s|%s" % [dice_before, w.tick, w._zone_step, 1 if w._turns_open else 0, 1 if _turn_has_target else 0,
		before_e, before_t, JSON.stringify({"holders": _turn_holders, "los": _turn_los, "rally": _turn_rally}), w.rng.state, _turn_mark_e, _turn_mark_t, ";".join(_turn_reacts),
		JSON.stringify(turn_ab(e))])
	turning = false


# --- steering decisions (docs/ENGINE.md E5c) ------------------------------------------

static var steering := false
static var _steer_clear := []
static var _steer_route = null
static var _steer_free := []
static var _steer_reacts := PackedStringArray()


## Every creature's steer, and every 32nd body's (a walking crowd would drown the file).
static func steer_wanted(e) -> bool:
	return e.kind == "npc" or e.id % 32 == 0


static func _walker(e) -> String:
	var path := []
	for p in e.path:
		path.append([p.x, p.y])
	return JSON.stringify({"id": e.id, "pos": [e.pos.x, e.pos.y], "move_at": e.move_at, "path_wait": e.path_wait, "path_fails": e.path_fails,
		"blocked_ticks": e.blocked_ticks, "path_goal": [e.path_goal.x, e.path_goal.y], "path": path})


static func steer_start(w, e, with_free: bool = false) -> String:
	steering = true
	_steer_clear = []
	_steer_route = null
	_steer_reacts = PackedStringArray()
	_steer_free = []
	if with_free:
		for d in w.DIRS:
			var to: Vector2i = e.pos + d
			_steer_free.append(1 if (w.is_walkable(to) and not w.map.exits.has(to)) else 0)
	return _walker(e)


static func steer_clear(ok: bool) -> void:
	_steer_clear.append(1 if ok else 0)


static func steer_route(route: Array) -> void:
	_steer_route = []
	for p in route:
		_steer_route.append([p.x, p.y])


static func steer_react(kind: String, args: Array, before: int, after: int) -> void:
	_steer_reacts.append("%s:%s@%d@%d" % [kind, ",".join(PackedStringArray(args.map(func(a): return str(a)))), before, after])


## `steer|dice before|tick|searches before|searches after|mode|goal or from|radius|onto|walker before|context|result|walker after|reactions`
static func steer_line(mode: String, w, e, dice_before: int, searches: int, before: String, goal: Vector2i, radius: int, onto: bool, ok: bool) -> void:
	lines.append("steer|%d|%d|%d|%d|%s|%d,%d|%d|%d|%s|%s|%d|%s|%s" % [dice_before, w.tick, searches, w.searches_left, mode, goal.x, goal.y, radius,
		1 if onto else 0, before, JSON.stringify({"clear": _steer_clear, "route": _steer_route, "free": _steer_free}), 1 if ok else 0,
		_walker(e), ";".join(_steer_reacts)])
	steering = false


# --- sleeping, dormant, idle (docs/ENGINE.md E5e) -------------------------------------

static var idling := false
static var idle_all := false
static var _idle_near := []
static var _idle_reacts := PackedStringArray()


## Every 8th creature's tick (all of them are too many lines); idle_all in the small scenes.
static func idle_wanted(e) -> bool:
	return idle_all or e.id % 8 == 0


static func idle_body(w, e) -> String:
	return JSON.stringify({"id": e.id, "faction": e.faction, "guard_post": e.guard_post, "hostile": e.hostile, "threat": not e.threat.is_empty(),
		"target": e.target_id, "gaze": not e.gaze.is_empty(), "rain": not e.rain.is_empty(), "effects": not e.effects.is_empty(),
		"hp": e.hp, "max_hp": e.max_hp, "mana": e.mana, "max_mana": e.max_mana, "sta": e.sta, "max_sta": e.max_sta, "move_at": e.move_at,
		"attack_at": e.attack_at, "cast_at": e.cast_at, "item_at": e.item_at, "pos": [e.pos.x, e.pos.y], "home": [e.home.x, e.home.y],
		"ground": w.ground.has(e.pos)})


static func idle_start() -> void:
	idling = true
	_idle_near = []
	_idle_reacts = PackedStringArray()


static func idle_near(ok: bool) -> void:
	if idling:
		_idle_near.append(1 if ok else 0)


static func idle_react(kind: String, args: Array, before: int, after: int) -> void:
	_idle_reacts.append("%s:%s@%d@%d" % [kind, ",".join(PackedStringArray(args.map(func(a): return str(a)))), before, after])


## `idle|dice before|tick|ztick|zone step|decision steps|ticks per second|quiet|sleeping|creature|near answers|outcome|dice after|reactions`
static func idle_line(w, dice_before: int, before: String, outcome: String) -> void:
	lines.append("idle|%d|%d|%d|%d|%d|%d|%d|%d|%s|%s|%s|%d|%s" % [dice_before, w.tick, w.ztick, w._zone_step, w._zone_decision_steps, w.TICKS_PER_SECOND,
		1 if w._zone_quiet else 0, 1 if w.sleeping else 0, before, JSON.stringify(_idle_near), outcome, dice_before if outcome == "think" else w.rng.state,
		";".join(_idle_reacts)])
	idling = false


# --- the adventurer's decision (docs/ENGINE.md E6a) -----------------------------------

static var deciding := false
static var _decide_reacts := PackedStringArray()
static var _decide_ctx := {}
static var all_decisions := false


## Every 4th adventurer's decisions in the bench; all of them in the small scenes.
static func decide_wanted(e) -> bool:
	return thinking or all_decisions or e.id % 4 == 0


static func _bits(x: float) -> int:
	return PackedFloat64Array([x]).to_byte_array().decode_s64(0)


static func _pairs(d: Dictionary) -> Array:
	var out := []
	for k in d:
		out.append([int(k), d[k]])
	return out


static func decide_body(e) -> String:
	if thinking:
		return JSON.stringify(_union(_think_w, e))
	return JSON.stringify(_decide_dict(e))


static func _decide_dict(e) -> Dictionary:
	var threat := []
	for id in e.threat:
		threat.append([id, e.threat[id]])
	return {"id": e.id, "group": e.group, "decisions": e.decisions, "threat": threat, "why": str(e.mind.get("why", "")),
		"activity": e.activity, "target_id": e.target_id,
		# what the inputs read (E6b); the floats as bits
		"hp": e.hp, "max_hp": e.max_hp, "mana": e.mana, "max_mana": e.max_mana, "red": int(e.inventory.get("red_potion", 0)),
		"bold": _bits(e.bold), "loyal": _bits(e.loyal), "greedy": _bits(e.greedy), "sociable": _bits(e.sociable), "level": e.level,
		"side": e.side, "errand": e.errand, "pos": [e.pos.x, e.pos.y], "home": [e.home.x, e.home.y], "gold": e.gold, "rich": e.rich,
		"meditating": e.meditating, "asked_at": e.mind.get("asked_at"), "short_since": e.mind.get("short_since"),
		# what the winning option's effect sets (E6d)
		"task": [str(e.mind["task"]["name"]), int(e.mind["task"]["at"])] if e.mind.has("task") else null, "booked": e.booked,
		"wait_until": e.wait_until, "loot_at": [e.loot_at.x, e.loot_at.y], "team_resting": e.mind.has("team_resting"),
		"invitee": e.mind.get("invitee"), "asked": _pairs(e.mind.get("asked", {}))}


## What the look saw and what a team shows the inputs: recorded after Senses.look.
static func decide_percept(w, e, p: Dictionary) -> void:
	var enemies := []
	for c in p["enemies"]:
		enemies.append([c.id, c.level, c.hp, c.max_hp, 1 if w.enemies(e, c) else 0])
	var team = null
	var g = w.groups.get(e.group)
	if g != null:
		var leader = w.body_by_id(int(g["leader"]))
		var here: bool = leader != null and w.zone_of(leader.id) == w.map.name
		team = {"leader": int(g["leader"]), "leader_found": leader != null, "leader_here": here, "hold": bool(g["hold"]), "intent": str(g.get("intent", "hunt")),
			"guard_here": g.has("guard") and str(g["guard"]["zone"]) == w.map.name, "leader_safe": here and w.map.is_safe(leader.pos),
			"leader_pos": [leader.pos.x, leader.pos.y] if leader != null else [0, 0], "moved": leader.moved_tick if leader != null else 0,
			"role": str(Data.CLASSES.get(e.class_id, {}).get("role", "front"))}
	_decide_ctx["percept"] = {"foes": p["foes"].map(func(c): return c.id), "ally_foe": p["ally_foe"].id if p["ally_foe"] != null else -1,
		"prey": p["prey"].id if p["prey"] != null else -1, "pile_x": p["pile"].x, "pile_y": p["pile"].y, "allies": p["allies"], "hostiles": p["hostiles"],
		"enemies": enemies, "team": team, "banker": load("res://sim/towns.gd").town_spots(w).has("banker")}


static func decide_start() -> void:
	deciding = true
	_decide_reacts = PackedStringArray()
	_decide_ctx = {}


static func decide_set(key: String, value) -> void:
	if deciding:
		_decide_ctx[key] = value


static func decide_react(kind: String, args: Array, before: int, after: int) -> void:
	_decide_reacts.append("%s:%s@%d@%d" % [kind, ",".join(PackedStringArray(args.map(func(a): return str(a)))), before, after])


## What an input answered: its name and the answer's bits (a float is compared exactly).
static func decide_ask(c: Callable, x, before: int, after: int) -> void:
	var name: String = str(c.get_method())
	if x is float:
		decide_react("ask", [name, PackedFloat64Array([x]).to_byte_array().decode_s64(0)], before, after)
	else:
		decide_react("target", [name, x.id if x != null else -1], before, after)


## `decide|dice before|tick|profile|creature before|context|dice after|creature after|reactions`
static func decide_line(w, dice_before: int, profile: String, before: String, e) -> void:
	if thinking:
		_think_phases.append('{"p":"decide","pf":%s,"b":%s,"ctx":%s,"rx":%s}' % [JSON.stringify(profile), _bj(before), JSON.stringify(_decide_ctx), JSON.stringify(";".join(_decide_reacts))])
		deciding = false
		return
	lines.append("decide|%d|%d|%s|%s|%s|%d|%s|%s" % [dice_before, w.tick, profile, before, JSON.stringify(_decide_ctx), w.rng.state, decide_body(e), ";".join(_decide_reacts)])
	deciding = false


## `memory|id|kind|other|amount|people before|people after`: Memory.note.
static func memory_line(e, other_id: int, amount: int, before: String) -> void:
	lines.append("memory|%d|%s|%d|%d|%s|%s" % [e.id, e.kind, other_id, amount, before, JSON.stringify(e.mind.get("people", {}))])


## `cap|died_at or -|zone|tick|result`: Memory.level_cap.
static func cap_line(e, zone: String, tick: int, result: int) -> void:
	lines.append("cap|%s|%s|%d|%d" % [JSON.stringify(e.mind["died_at"]) if e.mind.has("died_at") else "-", zone, tick, result])


# --- the adventurer's reflexes (docs/ENGINE.md E6c) ------------------------------------

static var reflexing := false
static var all_reflex := false
static var _reflex_reacts := PackedStringArray()


## Every 4th adventurer when something is up (hurt, an effect on it, every 4th tick of a fight, a friend in need near) and a quiet sample; all in the small scenes.
static func reflex_wanted(w, e, part: String) -> bool:
	if all_reflex or thinking:
		return true
	if e.id % 4 != 0:
		return false
	if (w.ztick + e.id) % 24 == 0:
		return true
	if part == "drink":
		return e.hp * 10 < e.max_hp * 5 or (e.max_mana > 0 and e.mana * 10 < e.max_mana * 4)
	if e.hp * 10 < e.max_hp * 7 or not e.effects.is_empty() or (e.activity == "fight" and (w.ztick + e.id) % 4 == 0):
		return true
	return e.max_mana > 0 and (w.ztick + e.id) % 4 == 0 and not load("res://sim/ai/senses.gd").needy(w).is_empty()


## What the reflexes read of the body.
static func reflex_body(w, e) -> String:
	if thinking:
		return JSON.stringify(_union(w, e))
	return JSON.stringify(_reflex_dict(w, e))


static func _reflex_dict(w, e) -> Dictionary:
	var classes: Dictionary = Data.CLASSES.get(e.class_id, {})
	return {"id": e.id, "hp": e.hp, "max_hp": e.max_hp, "mana": e.mana, "max_mana": e.max_mana, "item_at": e.item_at,
		"cast_at": e.cast_at, "red": int(e.inventory.get("red_potion", 0)), "blue": int(e.inventory.get("blue_potion", 0)), "sta": e.sta,
		"max_sta": e.max_sta, "level": e.level, "magic": int(e.skills.get("magic", 0)), "group": e.group, "target_id": e.target_id,
		"pos": [e.pos.x, e.pos.y], "mender": str(classes.get("role", "front")) == "mender", "next_blow_empty": e.next_blow.is_empty(),
		"loyal": _bits(e.loyal), "activity": e.activity, "effects": e.effects.keys(), "class_spells": classes.get("spells", []),
		"learned": e.learned, "grandfathered": e.grandfathered, "spell_ready": e.spell_ready}


static func reflex_start() -> void:
	reflexing = true
	_reflex_reacts = PackedStringArray()


## A call of the world (or what it answered) inside a reflex: `kind:args=value@before@after`.
static func reflex_react(kind: String, args: Array, value: String, before: int, after: int) -> void:
	if reflexing:
		_reflex_reacts.append("%s:%s=%s@%d@%d" % [kind, ",".join(PackedStringArray(args.map(func(a): return str(a)))), value, before, after])


## `reflex|part|dice before|tick|ztick|body|dice after|reactions`
static func reflex_line(part: String, w, dice_before: int, before: String) -> void:
	if thinking:
		_think_phases.append('{"p":"%s","b":%s,"rx":%s}' % [part, _bj(before), JSON.stringify(";".join(_reflex_reacts))])
		reflexing = false
		return
	lines.append("reflex|%s|%d|%d|%d|%s|%d|%s" % [part, dice_before, w.tick, w.ztick, before, w.rng.state, ";".join(_reflex_reacts)])
	reflexing = false


# --- task lists and logging out (docs/ENGINE.md E6d) ------------------------------------

## What a task list and a logout read and change of the body.
static func task_body(e) -> String:
	if thinking:
		return JSON.stringify(_union(_think_w, e))
	return JSON.stringify(_task_dict(e))


static func _task_dict(e) -> Dictionary:
	return {"id": e.id, "group": e.group, "pos": [e.pos.x, e.pos.y], "heading": [e.heading.x, e.heading.y], "booked": e.booked,
		"wait_until": e.wait_until, "errands_done": e.errands_done, "target_id": e.target_id, "logout_at": e.logout_at,
		"task": [str(e.mind["task"]["name"]), int(e.mind["task"]["at"])] if e.mind.has("task") else null, "errand": e.errand,
		"next": str(e.mind.get("next", "")), "activity": e.activity}


## `task|dice before|tick|body before|body after|result|dice after|reactions`, and the same for `logout`.
static func task_line(kind: String, w, dice_before: int, before: String, e, result: int) -> void:
	if thinking:
		_think_phases.append('{"p":"%s","b":%s,"rx":%s,"r":%d}' % [kind, _bj(before), JSON.stringify(";".join(_reflex_reacts)), result])
		reflexing = false
		return
	lines.append("%s|%d|%d|%s|%s|%d|%d|%s" % [kind, dice_before, w.tick, before, task_body(e), result, w.rng.state, ";".join(_reflex_reacts)])
	reflexing = false


# --- the actions (docs/ENGINE.md E6f) --------------------------------------------------------

static var acting := false
static var all_acts := false


## Every 16th adventurer's action and every 8th townsperson's errand (a whole crowd would drown the file); all in the small scenes.
static func act_wanted(e) -> bool:
	return thinking or all_acts or e.id % (16 if e.kind == "adventurer" else 8) == 0


## What the actions read and change of the body.
static func act_body(w, e) -> String:
	if thinking:
		return JSON.stringify(_union(w, e))
	return JSON.stringify(_act_dict(w, e))


static func _act_dict(w, e) -> Dictionary:
	var m: Dictionary = e.mind
	var ls = m.get("last_seen")
	var at = m.get("hold_at")
	return {"id": e.id, "pos": [e.pos.x, e.pos.y], "heading": [e.heading.x, e.heading.y], "move_at": e.move_at, "activity": e.activity,
		"target_id": e.target_id, "group": e.group, "loot_at": [e.loot_at.x, e.loot_at.y], "home": [e.home.x, e.home.y], "path_fails": e.path_fails,
		"blocked_ticks": e.blocked_ticks, "fight_seen": e.fight_seen, "fight_seen_id": e.fight_seen_id, "mana": e.mana,
		"last_seen": [int(ls[0]), int(ls[1]), int(ls[2]), int(ls[3])] if ls != null else null, "next": str(m.get("next", "")),
		"hold_at": [int(at[0]), int(at[1])] if at != null else null, "invitee": int(m["invitee"]) if m.has("invitee") else null,
		"asked_at": int(m["asked_at"]) if m.has("asked_at") else null, "asked": _pairs(m.get("asked", {})), "errand": e.errand,
		"wait_until": e.wait_until, "booked": e.booked, "errands_done": e.errands_done, "goal": [e.goal.x, e.goal.y],
		"has_task": m.has("task"), "ztick": w.ztick}


static func act_start() -> void:
	reflex_start()
	acting = true


## A call of the world inside an action, with the dice before it: `kind:args=value@before@after`.
static func act_call(w, kind: String, args: Array, value: String, before: int) -> void:
	reflex_react(kind, args, value, before, w.rng.state)


## A question of the world inside an action (no dice).
static func act_ask(w, name: String, args: Array, value: String) -> void:
	reflex_react("ask", [name] + args, value, w.rng.state, w.rng.state)


## `act|action|dice before|tick|body before|body after|result|dice after|reactions`; the result -1 is "see the task line".
static func act_line(action: String, w, dice_before: int, before: String, e, result: int) -> void:
	if thinking:
		_think_phases.append('{"p":"act","n":%s,"b":%s,"rx":%s,"r":%d}' % [JSON.stringify(action), _bj(before), JSON.stringify(";".join(_reflex_reacts)), result])
		reflexing = false
		acting = false
		return
	lines.append("act|%s|%d|%d|%s|%s|%d|%d|%s" % [action, dice_before, w.tick, before, act_body(w, e), result, w.rng.state, ";".join(_reflex_reacts)])
	reflexing = false
	acting = false


## The constants the actions read (checked by C++ against its own).
static func act_k() -> String:
	var P = load("res://sim/ai/profiles.gd")
	var G = load("res://sim/ai/group.gd")
	var M = load("res://sim/ai/memory.gd")
	var F = load("res://sim/ai/actions/fight.gd")
	var S = load("res://sim/ai/steer.gd")
	return JSON.stringify({"hunt": P.HUNT_RADIUS, "roam": P.ROAM_RADIUS, "keep_away": P.KEEP_AWAY, "search_ticks": M.SEARCH_TICKS,
		"sight_every": F.SIGHT_EVERY, "invite_ticks": G.INVITE_TICKS, "ask_every": G.ASK_EVERY_TICKS, "ask_again": G.ASK_AGAIN_TICKS,
		"invite_calm": G.INVITE_CALM, "keep_steps": S.KEEP_STEPS, "give_up": load("res://sim/ai/actions/errand.gd").GIVE_UP_TICKS})


# --- the upkeep of a body in the zone's step (docs/ENGINE.md E7a) --------------------------

static var all_upkeep := false


## Every 32nd body in the bench; all in the small scenes.
static func upkeep_wanted(e) -> bool:
	return all_upkeep or e.id % 32 == 0


static func upkeep_body(e) -> String:
	return JSON.stringify({"id": e.id, "hp": e.hp, "max_hp": e.max_hp, "mana": e.mana, "max_mana": e.max_mana, "sta": e.sta, "max_sta": e.max_sta,
		"regen": e.regen, "level": e.level, "last_fight": e.last_fight, "meditating": e.meditating, "char": e.kind == "player" or e.kind == "adventurer",
		"well_fed": e.effects.has("well_fed"), "sta_carry": e.sta_carry, "skills": {"survival": int(e.skills.get("survival", 0)), "meditation": int(e.skills.get("meditation", 0))},
		"practice": e.practice, "skill_base": e.skill_base})


static func upkeep_start() -> void:
	pass


## `upkeep|tick|last|body before|body after`
static func upkeep_line(w, last: int, before: String, e) -> void:
	lines.append("upkeep|%d|%d|%s|%s" % [w.tick, last, before, upkeep_body(e)])


## The constants the upkeep reads (checked by C++ against its own).
static func upkeep_k() -> String:
	var C = load("res://sim/combat.gd")
	return JSON.stringify({"regen_interval": load("res://sim/world.gd").REGEN_INTERVAL, "ticks_per_second": load("res://sim/world.gd").TICKS_PER_SECOND, "calm_ticks": Data.CALM_TICKS, "skill_cap": C.SKILL_CAP,
		"max_level": Data.MAX_LEVEL, "practice_success": Data.PRACTICE_SUCCESS, "practice_failure": Data.PRACTICE_FAILURE, "practice_first": Data.PRACTICE_FIRST_POINT, "practice_effort": Data.PRACTICE_EFFORT,
		"practice_growth": _bits(Data.PRACTICE_GROWTH), "survival_base": _bits(Data.SURVIVAL_BASE), "survival_per_skill": _bits(Data.SURVIVAL_PER_SKILL),
		"meditate_base": _bits(Data.MEDITATE_BASE), "meditate_per_skill": _bits(Data.MEDITATE_PER_SKILL), "sta_regen_pct": Data.SURVIVAL_STA_REGEN_PCT})


# --- the zone's clock and who runs (docs/ENGINE.md E7a) -----------------------------------

static var all_zclock := false
## True while World._work_tiers runs under a recorded _zone_order: it notes each zone it moves into or out of outline.
static var zo_on := false
static var zo_changes := {}


## Every 16th tick in the bench; every tick in the small scenes.
static func zclock_wanted(tick: int) -> bool:
	return all_zclock or tick % 16 == 0


## A zone step's inputs, before it changes the zone's record.
static func zclock_in(w, zr: Dictionary) -> String:
	if w.ladder_level > 0:
		# The overload ladder's inputs for this step (docs/SCALE.md 18.12), only while it is on: a recording made at level 0 has none.
		var row: Dictionary = w._ladder_row(int(zr.get("tier", 0)))
		return JSON.stringify({"tick": w.tick, "steps": int(zr["steps"]) if zr.has("steps") else -1, "last": int(zr["last"]) if zr.has("last") else -1,
			"tier": int(zr.get("tier", 0)), "player": w._zone_has_player(w.map.name), "amb": int(row["amb"]), "scap": int(row["scap"]), "envp": int(row["envp"]),
			"env_last": int(zr.get("env_last", -1))})
	return JSON.stringify({"tick": w.tick, "steps": int(zr["steps"]) if zr.has("steps") else -1, "last": int(zr["last"]) if zr.has("last") else -1,
		"tier": int(zr.get("tier", 0)), "player": w._zone_has_player(w.map.name)})


## `zclock|tick|inputs|outputs`
static func zclock_line(w, inputs: String, last: int, seconds: int, second_tick: bool, sta_n: int, regen_n: int) -> void:
	var out := {"steps": int(w.zones[w.map.name]["steps"]), "ztick": w.ztick, "zone_step": w._zone_step,
		"decision_steps": w._zone_decision_steps, "last": int(w.zones[w.map.name]["last"]), "seconds": seconds, "second": second_tick, "sta_n": sta_n, "regen_n": regen_n}
	if w.ladder_level > 0:
		out["searches"] = w.searches_left
		out["env_n"] = 1 if w._env_swept else 0
		out["env_last"] = int(w.zones[w.map.name].get("env_last", -1))
	lines.append("zclock|%d|%s|%s" % [w.tick, inputs, JSON.stringify(out)])


## Every 64th tick in the bench (a line carries the whole zone graph: 140 KB); every tick in the small scenes.
static func zorder_wanted(tick: int) -> bool:
	return all_zclock or tick % 64 == 0


static func _zkey(k: String) -> String:
	return k.replace("|", "~")


static func zorder_in(w) -> String:
	var zs: Array = []
	for z in w.zones:
		var zr: Dictionary = w.zones[z]
		var exits: Array = []
		for at in zr["map"].exits:
			exits.append(str(zr["map"].exits[at]["to"]))
		zs.append([z, int(zr["tier"]) if zr.has("tier") else -1, zr.has("as_of"), exits])
	zo_changes = {}
	zo_on = true
	return JSON.stringify({"tick": w.tick, "zone_step": w._zone_step, "far": w.far_zones, "outline": w.outline_on, "players_empty": w.players.is_empty(),
		"has_current": w.zones.has(w.map.name), "current": w.map.name, "homes": w.player_zones(), "held": load("res://sim/events.gd").zones_of(w) if w.events_on else [],
		"far_order": w._far_order, "key": _zkey(w._tier_key), "zones": zs})


## `zorder|tick|inputs|outputs`; 
static func zorder_line(w, inputs: String, key_before: String, order: Array, before_far_since: Dictionary) -> void:
	zo_on = false
	var ran: bool = w._tier_key != key_before and not (w.players.is_empty() and not w.zones.has(w.map.name))
	var changes: Array = []
	if ran:
		var was_as_of := {}
		for zs in JSON.parse_string(inputs)["zones"]:
			was_as_of[zs[0]] = zs[2]
		for z in w.zones:
			var zr: Dictionary = w.zones[z]
			var enter: int = int(zo_changes.get(z, 0))
			changes.append([z, int(zr["tier"]), not was_as_of.get(z, false) and zr.has("as_of"),
				int(zr["tier"]) == 2 and int(zr.get("far_since", -1)) == w.tick and int(before_far_since.get(z, -1)) != w.tick, enter])
	lines.append("zorder|%d|%s|%s" % [w.tick, inputs, JSON.stringify({"ran": ran, "changes": changes, "order": order, "far_order": w._far_order,
		"zone_step": w._zone_step, "key": _zkey(w._tier_key)})])


## The overload ladder (docs/SCALE.md 18.12): its level is an INPUT, written when it changes (and its table once, flattened as the
## Engine line's constants check wants it: ladder_amb_1..3, ladder_scap_1..3, ladder_envp_1..3). `ladder|tick|level`.
static var _ladder_k_written := false


## One applied intent (docs/SCALE.md 18.13): `intent|tick|seq|pid|zone|name|args-json|res`; the tick is the one the intent applies at the start of.
static func intent_line(w, seq: int, pid: int, zone: String, name: String, args: Array, res: String) -> void:
	var out: Array = []
	for a in args:
		out.append([a.x, a.y] if a is Vector2i else a)
	lines.append("intent|%d|%d|%d|%s|%s|%s|%s" % [w.tick + 1, seq, pid, zone, name, JSON.stringify(out), res])


static func ladder_line(w, level: int) -> void:
	if not _ladder_k_written:
		_ladder_k_written = true
		lines.append("ladder|k|%s" % ladder_k())
	lines.append("ladder|%d|%d" % [w.tick, level])


static func ladder_k() -> String:
	var k := {}
	for i in range(1, Data.LADDER.size()):
		k["ladder_amb_%d" % i] = int(Data.LADDER[i]["amb"])
		k["ladder_scap_%d" % i] = int(Data.LADDER[i]["scap"])
		k["ladder_envp_%d" % i] = int(Data.LADDER[i]["envp"])
	return JSON.stringify(k)


static func zclock_k() -> String:
	return JSON.stringify({"far_every": Data.FAR_EVERY, "near_exits": Data.NEAR_EXITS, "outline_exits": Data.OUTLINE_EXITS, "decision_ticks": Data.DECISION_TICKS,
		"regen_interval": load("res://sim/world.gd").REGEN_INTERVAL, "ticks_per_second": load("res://sim/world.gd").TICKS_PER_SECOND})


# --- one whole tick of an adventurer (docs/ENGINE.md E6g) ----------------------------------

## Every `think_every`th adventurer's whole tick, recorded as one line (0: none). The phases (reflexes, logout, decide, act, task)
## then write into the line instead of their own: each with the body at its start, its reactions and its result.
static var think_every := 0
static var thinking := false
static var _think_phases := PackedStringArray()
static var _think_w = null
static var _think_last := ""


## A phase's body at its start; `null` when it is the one the phase before had (nothing changed: the file is half the size).
static func _bj(body: String) -> String:
	if body == _think_last:
		return "null"
	_think_last = body
	return body


static func think_wanted(e) -> bool:
	return think_every > 0 and not thinking and e.id % think_every == 0


## What every phase reads and changes of the body: the bodies of the four families in one.
static func _union(w, e) -> Dictionary:
	var d: Dictionary = _decide_dict(e)
	d.merge(_reflex_dict(w, e))
	d.merge(_task_dict(e))
	d.merge(_act_dict(w, e))
	return d


static func think_start(w) -> void:
	thinking = true
	_think_w = w
	_think_last = ""
	_think_phases = PackedStringArray()


## `think|dice before|tick|ztick|decision steps|session end|body after|dice after|phases`
static func think_line(w, dice_before: int, session_end: int, e) -> void:
	lines.append("think|%d|%d|%d|%d|%d|%s|%d|[%s]" % [dice_before, w.tick, w.ztick, w.decision_steps(), session_end, JSON.stringify(_union(w, e)), w.rng.state,
		",".join(_think_phases)])
	thinking = false
	_think_w = null


# --- teams (docs/ENGINE.md E6e) ----------------------------------------------------------

static var _gstack := []
static var _gdice := []


static func grp_begin(w) -> void:
	_gstack.append(PackedStringArray())
	_gdice.append(w.rng.state)


## A call of the world inside a team rule: `kind:args=value@dice before@dice after` (`before` when the call began, if it drew dice).
static func grp_react(w, kind: String, args: Array, value: String = "", before: int = -1) -> void:
	if not _gstack.is_empty():
		_gstack[-1].append("%s:%s=%s@%d@%d" % [kind, ",".join(PackedStringArray(args.map(func(a): return str(a)))), value, w.rng.state if before == -1 else before, w.rng.state])


## `group|rule|dice before|tick|input|output|dice after|reactions`
static func grp_line(rule: String, w, input: Dictionary, output: String) -> void:
	var reacts: PackedStringArray = _gstack.pop_back()
	var dice_before: int = _gdice.pop_back()
	lines.append("group|%s|%d|%d|%s|%s|%d|%s" % [rule, dice_before, w.tick, JSON.stringify(input), output, w.rng.state, ";".join(reacts)])


## A team as text: `id:leader:members:intent:focus:ax,ay:zone:hold:formed`, "-" when there is none.
static func grp_team(g) -> String:
	if g == null:
		return "-"
	return "%d:%d:%s:%s:%d:%d,%d:%s:%d:%d" % [int(g["id"]), int(g["leader"]), ",".join(PackedStringArray(g["members"].map(func(m): return str(m)))), str(g["intent"]),
		int(g["focus"]), int(g["anchor"][0]), int(g["anchor"][1]), str(g["anchor_zone"]), 1 if g["hold"] else 0, int(g["formed"])]


## Which of `ids` are the players, in order of id.
static func grp_players(w, ids: Array) -> Array:
	var out := []
	for id in w.players.keys():
		if ids.has(id):
			out.append(id)
	out.sort()
	return out


## The team rules' constants, so C++ can check its own.
static func grp_k() -> Dictionary:
	var G = load("res://sim/ai/group.gd")
	return {"team_max": Data.TEAM_MAX, "team_accept": _bits(Data.TEAM_ACCEPT), "level_full": G.LEVEL_FULL, "level_none": G.LEVEL_NONE,
		"gone_ticks": G.GONE_TICKS, "band_ticks": G.BAND_TICKS, "band_gap": G.BAND_GAP, "memory_leave": G.MEMORY_LEAVE, "leaving_ticks": G.LEAVING_TICKS,
		"ask_calm": G.INVITE_CALM, "ask_levels": G.ASK_LEVELS, "ask_liked": G.ASK_LIKED, "ask_again": G.ASK_AGAIN_TICKS, "ask_anyone": _bits(G.ASK_ANYONE),
		"focus_hit": G.FOCUS_HIT_TICKS, "potions_say": G.POTIONS_SAY_TICKS, "guard_ticks": G.GUARD_TICKS}


## What the team rules read of a character.
static func grp_body(e) -> Dictionary:
	return {"id": e.id, "kind": e.kind, "side": e.side, "level": e.level, "hp": e.hp, "max_hp": e.max_hp, "activity": e.activity, "group": e.group,
		"ghost": e.ghost, "alive": e.alive, "sociable": _bits(e.sociable), "last_fight": e.last_fight, "session_end": e.session_end,
		"x": e.pos.x, "y": e.pos.y, "people": _pairs(e.mind.get("people", {})), "asked": _pairs(e.mind.get("asked", {}))}
