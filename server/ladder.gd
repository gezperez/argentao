extends RefCounted
## The overload controller (docs/SCALE.md 18.4 and 18.12): it watches the tick's two phases and climbs one of two
## ladders, one step at a time.
##   A (ambient sim, 0 to 3): `World.set_ladder(level)`; an INPUT the sim logs, the sim never measures time.
##   R (replication, 0 to 2, server only): R1 far bodies every 6th send, R2 sounds and effects beyond the inner box dropped.
## Dilation (D) is not built: when both ladders are at the top and the tick is still over, nothing more happens (it is counted).
## Hysteresis: up when the tick is above 85% of its budget for `UP_TICKS` (2 s) in a row, down when below 60% for `DOWN_TICKS` (10 s).
## Which ladder climbs: the one of the bigger phase (world step against snapshots); one that is at its top passes the step to the
## other. It comes down in the reverse order it went up.

const UP_FRAC := 0.85
const DOWN_FRAC := 0.60
const UP_TICKS := 40
const DOWN_TICKS := 200
const A_TOP := 3
const R_TOP := 2

var tick_us := 50000
var a_level := 0
var r_level := 0
## Ticks in a row above / below the thresholds.
var over := 0
var under := 0
## Ticks spent over with both ladders at the top (dilation would be next; not built).
var capped := 0
## The order the steps were taken ("A" or "R"), so the way down is the reverse.
var stack: Array = []
## Phase times summed over the current run of over-budget ticks.
var _world_sum := 0
var _snap_sum := 0
var changes := 0


## One tick's times in microseconds. Returns true when a level changed (the caller applies it and logs).
func observe(world_us: int, snap_us: int, total_us: int) -> bool:
	if total_us > int(tick_us * UP_FRAC):
		over += 1
		under = 0
		_world_sum += world_us
		_snap_sum += snap_us
		if over >= UP_TICKS:
			var r := _climb()
			over = 0
			_world_sum = 0
			_snap_sum = 0
			return r
		return false
	over = 0
	_world_sum = 0
	_snap_sum = 0
	if total_us < int(tick_us * DOWN_FRAC):
		under += 1
		if under >= DOWN_TICKS:
			under = 0
			return _descend()
	else:
		under = 0
	return false


func _climb() -> bool:
	var prefer_a: bool = _world_sum >= _snap_sum
	var order: Array = ["A", "R"] if prefer_a else ["R", "A"]
	for which in order:
		if which == "A" and a_level < A_TOP:
			a_level += 1
			stack.append("A")
			changes += 1
			return true
		if which == "R" and r_level < R_TOP:
			r_level += 1
			stack.append("R")
			changes += 1
			return true
	capped += 1
	return false


func _descend() -> bool:
	if stack.is_empty():
		return false
	var which: String = stack.pop_back()
	if which == "A":
		a_level -= 1
	else:
		r_level -= 1
	changes += 1
	return true


func describe() -> String:
	return "ladder A%d R%d" % [a_level, r_level]
