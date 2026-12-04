extends RefCounted
## Hot path (docs/SPEED.md S4): type bodies as Entity and locals by kind;
## typed property access is about 15% faster. (Godot sets the "untyped
## declaration" warning per project, not per file.)
## The reasoner (docs/AI.md 3.2, step A4): scores the options of an agent's
## profile (sim/ai/profiles.gd) and runs the winner's action
## (sim/ai/actions/). Static and node-free; never preload sim/world.gd here.
##
## Actions preload sim/ai/act.gd (their results, step_toward), not this
## file, so this one preloads them all and calls them directly.

const Data = preload("res://sim/data.gd")
## Bodies, typed in the hot paths (docs/SPEED.md S4).
const Entity = preload("res://sim/entity.gd")
const Senses = preload("res://sim/ai/senses.gd")
const Profiles = preload("res://sim/ai/profiles.gd")
const Reflexes = preload("res://sim/ai/reflexes.gd")
const Inputs = preload("res://sim/ai/inputs.gd")
const Curves = preload("res://sim/ai/curves.gd")
const Effects = preload("res://sim/ai/effects.gd")
const Act = preload("res://sim/ai/act.gd")
const Fight = preload("res://sim/ai/actions/fight.gd")
const Flee = preload("res://sim/ai/actions/flee.gd")
const Loot = preload("res://sim/ai/actions/loot.gd")
const Rest = preload("res://sim/ai/actions/rest.gd")
const Roam = preload("res://sim/ai/actions/roam.gd")
const FollowSlot = preload("res://sim/ai/actions/follow_slot.gd")
const FollowOut = preload("res://sim/ai/actions/follow_out.gd")
const Invite = preload("res://sim/ai/actions/invite.gd")
const Guard = preload("res://sim/ai/actions/guard.gd")
const Stay = preload("res://sim/ai/actions/stay.gd")
const HoldHere = preload("res://sim/ai/actions/hold_here.gd")
const CreatureInputs = preload("res://sim/ai/creature_inputs.gd")
const AbilityHold = preload("res://sim/ai/actions/ability_hold.gd")
const Abilities = preload("res://sim/ai/actions/abilities.gd")
const CreatureMelee = preload("res://sim/ai/actions/creature_melee.gd")
const CreatureCast = preload("res://sim/ai/actions/creature_cast.gd")
const CreatureChase = preload("res://sim/ai/actions/creature_chase.gd")
const HoldPost = preload("res://sim/ai/actions/hold_post.gd")
const CreatureWander = preload("res://sim/ai/actions/creature_wander.gd")
const Errand = preload("res://sim/ai/actions/errand.gd")
const Idle = preload("res://sim/ai/actions/idle.gd")
const Group = preload("res://sim/ai/group.gd")
const TownTrip = preload("res://sim/ai/actions/town_trip.gd")
const ReturnHome = preload("res://sim/ai/actions/return_home.gd")
const EventAction = preload("res://sim/ai/actions/event.gd")
const Logout = preload("res://sim/ai/actions/logout.gd")
const Towns = preload("res://sim/towns.gd")

## What an action's tick returns (sim/ai/act.gd).
const RUNNING := Act.RUNNING
const DONE := Act.DONE
const FAILED := Act.FAILED
const HANDOVER := Act.HANDOVER
const SKIP := Act.SKIP

## Every action by its file name. The one that runs for an activity no
## action owns ("", "leaving" and "logout" after an interrupted logout) is
## roam, as before.
## The creatures' actions (A5), by file name: tick(w, e, target) -> int.
const CREATURE_ACTIONS := {
	"ability_hold": AbilityHold, "abilities": Abilities, "creature_melee": CreatureMelee,
	"creature_cast": CreatureCast, "creature_chase": CreatureChase, "hold_post": HoldPost,
	"creature_wander": CreatureWander, "errand": Errand, "idle": Idle,
}

const ACTIONS := {
	"fight": Fight, "flee": Flee, "loot": Loot, "rest": Rest, "roam": Roam, "follow_slot": FollowSlot, "follow_out": FollowOut, "invite": Invite, "guard": Guard, "stay": Stay, "hold_here": HoldHere,
	"town_trip": TownTrip, "return_home": ReturnHome, "event": EventAction,
}

