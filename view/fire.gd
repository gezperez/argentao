extends RefCounted
## The fire of torches and braziers (POLISH PO22), drawn in code over the
## prop's picture: a flame in one-unit cells with a hot core and a ragged,
## grainy edge, swaying and licking unevenly (no loop the eye catches), a few
## sparks rising and fading, and a level that the ground glow breathes with.
## Colours are multiplied by `bright` (Daylight.undo), so night does not dim a
## flame.

## The fire's strength at a time, 0 to 1, about 0.5: three waves that do not
## repeat together, and now and then a gust that ducks it. `h` puts each fire
## out of step with its neighbours.
static func level(t: float, h: float) -> float:
	var v: float = 0.5 + 0.2 * sin(t * 7.3 + h) + 0.14 * sin(t * 12.9 + 2.1 * h) + 0.1 * sin(t * 19.7 + 0.7 * h)
	var gust: float = maxf(0.0, sin(t * 1.9 + h * 3.0))
	v -= 0.28 * pow(gust, 12.0)
	return clampf(v, 0.0, 1.0)


## How bright the ground glow is at that level: about 0.82, 0.62 to 1.0.
static func glow(lvl: float) -> float:
	return 0.82 + 0.36 * (lvl - 0.5)


static func _hash(a: int, b: int, c: int = 0) -> float:
	var n: int = (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	n = (n ^ (n >> 13)) * 1274126177
	return float(absi(n) % 1000) / 1000.0


## The colour of a flame at an intensity (0 edge, 1 heart), alpha too.
static func _ramp(i: float) -> Color:
	if i > 0.72:
		return Color(1.0, 0.96, 0.74, 1.0)
	if i > 0.5:
		return Color(1.0, 0.82, 0.3, 1.0)
	if i > 0.3:
		return Color(1.0, 0.54, 0.12, 0.95)
	return Color(0.86, 0.26, 0.06, 0.7)


## One flame standing on `at` (world units, its bottom middle), `s` times the
## usual size, at time `t`, put out of step by `h`. The cells go to `ci`.
static func draw(ci: CanvasItem, at: Vector2, s: float, t: float, h: float, bright: Color) -> void:
	var lvl: float = level(t, h)
	var height: float = 15.0 * s * (0.72 + 0.5 * lvl)
	var half: float = 3.8 * s * (0.85 + 0.3 * lvl)
	var sway: float = s * (1.5 * sin(t * 5.1 + h) + 0.9 * sin(t * 8.3 + h * 1.7) + 0.5 * sin(t * 13.1 + h * 2.3))
	var tick: int = int(t * 14.0)
	var rows: int = int(ceil(height))
	var cols: int = int(ceil(half + absf(sway))) + 1
	for row in range(rows):
		var u: float = (float(row) + 0.5) / height
		if u >= 1.0:
			break
		var w: float = half * pow(1.0 - u, 0.75) * (1.0 + 0.22 * sin(float(row) * 1.3 - t * 15.0 + h))
		if w <= 0.4:
			continue
		var centre: float = sway * pow(u, 1.5)
		for col in range(-cols, cols + 1):
			var d: float = absf(float(col) + 0.5 - centre)
			if d >= w:
				continue
			var i: float = (1.0 - d / w) * (1.0 - 0.25 * u)
			# Ragged at the edge and the tip: a cell drops out now and then.
			if i < 0.14 + 0.34 * _hash(col, row, tick):
				continue
			var c: Color = _ramp(i)
			ci.draw_rect(Rect2(at + Vector2(float(col), -float(row) - 1.0), Vector2.ONE), Color(c.r * bright.r, c.g * bright.g, c.b * bright.b, c.a))
	# Sparks: each leaves the flame's tip now and then, rises with a drift and fades.
	for k in range(3):
		var period: float = 0.9 + 0.37 * float(k)
		var x: float = t / period + _hash(int(h * 10.0), k) * 7.0
		var life: float = x - floorf(x)
		if _hash(int(floorf(x)), k, int(h * 10.0)) > 0.65:
			continue
		var p: Vector2 = at + Vector2(sin(life * 5.0 + float(k) * 2.0 + h) * 3.2 * s + sway * 0.6, -(height * 0.55 + life * 20.0 * s))
		var a: float = pow(1.0 - life, 1.4)
		ci.draw_rect(Rect2(p.floor(), Vector2.ONE), Color(1.0 * bright.r, 0.72 * bright.g, 0.26 * bright.b, a))
