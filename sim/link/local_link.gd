extends "res://sim/link/game_link.gd"
## The in-process link: wraps a World exactly as the view used it. Intents
## are queued and applied at the start of a tick, just before `step_begin`
## (where the view's held keys were applied), so the world does not change.
## Owns the clock for now (ENGINE T4): `advance` is the loop that lived in
## `view/main.gd`'s `_process`.
##
## Bound to one player (SERVER SV2): `new(world)` is the first player's;
## `new(world, id)` is another's, on the same world. Only one link runs the
## clock (`step`, `advance`); the others `flush()` their intents before it
## does. Every call that reads or acts for the player first puts the zone in
## use where they are, and leaves it where the first player is.

const World = preload("res://sim/world.gd")
const Data = preload("res://sim/data.gd")
const Wire2 = preload("res://sim/link/wire2.gd")
const Snapshot = preload("res://sim/link/snapshot.gd")
const Body = preload("res://sim/link/body.gd")
const ZoneInfo = preload("res://sim/link/zone_info.gd")
const Wire = preload("res://sim/link/wire.gd")

## Microseconds of one frame a tick's zones may use (was FRAME_SLICE_US).
var slice_us := 2500
var world: World
## The player this link is for.
var pid := -1
var _acc := 0.0
var _zones := {}
var _snap = null
## Ask for the AI debug lines on bodies (F3).
var debug := false
## The interest box of `wire_snapshot` (docs/SCALE.md 13), half-sizes in
## tiles: a body enters the player's view inside `interest_in` and stays
## until it is outside `interest_out`. (0, 0) sends the whole zone.
var interest_in := Vector2i.ZERO
var interest_out := Vector2i.ZERO
## Ids of the bodies the last wire snapshot held (for the box's hysteresis).
var _view_ids := {}
## The last frozen ground of each zone (this process): when a tick's copy equals it the old object is
## kept, so a state's ground is the same object tick after tick and the diff is one identity test.
static var _frozen_prev := {}
## zone name -> {body id -> {"b": its sparse dictionary, "f": {relation flags -> that dictionary with them}}}, kept from tick to
## tick: a body whose sparse dictionary equals last tick's keeps the OLD object, and so do its flagged copies, so for every
## viewer a body that did not change is one identity test in the section and the diffs (docs/SCALE.md 18.10c).
static var _sparse_prev := {}
## Cells of the zone block's hash, in tiles (a power of two: shifted).
const CELL_SHIFT := 3


func _init(w: World, player_id: int = -1) -> void:
	world = w
	pid = player_id if player_id >= 0 else (w.player.id if w.player != null else -1)


## The player's body.
func _p():
	return world.players.get(pid)


## Puts the zone in use where the player is.
func _enter() -> void:
	var p = _p()
	if p != null and world.map.name != p.zone and world.zones.has(p.zone):
		world._use_zone(p.zone)


## Back to the first player's zone, where a step leaves it.
func _leave() -> void:
	world._settle_zone()


## A new game: the world, its first map and every other map, one character.
## `quiet` leaves out the other players and adventurers (tests, the robot).
static func create(world_seed: int, first, others: Array, class_id: String, race_id: String, char_name: String, faction: String, quiet: bool, hour: float, weekend: bool):
	var w := World.new(world_seed, first)
	# Other players come and go by the hour of this computer's clock (P4).
	w.sessions = not quiet
	w.events_on = not quiet
	# Only the player's zone is shown: the rest need not build events (S1).
	w.far_events = false
	w.no_adventurers = quiet
	w.hour = hour
	w.weekend = weekend
	w.spawn_player(first.spawn, class_id, race_id, char_name, faction)
	w.populate()
	for m in others:
		w.add_zone(m)
	return new(w, w.player.id)


## The drafted character as a body, from a scratch world: the real numbers
## the rules produce, for the creation screen.
static func preview_body(class_id: String, race_id: String, gender: String, head: int):
	var scratch := World.new(0, preload("res://sim/game_map.gd").new(3, 3))
	var p = scratch.spawn_player(Vector2i(1, 1), class_id, race_id, "")
	p.gender = gender
	p.head = head
	return new(scratch, p.id)._body(p, true)


## The creation screen's choices: look, birthplace, and the walk to its
## city. False when the city is not in this world.
func set_origin(gender: String, head: int, city: String) -> bool:
	var p = _p()
	p.gender = gender
	p.head = head
	p.origin = city
	_snap = null
	if not world.zones.has(city):
		return false
	world.travel(city, world.zones[city]["map"].spawn, p)
	p.home_zone = city
	_leave()
	return true


