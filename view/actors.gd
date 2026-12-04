extends RefCounted
## Characters and creatures as drawn in the world: the body, worn gear, glows, auras, badges, horses and boats. No rules here (docs/SPLIT.md M2).
## Moved out of view/main.gd (docs/SPLIT.md); no rule changed. Static functions: `main` is
## the main scene.

const Data = preload("res://sim/data.gd")
const World = preload("res://sim/world.gd")
const Rules = preload("res://sim/link/rules.gd")


static func _draw_actor(main, e) -> void:
	var origin: Vector2 = main._visual_pos(e)
	if e.meditating:
		_draw_meditation(main, e, origin)
	# On horseback: the mount under the rider (its frames from
	# assets/gear/mount/, else a drawn horse), the rider lifted to the seat;
	# the mount's "over" picture goes over the rider.
	var over = null
	var over_at := Rect2()
	if e.mounted != "":
		var info: Dictionary = main._mount_info(e.mounted)
		var frames: Array = main._mount_textures(e, info) if not info.is_empty() else []
		if frames.is_empty():
			_draw_horse(main, e, origin)
		else:
			var shade := Color.WHITE
			if int(e.effects.get("slowed", 0)) > 0:
				shade = main.SLOWED_TINT
			if e.hidden:
				shade.a = 0.35
			over_at = main._mount_rect(origin, info)
			if not (e.hidden and e != main.snap.me):
				main.draw_texture_rect(frames[0], over_at, false, shade)
				over = frames[1]
		origin += Vector2(0, main._mount_lift(e))
	_draw_actor_body(main, e, origin)
	if over != null:
		var shade := Color.WHITE
		if int(e.effects.get("slowed", 0)) > 0:
			shade = main.SLOWED_TINT
		if e.hidden:
			shade.a = 0.35
		main.draw_texture_rect(over, over_at, false, shade)


## The rider (or the bare actor) at `origin`.
static func _draw_actor_body(main, e, origin: Vector2) -> void:
	if e.sailing:
		_draw_boat(main, origin)
	# Hidden: you see yourself faintly; others do not see you at all.
	if e.hidden and e != main.snap.me:
		return
	# Gear art (docs/GEAR_ART.md): when everything it wears has frames of its
	# own, the character is built from them; otherwise the older sprite.
	if Rules.is_character(e) and not e.ghost and _draw_gear(main, e, origin):
		main._gear_tall[e.id] = true
		_draw_swing(main, e, origin)
		return
	main._gear_tall.erase(e.id)
	# World art (docs/world-art/CREATURES.md): creatures and townsfolk from
	# their own frames; otherwise the older sprite.
	main._creature_drawn.erase(e.id)
	if not Rules.is_character(e) and main._draw_creature(e, origin):
		main._creature_drawn[e.id] = true
		_draw_swing(main, e, origin)
		return
	var look: String = e.template
	var dir_name: String = main.DIR_NAMES.get(e.heading, "d")
	var frame := 0
	if e.move_delay > 0 and main.snap.tick - e.moved_tick < e.move_delay:
		frame = main.WALK_CYCLE[(main.snap.tick / 3) % main.WALK_CYCLE.size()]
	var rect := Rect2(origin + Vector2(0, -main.TILE * 0.5), Vector2(main.TILE, main.TILE * 1.5))
	var tex = null
	# What the player holds is drawn as separate layers over a bare body, so
	# the sprite always shows the weapon and shield actually equipped.
	var layers: Array = []
	if Rules.is_character(e):
		# A class without art of its own borrows another's (the Assassin, the Rogue's).
		var art_class: String = str(Data.CLASSES.get(e.class_id, {}).get("art", e.class_id))
		look = "%s_%s" % [art_class, e.race_id]
		var size_tag: String = "s" if e.race_id in ["dwarf", "halfling"] else "n"
		if e.equipment.has("weapon"):
			var kind: String = Data.ITEMS[e.equipment["weapon"]].get("look", "sword")
			layers.append(main._art.texture("weapon_%s_%s_%s_%d" % [kind, size_tag, dir_name, frame]))
		if e.equipment.has("shield"):
			layers.append(main._art.texture("shield_%s_%s_%d" % [size_tag, dir_name, frame]))
	tex = main._art.texture("actor_%s_%s_%d" % [look, dir_name, frame])
	if tex == null and Rules.is_character(e):
		tex = main._art.texture("actor_%s_%s_%d" % [str(Data.CLASSES.get(e.class_id, {}).get("art", e.class_id)), dir_name, frame])
		layers.clear()
	# A ghost is drawn pale and see-through, bobbing a little, without its gear.
	if e.ghost and tex != null:
		var bob: float = sin(main.snap.tick * 0.15) * 2.0
		main.draw_texture_rect(tex, Rect2(rect.position + Vector2(0, -3 + bob), rect.size), false, Color(0.75, 0.88, 1.0, 0.45))
		return
	if tex != null:
		if dir_name == "u":
			for layer in layers:
				if layer != null:
					main.draw_texture_rect(layer, rect, false)
		var shade: Color = Color(e.tint) if e.tint != "" else Color.WHITE
		if e.hidden:
			shade.a = 0.35
		if e.meditating:
			# Seated: a little lower.
			rect.position.y += 5.0
		main.draw_texture_rect(tex, rect, false, shade)
		if dir_name != "u":
			for layer in layers:
				if layer != null:
					main.draw_texture_rect(layer, rect, false)
	else:
		var body := Color(e.color)
		main.draw_rect(Rect2(origin + Vector2(8, 28), Vector2(16, 3)), Color(0, 0, 0, 0.3))
		main.draw_rect(Rect2(origin + Vector2(9, 10), Vector2(14, 18)), body)
		main.draw_rect(Rect2(origin + Vector2(9, 10), Vector2(14, 18)), body.darkened(0.45), false, 1.0)
		main.draw_circle(origin + Vector2(16, 5), 6.0, Color("e9c9a0") if e.template != "wolf" else body.lightened(0.2))
		var hand: Vector2 = origin + Vector2(16, 18)
		main.draw_line(hand, hand + Vector2(e.heading) * 13.0, Color("e8e8ee"), 2.0)
	_draw_swing(main, e, origin)


