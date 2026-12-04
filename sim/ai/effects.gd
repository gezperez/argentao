extends RefCounted
## What a winning option also does, after its action is set (docs/AI.md A4,
## "What each rule also does"): (w, e, p) -> void, named by an option's
## "then". Never preload sim/world.gd here.

const Tasks = preload("res://sim/ai/tasks.gd")
const Towns = preload("res://sim/towns.gd")
const Dice = preload("res://sim/dice.gd")
const Recorder = preload("res://sim/recorder.gd")


## A team rest began: it will say when it is ready (T4).
static func note_team_rest(w, e, p: Dictionary) -> void:
	e.mind["team_resting"] = true


## Notes whom it is about to ask, and when (docs/AI.md T3).
static func note_invitee(w, e, p: Dictionary) -> void:
	var c = p["_invitee"]
	Recorder.decide_set("invitee", c.id)
	e.mind["invitee"] = c.id
	e.mind["asked_at"] = w.tick
	if not e.mind.has("asked"):
		e.mind["asked"] = {}
	var asked: Dictionary = e.mind["asked"]
	asked[str(c.id)] = w.tick
	# At most eight: the oldest goes.
	while asked.size() > 8:
		var oldest := ""
		for k in asked:
			if oldest == "" or int(asked[k]) < int(asked[oldest]):
				oldest = k
		asked.erase(oldest)


## The town trip starts in the merchant's queue, from its first step.
static func book_merchant(w, e, p: Dictionary) -> void:
	Towns.book(w, e, "merchant")
	Tasks.start(e, "town_trip")


static func set_loot_at(w, e, p: Dictionary) -> void:
	e.loot_at = p["pile"]


## Sits down to meditate, if not already.
static func meditate(w, e, p: Dictionary) -> void:
	if not e.meditating:
		w.try_meditate(e)


## A word for a passing friend: the dice only when the player is within
## three tiles and not an enemy. Recorded for the C++ port (E6d): how many
## players qualify, then the rolls (drawn there) and the word.
static func greet(w, e, p: Dictionary) -> void:
	var near := []
	for id in w.players:
		var pl = w.players[id]
		if pl.alive and pl.zone == w.map.name and w.entities.has(pl.id) and w.distance(pl.pos, e.pos) <= 3 and not w.enemies(pl, e):
			near.append(pl)
	if Recorder.deciding:
		Recorder.decide_react("ask", ["greet_players", near.size()], w.rng.state, w.rng.state)
	for pl in near:
		if Dice.unit(w.rng) < 0.25:
			var b: int = w.rng.state
			w.speak(e, "greet")
			if Recorder.deciding:
				Recorder.decide_react("say", ["greet"], b, w.rng.state)
			return