func start_sessions() -> void:
	world.start_sessions()


## The computer's clock, for the hour of the day and the weekend.
func set_clock(hour: float, weekend: bool) -> void:
	world.hour = hour
	world.weekend = weekend


func save_state(full: bool) -> Dictionary:
	return world.save_state(full)


## A save in pieces (the offline autosave, so no frame holds the whole copy):
## `save_begin`, `save_step` a few zones a frame until it says done, then
## `save_end` for the state, or {} when a body moved between zones meanwhile
## (the zones would not agree: begin again).
func save_begin() -> Dictionary:
	return {"names": world.save_zone_names(true), "next": 0, "parts": {}, "moves": world.zone_moves}


func save_step(job: Dictionary, count: int) -> bool:
	var names: Array = job["names"]
	var n: int = mini(count, names.size() - int(job["next"]))
	for i in range(n):
		var zone_name: String = names[int(job["next"])]
		job["next"] = int(job["next"]) + 1
		if world.zones.has(zone_name):
			job["parts"][zone_name] = world.save_one_zone(zone_name)
	return int(job["next"]) >= names.size()


func save_end(job: Dictionary) -> Dictionary:
	if world.zone_moves != int(job["moves"]):
		return {}
	return world.save_head(job["parts"])


func load_state(data: Dictionary) -> bool:
	_snap = null
	return world.load_state(data)


func mark_all_changed() -> void:
	world.mark_all_changed()


func flush() -> int:
	var n := queue.size()
	var p = _p()
	if p != null:
		for it in queue:
			_enter()
			_apply(p, it["name"], it["args"])
			_leave()
	queue.clear()
	if n > 0:
		_snap = null
	return n


func _apply(p, name: String, a: Array) -> void:
	match name:
		"move": world.try_move(p, a[0])
		"attack": world.try_attack(p)
		"shoot": world.try_shoot(p, a[0])
		"throw_item": world.try_throw(p, a[0], a[1])
		"cast": world.try_cast(p, a[0], a[1])
		"use_item": world.activate_item(p, a[0])
		"gather": world.try_gather(p)
		"pickup":
			if not world.try_pickup(p):
				_note("There is nothing here to pick up.")
		"talk":
			if not world.talk(p):
				_note("There is nobody to talk to here.")
		"hide": world.try_hide(p)
		"meditate": world.try_meditate(p)
		"ride": world.try_ride(p)
		"buy": world.try_buy(p, a[0])
		"sell": world.try_sell(p, a[0])
		"craft": world.craft(p, a[0])
		"deposit": world.deposit(p, a[0])
		"withdraw": world.withdraw(p, a[0])
		"deposit_gold": world.deposit_gold(p, a[0])
		"withdraw_gold": world.withdraw_gold(p, a[0])
		"equip": world.equip(p, a[0])
		"unequip": world.unequip(p, a[0])
		"set_hot":
			if world.set_hot(p, a[0], a[1], a[2]):
				var label: String = Data.ITEMS[a[2]]["name"] if a[1] == "item" else Data.SPELLS[a[2]]["name"]
				_note("%s is on quick slot %d." % [label, (int(a[0]) + 1) % 10])
		"clear_hot": world.clear_hot(p, a[0])
		"answer": world.answer(a[0], p)
		"toggle_safe_mode": world.toggle_safe_mode(p)
		"accept_invite": world.accept_invite(p)
		"leave_team": world.leave_team(p)
		"set_team_hold": world.set_team_hold(a[0], p)
		"touch_priest": world.touch_priest(p, a[0])
		"say": pass
		_: push_error("LocalLink: unknown intent " + name)


## Friends need other people: the online game.
func social_op(_op: String, _name: String, _extra: String = "") -> void:
	_note("Friends and mutes need the online game.")


## Trading needs another player: the online game.
func trade_op(_op: String, _extra: Dictionary = {}) -> void:
	_note("Nobody to trade with: trading needs the online game.")


## The offline game has nobody to hear a chat line.
func chat(_channel: String, _to: String, _text: String) -> void:
	_note("Nobody hears you: chat needs the online game.")


## A message the world has no event for (an intent that found nothing to
## do): handed to the screen like any `info` event.
func _note(text: String) -> void:
	var p = _p()
	if p != null:
		world._hear(p, {"type": "info", "text": text, "zone": p.zone})


## One whole tick: queued intents, then the world's tick. For tests and
## anything that wants no frame slicing.
func step() -> void:
	flush()
	world.step()
	_snap = null


