extends RefCounted
## The abilities a creature chooses to use (the loop of the old
## World._use_abilities): in the order of e.abilities, each ready one of the
## seven kinds is tried by its own file (ability_<kind>.gd); the first that
## spends the turn ends it. Kinds that ride on blows (on_hit, bolt) are not
## used here. SKIP when none spent the turn.

const Data = preload("res://sim/data.gd")
const R = preload("res://sim/ai/act.gd")
const Fury = preload("res://sim/ai/actions/ability_fury.gd")
const Gaze = preload("res://sim/ai/actions/ability_gaze.gd")
const Charge = preload("res://sim/ai/actions/ability_charge.gd")
const Rain = preload("res://sim/ai/actions/ability_rain.gd")
const Rally = preload("res://sim/ai/actions/ability_rally.gd")
const Pull = preload("res://sim/ai/actions/ability_pull.gd")
const Pounce = preload("res://sim/ai/actions/ability_pounce.gd")

const ACTIVITY := "ability"
## The seven kinds, each with its file.
const KINDS := {"fury": Fury, "gaze": Gaze, "charge": Charge, "rain": Rain, "rally": Rally, "pull": Pull, "pounce": Pounce}


static func tick(w, e, t) -> int:
	for ability in e.abilities:
		var sp: Dictionary = Data.CREATURE_SPELLS[ability]
		if w.tick < int(e.ability_ready.get(ability, 0)):
			continue
		var kind = KINDS.get(str(sp["kind"]))
		if kind != null and kind.use(w, e, t, ability, sp):
			return R.RUNNING
	return R.SKIP
