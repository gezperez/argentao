extends RefCounted
## The town trip (docs/AI.md A4b): the task list "town_trip" of
## sim/ai/tasks.gd. It ends by handing over to return_home.

const Tasks = preload("res://sim/ai/tasks.gd")
const R = preload("res://sim/ai/act.gd")
const Recorder = preload("res://sim/recorder.gd")

const ACTIVITY := "town"


static func tick(w, e, m: Dictionary) -> int:
	if e.errand == "":
		m.erase("task")
		m["next"] = "return_home"
		return R.HANDOVER
	# The list's steps are the `task` lines; this short line proves only that the list is started when it is not running.
	var rec: bool = Recorder.on and Recorder.act_wanted(e)
	var dice_before: int = w.rng.state
	var before: String = Recorder.act_body(w, e) if rec else ""
	if not Tasks.running(e, "town_trip"):
		Tasks.start(e, "town_trip")
	if rec:
		Recorder.act_start()
		Recorder.act_line("town_trip", w, dice_before, before, e, -1)
	return Tasks.tick(w, e)
