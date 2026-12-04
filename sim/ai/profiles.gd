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

## The tables themselves are content/profiles.json (docs/ENGINE.md E6.0), read by
## both engines; the comments that stood among its options are in content/NOTES.md.
const _T := preload("res://sim/content.gd")
static var _DOC: Dictionary = _T.table("profiles")

## Health shares: drink a red potion below DRINK_AT; the cautious flee below
## FLEE_AT (the bold go lower, see Inputs.flee_at); rest until REST_UNTIL.
static var DRINK_AT: float = float(_DOC["constants"]["drink_at"])
static var MANA_DRINK_AT: float = float(_DOC["constants"]["mana_drink_at"])
static var FLEE_AT: float = float(_DOC["constants"]["flee_at"])
static var REST_BELOW: float = float(_DOC["constants"]["rest_below"])
static var REST_UNTIL: float = float(_DOC["constants"]["rest_until"])
## How far it looks for prey, and how far it strays from its camp.
static var HUNT_RADIUS: int = int(_DOC["constants"]["hunt_radius"])
static var ROAM_RADIUS: int = int(_DOC["constants"]["roam_radius"])
## Casters and archers keep at least this far from their target.
static var KEEP_AWAY: int = int(_DOC["constants"]["keep_away"])

## Profile name -> its package names, in order.
static var PROFILES: Dictionary = _DOC["profiles"]

## How a profile is run. The adventurer's: decided every decision tick
## (World.decision_steps), the running option at 1.2 (inertia), the winner
## kept. A creature's ("beast", creatures and soldiers, docs/AI.md A5):
## every tick, no inertia, and walked top to bottom in written order: the
## first option whose considerations hold runs its action, and an action
## that returns SKIP lets the next one try in the same tick. Its inputs are
## in sim/ai/creature_inputs.gd and take the target, not a percept.
static var SETTINGS: Dictionary = _DOC["settings"]

## Package name -> its options (see the top of this file).
static var PACKAGES: Dictionary = _DOC["packages"]