func advance(delta: float) -> float:
	_snap = null
	_acc += delta
	var dt: float = 1.0 / World.TICKS_PER_SECOND
	var steps := 0
	if world.mid_tick():
		world.step_some(slice_us)
	while _acc >= dt and steps < 5:
		if world.mid_tick():
			world.step_some(-1)
		if before_tick.is_valid():
			before_tick.call()
		flush()
		world.step_begin()
		world.step_some(slice_us)
		_acc -= dt
		steps += 1
	if steps == 5:
		_acc = 0.0
	return _acc


## The snapshot of now, built once and kept until the world runs or an
## intent is applied (ENGINE 7.2 point 6: one per tick, not one per read).
func snapshot():
	if _snap != null:
		return _snap
	_snap = _build()
	return _snap


## Forget the kept snapshot (something changed the world from outside the
## link: the creation screen, a load).
func invalidate() -> void:
	_snap = null


func has_zone(name: String) -> bool:
	return world.zones.has(name)


## A zone's static information, or null for an unknown name.
func zone_info(name: String):
	if not world.zones.has(name):
		return null
	return _zone_info(world.zones[name]["map"])


func _build():
	_enter()
	var s = _build_here()
	_leave()
	return s


## The snapshot for the wire (the server): the same as `snapshot()`, but the
## other bodies come as sparse dictionaries (`other_sparse`) taken from
## `cache`, one block per zone, filled by the first player who asks in a
## tick and shared by the rest. Only what depends on who looks (friend,
## enemy, mate...) is worked out per player. `cache` must be dropped when the
## world next changes. Not kept: every call builds.
func wire_snapshot(cache: Dictionary):
	_enter()
	var s = _build_here(cache)
	_leave()
	return s


func _build_here(cache = null):
	var s := Snapshot.new()
	var p = _p()
	s.tick = world.tick
	s.zone = _zone_info(world.map)
	s.me = _body(p, true)
	s.bodies[p.id] = s.me
	if cache != null and not debug:
		_share_bodies(s, p, cache)
	else:
		for id in world.entities:
			var e = world.entities[id]
			if e == p or (e.hidden and e != p):
				continue
			s.bodies[id] = _body(e, false)
		for b in s.bodies.values():
			if b != s.me:
				_relate(b, world.entities.get(b.id), p)
	if cache == null or debug:
		s.ground = world.ground
	elif interest_in.x <= 0:
		s.ground = _ground_frozen(_block(cache))["all"]
		s.frozen = true
	s.question = world.question(p)
	s.facing = {
		"vendor": world.facing_vendor(p), "banker": world.facing_banker(p),
		"crafter": world.crafter_trade(p), "crafter_here": world.facing_crafter(p),
		"crafter_free": world.facing_crafter(p) and not world.has_quest_for(p),
	}
	s.spells = world.spells_of(p)
	s.shop = world.shop_list() if s.facing["vendor"] else []
	for qid in p.quests:
		if p.quests[qid]["state"] == "active":
			s.quest_progress[qid] = world.quest_progress(p, qid)
	var qid: String = world.tracked_quest(p)
	if qid != "":
		s.tracked = {"id": qid, "progress": world.quest_progress(p, qid), "goal": world.quest_goal(p, qid)}
	s.guide_tile = _guide_tile(p, qid)
	if not p.invite.is_empty():
		var asker = world.entities.get(int(p.invite.get("from", -1)))
		if asker != null:
			s.invite = {"from": asker.id, "name": asker.display_name}
	var g = world.groups.get(p.group)
	s.team = {"rows": world.team_rows(p), "hold": g != null and bool(g["hold"])}
	s.world_event = _event()
	s.marked_ground = _block(cache)["marked"] if cache != null and not debug else world.marked_ground()
	s.frozen = s.frozen or (cache != null and not debug)
	s.visited = p.visited
	s.explored = p.explored
	s.start_zone = world.start_zone
	s.events = []
	return s


## The zone's block in `cache` for this tick: made by the first player who
## asks. It holds what every player of the zone shares: the other bodies'
## sparse dictionaries, the cells, the loot cells, the rain marks (one scan of
## the zone's bodies instead of one per player).
func _block(cache: Dictionary) -> Dictionary:
	var zone: String = world.map.name
	var block: Dictionary = cache.get(zone, {})
	if block.is_empty() or block["tick"] != world.tick:
		block = {"tick": world.tick, "bodies": {}, "cells": null, "gcells": null, "marked": world.marked_ground(), "ground": null, "rel": {}, "vm": {}}
		cache[zone] = block
	return block


