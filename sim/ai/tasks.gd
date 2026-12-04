extends RefCounted
## Task lists (docs/AI.md 3.8, step A4b): an option that is several steps in
## order, written as data. A step is "verb" or "verb:argument". The running
## list and its place are e.mind["task"] = {"name", "at"}. Steps that finish
## at once run on in the same tick; a step that has to wait for the world
## (a walk, a wait) stops the tick. A failed step fails the list.
## Never preload sim/world.gd here.

const Act = preload("res://sim/ai/act.gd")
const Inputs = preload("res://sim/ai/inputs.gd")
const Towns = preload("res://sim/towns.gd")
const Recorder = preload("res://sim/recorder.gd")

const LISTS := {
	# The old Brain._town, step for step: queue at the merchant, trade, stay
	# two seconds; with gold to spare, the same at the banker; then home.
	"town_trip": ["walk:merchant", "trade", "wait:40",
		"if:gold_to_bank", "walk:banker", "bank", "wait:40", "end",
		"return_home"],
}

## A step that finished: the list goes on to the next one this tick.
const NEXT := -1


## Starts `name` from its first step (a wait left over from an interrupted
## list is forgotten).
static func start(e, name: String) -> void:
	e.mind["task"] = {"name": name, "at": 0}
	e.wait_until = 0


## Whether e is running the list `name`.
static func running(e, name: String) -> bool:
	var task = e.mind.get("task")
	return task != null and str(task.get("name", "")) == name


## Runs the list until a step has to wait. Returns an action result.
static func tick(w, e) -> int:
	var task = e.mind.get("task")
	if task == null:
		return Act.FAILED
	if not Recorder.on:
		return run(w, e, task, LISTS[str(task["name"])])
	# Recorded for the C++ port (docs/ENGINE.md E6d): the town's calls come back as reactions.
	var before: String = Recorder.task_body(e)
	var dice_before: int = w.rng.state
	Recorder.reflex_start()
	var result: int = run(w, e, task, LISTS[str(task["name"])])
	Recorder.task_line("task", w, dice_before, before, e, result)
	return result


## Runs `steps` from task["at"] until a step has to wait.
static func run(w, e, task: Dictionary, steps: Array) -> int:
	while true:
		var at: int = int(task["at"])
		if at >= steps.size():
			e.mind.erase("task")
			return Act.DONE
		var result: int = _step(w, e, str(steps[at]), task, steps)
		if result == NEXT:
			continue
		if result != Act.RUNNING:
			e.mind.erase("task")
		return result
	return Act.FAILED


## One step. NEXT when it finished (task["at"] already moved on), else an
## action result.
static func _step(w, e, step: String, task: Dictionary, steps: Array) -> int:
	var verb: String = step.get_slice(":", 0)
	var arg: String = step.get_slice(":", 1) if step.contains(":") else ""
	var result: int = NEXT
	match verb:
		"walk":
			result = _walk(w, e, arg)
		"trade":
			var b: int = w.rng.state
			Towns.adventurer_shop(w, e)
			Recorder.reflex_react("shop", [], "%d/%d" % [e.heading.x, e.heading.y], b, w.rng.state)
			b = w.rng.state
			w.speak(e, "shop")
			Recorder.reflex_react("say", ["shop"], "", b, w.rng.state)
		"bank":
			var b: int = w.rng.state
			Towns.adventurer_bank(w, e)
			Recorder.reflex_react("bank", [], "", b, w.rng.state)
		"wait":
			result = _wait(w, e, int(arg))
		"if":
			var yes: bool = Callable(Inputs, arg).call(w, e, {}) > 0.0
			Recorder.reflex_react("ask", [arg], "1" if yes else "0", w.rng.state, w.rng.state)
			if not yes:
				# To the step after the next "end".
				var i: int = int(task["at"]) + 1
				while i < steps.size() and str(steps[i]) != "end":
					i += 1
				task["at"] = i + 1
				return NEXT
		"end":
			pass
		"return_home":
			e.errand = ""
			# In a team, back to its place by the leader (T4), not home.
			e.mind["next"] = "follow_slot" if e.group >= 0 else "return_home"
			return Act.HANDOVER
		_:
			return Act.FAILED
	if result == NEXT:
		task["at"] = int(task["at"]) + 1
	return result


## Joins the spot's queue (that tick it only books), then walks the queue
## until it stands at the counter and turns to face the folk there.
static func _walk(w, e, spot: String) -> int:
	if e.errand != spot or e.booked < 0:
		var b0: int = w.rng.state
		Towns.book(w, e, spot)
		Recorder.reflex_react("book", [spot], "", b0, w.rng.state)
		return Act.RUNNING
	var b: int = w.rng.state
	var walked: bool = Towns.walk_queue(w, e)
	Recorder.reflex_react("walk_queue", [], "%d/%d/%d/%d/%d/%d/%d" % [1 if walked else 0, e.pos.x, e.pos.y, e.heading.x, e.heading.y, e.blocked_ticks, e.path_fails], b, w.rng.state)
	if not walked:
		return Act.RUNNING
	var folk = w.entities.get(Towns.town_spots(w)[spot]["folk"])
	if Recorder.reflexing:
		Recorder.reflex_react("ask", ["folk", spot], "-" if folk == null else "%d/%d/%d/%d" % [folk.pos.x, folk.pos.y, e.pos.x, e.pos.y], w.rng.state, w.rng.state)
	if folk != null:
		e.heading = folk.pos - e.pos
	return NEXT


## Stands `ticks` ticks (in e.wait_until, which World reads), then leaves
## the queue: one errand done.
static func _wait(w, e, ticks: int) -> int:
	if e.wait_until <= 0:
		e.wait_until = w.tick + ticks
		return Act.RUNNING
	if w.tick < e.wait_until:
		return Act.RUNNING
	e.wait_until = 0
	var b: int = w.rng.state
	Towns.unbook(w, e)
	Recorder.reflex_react("unbook", [], "", b, w.rng.state)
	e.errands_done += 1
	return NEXT