## A short arc in front of anyone who has just swung.
static func _draw_swing(main, e, origin: Vector2) -> void:
	var swing: int = int(e.cooldown["attack"])
	if swing > World.ATTACK_DELAY - 4 and swing <= World.ATTACK_DELAY:
		var centre: Vector2 = origin + Vector2(16, 12) + Vector2(e.heading) * 14.0
		var angle: float = Vector2(e.heading).angle()
		main.draw_arc(centre, 9.0, angle - 1.1, angle + 1.1, 10, Color(1, 1, 1, 0.85), 1.5)


## For tools/gear_preview.gd: whether `e` would be drawn from gear frames now.
static func _draw_gear_check(main, e) -> bool:
	return _gear_textures(main, e).size() > 0


## Draws a character from the frames of what it wears (assets/gear/, made by
## tools/gear_art.py). False, drawing nothing, when any worn piece has no
## frames yet, so a half-drawn outfit never shows.
static func _draw_gear(main, e, origin: Vector2) -> bool:
	var textures: Dictionary = _gear_textures(main, e)
	if textures.is_empty():
		return false
	var dir_name: String = main.DIR_NAMES.get(e.heading, "d")
	var rect: Rect2 = main._gear_rect(e, origin)
	var shade := Color.WHITE
	if int(e.effects.get("slowed", 0)) > 0:
		shade = main.SLOWED_TINT
	if e.hidden:
		shade.a = 0.35
	# A "light" glow also brightens the figure a little (GEAR_ART 6.1): the
	# parts drawn overbright in the glow's colour, pulsing with it.
	for aura in main._auras_of(e):
		if aura["shape"] == "light" and not main.old_world_art:
			var c := Color(str(aura["colour"]))
			var t: float = main.snap.tick / float(Rules.TICKS_PER_SECOND) + main._acc + e.id * 1.618
			var k: float = main.LIGHT_ON_FIGURE * (0.72 + 0.28 * sin(t * 2.4))
			shade = Color(shade.r + k * c.r, shade.g + k * c.g, shade.b + k * c.b, shade.a)
			break
	var disarmed: bool = int(e.effects.get("disarmed", 0)) > 0
	for slot in main.GEAR_ORDER[dir_name]:
		if textures.has(slot):
			var tone: Color = shade * main.DISARMED_SHADE if disarmed and slot == "weapon" else shade
			main.draw_texture_rect(textures[slot], rect, false, tone)
	return true