## Fills `s.other_sparse` for the player `p` from the zone's block in `cache`.
func _share_bodies(s, p, cache: Dictionary) -> void:
	var block: Dictionary = _block(cache)
	var bodies: Dictionary = block["bodies"]
	var rels: Dictionary = block["rel"]
	var pv: Array = _viewer_rel(p)
	# Per world: ticks mean nothing across worlds (tests run several in one process).
	var zname := "%d/%s" % [world.get_instance_id(), world.map.name]
	var zkeep: Dictionary = _sparse_prev.get(zname, {})
	if zkeep.size() > world.entities.size() * 2:
		zkeep = {}
	_sparse_prev[zname] = zkeep
	s.changes = zkeep
	var ids: Array
	if interest_in.x > 0:
		ids = _ids_in_box(p, block)
		s.ground = _ground_in_box(p, block)
	else:
		ids = world.entities.keys()
	# Viewers who bring the same to a relation (side, side-group, team, a character) are told the same about every body whose
	# threshold for ignoring does not depend on their level (all but the hostile creatures): one answer per body for them all.
	var vkey := "%s/%s/%s/%d/%s" % [pv[0], pv[1], pv[2], pv[3], pv[5]]
	var vmemo: Dictionary = block["vm"].get(vkey, {})
	block["vm"][vkey] = vmemo
	for id in ids:
		var memo = vmemo.get(id)
		if memo != null and id != p.id:
			s.other_sparse[id] = memo
			continue
		var e = world.entities[id]
		if e == p or e.hidden:
			continue
		var base = bodies.get(id)
		if base == null:
			base = _sparse_other(e)
			var keep = zkeep.get(id)
			if keep != null and keep["b"] == base:
				base = keep["b"]
			else:
				# "nm": the tick of the last change beyond motion (this one, when the body is new or more than its motion changed).
				var nm: int = world.tick
				if keep != null and Wire2.only_motion(keep["b"], base):
					nm = int(keep["nm"])
				zkeep[id] = {"b": base, "f": {}, "nm": nm}
			bodies[id] = base
		var rel = rels.get(id)
		if rel == null:
			rel = _body_rel(e)
			rels[id] = rel
		var told: Dictionary = _relate_fast(base, rel, pv, zkeep[id]["f"] if zkeep.has(id) else null)
		s.other_sparse[id] = told
		if rel[6] == 1 << 30:
			vmemo[id] = told


## The zone's bodies by cell, built by the first player who looks in a tick.
func _cells(block: Dictionary) -> Dictionary:
	if block["cells"] == null:
		var cells := {}
		for id in world.entities:
			var e = world.entities[id]
			if e.hidden:
				continue
			var at := Vector2i(e.pos.x >> CELL_SHIFT, e.pos.y >> CELL_SHIFT)
			if cells.has(at):
				cells[at].append(id)
			else:
				cells[at] = [id]
		block["cells"] = cells
	return block["cells"]


## Ids in the player's box: inside the inner one, or in the outer one and in
## view last time, or a teammate. Remembers the result for next time.
func _ids_in_box(p, block: Dictionary) -> Array:
	var cells: Dictionary = _cells(block)
	var c: Vector2i = p.pos
	var out: Array = []
	var seen := {}
	for cy in range((c.y - interest_out.y) >> CELL_SHIFT, ((c.y + interest_out.y) >> CELL_SHIFT) + 1):
		for cx in range((c.x - interest_out.x) >> CELL_SHIFT, ((c.x + interest_out.x) >> CELL_SHIFT) + 1):
			var list = cells.get(Vector2i(cx, cy))
			if list == null:
				continue
			for id in list:
				var at: Vector2i = world.entities[id].pos
				var dx: int = absi(at.x - c.x)
				var dy: int = absi(at.y - c.y)
				if (dx <= interest_in.x and dy <= interest_in.y) or (_view_ids.has(id) and dx <= interest_out.x and dy <= interest_out.y):
					out.append(id)
					seen[id] = true
	var g = world.groups.get(p.group)
	if g != null:
		for mid in g["members"]:
			var m = world.entities.get(int(mid))
			if m != null and not seen.has(m.id) and m != p:
				out.append(m.id)
				seen[m.id] = true
	_view_ids = seen
	return out


