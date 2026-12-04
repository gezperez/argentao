extends RefCounted
## The per-viewer send budget (docs/SCALE.md 18.3): in a crowd a viewer gets the
## bodies that matter to them every send and the far ones that only MOVE less
## often. Nothing is hidden: a body that is new, gone, or whose state changed in
## any way beyond its motion is sent at once, and the interest box (S4) stays the
## only thing that removes a body.
##
## It works on the viewer's own state, before the diff: a held body is replaced
## by the version the client already has (the acked history state), so the diff
## and the v2 section make nothing of it, and the history keeps what the client
## believes. A held body is up to `far_period` sends late, never more.

const Wire2 = preload("res://sim/link/wire2.gd")

## What counts as walking is `Wire2.MOTION`; anything else changing (hit
## points, death, effects, equipment, side, group, relations ...) sends the body now.

## Defaults: full rate within `near` tiles, every `mid_period` send within `mid`,
## every `far_period` beyond; the budget only acts when the viewer has more than
## `min_bodies` bodies in view.
const DEFAULTS := {"near": 6, "mid": 12, "mid_period": 2, "far_period": 4, "min_bodies": 40}


static func settings(over: Dictionary = {}) -> Dictionary:
	var d: Dictionary = DEFAULTS.duplicate()
	d.merge(over, true)
	return d


## Replaces the held bodies of `new_bodies` (id -> sparse body) with their `old_bodies`
## version; `sends` is the viewer's send counter. Returns how many were held.
## `keep` (the zone's kept bodies, `Snapshot.changes`) and `base_tick` (the tick of `old_bodies`) make "only
## its motion changed" one comparison of ticks instead of a walk over the two dictionaries; without them
## the bodies are compared.
static func apply(new_bodies: Dictionary, old_bodies: Dictionary, me_id: int, sends: int, cfg: Dictionary, keep = null, base_tick: int = -1) -> int:
	if new_bodies.size() <= int(cfg["min_bodies"]):
		return 0
	var me = new_bodies.get(me_id)
	if me == null:
		return 0
	var mp: Vector2i = me.get("pos", Vector2i.ZERO)
	var my_target: int = int(me.get("target_id", -1))
	var my_group: int = int(me.get("group", -1))
	var near: int = int(cfg["near"])
	var mid: int = int(cfg["mid"])
	var mid_period: int = int(cfg["mid_period"])
	var far_period: int = int(cfg["far_period"])
	# A body whose turn is now at every ring's period is sent whatever its distance.
	var both: int = mid_period * far_period / _gcd(mid_period, far_period)
	var fast: bool = keep != null and base_tick >= 0
	var held := 0
	for id in new_bodies:
		if id == me_id or (sends + id) % both == 0:
			continue
		var old = old_bodies.get(id)
		if old == null:
			continue
		var b: Dictionary = new_bodies[id]
		if is_same(old, b):
			continue
		var p: Vector2i = b.get("pos", Vector2i.ZERO)
		var dist: int = maxi(absi(p.x - mp.x), absi(p.y - mp.y))
		if dist <= near:
			continue
		# Always at full rate: the viewer's target, whoever has the viewer as target,
		# an enemy, a teammate, the hostile ones within the middle ring.
		if id == my_target or int(b.get("target_id", -1)) == me_id or b.get("enemy", false):
			continue
		if my_group != -1 and int(b.get("group", -1)) == my_group:
			continue
		var period: int = mid_period if dist <= mid else far_period
		if b.get("hostile", false) and dist <= mid:
			continue
		if (sends + id) % period == 0:
			continue
		if fast:
			var entry = keep.get(id)
			if entry == null or int(entry["nm"]) > base_tick:
				continue
			# The relation flags are in the dictionaries but not in "nm".
			if old.has("friend") != b.has("friend") or old.has("enemy") != b.has("enemy") or old.has("mate") != b.has("mate") \
					or old.has("ghost_friend") != b.has("ghost_friend") or old.has("ignores_me") != b.has("ignores_me"):
				continue
		elif not Wire2.only_motion(old, b):
			continue
		new_bodies[id] = old
		held += 1
	return held


static func _gcd(a: int, b: int) -> int:
	while b != 0:
		var t: int = b
		b = a % b
		a = t
	return a
