extends RefCounted
## Tiles and ground as drawn: terrain, herbs, flecks, loot piles and tree canopies. No rules here (docs/SPLIT.md M3).
## Moved out of view/main.gd (docs/SPLIT.md); no rule changed. Static functions: `main` is
## the main scene.

const Props = preload("res://sim/props.gd")
const Tiles = preload("res://sim/tiles.gd")


## The ground layer: tiles and loot, under the glows and everyone.
static func _paint_ground(main, ci: CanvasItem) -> void:
	if main.snap == null:
		return
	var since: int = main._prof_start()
	var v: Array[int] = main._view_tiles()
	for y in range(v[1], v[3] + 1):
		for x in range(v[0], v[2] + 1):
			_draw_tile(main, ci, Vector2i(x, y))
	# Props lying flat on the ground (crop beds): under every shadow and body.
	var flat: Dictionary = main._props_in_view(v[0], v[1], v[2], v[3], true)
	for r in flat:
		main._draw_prop_row(ci, flat, r)
	# Standing props' shadows, with the trees'.
	for at in main.snap.zone.props_in(Rect2i(v[0] - main._prop_reach().x, v[1], v[2] - v[0] + 1 + 2 * main._prop_reach().x, v[3] - v[1] + 1 + main._prop_reach().y)):
		var kind: String = main.snap.zone.props[at]
		var s = main._prop_info(kind).get("shadow", null)
		if bool(Props.KINDS[kind].get("shadow", false)) and s is Array and s.size() == 3:
			main._draw_shadow(ci, Vector2(at) * main.TILE + Vector2(main.TILE * 0.5, main.TILE - main.SHADOW_FEET) + Vector2(float(s[0]), float(s[1])), float(s[2]))
	# Trees' shadows, once all the ground is down (one spills into the next tile).
	for y in range(v[1], v[3] + 1):
		for x in range(v[0], v[2] + 1):
			var t: int = main.snap.zone.get_tile(Vector2i(x, y))
			if main._tree_is_prop(t) and main.snap.zone.in_bounds(Vector2i(x, y)):
				var shade: Array = main._tree_shadow(t, Vector2i(x, y))
				main._draw_shadow(ci, Vector2(x, y) * main.TILE + Vector2(main.TILE * 0.5, main.TILE - main.SHADOW_FEET) + shade[0], shade[1])
	for at in main.snap.ground:
		if at.x >= v[0] and at.x <= v[2] and at.y >= v[1] and at.y <= v[3]:
			if not main.old_world_art:
				main._draw_shadow(ci, Vector2(at) * main.TILE + Vector2(main.TILE * 0.5, main.TILE - main.SHADOW_FEET - 2.0), 9.0)
			_draw_loot(main, ci, at, main.snap.ground[at])
	if not main.old_world_art:
		for e in main._view_actors(v[0], v[1], v[2], v[3]):
			if e.ghost or e.sailing or (e.hidden and e != main.snap.me):
				continue
			main._draw_shadow(ci, main._visual_pos(e) + Vector2(main.TILE * 0.5, main.TILE - main.SHADOW_FEET), main._shadow_half_width(e))
	main._prof_add("_paint_ground", since)


## Soft edges between kinds of ground (POLISH PO14, DECISIONS 53; the overlays
## are assets/world/edges/, `edges_for` in tools/world_art.py is the reference):
## a higher kind spills a ragged lip onto a lower neighbour, and land spills
## shallows and foam onto water. Rank low to high: road, dirt, sand, grass, snow.
const EDGE_ORDER := ["road", "dirt", "sand", "grass", "snow"]
const EDGE_SIDES := [["n", Vector2i(0, -1), 1], ["e", Vector2i(1, 0), 2], ["s", Vector2i(0, 1), 4], ["w", Vector2i(-1, 0), 8]]
const EDGE_CORNERS := [["ne", Vector2i(1, -1), 1, 2], ["se", Vector2i(1, 1), 4, 2], ["sw", Vector2i(-1, 1), 4, 8], ["nw", Vector2i(-1, -1), 1, 8]]
## How long a worked-out edge stays (a felled tree or a mined rock changes its neighbours).
const EDGE_KEEP_MS := 3000


## The edge kind of a tile id: one of EDGE_ORDER, "water", "lava" or "other"
## (walls, floors, ore: hard edges); "" off the map.
static func edge_kind(tile: int) -> String:
	match tile:
		Tiles.GRASS, Tiles.TREE, Tiles.HERB: return "grass"
		Tiles.SNOW, Tiles.PINE: return "snow"
		Tiles.DIRT: return "dirt"
		Tiles.ROAD: return "road"
		Tiles.SAND: return "sand"
		Tiles.WATER: return "water"
		Tiles.LAVA: return "lava"
	return "other"