## The zone's ground as it is this tick, copied once for every viewer: {"all": the frozen dictionary, "box": the
## Rect2i of its piles}. Equal to last tick's copy, the old object is kept (identity across ticks).
func _ground_frozen(block: Dictionary) -> Dictionary:
	if block["ground"] == null:
		var g: Dictionary = world.ground.duplicate(true)
		var zone := "%d/%s" % [world.get_instance_id(), world.map.name]
		var prev = _frozen_prev.get(zone)
		if prev != null and prev == g:
			g = prev
		else:
			_frozen_prev[zone] = g
		var box := Rect2i()
		var first := true
		for at in g:
			if first:
				box = Rect2i(at, Vector2i.ZERO)
				first = false
			else:
				box = box.expand(at)
		block["ground"] = {"all": g, "box": box}
	return block["ground"]


## The loot piles inside the inner box (a piece of the ground a player
## cannot see is not sent). From the frozen copy; all of it, as the same
## object for everyone, when every pile is inside the box (a crowd).
func _ground_in_box(p, block: Dictionary) -> Dictionary:
	var fz: Dictionary = _ground_frozen(block)
	var all: Dictionary = fz["all"]
	if all.is_empty():
		return all
	var cc: Vector2i = p.pos
	var rb: Rect2i = fz["box"]
	if rb.position.x >= cc.x - interest_in.x and rb.end.x - 1 <= cc.x + interest_in.x and rb.position.y >= cc.y - interest_in.y and rb.end.y - 1 <= cc.y + interest_in.y:
		return all
	if block["gcells"] == null:
		var gcells := {}
		for at in world.ground:
			var key := Vector2i(at.x >> CELL_SHIFT, at.y >> CELL_SHIFT)
			if gcells.has(key):
				gcells[key].append(at)
			else:
				gcells[key] = [at]
		block["gcells"] = gcells
	var gcells: Dictionary = block["gcells"]
	var c: Vector2i = p.pos
	var out := {}
	for cy in range((c.y - interest_in.y) >> CELL_SHIFT, ((c.y + interest_in.y) >> CELL_SHIFT) + 1):
		for cx in range((c.x - interest_in.x) >> CELL_SHIFT, ((c.x + interest_in.x) >> CELL_SHIFT) + 1):
			var list = gcells.get(Vector2i(cx, cy))
			if list == null:
				continue
			for at in list:
				if absi(at.x - c.x) <= interest_in.x and absi(at.y - c.y) <= interest_in.y:
					out[at] = all[at]
	return out


## What about a body decides what it is to any viewer (friend, enemy, mate, ghost friend, ignores), worked
## out once per body per tick for the whole zone: [a character that could be a friend (alive, not a ghost),
## its side, whether the side is host or unsworn, its side-group, its team, a ghost character, the level
## from which a creature ignores the viewer (a huge number when it never does)]. `_relate_sparse` is the
## same rules asked of the bodies one pair at a time; the shared-equals-plain test holds this to them.
func _body_rel(e) -> Array:
	var is_char: bool = World.is_character(e)
	var ign: int = 1 << 30
	if e.kind == "npc" and e.hostile and e.faction == "" and not e.boss:
		ign = e.level + Data.AGGRO_LEVEL_GAP
	return [is_char and e.alive and not e.ghost, e.side, e.side in ["host", "unsworn"], World.Rules.group_of(e), e.group, e.ghost and is_char, ign]


## What the viewer brings to a relation: [side, side is host or unsworn, side-group, team, level, a character].
func _viewer_rel(p) -> Array:
	return [p.side, p.side in ["host", "unsworn"], World.Rules.group_of(p), p.group, p.level, World.is_character(p)]


## `_relate_sparse` from the two precomputed halves.
func _relate_fast(base: Dictionary, rel: Array, pv: Array, made = null) -> Dictionary:
	var friend: bool = rel[0] and (pv[0] == rel[1] or (pv[1] and rel[2]))
	var enemy: bool = pv[2] != "" and rel[3] != "" and pv[2] != rel[3]
	var mate: bool = pv[3] >= 0 and pv[3] == rel[4]
	var ghost_friend: bool = rel[5] and (mate or not enemy)
	var ignores_me: bool = pv[5] and pv[4] >= rel[6]
	if not (friend or enemy or mate or ghost_friend or ignores_me):
		return base
	# One copy per combination of flags, shared by every viewer (and kept while the body is unchanged).
	var key: int = int(friend) | (int(enemy) << 1) | (int(mate) << 2) | (int(ghost_friend) << 3) | (int(ignores_me) << 4)
	if made != null and made.has(key):
		return made[key]
	var d: Dictionary = base.duplicate()
	if friend:
		d["friend"] = true
	if enemy:
		d["enemy"] = true
	if mate:
		d["mate"] = true
	if ghost_friend:
		d["ghost_friend"] = true
	if ignores_me:
		d["ignores_me"] = true
	if made != null:
		made[key] = d
	return d


