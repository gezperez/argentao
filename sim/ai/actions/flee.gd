extends RefCounted
## Away from the first foe on it (the old Brain._flee); with nothing on it
## any more, hands over to rest.

const Senses = preload("res://sim/ai/senses.gd")
const Steer = preload("res://sim/ai/steer.gd")
const R = preload("res://sim/ai/act.gd")
const Recorder = preload("res://sim/recorder.gd")

const ACTIVITY := "flee"


static func tick(w, e, m: Dictionary) -> int:
	var foes: Array = Senses.foes_on(w, e)
	if Recorder.acting:
		Recorder.act_ask(w, "foe", [], "-" if foes.is_empty() else "%d/%d" % [foes[0].pos.x, foes[0].pos.y])
	if foes.is_empty():
		m["next"] = "rest"
		return R.HANDOVER
	Steer.away(w, e, foes[0].pos)
	return R.RUNNING
