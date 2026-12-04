extends RefCounted
## Hot path (docs/SPEED.md S4): type bodies as Entity and locals by kind;
## typed property access is about 15% faster. (Godot sets the "untyped
## declaration" warning per project, not per file.)

## Bodies, typed in the hot paths (docs/SPEED.md S4).
const Entity = preload("res://sim/entity.gd")
const Recorder = preload("res://sim/recorder.gd")
## Steering (docs/AI.md 3.4, step A2): getting somewhere with few searches.
## First the path a search found (kept for up to KEEP_STEPS steps), then
## the straight step, else a new search: only when the kept path is
## blocked or the goal moved more than 2 tiles, and at most
## SEARCHES_PER_TICK a zone a tick. A failed search waits 1, then 2, then 4 seconds before the next.
## Static and node-free; `w` is the world, `e` the walker, both in the zone
## in use. Never preload sim/world.gd here. Town walking (World.walk_to,
## flow fields) stays in World.

const SEARCHES_PER_TICK := 8
const KEEP_STEPS := 8


## One step toward `goal`. `onto`: may step onto the goal tile itself.
## `radius`: how far a search may look. True when it moved.
static func toward(w, e: Entity, goal: Vector2i, radius: int, onto: bool = false) -> bool:
	if Recorder.acting:
		# Inside an action's record (docs/ENGINE.md E6f): the step is a call of the world, with what it left of the body.
		var b: int = w.rng.state
		var ok: bool = _toward_line(w, e, goal, radius, onto)
		Recorder.act_call(w, "steer", ["toward", goal.x, goal.y, radius, 1 if onto else 0], _walked(e, ok), b)
		return ok
	return _toward_line(w, e, goal, radius, onto)


static func _walked(e, ok: bool) -> String:
	return "%d/%d/%d/%d/%d/%d/%d" % [1 if ok else 0, e.pos.x, e.pos.y, e.heading.x, e.heading.y, e.path_fails, e.blocked_ticks]


static func _toward_line(w, e: Entity, goal: Vector2i, radius: int, onto: bool) -> bool:
	if not Recorder.on or not Recorder.steer_wanted(e):
		return _toward(w, e, goal, radius, onto)
	var before: String = Recorder.steer_start(w, e)
	var dice_before: int = w.rng.state
	var searches: int = w.searches_left
	var ok: bool = _toward(w, e, goal, radius, onto)
	Recorder.steer_line("toward", w, e, dice_before, searches, before, goal, radius, onto, ok)
	return ok


static func _toward(w, e: Entity, goal: Vector2i, radius: int, onto: bool) -> bool:
	if w.tick < e.move_at or w.tick < e.path_wait:
		return false
	var d0: Vector2i = goal - e.pos
	if d0 == Vector2i.ZERO:
		return false
	# Already beside a goal it may not step onto: nothing to do.
	if not onto and absi(d0.x) + absi(d0.y) == 1:
		return false
	# The path a search found, while the goal has not moved far. First,
	# before the straight step: a path round a wall steps sideways, and the
	# straight step would undo it at once (the walker would sway forever).
	if not e.path.is_empty() and w.distance(e.path_goal, goal) <= 2:
		var next: Vector2i = e.path[0]
		var dir: Vector2i = next - e.pos
		if absi(dir.x) + absi(dir.y) == 1 and (next != goal or onto) and _mv(w, e, dir):
			e.path.remove_at(0)
			_moved(e)
			return true
		e.path.clear()
	# The straight step when it is free (most steps): along the longer axis,
	# then the other.
	var straight: Vector2i = Vector2i(signi(d0.x), 0) if absi(d0.x) >= absi(d0.y) else Vector2i(0, signi(d0.y))
	if _clear(w, e, straight, goal, onto) and _mv(w, e, straight):
		_moved(e)
		return true
	var other: Vector2i = Vector2i(0, signi(d0.y)) if absi(d0.x) >= absi(d0.y) else Vector2i(signi(d0.x), 0)
	if _clear(w, e, other, goal, onto) and _mv(w, e, other):
		_moved(e)
		return true
	# A new search, if the zone has any left this tick; otherwise try again
	# next tick.
	if w.searches_left <= 0:
		return false
	w.searches_left -= 1
	var route: Array[Vector2i] = w.find_path(e, goal, radius)
	if Recorder.steering:
		Recorder.steer_route(route)
	if not onto and not route.is_empty() and route[route.size() - 1] == goal:
		route.remove_at(route.size() - 1)
	if not route.is_empty() and _mv(w, e, route[0] - e.pos):
		e.path = route.slice(1, KEEP_STEPS)
		e.path_goal = goal
		_moved(e)
		return true
	# No way: wait longer each time before searching again.
	e.path.clear()
	e.path_fails += 1
	e.path_wait = w.tick + mini(80, 20 * (1 << mini(e.path_fails - 1, 2)))
	e.blocked_ticks += 1
	return false


## Whether the step `dir` is worth trying: a real step onto a walkable tile
## that is not a way out, and not the goal unless it may step onto it.
static func _clear(w, e, dir: Vector2i, goal: Vector2i, onto: bool) -> bool:
	var ok := false
	if dir != Vector2i.ZERO:
		var to: Vector2i = e.pos + dir
		ok = (to != goal or onto) and w.is_walkable(to) and not w.map.exits.has(to)
	if Recorder.steering:
		Recorder.steer_clear(ok)
	return ok


## World.try_move, with the step written down when a steer is being recorded.
static func _mv(w, e, dir: Vector2i) -> bool:
	if not Recorder.steering:
		return w.try_move(e, dir)
	var before: int = w.rng.state
	var ok: bool = w.try_move(e, dir)
	Recorder.steer_react("move", [e.id, dir.x, dir.y, 1 if ok else 0], before, w.rng.state)
	return ok


static func _moved(e) -> void:
	e.path_fails = 0
	e.blocked_ticks = 0


## One step to the neighbouring tile furthest from `from`. False if
## cornered (no tile further) or it cannot move yet.
static func away(w, e, from: Vector2i) -> bool:
	if Recorder.acting:
		var b: int = w.rng.state
		var ok: bool = _away_line(w, e, from)
		Recorder.act_call(w, "steer", ["away", from.x, from.y], _walked(e, ok), b)
		return ok
	return _away_line(w, e, from)


static func _away_line(w, e, from: Vector2i) -> bool:
	if not Recorder.on or not Recorder.steer_wanted(e):
		return _away(w, e, from)
	var before: String = Recorder.steer_start(w, e, true)
	var dice_before: int = w.rng.state
	var searches: int = w.searches_left
	var ok: bool = _away(w, e, from)
	Recorder.steer_line("away", w, e, dice_before, searches, before, from, 0, false, ok)
	return ok


static func _away(w, e, from: Vector2i) -> bool:
	if w.tick < e.move_at:
		return false
	var best := Vector2i.ZERO
	var best_far: int = w.distance(e.pos, from)
	for d in w.DIRS:
		var to: Vector2i = e.pos + d
		if w.is_walkable(to) and not w.map.exits.has(to) and w.distance(to, from) > best_far:
			best = d
			best_far = w.distance(to, from)
	if best != Vector2i.ZERO:
		return _mv(w, e, best)
	return false


## Keeps between `lo` and `hi` tiles of `at`: away when closer, toward when
## further. True when it moved (the fight's archers and casters, docs/ENGINE.md E6f).
static func keep_range(w, e, at: Vector2i, lo: int, hi: int) -> bool:
	var d: int = w.distance(e.pos, at)
	if d < lo:
		return away(w, e, at)
	if d > hi:
		return toward(w, e, at, d + 6)
	return false