## `base` (a body as nobody in particular sees it) with what `e` is to `p`
## added: the same fields `_relate` sets, as `Wire.to_sparse` would keep
## them (the bools are false by default). The same dictionary when none holds.
func _relate_sparse(base: Dictionary, e, p) -> Dictionary:
	var friend: bool = world.friend(p, e)
	var enemy: bool = World.enemies(p, e)
	var mate: bool = World.Group.mates(p, e)
	var ghost_friend: bool = e != p and e.ghost and World.is_character(e) and (mate or not enemy)
	var ignores_me: bool = e.kind == "npc" and e.hostile and world.ignores(e, p)
	if not (friend or enemy or mate or ghost_friend or ignores_me):
		return base
	var d: Dictionary = base.duplicate()
	if friend:
		d["friend"] = true
	if enemy:
		d["enemy"] = true
	if mate:
		d["mate"] = true
	if ghost_friend:
		d["ghost_friend"] = true
	if ignores_me:
		d["ignores_me"] = true
	return d


func take_events() -> Array:
	var p = _p()
	if p == null:
		return []
	var out: Array = []
	for ev in p.inbox:
		out.append(_for_me(ev, p))
	p.inbox.clear()
	# The shared list only keeps what the first player's link has not taken.
	if world.player != null and p.id == world.player.id:
		world.events.clear()
	return out


## The same as `take_events`, each event as bytes encoded once for every viewer in `cache` (`Wire.Raw`): an event with
## no ids is one entry for all of them (keyed by content: equal events encode equally); one with ids has up to 8 readings (on_player, by_player, mine), each made once.
func take_events_raw(cache: Dictionary) -> Array:
	var p = _p()
	if p == null:
		return []
	var shared: Dictionary = cache.get("ev", {})
	cache["ev"] = shared
	var out: Array = []
	for ev in p.inbox:
		var flags := 0
		if ev.has("target_id") and int(ev["target_id"]) == p.id:
			flags |= 1
		if ev.has("source_id") and int(ev["source_id"]) == p.id:
			flags |= 2
		if ev.has("mine_id") and int(ev["mine_id"]) == p.id:
			flags |= 4
		var entry = shared.get(ev)
		if entry == null:
			entry = [ev, {}]
			shared[ev] = entry
		var r = entry[1].get(flags)
		if r == null:
			r = Wire.raw(_for_me(ev, p))
			entry[1][flags] = r
		out.append(r)
	p.inbox.clear()
	if world.player != null and p.id == world.player.id:
		world.events.clear()
	return out


## What `take_events` would return for `evs` (a test's reference; leaves the inbox alone).
func take_events_plain_for_test(evs: Array) -> Array:
	var p = _p()
	var out: Array = []
	for ev in evs:
		out.append(_for_me(ev, p))
	return out


## An event as this player reads it: the ids that name them become flags.
func _for_me(ev: Dictionary, p) -> Dictionary:
	var has_target: bool = ev.has("target_id")
	var has_source: bool = ev.has("source_id")
	var has_mine: bool = ev.has("mine_id")
	if not (has_target or has_source or has_mine):
		return ev
	var out: Dictionary = ev.duplicate()
	if has_target:
		out["on_player"] = int(ev["target_id"]) == p.id
	if has_source:
		out["by_player"] = int(ev["source_id"]) == p.id
	if has_mine:
		out["mine"] = int(ev["mine_id"]) == p.id
	return out


## The tile the card's arrow points at: the goal when it is on this map,
## else the way out toward it; a ghost is shown the nearest priest.
func _guide_tile(p, qid: String) -> Vector2i:
	if p.ghost:
		var holy: Dictionary = world.nearest_priest(p)
		if holy.is_empty():
			return Vector2i(-1, -1)
		return holy["pos"] if holy["zone"] == world.map.name else world.way_toward(holy["zone"])
	if qid == "":
		return Vector2i(-1, -1)
	var goal: Dictionary = world.quest_goal(p, qid)
	if goal.is_empty():
		return Vector2i(-1, -1)
	if goal["zone"] == world.map.name:
		return goal["pos"]
	return world.way_toward(goal["zone"])