## A compiled option is an Array (faster than a Dictionary in the loop):
enum { O_NAME, O_RANK, O_WEIGHT, O_WHY, O_ACTIVITY, O_TARGET, O_CLEAR, O_SAY, O_SAY_CHANGE, O_THEN }
## and a consideration [input Callable, curve, a, b]; curves by number.
enum { C_SWITCH, C_NOT, C_BELOW, C_ABOVE, C_RISING, C_FALLING, C_BELL }
const CURVE_CODES := {"switch": C_SWITCH, "not": C_NOT, "below": C_BELOW, "above": C_ABOVE,
	"rising": C_RISING, "falling": C_FALLING, "bell": C_BELL}

## The same, flat for scoring: a profile's table is an Array of these.
enum { T_RANKS, T_WEIGHTS, T_STARTS, T_INPUTS, T_CURVES, T_PARAMS, T_NAMES, T_GATED, T_SLOTS, T_NSLOTS }

## Inputs that only read (no dice, nothing written into the percept): asked
## once per decision however many options ask them (docs/SPEED.md S6).
const PURE := ["foes_on_me", "hp_share", "fighting", "follower", "holding", "in_team"]
## Options whose first consideration is one of these, switched on, are
## skipped at once when the body is in no team (they would score 0 there).
const TEAM_GATES := ["follower", "in_team"]

## Creatures and soldiers walk their profile by hand (S6), the same walk
## as the table's; off only for the test that proves the two agree.
const Recorder = preload("res://sim/recorder.gd")

static var hand_walk := true

## Compiled profiles by name (option rows, and the flat table), built on
## first use.
static var _compiled := {}
static var _tables := {}


## The one way in for every agent (docs/AI.md A6): adventurers by their
## profile; townsfolk and creatures by theirs, walked every tick. World
## keeps the caravan (Events moves it) and the dormant creatures (A3) out.
static func think(w, e) -> void:
	if e.kind == "adventurer":
		_think_adventurer(w, e)
	elif Towns.is_townsfolk(w, e):
		_walk_profile(w, e, "townsfolk", null)
	else:
		think_creature(w, e)


## Every tick: dead, nothing; the reflexes; the logout pre-check; decide
## when due; run the action.
static func _think_adventurer(w, e) -> void:
	if not e.alive:
		return
	# One line for the whole tick (docs/ENGINE.md E6g): the phases write into it.
	if Recorder.on and Recorder.think_wanted(e):
		var session_end: int = e.session_end
		var dice_before: int = w.rng.state
		Recorder.think_start(w)
		_think_rules(w, e)
		Recorder.think_line(w, dice_before, session_end, e)
		return
	_think_rules(w, e)


static func _think_rules(w, e) -> void:
	var t_reflex: int = Time.get_ticks_usec() if w.profile else 0
	Reflexes.drink(w, e)
	Reflexes.spells(w, e)
	if w.profile:
		w.prof["a:reflexes"] = int(w.prof.get("a:reflexes", 0)) + Time.get_ticks_usec() - t_reflex
	if e.session_end >= 0 and w.tick >= e.session_end and Logout.run(w, e):
		return
	var t0: int = Time.get_ticks_usec() if w.profile else 0
	# Whose turn it is goes by the zone's own clock (docs/SPEED.md S5).
	if (w.ztick + e.id) % w.decision_steps() == 0 or e.activity == "":
		decide(w, e)
		# The look lasts one decision: kept, it would tie adventurers to each
		# other (RefCounted cycles) and none would ever be freed.
		e.percept = {}
	if w.profile:
		w.prof["a:decide"] = int(w.prof.get("a:decide", 0)) + Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
	act(w, e)
	if w.profile:
		w.prof["a:" + e.activity] = int(w.prof.get("a:" + e.activity, 0)) + Time.get_ticks_usec() - t0


# --- creatures and soldiers (docs/AI.md A5) -------------------------------------