## The overlay pictures a tile gets, in drawing order (cached a few seconds).
static func _edges(main, p: Vector2i, tile: int) -> Array:
	var now: int = Time.get_ticks_msec()
	var zone_name: String = str(main.snap.zone.name)
	if zone_name != main._edge_zone:
		main._edge_cache.clear()
		main._edge_zone = zone_name
	var held = main._edge_cache.get(p)
	if held != null and int(held[1]) > now:
		return held[0]
	var zone = main.snap.zone
	var own: String = edge_kind(tile)
	var names: Array[String] = []
	var kinds := {}
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx != 0 or dy != 0:
				var q := p + Vector2i(dx, dy)
				kinds[Vector2i(dx, dy)] = edge_kind(zone.get_tile(q)) if zone.in_bounds(q) else ""
	if own == "water":
		var m := 0
		for side in EDGE_SIDES:
			var k: String = kinds[side[1]]
			if k != "" and k != "water" and k != "lava":
				m |= int(side[2])
		if m != 0:
			names.append("shore_%d" % m)
		for c in EDGE_CORNERS:
			var k: String = kinds[c[1]]
			if k != "" and k != "water" and k != "lava" and (m & int(c[2])) == 0 and (m & int(c[3])) == 0:
				names.append("shore_" + str(c[0]))
	elif own in EDGE_ORDER:
		for kind in EDGE_ORDER.slice(EDGE_ORDER.find(own) + 1):
			if kind == "road":
				continue
			var m := 0
			for side in EDGE_SIDES:
				if kinds[side[1]] == kind:
					m |= int(side[2])
			if m != 0:
				names.append("%s_%d" % [kind, m])
			for c in EDGE_CORNERS:
				if kinds[c[1]] == kind and (m & int(c[2])) == 0 and (m & int(c[3])) == 0:
					names.append("%s_%s" % [kind, c[0]])
	var pics: Array = []
	for n in names:
		var tex = main._art.texture("world/edges/" + n)
		if tex != null:
			pics.append(tex)
	# Each tile is looked at again after its own time, so the work is spread, not all at once.
	main._edge_cache[p] = [pics, now + EDGE_KEEP_MS + absi((p.x * 73856093) ^ (p.y * 19349663)) % 1500]
	return pics


static func _draw_edges(main, ci: CanvasItem, p: Vector2i, tile: int, rect: Rect2) -> void:
	if main.old_world_art or not main.soft_edges:
		return
	for tex in _edges(main, p, tile):
		ci.draw_texture_rect(tex, rect, false)


static func _draw_tile(main, ci: CanvasItem, p: Vector2i) -> void:
	var origin: Vector2 = Vector2(p) * main.TILE
	var rect := Rect2(origin, Vector2(main.TILE, main.TILE))
	if not main.snap.zone.in_bounds(p):
		ci.draw_rect(rect, Color("16241a"))
		return
	var tile: int = main.snap.zone.get_tile(p)
	# The new world art holds the ore's rock and the herb's plant in the
	# picture, clear round it: the ground of the nearest walkable neighbour
	# goes under it first, in that neighbour's own picture (owner, B1 v2).
	var pic = main._world_tile(tile, p)
	if pic != null:
		if main._tree_is_prop(tile):
			# A tree is drawn standing, as a prop: under it, its neighbour's ground.
			# In a thick wood with no open neighbour, its own ground (WORLD_TILES:
			# snow under pines, grass under trees).
			# Its own ground (WORLD_TILES: grass under trees, snow under pines)
			# when any neighbour has it, so a wood by a path keeps its grass;
			# else the nearest open neighbour's (ash under a dead tree).
			var below: Array = main._ground_under(p)
			var own: int = main._tree_own_ground(tile)
			var ground_pic = null
			if below[1] != p and below[0] != own and not main._ground_near(p, own):
				ground_pic = main._world_tile(below[0], below[1])
			ci.draw_texture_rect(ground_pic if ground_pic != null else pic, rect, false)
			return
		if tile in main.GROUND_UNDER:
			var under: Array = main._ground_under(p)
			var floor_pic = main._world_tile(under[0], under[1])
			if floor_pic != null:
				ci.draw_texture_rect(floor_pic, rect, false)
		ci.draw_texture_rect(pic, rect, false)
		if not tile in main.GROUND_UNDER:
			_draw_edges(main, ci, p, tile, rect)
		return
	var tex = main._tile_texture(tile, p)
	if tex != null:
		ci.draw_texture_rect(tex, rect, false)
		if main.ORE_FLECKS.has(tile):
			_draw_flecks(main, ci, origin, main.ORE_FLECKS[tile])
		if tile == Tiles.HERB:
			_draw_herb(main, ci, origin)
		return
	var shade: float = 1.0 - float(((p.x * 73856093) ^ (p.y * 19349663)) & 7) * 0.012
	var base: Color = main.TILE_COLORS[tile]
	ci.draw_rect(rect, Color(base.r * shade, base.g * shade, base.b * shade))
	match tile:
		Tiles.WATER:
			ci.draw_line(origin + Vector2(6, 11), origin + Vector2(16, 11), Color("6fa8dc"), 2.0)
			ci.draw_line(origin + Vector2(15, 22), origin + Vector2(26, 22), Color("6fa8dc"), 2.0)
		Tiles.WALL:
			ci.draw_rect(Rect2(origin, Vector2(main.TILE, 6)), Color("8d8f99"))
			ci.draw_rect(Rect2(origin + Vector2(0, main.TILE - 4), Vector2(main.TILE, 4)), Color("4a4c54"))
			ci.draw_line(origin + Vector2(16, 6), origin + Vector2(16, main.TILE - 4), Color("55575f"), 1.0)
		Tiles.FLOOR:
			ci.draw_rect(rect, Color("9c8862"), false, 1.0)
		Tiles.TREE:
			ci.draw_rect(Rect2(origin + Vector2(13, 14), Vector2(6, 16)), Color("5b3d24"))
		Tiles.BRONZE_ORE, Tiles.SILVER_ORE, Tiles.GOLD_ORE:
			ci.draw_circle(origin + Vector2(16, 19), 12.0, Color("6f7078"))
			ci.draw_circle(origin + Vector2(12, 15), 7.0, Color("8b8d96"))
			_draw_flecks(main, ci, origin, main.ORE_FLECKS[tile])
		Tiles.ORE:
			ci.draw_circle(origin + Vector2(16, 19), 12.0, Color("6f7078"))
			ci.draw_circle(origin + Vector2(12, 15), 7.0, Color("8b8d96"))
			ci.draw_circle(origin + Vector2(19, 21), 2.5, Color("c9772e"))
			ci.draw_circle(origin + Vector2(11, 20), 2.0, Color("c9772e"))
			ci.draw_circle(origin + Vector2(17, 13), 2.0, Color("c9772e"))
		Tiles.STAIRS_UP:
			for i in range(4):
				var step: float = 3.0 + i * 3.5
				ci.draw_rect(Rect2(origin + Vector2(step, step), Vector2(main.TILE - step * 2.0, main.TILE - step * 2.0)), Color("8a8074").lightened(i * 0.12))
		Tiles.STAIRS:
			for i in range(4):
				var inset: float = 3.0 + i * 3.5
				ci.draw_rect(Rect2(origin + Vector2(inset, inset), Vector2(main.TILE - inset * 2.0, main.TILE - inset * 2.0)), Color("6b6258").darkened(i * 0.22))


