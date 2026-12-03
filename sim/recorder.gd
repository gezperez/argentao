extends RefCounted
## The recording mode of docs/ENGINE.md 4.4: while `on`, the functions that
## decide a blow write their inputs and output as one line each, so the C++
## system can replay them and must give the same answers. Off in play: the
## cost is one flag test. Lines: kind | dice state before | attacker id |
## defender id | chance | result | dice state after. Starts with combat's
## blows (roll_melee, roll_shot).

static var on := false
static var lines := PackedStringArray()


static func clear() -> void:
	lines = PackedStringArray()


## One blow: `before` is the dice state taken before the call.
static func blow(kind: String, before: int, rng: RandomNumberGenerator, attacker, defender, chance: float, result: int) -> void:
	lines.append("%s|%d|%d|%d|%.6f|%d|%d" % [kind, before, attacker.id, defender.id, chance, result, rng.state])
