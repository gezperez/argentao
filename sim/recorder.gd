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
