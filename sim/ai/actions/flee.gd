extends RefCounted
## Away from the first foe on it (the old Brain._flee); with nothing on it
## any more, hands over to rest.

const Senses = preload("res://sim/ai/senses.gd")
const Steer = preload("res://sim/ai/steer.gd")
const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "flee"


static func tick(w, e, m: Dictionary) -> int:
	var foes: Array = Senses.foes_on(w, e)
	if foes.is_empty():
		m["next"] = "rest"
		return R.HANDOVER
	Steer.away(w, e, foes[0].pos)
	return R.RUNNING