## The standing event as the panels read it (relic, caravan, border).
func _event() -> Dictionary:
	var ev: Dictionary = world.event
	if ev.is_empty():
		return {}
	var out := {"kind": str(ev["kind"]), "ends": int(ev["ends"]), "zone": str(ev.get("zone", ""))}
	match out["kind"]:
		"border":
			out["progress"] = ev["progress"].duplicate()
			var r: Rect2i = World.Events.rect_of(world)
			out["rect"] = r
		"relic":
			out["carrier"] = int(ev["carrier"])
			out["at"] = Vector2i(int(ev["at"][0]), int(ev["at"][1]))
			var holder = World.Events.carrier(world)
			out["holder"] = holder.display_name if holder != null else ""
			var drop: Dictionary = World.Events.relic_drop(world, World.side_group(_p().side))
			out["drop_town"] = str(world.zones[drop["zone"]]["map"].town) if not drop.is_empty() else ""
		"caravan":
			var cv = World.Events.caravan(world)
			out["caravan_hp"] = int(100.0 * cv.hp / cv.max_hp) if cv != null else -1
	var zone: String = World.Events.zone_of(world)
	out["where"] = str(world.zones[zone]["map"].title) if world.zones.has(zone) else ""
	return out


func _zone_info(m) -> ZoneInfo:
	var zi = _zones.get(m.name)
	zi = ZoneInfo.from_map(m, zi)
	_zones[m.name] = zi
	return zi


## What `b` is to the player `p` (friend, enemy, teammate...).
func _relate(b, e, p) -> void:
	if e == null:
		return
	b.friend = world.friend(p, e)
	b.enemy = World.enemies(p, e)
	b.mate = World.Group.mates(p, e)
	b.ghost_friend = e != p and e.ghost and World.is_character(e) and (b.mate or not b.enemy)
	b.ignores_me = e.kind == "npc" and e.hostile and world.ignores(e, p)
	b.townsfolk = world.is_townsfolk(e)
	if debug and (e.kind == "adventurer" or b.townsfolk):
		var tgt = world.entities.get(e.target_id)
		var line: String = "%s%s  L%d" % [e.activity, (": " + tgt.display_name) if tgt != null else "", e.level]
		if e.errand != "":
			line = "%s %s%s" % [e.activity, e.errand, (" #%d" % (world.spot_queue(e.errand).find(e.id) + 1)) if e.booked >= 0 else ""]
		b.debug_line = line
		var tg = world.groups.get(e.group)
		if tg != null:
			var focus = world.entities.get(int(tg["focus"]))
			b.debug_team_line = "team %d %s, focus %s%s" % [int(tg["id"]), str(tg["intent"]), focus.display_name if focus != null else "none", ", waiting" if bool(tg["hold"]) else ""]


## The sparse body of a creature or player as nobody in particular sees it (what `Wire.to_sparse(_body(e, false), Body)` makes, with
## `townsfolk` set), made directly: no Body object and no walk over all its fields. Generated from Body's public fields in their order;
## `test_sparse_body_direct` holds it to the generic path (bytes of the block equal) for every kind of body.
func _sparse_other(e) -> Dictionary:
	var d := {}
	if e.id != 0:
		d["id"] = e.id
	if e.kind != "npc":
		d["kind"] = e.kind
	if e.template != "":
		d["template"] = e.template
	if e.class_id != "":
		d["class_id"] = e.class_id
	if e.race_id != "":
		d["race_id"] = e.race_id
	if e.display_name != "":
		d["display_name"] = e.display_name
	if e.gender != "male":
		d["gender"] = e.gender
	if e.head != 0:
		d["head"] = e.head
	if e.side != "":
		d["side"] = e.side
	if e.group != -1:
		d["group"] = e.group
	if e.army != "":
		d["army"] = e.army
	if e.rank != 0:
		d["rank"] = e.rank
	if e.color != "ffffff":
		d["color"] = e.color
	if e.tint != "":
		d["tint"] = e.tint
	if e.pos != Vector2i.ZERO:
		d["pos"] = e.pos
	if e.prev_pos != Vector2i.ZERO:
		d["prev_pos"] = e.prev_pos
	if e.heading != Vector2i(0, 1):
		d["heading"] = e.heading
	if e.hp != 1:
		d["hp"] = e.hp
	if e.max_hp != 1:
		d["max_hp"] = e.max_hp
	if e.level != 1:
		d["level"] = e.level
	if e.alive != true:
		d["alive"] = e.alive
	if e.ghost != false:
		d["ghost"] = e.ghost
	if e.hidden != false:
		d["hidden"] = e.hidden
	if e.hostile != false:
		d["hostile"] = e.hostile
	if e.sailing != false:
		d["sailing"] = e.sailing
	if e.mounted != "":
		d["mounted"] = e.mounted
	if e.meditating != false:
		d["meditating"] = e.meditating
	if e.carrying != "":
		d["carrying"] = e.carrying
	if e.activity != "":
		d["activity"] = e.activity
	if e.errand != "":
		d["errand"] = e.errand
	if e.booked != -1:
		d["booked"] = e.booked
	if e.moved_tick != -1000:
		d["moved_tick"] = e.moved_tick
	if e.move_delay != 6:
		d["move_delay"] = e.move_delay
	if e.target_id != -1:
		d["target_id"] = e.target_id
	if e.zone != "":
		d["zone"] = e.zone
	if e.cast_at != 0:
		d["cast_at"] = e.cast_at
	if e.gate_at != 0:
		d["gate_at"] = e.gate_at
	if e.claimed_by != -1:
		d["claimed_by"] = e.claimed_by
	if e.rich != false:
		d["rich"] = e.rich
	if not e.next_blow.is_empty():
		d["next_blow"] = e.next_blow.duplicate(true)
	if not e.reputation.is_empty():
		d["reputation"] = e.reputation.duplicate(true)
	if not e.equipment.is_empty():
		d["equipment"] = e.equipment.duplicate(true)
	if not e.threat.is_empty():
		var th := {}
		for id in e.threat:
			th[id] = true
		d["threat"] = th
	if not e.effects.is_empty():
		var fx := {}
		for name in e.effects:
			fx[name] = world.effect_left(e, name)
		d["effects"] = fx
	var cd := {}
	for which in ["move", "attack", "cast", "item"]:
		cd[which] = world.cooldown_left(e, which)
	if cd != {"move": 0, "attack": 0, "cast": 0, "item": 0}:
		d["cooldown"] = cd
	if world.is_townsfolk(e):
		d["townsfolk"] = true
	return d