## The frame of each part `e` wears, by slot, for its facing and step; empty
## when any worn piece has none.
static func _gear_textures(main, e) -> Dictionary:
	var looks := {}
	for slot in ["armor", "helmet", "shield", "weapon"]:
		var id: String = str(e.equipment.get(slot, ""))
		if id == "":
			continue
		var look: String = str(Data.ITEMS.get(id, {}).get("gear", ""))
		if look == "":
			return {}
		looks[slot] = look
	if not looks.has("armor"):
		looks["armor"] = "bare"
	var body: String = "short" if e.race_id in main.GEAR_SHORT else "tall"
	var dir_name: String = main.DIR_NAMES.get(e.heading, "d")
	var frame := 0
	if e.move_delay > 0 and main.snap.tick - e.moved_tick < e.move_delay:
		frame = 1 + (main.snap.tick / 3) % 4
	# A strike or a cast shows over standing and walking (GEAR_ART 8.3, A4);
	# if any part lacks that frame, the plain one, so nobody flickers to
	# the older sprite.
	var act: int = main._action_frame(e)
	if act > 0:
		var acting: Dictionary = main._gear_textures_at(looks.duplicate(), e, "%s_%s_%d" % [body, dir_name, act])
		if not acting.is_empty():
			return acting
	return main._gear_textures_at(looks, e, "%s_%s_%d" % [body, dir_name, frame])


## The glow layer, drawn with additive blending onto the ground and under
## everyone: each glowing character's glows, behind where it stands. Only
## characters drawn from gear frames glow.
static func _paint_glows(main, ci: CanvasItem) -> void:
	if main.snap == null:
		return
	var since: int = main._prof_start()
	var v: Array[int] = main._view_tiles()
	for e in main._view_actors(v[0], v[1], v[2], v[3]):
		if not Rules.is_character(e) or e.ghost or (e.hidden and e != main.snap.me):
			continue
		var auras: Array = main._auras_of(e)
		if auras.is_empty() or not _draw_gear_check(main, e):
			continue
		var origin: Vector2 = main._visual_pos(e)
		origin += Vector2(0, main._mount_lift(e))
		var at: Vector2 = main._gear_rect(e, origin).position - main.AURA_FRAME_AT
		var short: bool = e.race_id in main.GEAR_SHORT
		# Smooth between ticks, and out of step with everyone else's.
		var t: float = main.snap.tick / float(Rules.TICKS_PER_SECOND) + main._acc + e.id * 1.618
		for aura in auras:
			var shape: String = aura["shape"]
			var spot: Vector2 = at + Vector2(0, main.AURA_SHORT_DROP[shape] if short else 0.0)
			_draw_aura(main, ci, shape, Color(str(aura["colour"])), spot, t, 0.35 if e.hidden else 1.0)
	main._paint_body_fx(ci, v)
	main._paint_spell_fx(ci)
	main._paint_prop_lights(ci, v)
	main._prof_add("_paint_glows", since)


## One glow, its picture's corner at `at`: the light pulses, the burst
## turns, the bubble drifts, the sparks fall, the embers rise, the ring
## breathes.
static func _draw_aura(main, ci: CanvasItem, shape: String, colour: Color, at: Vector2, t: float, strength: float) -> void:
	var tex = main._art.texture("gear/aura/" + shape)
	if tex == null:
		return
	var tint := Color(colour.r, colour.g, colour.b, strength)
	match shape:
		"light":
			var k: float = 0.72 + 0.28 * sin(t * 2.4)
			tint = Color(colour.r * k, colour.g * k, colour.b * k, strength)
			ci.draw_texture_rect(tex, Rect2(at, main.AURA_SIZE), false, tint)
		"burst":
			var centre: Vector2 = main.AURA_CENTRE["burst"]
			ci.draw_set_transform(at + centre, t * 0.3, Vector2.ONE)
			ci.draw_texture_rect(tex, Rect2(-centre, main.AURA_SIZE), false, tint)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"bubble":
			# Its picture is lit nearly all over: at full strength it turns a
			# light floor white, so it is added at a little over half.
			var drift := Vector2(sin(t * 0.9) * 1.5, sin(t * 0.63 + 1.0) * 1.2)
			tint = Color(colour.r * 0.55, colour.g * 0.55, colour.b * 0.55, strength)
			ci.draw_texture_rect(tex, Rect2(at + drift, main.AURA_SIZE), false, tint)
		"sparks", "embers":
			# The picture scrolled by `shift` rows, wrapping, band by band so
			# each band can fade by its height.
			var shift: float = fposmod(t * (main.SPARKS_SPEED if shape == "sparks" else -main.EMBERS_SPEED), main.AURA_SIZE.y)
			var y0 := 0.0
			while y0 < main.AURA_SIZE.y:
				var k: float = main._aura_fade(shape, y0 + main.AURA_BAND * 0.5)
				if k > 0.0:
					var band_tint := Color(colour.r, colour.g, colour.b, strength * k)
					var src: float = fposmod(y0 - shift, main.AURA_SIZE.y)
					var first: float = minf(main.AURA_BAND, main.AURA_SIZE.y - src)
					ci.draw_texture_rect_region(tex, Rect2(at + Vector2(0, y0), Vector2(main.AURA_SIZE.x, first)), Rect2(0, src, main.AURA_SIZE.x, first), band_tint)
					if first < main.AURA_BAND:
						ci.draw_texture_rect_region(tex, Rect2(at + Vector2(0, y0 + first), Vector2(main.AURA_SIZE.x, main.AURA_BAND - first)), Rect2(0, 0, main.AURA_SIZE.x, main.AURA_BAND - first), band_tint)
				y0 += main.AURA_BAND
		"ring":
			# Round the feet, breathing a little in size and strength.
			var z: float = 1.0 + 0.06 * sin(t * 1.8)
			var k: float = 0.75 + 0.25 * sin(t * 1.8 + 1.0)
			var feet: Vector2 = main.AURA_CENTRE["ring"]
			ci.draw_set_transform(at + feet, 0.0, Vector2(z, z))
			ci.draw_texture_rect(tex, Rect2(-feet, main.AURA_SIZE), false, Color(colour.r * k, colour.g * k, colour.b * k, strength))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The meditation aura (owner, 2026-11-30): it changes every 10 levels,
