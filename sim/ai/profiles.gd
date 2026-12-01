extends RefCounted
## The reasoner's tables (docs/AI.md 3.2, step A4): data only. A profile is
## a list of packages, a package a list of options. An option:
##   "name"   what e.mind["why"] shows when it wins
##   "rank"   higher ranks are scored first; once one scores above zero,
##            lower ranks are not scored at all
##   "why"    considerations, multiplied in the order written:
##            [input, curve, parameters...]; an input is a function of
##            sim/ai/inputs.gd, a curve one of sim/ai/curves.gd, and a
##            parameter a number or the name of an input
##   "do"     the action file in sim/ai/actions/ it starts, or "" to keep
##            the running one
##   "target" (optional) an input of inputs.gd returning the one to fight
##   "clear_target" (optional) forget the target
##   "say" / "say_on_change" (optional) a speech situation, every time it
##            wins / only when its action was not already running
##   "then"   (optional) a function of sim/ai/effects.gd run after it wins
##   "weight" (optional, 1.0 unless given)
##
## The adventurer's table is today's list of rules in today's order (the
## old Brain._decide): every rank differs and every consideration is on or
## off, so it makes exactly the old choices.

## Health shares: drink a red potion below DRINK_AT; the cautious flee below
## FLEE_AT (the bold go lower, see Inputs.flee_at); rest until REST_UNTIL.
const DRINK_AT := 0.4
const MANA_DRINK_AT := 0.3
const FLEE_AT := 0.3
const REST_BELOW := 0.6
const REST_UNTIL := 0.85
## How far it looks for prey, and how far it strays from its camp.
const HUNT_RADIUS := 12
const ROAM_RADIUS := 22
## Casters and archers keep at least this far from their target.
const KEEP_AWAY := 3

const PROFILES := {
	"adventurer": ["survive", "combat", "errands", "team", "rest", "courage", "social", "field"],
	"beast": ["creature"],
	"townsfolk": ["town_life"],
}

## How a profile is run. The adventurer's: decided every decision tick
## (World.decision_ticks), the running option at 1.2 (inertia), the winner
## kept. A creature's ("beast", creatures and soldiers, docs/AI.md A5):
## every tick, no inertia, and walked top to bottom in written order: the
## first option whose considerations hold runs its action, and an action
## that returns SKIP lets the next one try in the same tick. Its inputs are
## in sim/ai/creature_inputs.gd and take the target, not a percept.
const SETTINGS := {
	"adventurer": {"every": 0, "inertia": 1.2},
	"beast": {"every": 1, "inertia": 1.0},
	"townsfolk": {"every": 1, "inertia": 1.0},
}