## A creature's or soldier's turn, every tick: its target first
## (World._choose_target, unchanged), then the options of its profile from
## the top; the first whose considerations hold runs; SKIP goes on to the
## next. The same choices, in the same order, as the old World._ai.
static func think_creature(w, e) -> void:
	if w.profile:
		w.prof["n:ai"] = int(w.prof.get("n:ai", 0)) + 1
	var profile: String = str(Data.NPCS[e.template].get("ai", "beast"))
	if hand_walk and profile == "beast":
		var target = w._choose_target(e)
		if Recorder.on:
			var dice_before: int = w.rng.state
			var before_e: String = Recorder.turn_body(e)
			Recorder.turn_start(w, e, target)
			var before_t: String = Recorder.turn_target(w, target)
			_creature_turn(w, e, target)
			Recorder.turn_line(w, dice_before, before_e, before_t, e, target)
			return
		_creature_turn(w, e, target)
		return
	_walk_profile(w, e, profile, w._choose_target(e))


## The "beast" profile (Profiles.PACKAGES "creature") walked by hand, in
## the table's order, without Callables (docs/SPEED.md S6): the first
## option whose considerations hold runs; SKIP goes on to the next.
## test_creature_turn proves it chooses as _walk_profile does.
static func _creature_turn(w, e: Entity, t) -> void:
	if t != null:
		if CreatureInputs.holding_ability(w, e, t) > 0.0 and AbilityHold.tick(w, e, t) != SKIP:
			return
		if CreatureInputs.has_abilities(w, e, t) > 0.0 and Abilities.tick(w, e, t) != SKIP:
			return
		if CreatureInputs.beside(w, e, t) > 0.0 and CreatureMelee.tick(w, e, t) != SKIP:
			return
		if CreatureInputs.can_cast(w, e, t) > 0.0 and CreatureCast.tick(w, e, t) != SKIP:
			return
		CreatureChase.tick(w, e, t)
		# post and wander want no target.
		return
	if CreatureInputs.off_post(w, e, t) > 0.0 and HoldPost.tick(w, e, t) != SKIP:
		return
	CreatureWander.tick(w, e, t)


## Walks a creature-style profile from the top: the first option whose
## considerations hold runs; SKIP goes on to the next.
static func _walk_profile(w, e: Entity, profile: String, t) -> void:
	var table: Array = _creature_table(profile)
	for o in table:
		var held := true
		for c in o[1]:
			var input: Callable = c[0]
			var on: bool = input.call(w, e, t) > 0.0
			if on != bool(c[1]):
				held = false
				break
		if not held:
			continue
		var act: Callable = o[2]
		if act.call(w, e, t) != SKIP:
			return


## The abilities' part of a creature's turn alone (the old
## World._use_abilities, which tests call): true when it spent the turn.
static func creature_abilities(w, e, t) -> bool:
	if e.abilities.is_empty():
		return false
	if not e.rain.is_empty() or not e.gaze.is_empty():
		AbilityHold.tick(w, e, t)
		return true
	return Abilities.tick(w, e, t) != SKIP


## A creature profile compiled once: per option [name, [[input, wanted]],
## action's tick]. Only on/off considerations ("switch" true, "not" false).
static var _creature_tables := {}


static func _creature_table(profile: String) -> Array:
	if _creature_tables.has(profile):
		return _creature_tables[profile]
	var out: Array = []
	for package in Profiles.PROFILES[profile]:
		for o in Profiles.PACKAGES[package]:
			var why: Array = []
			for c in o["why"]:
				why.append([Callable(CreatureInputs, c[0]), str(c[1]) == "switch"])
			out.append([str(o["name"]), why, Callable(CREATURE_ACTIONS[o["do"]], "tick")])
	_creature_tables[profile] = out
	return out


## Grudges fade, then the options are scored, highest rank first, and the
## winner applied.
static func decide(w, e: Entity, profile: String = "adventurer") -> void:
	if not Recorder.on or not Recorder.decide_wanted(e):
		_decide_rules(w, e, profile)
		return
	var dice_before: int = w.rng.state
	var before: String = Recorder.decide_body(e)
	Recorder.decide_start()
	_decide_rules(w, e, profile)
	Recorder.decide_line(w, dice_before, profile, before, e)


