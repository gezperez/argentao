extends RefCounted
## The map screen and the minimap, painted on the interface's canvas (docs/SPLIT.md M1).
## Moved out of view/main.gd (docs/SPLIT.md); no rule changed. Static functions: `main` is
## the main scene.

const World = preload("res://sim/world.gd")
const Rules = preload("res://sim/link/rules.gd")
const WorldSpec = preload("res://sim/world_spec.gd")


static func _paint_map(main, ci: Control) -> void:
	var window := Rect2(main.VIEW.position + Vector2(70, 26), main.VIEW.size - Vector2(140, 110))
	ci.draw_rect(window, main.INK)
	ci.draw_rect(window, main.BRASS_DIM, false, 2.0)
	# Tab strip.
	var tab_w: float = 130.0
	var x0: float = window.position.x + (window.size.x - tab_w * main.MAP_TABS.size()) * 0.5
	for i in range(main.MAP_TABS.size()):
		var t: String = main.MAP_TABS[i]
		var r := Rect2(Vector2(x0 + i * tab_w, window.position.y + 8.0), Vector2(tab_w - 8.0, 24.0))
		var on: bool = t == main._map_tab
		ci.draw_rect(r, main.BRASS_DIM.darkened(0.3) if on else Color(0.05, 0.045, 0.04))
		ci.draw_rect(r, main.BRASS if on else main.BRASS_DIM, false, 1.0)
		ci.draw_string(main._serif, r.position + Vector2(0, 17), t.capitalize(), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, main.BRASS if on else main.PARCHMENT)
	var inner := Rect2(window.position + Vector2(16, 44), window.size - Vector2(32, 92))
	var legend := ""
	match main._map_tab:
		"world":
			legend = _paint_world_tab(main, ci, inner)
		"dungeon":
			legend = _paint_dungeon_tab(main, ci, inner)
		_:
			var m = main.link.zone_info(main._map_area) if main.link.has_zone(main._map_area) else main.snap.zone
			legend = _paint_area_tab(main, ci, inner, m)
	ci.draw_string(main._font, Vector2(window.position.x, window.end.y - 30.0), legend, HORIZONTAL_ALIGNMENT_CENTER, window.size.x, 12, main.PARCHMENT)
	ci.draw_string(main._font, Vector2(window.position.x, window.end.y - 12.0), "Tab: next tab   Arrows: move   Enter: open   N or Esc: close",
		HORIZONTAL_ALIGNMENT_CENTER, window.size.x, 11, main.BRASS_DIM.lightened(0.3))


