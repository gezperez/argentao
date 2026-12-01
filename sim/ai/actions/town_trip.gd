extends RefCounted
## The town trip (docs/AI.md A4b): the task list "town_trip" of
## sim/ai/tasks.gd. It ends by handing over to return_home.

const Tasks = preload("res://sim/ai/tasks.gd")
const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "town"


static func tick(w, e, m: Dictionary) -> int:
	if e.errand == "":
		m.erase("task")
		m["next"] = "return_home"
		return R.HANDOVER
	if not Tasks.running(e, "town_trip"):
		Tasks.start(e, "town_trip")
	return Tasks.tick(w, e)