static func _decide_rules(w, e: Entity, profile: String) -> void:
	e.decisions += 1
	if w.profile:
		w.prof["n:decide"] = int(w.prof.get("n:decide", 0)) + 1
	# Grudges fade: threat from other characters drops a tenth a decision.
	for id in e.threat.keys():
		e.threat[id] = int(e.threat[id]) * 9 / 10
		if int(e.threat[id]) < 50:
			e.threat.erase(id)
	# A member's reasons to leave its team (docs/AI.md T1).
	if e.group >= 0:
		if Recorder.deciding:
			var b0: int = w.rng.state
			Group.check_leave(w, e)
			Recorder.decide_react("check_leave", [e.id], b0, w.rng.state)
		else:
			Group.check_leave(w, e)
	Recorder.decide_set("g1", e.group)
	if e.group >= 0:
		if Recorder.deciding:
			var b1: int = w.rng.state
			Group.member_notes(w, e, Profiles.REST_UNTIL)
			Recorder.decide_react("member_notes", [e.id], b1, w.rng.state)
		else:
			Group.member_notes(w, e, Profiles.REST_UNTIL)
	var p: Dictionary = Senses.look(w, e)
	Recorder.decide_set("g2", e.group)
	if Recorder.deciding:
		Recorder.decide_percept(w, e, p)
	var running: String = str(e.mind.get("why", ""))
	# The compiled table, flat and typed: walked by index, it costs about
	# what the old chain of ifs did.
	var t: Array = _table(profile)
	var ranks: PackedInt32Array = t[T_RANKS]
	var weights: PackedFloat64Array = t[T_WEIGHTS]
	var starts: PackedInt32Array = t[T_STARTS]
	var inputs: Array[Callable] = t[T_INPUTS]
	var curves: PackedInt32Array = t[T_CURVES]
	var names: PackedStringArray = t[T_NAMES]
	var gated: PackedByteArray = t[T_GATED]
	var slots: PackedInt32Array = t[T_SLOTS]
	# Pure inputs, asked once this decision (S6); NAN: not asked yet.
	var cache := PackedFloat64Array()
	cache.resize(int(t[T_NSLOTS]))
	cache.fill(NAN)
	var teamless: bool = e.group < 0
	var best := -1
	var best_score := 0.0
	for i in range(ranks.size()):
		if best >= 0 and ranks[i] < ranks[best]:
			break
		if teamless and gated[i] == 1:
			continue
		var score: float = weights[i]
		for j in range(starts[i], starts[i + 1]):
			var x: float
			var slot: int = slots[j]
			var b2: int = w.rng.state if Recorder.deciding else 0
			if slot >= 0:
				x = cache[slot]
				if is_nan(x):
					x = inputs[j].call(w, e, p)
					cache[slot] = x
					if Recorder.deciding:
						Recorder.decide_ask(inputs[j], x, b2, w.rng.state)
			else:
				x = inputs[j].call(w, e, p)
				if Recorder.deciding:
					Recorder.decide_ask(inputs[j], x, b2, w.rng.state)
			# On and off, the common case, without a call.
			var curve: int = curves[j]
			if curve == C_SWITCH:
				if x <= 0.0:
					score = 0.0
					break
			elif curve == C_NOT:
				if x > 0.0:
					score = 0.0
					break
			else:
				score *= _curve(t[T_PARAMS][j], curve, x, w, e, p)
				if score == 0.0:
					break
		if score <= 0.0:
			continue
		if names[i] == running:
			score *= 1.2
		if best < 0 or score > best_score or (score == best_score and names[i] == running):
			best = i
			best_score = score
	if best >= 0:
		_apply(w, e, options(profile)[best], p)


