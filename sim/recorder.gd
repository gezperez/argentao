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

static var on := false
static var lines := PackedStringArray()
static var _index := {}


static func clear() -> void:
	lines = PackedStringArray()
	_index = {}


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
static func kill_line(w, dice_before: int, creature: String, before_t: String, before_k: String, before_team: String, target, after_k: String, after_team: String) -> void:
	_close(w.rng.state)
	lines.append("kill|%d|%d|%d|%s|%s|%s|%s|%d|%d,%d,%d,%s|%s|%s|%s|%s|%s" % [dice_before, w.tick, 1 if w._turns_open else 0, creature, before_t, before_k,
		before_team, w.rng.state, target.respawn_at, pile_owner, owned_until, "+".join(found), effect_state(w, target), after_k, after_team,
		";".join(deposits), ";".join(_reactions)])
	_reactions = PackedStringArray()