static func _paint_world_tab(main, ci: Control, inner: Rect2) -> String:
	var land_title: String = str(main.world_index.get("landmasses", {}).get(main._map_land, {}).get("title", ""))
	var more: String = "   (PgUp/PgDn: other lands)" if main.known_lands().size() > 1 else ""
	var in_city: bool = main._map_land.begins_with("city_")
	if in_city:
		land_title += ", the city   (safe)" if main._city_safe_for_you(main.index_area_map(main._map_land)) else ", the city   (enemy town)"
	ci.draw_string(main._serif, Vector2(inner.position.x, inner.position.y + 14), land_title.substr(0, 1).to_upper() + land_title.substr(1) + more,
		HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, 17, main.BRASS)
	inner = Rect2(inner.position + Vector2(0, 24), inner.size - Vector2(0, 24))
	var grid: Array = main.land_grid()
	var cols: int = int(grid[0])
	var rows: int = int(grid[1])
	var cell := Vector2(floorf(inner.size.x / cols), floorf(minf(inner.size.y / rows, inner.size.x / cols * 0.62)))
	var origin: Vector2 = inner.get_center() - Vector2(cols, rows) * cell * 0.5
	var cells: Dictionary = main.world_cells()
	var here: String = main.snap.zone.name if main.snap.zone.kind == "area" else main._area_of(main.snap.zone)
	var home: String = main.snap.me.home_zone if main.snap.me.home_zone != "" else main.snap.start_zone
	var boxes := {}
	for id in cells:
		var g: Vector2i = main._area_grid(id)
		boxes[id] = Rect2(origin + Vector2(g) * cell + Vector2(10, 10), cell - Vector2(20, 20))
	if in_city:
		# The city wall round its districts, and its gates on the outer walls.
		var wall := Rect2(origin + Vector2(2, 2), Vector2(cols, rows) * cell - Vector2(4, 4))
		ci.draw_rect(wall, Color("5c5a62"), false, 5.0)
		var moor: String = main._city_moor(main._map_land)
		for id in WorldSpec.AREAS.get(moor, {}).get("city", {}).values():
			var gc: Rect2 = Rect2(origin + Vector2(main._area_grid(str(id))) * cell, cell)
			var side: String = main._gate_side(moor, str(id))
			var gate_at: Vector2 = {"north": Vector2(gc.get_center().x, wall.position.y), "south": Vector2(gc.get_center().x, wall.end.y),
				"west": Vector2(wall.position.x, gc.get_center().y), "east": Vector2(wall.end.x, gc.get_center().y)}.get(side, gc.get_center())
			main._paint_gate_mark(ci, gate_at + Vector2(0, 4), 0.9)
	# Roads between neighbouring cells first, under the boxes.
	for id in cells:
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			var other: String = main.area_at(main._area_grid(id) + d)
			if boxes.has(other):
				ci.draw_line(boxes[id].get_center(), boxes[other].get_center(), main.BRASS_DIM, 3.0)
	for id in cells:
		var a: Dictionary = main.index_area(id)
		var r: Rect2 = boxes[id]
		var known: bool = cells[id] == "visited"
		ci.draw_rect(r, Color(0.09, 0.08, 0.06) if known else Color(0.04, 0.036, 0.03))
		ci.draw_rect(r, main.BRASS_DIM, false, 1.5)
		if not known:
			ci.draw_string(main._serif, r.position + Vector2(0, r.size.y * 0.5 + 8), "?", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, main.BRASS_DIM)
			continue
		var lv := Vector2i(int(a["levels"][0]), int(a["levels"][1]))
		var title: String = str(a["title"]) + (" *" if str(a["town"]) != "" else "")
		var city_land: String = main._city_land_of(id)
		if in_city:
			# A district: its short name, who you find there, safe.
			var there = main.link.zone_info(id)
			ci.draw_string(main._serif, r.position + Vector2(0, 22), main._short_place(there), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, main.BRASS)
			var folk_lines: Array[String] = main._wrap_words(main._district_folk(id), r.size.x - 12.0, 11)
			for k in range(mini(2, folk_lines.size())):
				ci.draw_string(main._font, r.position + Vector2(0, 40 + k * 15), folk_lines[k], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, main.PARCHMENT)
		elif city_land != "":
			# A city's moor: the city's name, a small wall mark, the moor.
			var city_title: String = str(main.world_index.get("landmasses", {}).get(city_land, {}).get("title", ""))
			ci.draw_string(main._serif, r.position + Vector2(0, 22), city_title, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, main.BRASS)
			var tw: float = main._serif.get_string_size(city_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var mark := Rect2(Vector2(r.get_center().x + tw * 0.5 + 5.0, r.position.y + 11.0), Vector2(18, 10))
			ci.draw_rect(mark, Color("5c5a62"))
			ci.draw_rect(mark, Color.BLACK, false, 1.0)
			ci.draw_line(mark.position + Vector2(9, 0), mark.position + Vector2(9, 10), Color("3c3a40"), 1.0)
			ci.draw_string(main._font, r.position + Vector2(0, 40), "the moor %d-%d" % [lv.x, lv.y], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, main.band_colour(lv))
		else:
			ci.draw_string(main._serif, r.position + Vector2(0, 22), title, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, main.BRASS)
			ci.draw_string(main._font, r.position + Vector2(0, 40), "levels %d-%d" % [lv.x, lv.y], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, main.band_colour(lv))
		var marks: Array[String] = []
		if str(a["dungeon"]) != "" and main.known_dungeons().has(str(a["dungeon"])):
			marks.append("v dungeon")
		if a.get("harbour", false):
			marks.append("harbour")
		if id == home:
			marks.append("home")
		if id == here:
			marks.push_front("@ you")
		if marks.size() > 0:
			var marks_y: float = minf(57.0, r.size.y - 6.0)
			if in_city:
				marks_y = minf(74.0, r.size.y - 6.0)
			ci.draw_string(main._font, r.position + Vector2(0, marks_y), "  ".join(marks), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11,
				Color.WHITE if id == here else main.PARCHMENT)
	# Cursor.
	var cur := Rect2(origin + Vector2(main._map_cursor) * cell + Vector2(4, 4), cell - Vector2(8, 8))
	ci.draw_rect(cur, Color.WHITE, false, 2.0)
	var picked: String = main.area_at(main._map_cursor)
	if picked == "" or not cells.has(picked):
		return "Cursor: unexplored land.    @ you   * town   v dungeon   ? not yet visited"
	if cells[picked] == "unknown":
		return "Cursor: a place you have not been to yet. A way leads there from next door."
	var info: Dictionary = main.index_area(picked)
	var m = main.link.zone_info(picked)
	if main._city_land_of(picked) != "" and not in_city and main.known_lands().has(main._city_land_of(picked)):
		return "Cursor: %s, around the city of %s, levels %d-%d    (Enter: the city   Shift+Enter: the moor)" % [info["title"],
			str(main.world_index.get("landmasses", {}).get(main._city_land_of(picked), {}).get("title", "")), int(info["levels"][0]), int(info["levels"][1])]
	var parts: Array[String] = ["%s, levels %d-%d" % [info["title"], int(info["levels"][0]), int(info["levels"][1])], "%d%% explored" % int(round(main.seen_share(m) * 100.0))]
	if in_city:
		parts[0] = "%s, %s (%s)" % [main._city_name(m), main._short_place(m), "safe" if main._city_safe_for_you(m) else "enemy town"]
	if str(info["town"]) != "":
		parts.append("town of %s" % info["town"])
	if str(info["dungeon"]) != "" and main.known_dungeons().has(str(info["dungeon"])):
		parts.append(main._dungeon_title(str(info["dungeon"])))
	return "Cursor: " + "  ·  ".join(parts) + "    (Enter: open)"


## One map drawn to fit `inner`: explored tiles, the edges with where they
## lead, entrances and stairs, people, and you when you are on it.
static func _paint_area_tab(main, ci: Control, inner: Rect2, m) -> String:
	var title: String = main._place(m)
	var head: String = "%s   levels %d-%d" % [title, m.levels.x, m.levels.y]
	if main._is_district(m):
		head = "%s, %s   (%s)" % [main._city_name(m), main._short_place(m), "safe" if main._city_safe_for_you(m) else "enemy town"]
	ci.draw_string(main._serif, Vector2(inner.position.x, inner.position.y + 14), head,
		HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, 17, main.BRASS)
	var area := Rect2(inner.position + Vector2(0, 24), inner.size - Vector2(0, 24))
	var scale: float = floorf(minf(area.size.x / m.width, area.size.y / m.height))
	var drawn := Rect2(area.get_center() - Vector2(m.width, m.height) * scale * 0.5, Vector2(m.width, m.height) * scale)
	ci.draw_rect(drawn, Color(0.02, 0.018, 0.016))
	ci.draw_texture_rect(main._map_texture(m), drawn, false)
	ci.draw_rect(drawn, main.BRASS_DIM, false, 1.0)
	var sides := {}
	var city_gates: Array[Vector2] = []
	var city_title := ""
	for at in m.exits:
		var e: Dictionary = m.exits[at]
		var spot: Vector2 = drawn.position + (Vector2(at) + Vector2(0.5, 0.5)) * scale
		var to = main.link.zone_info(e["to"]) if main.link.has_zone(e["to"]) else null
		if e.get("kind", "gate") == "gate":
			ci.draw_rect(Rect2(drawn.position + Vector2(at) * scale, Vector2(scale, scale)), main.BRASS)
			sides[main.edge_side(m, at)] = e["to"]
		elif e["kind"] == "city":
			# A city gate (owner's districts sheet, 4): a gate mark, and its
			# name outside the wall on its own side.
			main._paint_gate_mark(ci, spot, 1.0)
			if to == null:
				continue
			if main._is_district(to):
				city_gates.append(spot)
				city_title = main._city_name(to).to_upper()
				var side: String = main._gate_side(m.name, to.name)
				var name_text: String = "%s gate" % main._bare(main._short_place(to))
				var off: Vector2 = {"north": Vector2(0, -12), "south": Vector2(0, 22), "west": Vector2(-6, 20), "east": Vector2(6, 20)}.get(side, Vector2(12, 5))
				var align := HORIZONTAL_ALIGNMENT_CENTER
				var box_x: float = spot.x + off.x - 100.0
				if side == "west":
					align = HORIZONTAL_ALIGNMENT_RIGHT
					box_x = spot.x + off.x - 200.0
				elif side == "east":
					align = HORIZONTAL_ALIGNMENT_LEFT
					box_x = spot.x + off.x
				ci.draw_string_outline(main._font, Vector2(box_x, spot.y + off.y), name_text, align, 200, 12, 4, Color.BLACK)
				ci.draw_string(main._font, Vector2(box_x, spot.y + off.y), name_text, align, 200, 12, main._label_colour(to))
			else:
				var out_text: String = "gate to %s" % main._place(to)
				ci.draw_string_outline(main._font, spot + Vector2(11, 5), out_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color.BLACK)
				ci.draw_string(main._font, spot + Vector2(11, 5), out_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, main.BRASS)
		elif main.seen_on(m, at):
			ci.draw_rect(Rect2(spot - Vector2(5, 5), Vector2(10, 10)), main.BRASS)
			var verb: String = {"up": "up to ", "path": "path to ", "dock": "dock to "}.get(str(e["kind"]), "down to ")
			var leads: String = verb + (main._place(to) if to != null else "?")
			ci.draw_string_outline(main._font, spot + Vector2(9, 5), leads, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color.BLACK)
			ci.draw_string(main._font, spot + Vector2(9, 5), leads, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, main.BRASS)
	if city_gates.size() >= 2:
		# The walled city seen from its moor, named in its middle.
		var mid := Vector2.ZERO
		for g in city_gates:
			mid += g
		mid /= city_gates.size()
		ci.draw_string_outline(main._serif, mid + Vector2(-100, -4), city_title, HORIZONTAL_ALIGNMENT_CENTER, 200, 11, 4, Color.BLACK)
		ci.draw_string(main._serif, mid + Vector2(-100, -4), city_title, HORIZONTAL_ALIGNMENT_CENTER, 200, 11, main.BRASS)
	# One label per open edge, in the middle of that side (lower when a
	# walled city stands in the middle).
	var side_drop: float = drawn.size.y * 0.3 if city_gates.size() >= 2 else 0.0
	for side in sides:
		var there = main.link.zone_info(sides[side]) if main.link.has_zone(sides[side]) else null
		if there == null:
			continue
		var text: String = main._label_of(there)
		var pos: Vector2
		var align := HORIZONTAL_ALIGNMENT_CENTER
		match side:
			"north": pos = Vector2(drawn.position.x, drawn.position.y + 16)
			"south": pos = Vector2(drawn.position.x, drawn.end.y - 8)
			"west":
				pos = Vector2(drawn.position.x + 6, drawn.get_center().y - 10 + side_drop)
				align = HORIZONTAL_ALIGNMENT_LEFT
			_:
				pos = Vector2(drawn.position.x, drawn.get_center().y - 10 + side_drop)
				align = HORIZONTAL_ALIGNMENT_RIGHT
		ci.draw_string_outline(main._font, pos, text, align, drawn.size.x - 6, 13, 4, Color.BLACK)
		ci.draw_string(main._font, pos, text, align, drawn.size.x - 6, 13, main._label_colour(there))
	if m == main.snap.zone:
		# From what was last seen, not from this frame's bodies: the server may
		# send only those near the player (docs/SCALE.md 13).
		var remembered: Dictionary = main.npc_memory.of(str(m.name))
		for id in remembered:
			var npc: Dictionary = remembered[id]
			if main.snap.is_explored(npc["pos"]):
				var spot: Vector2 = drawn.position + (Vector2(npc["pos"]) + Vector2(0.5, 0.5)) * scale
				ci.draw_rect(Rect2(spot - Vector2(3, 3), Vector2(6, 6)), Color("7fc4ff"))
				ci.draw_string_outline(main._font, spot + Vector2(6, -3), npc["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color.BLACK)
				ci.draw_string(main._font, spot + Vector2(6, -3), npc["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("bfe6ff"))
		var qid: String = str(main.snap.tracked.get("id", ""))
		var goal: Dictionary = main.snap.tracked.get("goal", {})
		if not goal.is_empty() and goal["zone"] == m.name:
			# The tracked quest's goal on this map (owner's sheet, 6).
			var g: Vector2 = drawn.position + (Vector2(goal["pos"]) + Vector2(0.5, 0.5)) * scale
			ci.draw_colored_polygon(PackedVector2Array([g + Vector2(0, -8), g + Vector2(7, 0), g + Vector2(0, 8), g + Vector2(-7, 0)]), Color.BLACK)
			ci.draw_colored_polygon(PackedVector2Array([g + Vector2(0, -5), g + Vector2(4.5, 0), g + Vector2(0, 5), g + Vector2(-4.5, 0)]), Color("ffd24d"))
		var here: Vector2 = drawn.position + (Vector2(main.snap.me.pos) + Vector2(0.5, 0.5)) * scale
		ci.draw_circle(here, 5.0, Color.BLACK)
		ci.draw_circle(here, 3.5, Color.WHITE)
	return "%d%% of this map seen.   White dot: you.   Brass edges: ways to the next area.   Blue: people." % int(round(main.seen_share(m) * 100.0))


static func _paint_dungeon_tab(main, ci: Control, inner: Rect2) -> String:
	var known: Array = main.known_dungeons()
	if main._map_dungeon == "" or not known.has(main._map_dungeon):
		ci.draw_string(main._serif, inner.get_center(), "You have not found a dungeon yet.", HORIZONTAL_ALIGNMENT_CENTER, -1, 16, main.PARCHMENT)
		return "Dungeons appear here once you have seen their entrance."
	var floors: Array = main.dungeon_floors(main._map_dungeon)
	ci.draw_string(main._serif, Vector2(inner.position.x, inner.position.y + 14), "%s   (%d of %d known; Left/Right: other dungeons)" % [main._dungeon_title(main._map_dungeon), known.find(main._map_dungeon) + 1, known.size()],
		HORIZONTAL_ALIGNMENT_LEFT, inner.size.x, 17, main.BRASS)
	var list_x: float = inner.position.x
	for i in range(floors.size()):
		var f = main.link.zone_info(floors[i])
		var reached: bool = main.snap.visited.has(f.name)
		var y: float = inner.position.y + 50.0 + i * 26.0
		var line: String = "Floor %d   %d-%d   %s" % [i + 1, f.levels.x, f.levels.y, ("explored %d%%" % int(round(main.seen_share(f) * 100.0))) if reached else "not reached"]
		if main.snap.zone == f:
			line += "   <- you"
		if i == main._map_floor:
			ci.draw_rect(Rect2(Vector2(list_x - 4, y - 16), Vector2(270, 22)), main.BRASS_DIM.darkened(0.3))
		ci.draw_string(main._font, Vector2(list_x, y), line, HORIZONTAL_ALIGNMENT_LEFT, 270, 13, main.band_colour(f.levels) if reached else main.PARCHMENT.darkened(0.3))
	var chosen = main.link.zone_info(floors[main._map_floor])
	var box := Rect2(inner.position + Vector2(290, 30), inner.size - Vector2(290, 30))
	if main.snap.visited.has(chosen.name):
		_paint_area_tab(main, ci, box, chosen)
	else:
		ci.draw_string(main._font, box.get_center(), "Not reached yet.", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, main.PARCHMENT)
	return "Up/Down: choose a floor.   Floors you have not reached are listed but not drawn."


## The minimap: explored tiles, the character, creatures in sight, ways out,
## and at each edge with a gate the name of the area it leads to.
static func _paint_minimap(main, ci: Control, box: Rect2) -> void:
	var p = main.snap.me
	var m = main.snap.zone
	ci.draw_rect(box, Color(0.02, 0.018, 0.016))
	var scale: float = minf((box.size.x - 4.0) / m.width, (box.size.y - 4.0) / m.height)
	var drawn := Rect2(box.get_center() - Vector2(m.width, m.height) * scale * 0.5, Vector2(m.width, m.height) * scale)
	ci.draw_texture_rect(main._minimap_texture(), drawn, false)
	var labelled := {}
	for at in m.exits:
		var e: Dictionary = m.exits[at]
		var spot: Vector2 = drawn.position + (Vector2(at) + Vector2(0.5, 0.5)) * scale
		if e.get("kind", "gate") == "gate":
			# Open edges: a brass line along the edge, one label per side.
			ci.draw_rect(Rect2(drawn.position + Vector2(at) * scale, Vector2(maxf(scale, 1.5), maxf(scale, 1.5))), main.BRASS)
			var side: String = main.edge_side(m, at)
			if labelled.has(side) or not main.link.has_zone(e["to"]):
				continue
			labelled[side] = true
			var there = main.link.zone_info(e["to"])
			var name_text: String = main._bare(main._short_place(there)) if main._is_district(there) else main._place(there)
			var pos: Vector2
			var align := HORIZONTAL_ALIGNMENT_CENTER
			match side:
				"north":
					pos = Vector2(drawn.position.x, drawn.position.y + 9.0)
				"south":
					pos = Vector2(drawn.position.x, drawn.end.y - 3.0)
				"west":
					pos = Vector2(drawn.position.x + 2.0, drawn.get_center().y + 3.0)
					align = HORIZONTAL_ALIGNMENT_LEFT
				_:
					pos = Vector2(drawn.position.x, drawn.get_center().y + 3.0)
					align = HORIZONTAL_ALIGNMENT_RIGHT
			ci.draw_string_outline(main._font, pos, name_text, align, drawn.size.x - 4.0, 9, 3, Color.BLACK)
			ci.draw_string(main._font, pos, name_text, align, drawn.size.x - 4.0, 9, main._label_colour(there))
		elif e.get("kind", "") == "city":
			main._paint_gate_mark(ci, spot, 0.45)
		elif main.snap.is_explored(at):
			# Stairs and entrances: a small triangle pointing the way they go.
			var tip: float = 4.0 if e.get("kind", "") == "up" else -4.0
			ci.draw_colored_polygon(PackedVector2Array([spot + Vector2(-4, -tip * 0.5), spot + Vector2(4, -tip * 0.5), spot + Vector2(0, tip)]), main.BRASS)
	for id in main.snap.bodies:
		var e = main.snap.bodies[id]
		if e.alive and e != p and Rules.distance(e.pos, p.pos) <= 14:
			var dot: Color = Color("e0463c") if e.hostile else Color("7fc4ff")
			if e.kind == "adventurer":
				dot = Color("ff6a5a") if Rules.enemies(e, p) else Color("7fe0a0")
			ci.draw_rect(Rect2(drawn.position + Vector2(e.pos) * scale - Vector2(1, 1), Vector2(2.5, 2.5)), dot)
	ci.draw_rect(Rect2(drawn.position + Vector2(p.pos) * scale - Vector2(2, 2), Vector2(4.5, 4.5)), Color.WHITE)
	if main._is_district(m):
		# A 2 by 2 key of the city, your district lit (owner's sheet, 3).
		var grid: Array = main.world_index.get("landmasses", {}).get(str(m.landmass), {}).get("grid", [1, 1])
		var mine: Vector2i = main._area_grid(m.name)
		var key_at: Vector2 = Vector2(drawn.position.x + 3.0, drawn.end.y - 3.0 - int(grid[1]) * 8.0)
		for gx in range(int(grid[0])):
			for gy in range(int(grid[1])):
				var cell := Rect2(key_at + Vector2(gx * 9.0, gy * 8.0), Vector2(8.0, 7.0))
				ci.draw_rect(cell, main.BRASS if Vector2i(gx, gy) == mine else Color(0.16, 0.13, 0.1))
				ci.draw_rect(cell, Color.BLACK, false, 1.0)
	ci.draw_rect(box, main.BRASS_DIM, false, 2.0)