## What the winner does on winning, in today's order: speak, target,
## activity, then its extra.
static func _apply(w, e, o: Array, p: Dictionary) -> void:
	var activity: String = o[O_ACTIVITY]
	if o[O_SAY] != "":
		_say(w, e, o[O_SAY])
	if o[O_SAY_CHANGE] != "" and e.activity != activity:
		_say(w, e, o[O_SAY_CHANGE])
	if activity != "":
		if o[O_TARGET] is Callable:
			var b: int = w.rng.state if Recorder.deciding else 0
			var chosen = o[O_TARGET].call(w, e, p)
			if Recorder.deciding:
				Recorder.decide_ask(o[O_TARGET], chosen, b, w.rng.state)
			e.target_id = chosen.id
		elif o[O_CLEAR]:
			e.target_id = -1
		e.activity = activity
	if o[O_THEN] is Callable:
		o[O_THEN].call(w, e, p)
		if Recorder.deciding:
			Recorder.decide_react("then", [str(o[O_THEN].get_method())], w.rng.state, w.rng.state)
	e.mind["why"] = o[O_NAME]


static func _say(w, e, situation: String) -> void:
	var b: int = w.rng.state if Recorder.deciding else 0
	w.speak(e, situation)
	if Recorder.deciding:
		Recorder.decide_react("say", [situation], b, w.rng.state)


## A consideration's curve at x, for the curves with parameters (on and
## off are worked out in decide).
static func _curve(params: Array, curve: int, x: float, w, e, p: Dictionary) -> float:
	var a: float = _param_value(params[0], w, e, p)
	var b: float = _param_value(params[1], w, e, p)
	match curve:
		C_BELOW:
			return Curves.below(x, a, b)
		C_ABOVE:
			return Curves.above(x, a, b)
		C_RISING:
			return Curves.rising(x, a, b)
		C_FALLING:
			return Curves.falling(x, a, b)
	return Curves.bell(x, a, b)


static func _param_value(param, w, e, p: Dictionary) -> float:
	if not (param is Callable):
		return param
	var before: int = w.rng.state if Recorder.deciding else 0
	var x: float = param.call(w, e, p)
	if Recorder.deciding:
		Recorder.decide_ask(param, x, before, w.rng.state)
	return x


## Runs the action of e.activity for one tick and applies its result.
static func act(w, e) -> void:
	# Recorded for the C++ port (docs/ENGINE.md E6f): one line a tick, the calls of the world as reactions. A town trip with
	# its list running writes its own `task` line (and a short `act` line from TownTrip).
	if not Recorder.on or e.kind != "adventurer" or not Recorder.act_wanted(e) or (e.activity == "town" and e.errand != ""):
		_act(w, e)
		return
	var name: String = _action_name(e.activity)
	var dice_before: int = w.rng.state
	var before: String = Recorder.act_body(w, e)
	Recorder.act_start()
	var result: int = _act(w, e)
	Recorder.act_line(name, w, dice_before, before, e, result)


static func _action_name(activity: String) -> String:
	match activity:
		"fight", "flee", "loot", "rest", "event", "invite", "guard", "stay":
			return activity
		"town":
			return "town_trip"
		"return":
			return "return_home"
		"follow":
			return "follow_slot"
		"cross":
			return "follow_out"
		"hold":
			return "hold_here"
	return "roam"


static func _act(w, e) -> int:
	var result: int
	match e.activity:
		"fight":
			result = Fight.tick(w, e, e.mind)
		"flee":
			result = Flee.tick(w, e, e.mind)
		"loot":
			result = Loot.tick(w, e, e.mind)
		"town":
			result = TownTrip.tick(w, e, e.mind)
		"return":
			result = ReturnHome.tick(w, e, e.mind)
		"rest":
			result = Rest.tick(w, e, e.mind)
		"event":
			result = EventAction.tick(w, e, e.mind)
		"follow":
			result = FollowSlot.tick(w, e, e.mind)
		"cross":
			result = FollowOut.tick(w, e, e.mind)
		"invite":
			result = Invite.tick(w, e, e.mind)
		"guard":
			result = Guard.tick(w, e, e.mind)
		"stay":
			result = Stay.tick(w, e, e.mind)
		"hold":
			result = HoldHere.tick(w, e, e.mind)
		_:
			result = Roam.tick(w, e, e.mind)
	if result == DONE or result == FAILED:
		e.activity = ""
	elif result == HANDOVER:
		var next: String = str(e.mind.get("next", ""))
		e.mind.erase("next")
		e.activity = ACTIONS[next].ACTIVITY
	return result