const PACKAGES := {
	"survive": [
		{"name": "flee", "rank": 90, "do": "flee", "say_on_change": "flee", "why": [
			["foes_on_me", "switch"], ["hp_share", "below", "flee_at"], ["red_potions", "not"]]},
	],
	"combat": [
		{"name": "keep_fighting", "rank": 80, "do": "fight", "why": [["target_valid", "switch"]]},
		{"name": "defend", "rank": 75, "do": "fight", "target": "who_first_foe", "why": [["foes_on_me", "switch"]]},
	],
	"errands": [
		# On its way to town or back, it keeps going (P3).
		{"name": "keep_errand", "rank": 70, "do": "", "why": [["errand_under_way", "switch"]]},
		{"name": "event", "rank": 40, "do": "event", "say_on_change": "event", "clear_target": true, "why": [
			["in_team", "not"], ["event_here", "switch"]]},
		{"name": "town", "rank": 35, "do": "town_trip", "say": "to_town", "clear_target": true, "then": "book_merchant", "why": [
			["town_allowed", "switch"], ["needs_town", "switch"]]},
		{"name": "go_home", "rank": 30, "do": "return_home", "clear_target": true, "why": [["in_team", "not"], ["beyond_roam", "switch"]]},
	],
	"team": [
		# A follower in a team (docs/AI.md T1): through the exit its leader
		# took, back to its place when far behind, at the team's focus, and
		# beside the leader.
		{"name": "team_cross", "rank": 72, "do": "follow_out", "clear_target": true, "why": [
			["follower", "switch"], ["holding", "not"], ["leader_elsewhere", "switch"]]},
		# After the player died: guard the bag, then wait on safe ground (T4).
		{"name": "team_guard", "rank": 73, "do": "guard", "clear_target": true, "why": [
			["follower", "switch"], ["guarding", "switch"]]},
		{"name": "team_catch_up", "rank": 71, "do": "follow_slot", "say_on_change": "team_wait", "clear_target": true, "why": [
			["follower", "switch"], ["holding", "not"], ["beyond_leash", "switch"]]},
		# The front engage first (T4): the same test as team_fight, above it.
		{"name": "team_fight_front", "rank": 62, "do": "fight", "target": "who_focus", "why": [
			["follower", "switch"], ["holding", "not"], ["is_front", "switch"], ["focus_valid", "switch"]]},
		{"name": "team_fight", "rank": 60, "do": "fight", "target": "who_focus", "why": [
			["follower", "switch"], ["holding", "not"], ["focus_valid", "switch"]]},
		# Hurt, with the leader standing still, or the team resting: it sits.
		{"name": "team_rest", "rank": 52, "do": "rest", "then": "note_team_rest", "why": [
			["in_team", "switch"], ["fighting", "not"], ["team_rest_due", "switch"]]},
		{"name": "team_follow", "rank": 58, "do": "follow_slot", "clear_target": true, "why": [
			["follower", "switch"], ["holding", "not"], ["off_leader", "switch"], ["fighting", "not"]]},
		# Told to wait (FIXES F3): back to where it was told, and stays. Below
		# defend and keep_fighting: it still fights what attacks it.
		{"name": "team_hold", "rank": 59, "do": "hold_here", "clear_target": true, "why": [
			["follower", "switch"], ["holding", "switch"], ["fighting", "not"]]},
		# Near its leader with nothing else to do, it stands still (FIXES F2):
		# above roam, below loot, hunt and invite.
		{"name": "team_stay", "rank": 1, "do": "stay", "why": [["follower", "switch"], ["holding", "not"]]},
		# Help a friend of its side attacked nearby; the roll comes last, so
		# the dice are drawn only when there is someone to help.
		{"name": "assist", "rank": 55, "do": "fight", "say": "assist", "target": "who_ally_foe", "why": [
			["ally_foe", "switch"], ["party_or_loyal", "switch"]]},
	],
	"rest": [
		{"name": "rest", "rank": 50, "do": "rest", "why": [["hp_share", "below", REST_BELOW], ["fighting", "not"]]},
		# Casters low on mana sit and meditate (PLAN 7.9).
		{"name": "meditate", "rank": 48, "do": "rest", "then": "meditate", "why": [
			["caster", "switch"], ["mana_short", "switch"], ["foes_on_me", "not"], ["fighting", "not"]]},
		{"name": "keep_meditating", "rank": 47, "do": "", "why": [["meditating", "switch"]]},
		{"name": "keep_resting", "rank": 44, "do": "", "why": [["resting", "switch"], ["hp_share", "below", REST_UNTIL]]},
	],
	"courage": [
		# Someone of the other side in reach, and the odds look good.
		{"name": "pick_fight", "rank": 45, "do": "fight", "say": "taunt", "target": "who_brave", "why": [["brave", "switch"]]},
	],
	"social": [
		# A sociable one hunting alone asks someone near to team up (T3).
		{"name": "invite", "rank": 22, "do": "invite", "then": "note_invitee", "why": [
			["in_team", "not"], ["sociable", "above", 0.6], ["may_invite", "switch"], ["invite_candidate", "switch"]]},
	],
	# Creatures and soldiers (the old World._ai and _use_abilities, A5).
	"creature": [
		{"name": "finish_ability", "rank": 90, "do": "ability_hold", "why": [["has_target", "switch"], ["holding_ability", "switch"]]},
		{"name": "abilities", "rank": 80, "do": "abilities", "why": [["has_target", "switch"], ["has_abilities", "switch"]]},
		{"name": "melee", "rank": 60, "do": "creature_melee", "why": [["has_target", "switch"], ["beside", "switch"]]},
		{"name": "cast", "rank": 55, "do": "creature_cast", "why": [["has_target", "switch"], ["can_cast", "switch"]]},
		{"name": "chase", "rank": 50, "do": "creature_chase", "why": [["has_target", "switch"]]},
		{"name": "post", "rank": 20, "do": "hold_post", "why": [["has_target", "not"], ["off_post", "switch"]]},
		{"name": "wander", "rank": 0, "do": "creature_wander", "why": [["has_target", "not"]]},
	],
	# Townsfolk (the old Brain.townsfolk, A6): an errand while the place has
	# a town, else nothing. Walked like the creatures' (inputs and actions
	# take a target, always null here).
	"town_life": [
		{"name": "errand", "rank": 10, "do": "errand", "why": [["in_town", "switch"]]},
		{"name": "idle", "rank": 0, "do": "idle", "why": []},
	],
	"field": [
		{"name": "loot", "rank": 25, "do": "loot", "then": "set_loot_at", "why": [["pile", "switch"]]},
		{"name": "hunt", "rank": 20, "do": "fight", "target": "who_prey", "why": [["prey", "switch"], ["prey_allowed", "switch"]]},
		{"name": "roam", "rank": 0, "do": "roam", "clear_target": true, "then": "greet", "why": []},
	],
}