## from a faint ring to a crown of light, and pulses as mana comes back.
static func _draw_meditation(main, e, origin: Vector2) -> void:
	var tier: int = clampi(int(e.level) / 10, 0, 5)
	var feet: Vector2 = origin + Vector2(main.TILE * 0.5, main.TILE * 0.85)
	var t: float = main.snap.tick / 20.0 + main._acc
	var pulse: float = 0.5 + 0.5 * sin(t * 3.0)
	match tier:
		0:
			# Levels 1-9: a soft blue ring that breathes.
			main.draw_arc(feet, 12.0 + pulse * 3.0, 0.0, TAU, 24, Color(0.5, 0.7, 1.0, 0.5 + 0.3 * pulse), 2.0)
		1:
			# 10-19: the ring and two motes circling.
			main.draw_arc(feet, 14.0, 0.0, TAU, 24, Color(0.5, 0.75, 1.0, 0.6), 2.0)
			for k in range(2):
				var a: float = t * 2.0 + k * PI
				main.draw_circle(feet + Vector2(cos(a) * 16.0, sin(a) * 6.0 - 10.0), 2.5, Color(0.75, 0.9, 1.0, 0.9))
		2:
			# 20-29: green motes rising.
			main.draw_arc(feet, 15.0, 0.0, TAU, 28, Color(0.45, 0.9, 0.55, 0.55), 2.0)
			for k in range(5):
				var rise: float = fposmod(t * 18.0 + k * 9.0, 36.0)
				main.draw_circle(feet + Vector2(-12.0 + k * 6.0, -rise), 2.0, Color(0.6, 1.0, 0.6, 1.0 - rise / 36.0))
		3:
			# 30-39: a turning violet circle of runes.
			var pts := PackedVector2Array()
			for k in range(7):
				var a: float = t * 0.8 + k * TAU / 6.0
				pts.append(feet + Vector2(cos(a) * 18.0, sin(a) * 7.0))
			main.draw_polyline(pts, Color(0.75, 0.5, 1.0, 0.8), 2.0)
			main.draw_arc(feet, 20.0, 0.0, TAU, 32, Color(0.6, 0.4, 1.0, 0.35 + 0.3 * pulse), 1.5)
		4:
			# 40-49: golden rays.
			for k in range(8):
				var a: float = t * 0.6 + k * TAU / 8.0
				main.draw_line(feet + Vector2(cos(a), sin(a) * 0.4) * 10.0, feet + Vector2(cos(a), sin(a) * 0.4) * (20.0 + pulse * 6.0), Color(1.0, 0.85, 0.35, 0.7), 2.0)
			main.draw_arc(feet, 12.0, 0.0, TAU, 24, Color(1.0, 0.9, 0.5, 0.7), 2.0)
		_:
			# 50: a double crown of light with orbs.
			main.draw_arc(feet, 14.0, 0.0, TAU, 28, Color(1.0, 0.95, 0.8, 0.8), 2.0)
			main.draw_arc(feet, 22.0 + pulse * 2.0, 0.0, TAU, 36, Color(1.0, 0.85, 0.4, 0.6), 2.0)
			for k in range(4):
				var a: float = t * 1.5 + k * TAU / 4.0
				main.draw_circle(feet + Vector2(cos(a) * 22.0, sin(a) * 9.0 - 14.0), 3.0, Color(1.0, 0.95, 0.7, 0.95))


