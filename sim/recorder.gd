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
##   effect|dice before|tick|turns open|dice after|args|result|state before|state after
##   expire|dice before|tick|turns open|dice after|seconds|-|state before|state after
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


## What the effect rules read and write of a body, as JSON (E4b).
static func effect_state(w, e) -> String:
	var asleep = w.zones[w.map.name].get("asleep")
	return JSON.stringify({
		"id": e.id, "kind": e.kind, "alive": e.alive, "hp": e.hp, "max_hp": e.max_hp, "hidden": e.hidden,
		"hide_ready": e.hide_ready, "shrug": e.shrug, "control": e.control, "last_turn": e.last_turn,
		"effects": e.effects, "power": e.effect_power, "source": e.effect_source,
		"asleep": asleep != null and asleep.has(e.id),
	})


static func effect_line(kind: String, dice_before: int, w, e, before: String, args: String, result: String) -> void:
	lines.append("%s|%d|%d|%d|%d|%s|%s|%s|%s" % [kind, dice_before, w.tick, 1 if w._turns_open else 0, w.rng.state, args, result, before, effect_state(w, e)])
