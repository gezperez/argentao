extends RefCounted
## Logging out (P4, PEOPLE 7.6; the old Brain._logging_out), called by the
## reasoner's pre-check, not by an option. Its session is over: never
## mid-fight; in town it goes at once; near a town it walks in first; in the
## field it stands still for ten seconds (attacked, it fights and starts
## again). True while it is busy leaving; it sets e.activity to "leaving" or
## "logout" itself.

const Sessions = preload("res://sim/sessions.gd")
const Senses = preload("res://sim/ai/senses.gd")
const Group = preload("res://sim/ai/group.gd")
const Towns = preload("res://sim/towns.gd")
const Recorder = preload("res://sim/recorder.gd")


## Recorded for the C++ port (docs/ENGINE.md E6d): the world's calls come back
## as reactions.
static func run(w, e) -> bool:
	if not Recorder.on:
		return _run_rules(w, e)
	var before: String = Recorder.task_body(e)
	var dice_before: int = w.rng.state
	Recorder.reflex_start()
	var busy: bool = _run_rules(w, e)
	Recorder.task_line("logout", w, dice_before, before, e, 1 if busy else 0)
	return busy


static func _run_rules(w, e) -> bool:
	var pressed: bool = not Senses.foes_on(w, e).is_empty()
	Recorder.reflex_react("ask", ["foes_on", e.id], "1" if pressed else "0", w.rng.state, w.rng.state)
	if pressed:
		e.logout_at = -1
		return false
	var t = w.entities.get(e.target_id) if e.target_id >= 0 else null
	if Recorder.reflexing and e.target_id >= 0:
		Recorder.reflex_react("ask", ["entity", e.target_id], "-" if t == null else "%d/%d/%d/%d/%d/%d/%d" % [1 if t.alive else 0, 1 if t.kind == "npc" else 0,
				1 if t.activity == "flee" else 0, t.hp, t.max_hp, t.pos.x, t.pos.y], w.rng.state, w.rng.state)
	if t != null and t.alive and e.activity == "fight" and w.distance(e.pos, t.pos) <= 6:
		return false
	if e.activity == "town" and e.errand != "":
		return false
	e.target_id = -1
	# Its session is over: it leaves its team, saying so (docs/AI.md T1).
	if e.group >= 0:
		var b0: int = w.rng.state
		Group.leave(w, e, "session")
		Recorder.reflex_react("leave", ["session"], "", b0, w.rng.state)
	var safe: bool = w.map.is_safe(e.pos)
	Recorder.reflex_react("ask", ["safe_here"], "1" if safe else "0", w.rng.state, w.rng.state)
	if safe or (e.logout_at >= 0 and w.tick >= e.logout_at):
		# log_out does nothing without a roster entry for it.
		var stored: bool = e.record >= 0 and not w.roster.is_empty() and e.record < w.roster["chars"].size()
		var b1: int = w.rng.state
		w.log_out(e)
		Recorder.reflex_react("log_out", [], "1" if stored else "0", b1, w.rng.state)
		return true
	if e.logout_at < 0:
		var open: bool = w.map.town != "" and not w.enemy_town(e)
		Recorder.reflex_react("ask", ["town_open"], "1" if open else "0", w.rng.state, w.rng.state)
		if open:
			var steps: int = Towns.steps_to(w, e.pos, w.map.spawn)
			Recorder.reflex_react("ask", ["steps_to_spawn"], str(steps), w.rng.state, w.rng.state)
			if steps >= 0 and steps <= 25:
				e.activity = "leaving"
				var b2: int = w.rng.state
				Towns.walk_to(w, e, w.map.spawn)
				Recorder.reflex_react("walk_to_spawn", [], "%d/%d/%d/%d/%d/%d" % [e.pos.x, e.pos.y, e.heading.x, e.heading.y, e.blocked_ticks, e.path_fails], b2, w.rng.state)
				return true
	if e.logout_at < 0:
		e.logout_at = w.tick + Sessions.LOGOUT_TICKS
	e.activity = "logout"
	return true
