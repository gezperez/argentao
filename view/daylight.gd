extends RefCounted
## Day and night for the view (docs/ART.md R4, POLISH PO12). A view-only
## tint of the world by the clock; the rules' day and night stay as they
## are. About 40% darker with a blue tint at full night, still readable;
## dusk and dawn fade.

## The tint at full night (a CanvasModulate colour).
const NIGHT := Color(0.52, 0.60, 0.82)
## Full night from NIGHT_FROM to NIGHT_TO; the fades are the hours between.
const DUSK_FROM := 18.0
const NIGHT_FROM := 21.0
const NIGHT_TO := 5.0
const DAWN_TO := 8.0


## How dark it is at an hour: 0 in daylight, 1 at full night.
static func darkness(hour: float) -> float:
	var h: float = fposmod(hour, 24.0)
	if h >= NIGHT_FROM or h < NIGHT_TO:
		return 1.0
	if h >= DUSK_FROM:
		return smoothstep(DUSK_FROM, NIGHT_FROM, h)
	if h < DAWN_TO:
		return 1.0 - smoothstep(NIGHT_TO, DAWN_TO, h)
	return 0.0


## The world's tint at an hour.
static func tint(hour: float) -> Color:
	return Color.WHITE.lerp(NIGHT, darkness(hour))


## The colour that undoes the tint, for what gives its own light (glows
## are added on top, so night must not dim them).
static func undo(hour: float) -> Color:
	var t: Color = tint(hour)
	return Color(1.0 / t.r, 1.0 / t.g, 1.0 / t.b)