func _body(e, mine: bool):
	var b := Body.new()
	b.id = e.id
	b.kind = e.kind
	b.template = e.template
	b.class_id = e.class_id
	b.race_id = e.race_id
	b.display_name = e.display_name
	b.gender = e.gender
	b.head = e.head
	b.side = e.side
	b.group = e.group
	b.army = e.army
	b.rank = e.rank
	b.color = e.color
	b.tint = e.tint
	b.pos = e.pos
	b.prev_pos = e.prev_pos
	b.heading = e.heading
	b.hp = e.hp
	b.max_hp = e.max_hp
	b.level = e.level
	b.alive = e.alive
	b.ghost = e.ghost
	b.hidden = e.hidden
	b.hostile = e.hostile
	b.sailing = e.sailing
	b.mounted = e.mounted
	b.meditating = e.meditating
	b.carrying = e.carrying
	b.activity = e.activity
	b.errand = e.errand
	b.booked = e.booked
	b.moved_tick = e.moved_tick
	b.move_delay = e.move_delay
	b.target_id = e.target_id
	b.zone = e.zone
	b.cast_at = e.cast_at
	b.next_blow = e.next_blow.duplicate(true)
	b.gate_at = e.gate_at
	b.claimed_by = e.claimed_by
	b.rich = e.rich
	b.reputation = e.reputation.duplicate()
	for id in e.threat:
		b.threat[id] = true
	b.equipment = e.equipment.duplicate()
	for which in b.cooldown:
		b.cooldown[which] = world.cooldown_left(e, which)
	for name in e.effects:
		b.effects[name] = world.effect_left(e, name)
	if mine:
		b.private = true
		b.mana = e.mana
		b.max_mana = e.max_mana
		b.sta = e.sta
		b.max_sta = e.max_sta
		b.xp = e.xp
		b.gold = e.gold
		b.min_hit = e.min_hit
		b.max_hit = e.max_hit
		b.armor = e.armor
		b.hp_gain = e.hp_gain
		b.mana_gain = e.mana_gain
		b.attrs = e.attrs.duplicate()
		b.skills = e.skills.duplicate()
		b.inventory = e.inventory.duplicate()
		b.bank = e.bank.duplicate()
		b.bank_gold = e.bank_gold
		b.hotbar = e.hotbar.duplicate(true)
		b.learned = e.learned.duplicate()
		b.grandfathered = e.grandfathered.duplicate()
		b.skill_base = e.skill_base.duplicate()
		b.worn_applied = e.worn_applied.duplicate()
		b.bestiary = e.bestiary.duplicate(true)
		b.army_kills = e.army_kills
		b.ember_kills = e.ember_kills
		b.quests = e.quests.duplicate(true)
		b.home_zone = e.home_zone
		b.origin = e.origin
		b.pardon_left = e.pardon_left
		b.former_side = e.former_side
		b.safe_mode = e.safe_mode
		b.newcomer = e.newcomer
		b.spell_ready = e.spell_ready.duplicate()
	return b
