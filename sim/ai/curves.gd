extends RefCounted
## The reasoner's palette (docs/AI.md A4). Each takes the input `x` and the
## consideration's two parameters (0 when not given) and returns 0 to 1.

static func switch(x: float, _a: float, _b: float) -> float:
	return 1.0 if x > 0.0 else 0.0


static func not_(x: float, _a: float, _b: float) -> float:
	return 1.0 if x <= 0.0 else 0.0


static func below(x: float, t: float, _b: float) -> float:
	return 1.0 if x < t else 0.0


static func above(x: float, t: float, _b: float) -> float:
	return 1.0 if x >= t else 0.0


static func rising(x: float, lo: float, hi: float) -> float:
	return clampf((x - lo) / (hi - lo), 0.0, 1.0)


static func falling(x: float, lo: float, hi: float) -> float:
	return 1.0 - rising(x, lo, hi)


static func bell(x: float, centre: float, width: float) -> float:
	return maxf(0.0, 1.0 - absf(x - centre) / width)


## The function for a curve's name in the tables ("not" is a keyword).
static func func_name(curve: String) -> String:
	return "not_" if curve == "not" else curve