## The character's states as small badges at the bottom left of the view:
## safe mode, meditating, hidden, well fed, carrying the Relic, renegade,
## beginner, warded by a Knot.
static func _paint_badges(main, ci: Control) -> void:
	var p = main.snap.me
	var badges: Array = []
	badges.append(["SAFE", Color("5fae5f")] if p.safe_mode else ["UNSAFE", Color("d0503a")])
	if p.mounted != "":
		badges.append(["MOUNTED", Color("c89a5a")])
	if p.sailing:
		badges.append(["SAILING", Color("6aa8d8")])
	if p.meditating:
		badges.append(["MEDITATING", Color("6a8fe0")])
	if p.hidden:
		badges.append(["HIDDEN", Color("8a8a96")])
	if p.effects.has("well_fed"):
		badges.append(["WELL FED", Color("d0a040")])
	if p.carrying == "relic":
		badges.append(["RELIC", Color("e8c050")])
	if p.side == "unsworn":
		badges.append(["RENEGADE", Color("b03030")])
	if p.newcomer:
		badges.append(["BEGINNER", Color("a0c8a0")])
	# Carrying a Warding Knot (docs/ITEMS.md I8): a death will not cost the bag.
	var knots: int = int(p.inventory.get("warding_knot", 0))
	if knots > 0:
		badges.append(["WARDED" if knots == 1 else "WARDED x%d" % knots, Color("b89cff")])
	var at := Vector2(main.VIEW.position.x + 10.0, main.VIEW.end.y - 88.0)
	for b in badges:
		var text: String = b[0]
		var width: float = 12.0 + text.length() * 7.5
		var box := Rect2(at, Vector2(width, 18.0))
		ci.draw_rect(box, Color(0, 0, 0, 0.6))
		ci.draw_rect(box, b[1], false, 1.5)
		ci.draw_string(main._font, at + Vector2(6, 13), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, b[1])
		at.x += width + 6.0


## A horse under its rider, by its tier's colour, facing the rider's way.
static func _draw_horse(main, e, origin: Vector2) -> void:
	var coat: Color = {"riding_horse": Color("8a5a32"), "war_horse": Color("4a3a30"), "destrier": Color("d8d0c0")}.get(e.mounted, Color("8a5a32"))
	var side: float = -1.0 if e.heading == Vector2i(-1, 0) else 1.0
	var body := Rect2(origin + Vector2(4, 16), Vector2(24, 11))
	main.draw_rect(Rect2(origin + Vector2(6, 30), Vector2(20, 3)), Color(0, 0, 0, 0.3))
	for leg in [7.0, 11.0, 21.0, 25.0]:
		main.draw_rect(Rect2(origin + Vector2(leg - 1.5, 25), Vector2(3, 7)), coat.darkened(0.3))
	main.draw_rect(body, coat)
	var head_x: float = 26.0 if side > 0 else 0.0
	main.draw_rect(Rect2(origin + Vector2(head_x, 10), Vector2(7, 9)), coat)
	main.draw_rect(Rect2(origin + Vector2(head_x + (1.0 if side > 0 else 2.0), 10), Vector2(4, 3)), coat.darkened(0.45))


## A rowboat under its rower (a drawn boat until the art pass).
static func _draw_boat(main, origin: Vector2) -> void:
	var hull := PackedVector2Array([origin + Vector2(2, 22), origin + Vector2(30, 22), origin + Vector2(26, 31), origin + Vector2(6, 31)])
	main.draw_colored_polygon(hull, Color("7a5230"))
	main.draw_line(origin + Vector2(2, 22), origin + Vector2(30, 22), Color("a87a4a"), 2.0)
	main.draw_line(origin + Vector2(0, 26), origin + Vector2(8, 34), Color("c8a878"), 2.0)


## Badges for the effects on the character, right-aligned ending at `right`
## (IAO shows them over the health bar): a coloured square with the effect's
## first letter and the seconds left.
static func _paint_status_badges(main, ci: Control, right: Vector2) -> void:
	var p = main.snap.me
	var x: float = right.x
	for effect in p.effects:
		var info: Dictionary = Data.EFFECTS[effect]
		if not info.has("icon"):
			continue
		var secs: int = ceili(float(int(p.effects.get(effect, 0))) / Rules.TICKS_PER_SECOND)
		var box := Rect2(Vector2(x - 34.0, right.y), Vector2(32.0, 16.0))
		var tint := Color(str(info["icon"]))
		ci.draw_rect(box, tint.darkened(0.55))
		ci.draw_rect(box, tint, false, 1.0)
		ci.draw_string(main._font, box.position + Vector2(0, 12), "%s %d" % [str(info["name"]).substr(0, 1), secs], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 11, tint.lightened(0.3))
		x -= 36.0
