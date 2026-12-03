class_name Dice
extends RefCounted
## Every die the rules roll goes through here (docs/ENGINE.md G2): one
## function per kind of draw, each consuming the generator exactly as the
## engine call it wraps. The C++ engine has one counterpart per function, and
## the recording mode of docs/ENGINE.md 4.4 can log the draws at this one
## place. The map generators (map_gen, city_gen, dungeon_gen) keep their own
## dice: they stay GDScript.

## An integer from lo to hi, both ends included (randi_range).
static func between(rng: RandomNumberGenerator, lo: int, hi: int) -> int:
	return rng.randi_range(lo, hi)


## A float in [0, 1] (randf).
static func unit(rng: RandomNumberGenerator) -> float:
	return rng.randf()


## A float from lo to hi (randf_range).
static func unit_between(rng: RandomNumberGenerator, lo: float, hi: float) -> float:
	return rng.randf_range(lo, hi)


## A normally distributed float (randfn).
static func normal(rng: RandomNumberGenerator, mean: float, deviation: float) -> float:
	return rng.randfn(mean, deviation)