## A herb patch: a tuft of leaves with a red and a blue flower.
static func _draw_herb(main, ci: CanvasItem, origin: Vector2) -> void:
	for leaf in [Vector2(10, 22), Vector2(16, 18), Vector2(22, 22), Vector2(13, 26), Vector2(19, 26)]:
		ci.draw_circle(origin + leaf, 3.5, Color("2f6a2a"))
	ci.draw_circle(origin + Vector2(12, 17), 2.5, Color("d0463a"))
	ci.draw_circle(origin + Vector2(21, 16), 2.5, Color("5a7ad8"))


static func _draw_flecks(main, ci: CanvasItem, origin: Vector2, colour: Color) -> void:
	for f in [Vector2(19, 21), Vector2(11, 20), Vector2(17, 13), Vector2(22, 16), Vector2(14, 25)]:
		ci.draw_circle(origin + f, 2.4, colour)


static func _draw_loot(main, ci: CanvasItem, at: Vector2i, pile: Dictionary) -> void:
	var origin: Vector2 = Vector2(at) * main.TILE
	# Line B's pile in the world-art style (ef59a92b): 64 by 64 at two pixels
	# a unit, one tile, its shadow in the picture. The older one otherwise.
	var tex = null if main.old_world_art else main._art.texture("world/loot")
	if tex == null:
		tex = main._art.texture("loot")
	if tex != null:
		ci.draw_texture_rect(tex, Rect2(origin, Vector2(main.TILE, main.TILE)), false)
		return
	if not pile["items"].is_empty():
		ci.draw_circle(origin + Vector2(16, 20), 7.0, Color("7a5230"))
		ci.draw_rect(Rect2(origin + Vector2(13, 10), Vector2(6, 5)), Color("5e3d22"))
	if int(pile["gold"]) > 0:
		ci.draw_circle(origin + Vector2(10, 24), 3.5, Color("f2c230"))
		ci.draw_circle(origin + Vector2(16, 26), 3.5, Color("ffd84d"))
		ci.draw_circle(origin + Vector2(22, 24), 3.5, Color("f2c230"))


static func _draw_canopy(main, p: Vector2i, pine: bool = false) -> void:
	var leaves = main._art.texture("canopy_pine" if pine else "canopy")
	if leaves != null:
		main.draw_texture_rect(leaves, Rect2(Vector2(p) * main.TILE + Vector2(-8, -34), Vector2(48, 48)), false)
		return
	if main._art.texture("tile_tree") != null:
		return
	var centre: Vector2 = Vector2(p) * main.TILE + Vector2(16, 8)
	main.draw_circle(centre, 15.0, Color("2c5e2a"))
	main.draw_circle(centre + Vector2(-4, -4), 9.0, Color("3d7a38"))
