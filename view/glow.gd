extends RefCounted
## The light of fires and glowing props (POLISH PO22b), laid in two additive
## passes: a pool on the floor round each light's foot under the world, and a
## halo at the flame over the props and bodies, so a torch lights the wall,
## the crate and the character beside it, not only the ground. Each light is
## three layers of one soft picture (a bright core, a body, a wide faint spill)
## whose colour goes from pale yellow at the heart to deep orange at the
## edge. Strength and size follow the flame's own noise (Fire.level).

const Fire = preload("res://view/fire.gd")
const Rules = preload("res://sim/link/rules.gd")

const PIC := 128
## How many lights are drawn, nearest you first, so a crowded dungeon stays cheap.
const MAX := 24
## The pool on the floor is flatter than it is wide (the view looks down at an angle).
const SQUASH := 0.78

static var _tex: ImageTexture = null


## A radial picture: 1 at the middle, falling off like a real light (about
## the inverse square near it) and reaching 0 at the edge, in the alpha and
## the grey alike so it can be added.
static func texture() -> ImageTexture:
	if _tex == null:
		var img := Image.create(PIC, PIC, false, Image.FORMAT_RGBA8)
		var half := float(PIC) * 0.5
		for y in range(PIC):
			for x in range(PIC):
				var r: float = Vector2(float(x) + 0.5 - half, float(y) + 0.5 - half).length() / half
				var v: float = 0.0
				if r < 1.0:
					v = (1.0 / (1.0 + 7.0 * r * r) - 1.0 / 8.0) / (1.0 - 1.0 / 8.0)
					v *= 1.0 - pow(r, 3.0)
					v = clampf(v, 0.0, 1.0)
				img.set_pixel(x, y, Color(v, v, v, v))
		_tex = ImageTexture.create_from_image(img)
	return _tex


## The lights in view: [{foot, flame, radius, colour, fire, lvl}], nearest first.
static func collect(main, v: Array[int]) -> Array:
	var r: Vector2i = main._prop_reach()
	var found: Array = []
	for at in main.snap.zone.props_in(Rect2i(v[0] - r.x - 2, v[1] - 2, v[2] - v[0] + 5 + 2 * r.x, v[3] - v[1] + 5 + r.y)):
		if main._prop_info(main.snap.zone.props[at]).has("light"):
			found.append(at)
	var out: Array = []
	if found.is_empty():
		return out
	var me: Vector2i = main.snap.me.pos
	found.sort_custom(func(a, b): return (a - me).length_squared() < (b - me).length_squared())
	var t: float = main.snap.tick / float(Rules.TICKS_PER_SECOND) + main._acc
	for i in range(mini(found.size(), MAX)):
		var at: Vector2i = found[i]
		var kind: String = main.snap.zone.props[at]
		var info: Dictionary = main._prop_info(kind)
		var light: Dictionary = info["light"]
		var pics: Array = main._prop_set(kind)
		var look: int = main._prop_look(kind, at, maxi(1, pics.size())) if not info.has("frames") else 0
		var c = light.get("colour", "ffffff")
		var colour := Color(str(c[look % c.size()]) if c is Array else str(c))
		var fire: bool = bool(info.get("flicker", kind.contains("torch") or kind.contains("brazier")))
		var tile: float = float(main.TILE)
		var foot: Vector2 = Vector2(at) * tile + Vector2(tile * 0.5, tile)
		var flame: Vector2
		if info.has("fire"):
			var f: Dictionary = info["fire"][info["fire"].size() / 2]
			flame = foot + Vector2(float(f["x"]), float(f["y"]) - 5.0)
		elif light.has("at"):
			# A light that is not a flame (a hanging lantern): where it sits, from the prop's base point.
			flame = foot + Vector2(float(light["at"]["x"]), float(light["at"]["y"]))
		else:
			var size := Vector2(float(info["size"][0]), float(info["size"][1]))
			var base := Vector2(float(info["base"][0]), float(info["base"][1]))
			var box: Array = info.get("box", [0, 0, size.x, size.y])
			var spot := Vector2((float(box[0]) + float(box[2])) * 0.5, float(box[1]) + (float(box[3]) - float(box[1])) * 0.25)
			flame = foot - base + spot
		var h: float = float(absi(at.x * 31 + at.y * 17) % 97)
		out.append({"foot": foot, "flame": flame, "radius": float(light.get("radius", 40)), "colour": colour, "fire": fire,
			"lvl": Fire.level(t, h) if fire else 0.5, "jit": 0.5 + 0.5 * sin(t * 31.0 + h * 5.0) if fire else 0.5})
	return out


static func _layer(ci: CanvasItem, centre: Vector2, radius: float, squash: float, colour: Color, strength: float) -> void:
	ci.draw_texture_rect(texture(), Rect2(centre - Vector2(radius, radius * squash), Vector2(radius, radius * squash) * 2.0), false,
		Color(colour.r * strength, colour.g * strength, colour.b * strength, 1.0))


## Warm light, pale at the heart and orange at the rim: the colour of a layer.
static func _pale(c: Color) -> Color:
	return c.lerp(Color(1.0, 0.95, 0.78), 0.55)


static func _deep(c: Color) -> Color:
	return Color(c.r, c.g * 0.62, c.b * 0.4)


## The pool on the floor, under the world: a wide faint spill, the body.
static func paint_ground(ci: CanvasItem, lights: Array) -> void:
	for L in lights:
		var k: float = Fire.glow(L["lvl"]) if L["fire"] else 0.82
		var breath: float = (0.94 + 0.12 * L["lvl"]) if L["fire"] else 1.0
		var c: Color = L["colour"]
		var R: float = L["radius"] * breath
		var at: Vector2 = L["foot"].lerp(L["flame"], 0.3)
		_layer(ci, at, R * 2.0, SQUASH, _deep(c), 0.42 * k)
		_layer(ci, at, R * 1.5, SQUASH, c, 0.6 * k)
		_layer(ci, at, R * 0.7, SQUASH, _pale(c), 0.2 * k * (0.9 + 0.2 * L["jit"]))


## The halo at the flame, over the props and bodies beside it.
static func paint_top(ci: CanvasItem, lights: Array) -> void:
	for L in lights:
		var k: float = Fire.glow(L["lvl"]) if L["fire"] else 0.82
		var breath: float = (0.94 + 0.12 * L["lvl"]) if L["fire"] else 1.0
		var c: Color = L["colour"]
		var R: float = L["radius"] * breath
		_layer(ci, L["flame"], R * 1.4, 0.9, _deep(c), 0.24 * k)
		_layer(ci, L["flame"], R * 0.6, 0.9, _pale(c), 0.13 * k * (0.9 + 0.2 * L["jit"]))
