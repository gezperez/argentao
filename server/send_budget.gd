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

## The fields that change when a body only walks (cooldown counts down its steps). Anything else changing (hit
## points, death, effects, equipment, side, group, relations ...) sends the body now.
const MOTION := {"pos": true, "prev_pos": true, "heading": true, "moved_tick": true, "activity": true, "cooldown": true}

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
static func apply(new_bodies: Dictionary, old_bodies: Dictionary, me_id: int, sends: int, cfg: Dictionary) -> int:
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
	var held := 0
	for id in new_bodies.keys():
		if id == me_id:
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
		if (sends + int(id)) % period == 0:
			continue
		if not _only_motion(old, b):
			continue
		new_bodies[id] = old
		held += 1
	return held


static func _only_motion(old: Dictionary, b: Dictionary) -> bool:
	for k in b:
		if not MOTION.has(k) and (not old.has(k) or typeof(old[k]) != typeof(b[k]) or old[k] != b[k]):
			return false
	for k in old:
		if not MOTION.has(k) and not b.has(k):
			return false
	return true
