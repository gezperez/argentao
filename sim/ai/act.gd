extends RefCounted
## What every action shares (docs/AI.md 3.3): its results and the step it
## walks with. Actions preload this, not reasoner.gd, so the reasoner can
## preload every action and call it directly.

const Steer = preload("res://sim/ai/steer.gd")
const Profiles = preload("res://sim/ai/profiles.gd")

## What an action's tick returns. DONE and FAILED make the agent decide at
## the top of the next tick; HANDOVER starts m["next"] at once, unscored.
const RUNNING := 0
const DONE := 1
const FAILED := 2
const HANDOVER := 3


## One step toward `goal` (Steer.toward), searching as far as the goal and
## a little more, never beyond HUNT_RADIUS + 6.
static func step_toward(w, e, goal: Vector2i, onto: bool = false) -> void:
	Steer.toward(w, e, goal, mini(Profiles.HUNT_RADIUS + 6, w.distance(e.pos, goal) + 6), onto)