## One step toward `goal` (sim/ai/act.gd).
static func step_toward(w, e, goal: Vector2i, onto: bool = false) -> void:
	Act.step_toward(w, e, goal, onto)


# --- compiling the tables ---------------------------------------------------------

## The profile's options, compiled once: sorted by rank (highest first,
## written order within a rank), names turned into Callables.
static func options(profile: String) -> Array:
	if not _compiled.has(profile):
		_compiled[profile] = compile(profile)
	return _compiled[profile]


## The flat table of a profile's options, in the same order: ranks,
## weights, where each option's considerations start (one extra at the
## end), and per consideration its input, curve and [a, b].
static func _table(profile: String) -> Array:
	if _tables.has(profile):
		return _tables[profile]
	var ranks := PackedInt32Array()
	var weights := PackedFloat64Array()
	var starts := PackedInt32Array()
	var inputs: Array[Callable] = []
	var curves := PackedInt32Array()
	var params: Array = []
	var names := PackedStringArray()
	var gated := PackedByteArray()
	var slots := PackedInt32Array()
	var slot_of := {}
	for o in options(profile):
		ranks.append(int(o[O_RANK]))
		weights.append(float(o[O_WEIGHT]))
		names.append(str(o[O_NAME]))
		starts.append(curves.size())
		var first: Array = o[O_WHY][0] if not o[O_WHY].is_empty() else []
		gated.append(1 if not first.is_empty() and int(first[1]) == C_SWITCH and TEAM_GATES.has(str(first[0].get_method())) else 0)
		for c in o[O_WHY]:
			inputs.append(c[0])
			curves.append(int(c[1]))
			params.append([c[2], c[3]])
			var input_name: String = str(c[0].get_method())
			if PURE.has(input_name):
				if not slot_of.has(input_name):
					slot_of[input_name] = slot_of.size()
				slots.append(int(slot_of[input_name]))
			else:
				slots.append(-1)
	starts.append(curves.size())
	var t: Array = [ranks, weights, starts, inputs, curves, params, names, gated, slots, slot_of.size()]
	_tables[profile] = t
	return t


static func compile(profile: String) -> Array:
	var rows: Array = []
	var order := 0
	for package in Profiles.PROFILES[profile]:
		for o in Profiles.PACKAGES[package]:
			rows.append([order, o])
			order += 1
	rows.sort_custom(func(x, y): return int(x[1]["rank"]) > int(y[1]["rank"]) or (int(x[1]["rank"]) == int(y[1]["rank"]) and int(x[0]) < int(y[0])))
	var out: Array = []
	for row in rows:
		var o: Dictionary = row[1]
		var why: Array = []
		for c in o["why"]:
			why.append([Callable(Inputs, c[0]), CURVE_CODES[c[1]], _param(c, 2), _param(c, 3)])
		var action: String = o["do"]
		var compiled: Array = []
		compiled.resize(O_THEN + 1)
		compiled[O_NAME] = str(o["name"])
		compiled[O_RANK] = int(o["rank"])
		compiled[O_WEIGHT] = float(o.get("weight", 1.0))
		compiled[O_WHY] = why
		compiled[O_ACTIVITY] = str(ACTIONS[action].ACTIVITY) if action != "" else ""
		compiled[O_TARGET] = Callable(Inputs, o["target"]) if o.has("target") else null
		compiled[O_CLEAR] = bool(o.get("clear_target", false))
		compiled[O_SAY] = str(o.get("say", ""))
		compiled[O_SAY_CHANGE] = str(o.get("say_on_change", ""))
		compiled[O_THEN] = Callable(Effects, o["then"]) if o.has("then") else null
		out.append(compiled)
	return out


## A consideration's parameter: a number, the Callable of an input named,
## or 0 when not given.
static func _param(c: Array, i: int):
	if c.size() <= i:
		return 0.0
	if typeof(c[i]) == TYPE_STRING:
		return Callable(Inputs, c[i])
	return float(c[i])
