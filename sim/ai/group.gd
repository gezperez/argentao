extends RefCounted
## Teams (docs/AI.md 4, step T1): a record on the world that finds its
## members in any zone. w.groups holds them by id:
##   {"id", "kind": "team", "leader", "members" (leader first), "intent",
##    "focus", "anchor": [x, y], "anchor_zone", "hold", "formed"}
## and each member's e.group is the team's id (-1: none). The player always
## leads a team it is in. Never preload sim/world.gd here.

const Data = preload("res://sim/data.gd")
const Memory = preload("res://sim/ai/memory.gd")

## The level term of "Team up": 1 within LEVEL_FULL levels, falling to 0 at
## LEVEL_NONE.
const LEVEL_FULL := 3
const LEVEL_NONE := 10
## How long a leader may be gone, or in ground far from a member's level,
## before the member leaves (5 minutes, 60 seconds), and how far from its
## level that ground is.
const GONE_TICKS := 5 * 60 * 20
const BAND_TICKS := 60 * 20
const BAND_GAP := 8
## A member who remembers its leader below this leaves.
const MEMORY_LEAVE := -40
## Under this much session left, it will not join (10 minutes).
const LEAVING_TICKS := 10 * 60 * 20
## Invitations (T3): asking anyone at most this often (3 minutes), the same
## one at most this often (10 minutes); how far and how many levels apart;
## how long the player has to answer (10 seconds); how calm the player must
## have been (5 seconds) for an invitation to show.
const ASK_EVERY_TICKS := 3 * 60 * 20
const ASK_AGAIN_TICKS := 10 * 60 * 20
const ASK_RANGE := 8
const ASK_LEVELS := 5
const INVITE_TICKS := 200
const INVITE_CALM := 100
## Remembered at least this well, or it asks only if very sociable.
const ASK_LIKED := 10
const ASK_ANYONE := 0.85

## How recent a leader's blow must be to set the team's focus.
const FOCUS_HIT_TICKS := 100


## Concord with Concord; the Ember Host with the Ember Host; renegades
## (side "unsworn") with renegades and with the Host (owner, 2026-11-30).
static func team_side(side: String) -> String:
	return "concord" if side == "concord" else "ash"


static func can_team(w, a, b) -> bool:
	return a != null and b != null and a != b and w.is_character(a) and w.is_character(b) \
			and team_side(a.side) == team_side(b.side)


static func mates(a, b) -> bool:
	return a != null and b != null and a.group >= 0 and a.group == b.group


## A new team of two led by `leader`; its id.
static func form(w, leader, member) -> int:
	var gid: int = w._next_group
	w._next_group += 1
	w.groups[gid] = {
		"id": gid, "kind": "team", "leader": leader.id, "members": [leader.id, member.id],
		"intent": "hunt", "focus": -1, "anchor": [leader.pos.x, leader.pos.y],
		"anchor_zone": w.zone_of(leader.id), "hold": false, "formed": w.tick,
	}
	leader.group = gid
	member.group = gid
	_joined(member)
	_told_join(w, w.groups[gid], member)
	return gid


## Adds `e` to the team; false when it is full or `e` may not team with
## its leader.
static func join(w, gid: int, e) -> bool:
	var g = w.groups.get(gid)
	if g == null or g["members"].size() >= Data.TEAM_MAX or e.group >= 0:
		return false
	if not can_team(w, w.body_by_id(int(g["leader"])), e):
		return false
	g["members"].append(e.id)
	e.group = gid
	_joined(e)
	_told_join(w, g, e)
	return true


## "<Name> joins you." for the player's team (T5, the Talk filter).
static func _told_join(w, g: Dictionary, e) -> void:
	if w.player != null and e != w.player and g["members"].has(w.player.id):
		w._emit("talk", {"text": "%s joins you." % e.display_name})


static func _joined(e) -> void:
	e.mind.erase("band_since")
	e.mind.erase("gone_since")


## Takes `e` out of its team, saying why when the player is in it
## ("team_leave_<why>"). A team left with one member is disbanded; a team
## that loses its leader is led by the next member (the player first).
static func leave(w, e, why: String) -> void:
	var g = w.groups.get(e.group)
	e.group = -1
	e.mind.erase("band_since")
	e.mind.erase("gone_since")
	if g == null:
		return
	var with_player: bool = w.player != null and g["members"].has(w.player.id)
	g["members"].erase(e.id)
	if with_player and e.kind == "adventurer":
		# "<Name> leaves: <why, in its words>." (T5)
		var lines: Array = Data.SPEECH.get("team_leave_" + why, [])
		if not lines.is_empty():
			var line: String = str(lines[absi(hash("%s|%s" % [e.display_name, why])) % lines.size()])
			w._emit("talk", {"text": "%s leaves: %s" % [e.display_name, line], "pos": e.pos, "id": e.id})
	# Left in another zone than where it logged in: it goes home to log out
	# there, so it does not live on where the team took it (T1).
	if e.kind == "adventurer" and e.mind.has("from") and why != "session":
		if str(e.mind["from"].get("zone", "")) != w.zone_of(e.id):
			e.session_end = w.tick
			e.mind["go_home"] = true
	if g["members"].size() <= 1:
		for id in g["members"]:
			var m = w.body_by_id(int(id))
			if m != null:
				m.group = -1
		w.groups.erase(int(g["id"]))
		return
	if int(g["leader"]) == e.id:
		var next: int = int(g["members"][0])
		if w.player != null and g["members"].has(w.player.id):
			next = w.player.id
		g["leader"] = next


## The leader's body, in any zone, or null.
static func leader_of(w, e):
	var g = w.groups.get(e.group)
	if g == null:
		return null
	return w.body_by_id(int(g["leader"]))


## A line the player must hear: not through World.speak (silent for 20
## seconds after the speaker's last line). The line is picked by name and
## situation, without dice.
static func say(w, e, situation: String) -> void:
	var lines: Array = Data.SPEECH.get(situation, [])
	if lines.is_empty():
		return
	var line: String = str(lines[absi(hash("%s|%s" % [e.display_name, situation])) % lines.size()])
	w._emit("talk", {"text": "%s: %s" % [e.display_name, line], "pos": e.pos, "id": e.id})


# --- asking -----------------------------------------------------------------------

## Whether `them` would join `asker` now, with the term that held it back:
## {"score", "reason"}. No dice: the same state gives the same answer.
static func willing(w, asker, them) -> Dictionary:
	if not can_team(w, asker, them):
		return {"score": 0.0, "reason": "side"}
	if them.group >= 0:
		return {"score": 0.0, "reason": "taken"}
	var mine = w.groups.get(asker.group)
	if mine != null and mine["members"].size() >= Data.TEAM_MAX:
		return {"score": 0.0, "reason": "full"}
	if them.activity in ["flee", "town"]:
		return {"score": 0.0, "reason": "busy"}
	if them.session_end >= 0 and them.session_end - w.tick < LEAVING_TICKS:
		return {"score": 0.0, "reason": "leaving"}
	var gap: int = absi(asker.level - them.level)
	var level_term: float = clampf(float(LEVEL_NONE - gap) / float(LEVEL_NONE - LEVEL_FULL), 0.0, 1.0)
	var memory_term: float = clampf(1.0 + float(Memory.value(them, asker.id)) / 100.0, 0.0, 2.0)
	var sociable: float = them.sociable
	var reason := "sociable"
	var low: float = sociable
	if level_term < low:
		reason = "level"
		low = level_term
	if memory_term < low:
		reason = "memory"
	return {"score": sociable * level_term * memory_term, "reason": reason}


## `asker` asks `them` to team up: forms or joins on yes, and `them` says
## its answer either way. True on yes.
static func ask(w, asker, them) -> bool:
	var answer: Dictionary = willing(w, asker, them)
	if float(answer["score"]) < Data.TEAM_ACCEPT:
		say(w, them, "team_no_" + str(answer["reason"]))
		return false
	var ok := false
	if asker.group >= 0:
		ok = join(w, asker.group, them)
	else:
		form(w, asker, them)
		ok = true
	if ok:
		say(w, them, "team_yes")
	return ok


# --- they ask (T3) ------------------------------------------------------------

## The one `e` would ask: the nearest character within ASK_RANGE it may team
## with, within ASK_LEVELS levels, not fighting nor on a town errand, alone
## or leading a team with room; remembered at ASK_LIKED or more (anyone when
## `e` is very sociable); not asked by `e` in ASK_AGAIN_TICKS. Null if none.
## `near`: the characters within ASK_RANGE (Senses.near; this file cannot
## preload senses.gd, which preloads it). Ties: the lower id.
static func invitee(w, e, near: Array):
	var asked: Dictionary = e.mind.get("asked", {})
	var best = null
	for c in near:
		if c == e or not c.alive or c.ghost or not can_team(w, e, c):
			continue
		if absi(c.level - e.level) > ASK_LEVELS or c.activity in ["fight", "flee", "town"]:
			continue
		if w.tick - c.last_fight < INVITE_CALM:
			continue
		if c.group >= 0:
			var g = w.groups.get(c.group)
			if g == null or int(g["leader"]) != c.id or g["members"].size() >= Data.TEAM_MAX:
				continue
		if Memory.value(e, c.id) < ASK_LIKED and e.sociable < ASK_ANYONE:
			continue
		if asked.has(str(c.id)) and w.tick - int(asked[str(c.id)]) < ASK_AGAIN_TICKS:
			continue
		var d: int = w.distance(c.pos, e.pos)
		if best == null or d < w.distance(best.pos, e.pos) or (d == w.distance(best.pos, e.pos) and c.id < best.id):
			best = c
	return best


# --- the team's blackboard ----------------------------------------------------------

## Refreshes the anchor (the leader's tile and zone) and the focus: the
## leader's target if alive and in its zone; else what the leader hit in
## the last FOCUS_HIT_TICKS; else the nearest creature on a member; else
## -1. Called with the leader's zone in use.
static func update(w, g: Dictionary) -> void:
	var leader = w.body_by_id(int(g["leader"]))
	if leader == null:
		return
	g["anchor"] = [leader.pos.x, leader.pos.y]
	g["anchor_zone"] = w.map.name
	var focus := -1
	var t = w.entities.get(leader.target_id) if leader.target_id >= 0 else null
	if t != null and t.alive:
		focus = t.id
	if focus < 0 and leader.last_hit >= 0 and w.tick - leader.last_hit_tick <= FOCUS_HIT_TICKS:
		var h = w.entities.get(leader.last_hit)
		if h != null and h.alive:
			focus = h.id
	if focus < 0:
		var best = null
		for id in w.entities:
			var c = w.entities[id]
			if c.kind == "npc" and c.alive and c.target_id >= 0 and g["members"].has(c.target_id):
				if best == null or w.distance(c.pos, leader.pos) < w.distance(best.pos, leader.pos) \
						or (w.distance(c.pos, leader.pos) == w.distance(best.pos, leader.pos) and c.id < best.id):
					best = c
		if best != null:
			focus = best.id
	g["focus"] = focus


## The team's focus as of now, for a member deciding in the leader's zone:
## the leader's target or fresh blow at once (so a member does not wait for
## the next update), else what the last update found.
static func focus_now(w, g: Dictionary) -> int:
	var leader = w.body_by_id(int(g["leader"]))
	if leader != null and w.zone_of(leader.id) == w.map.name:
		var t = w.entities.get(leader.target_id) if leader.target_id >= 0 else null
		if t != null and t.alive:
			return t.id
		if leader.last_hit >= 0 and w.tick - leader.last_hit_tick <= FOCUS_HIT_TICKS:
			var h = w.entities.get(leader.last_hit)
			if h != null and h.alive:
				return h.id
	return int(g["focus"])


## Where member `e` should stand: behind the leader by its number, or the
## free tile nearest that. (-1, -1) for the leader or one not in a team.
static func slot(w, e) -> Vector2i:
	var g = w.groups.get(e.group)
	if g == null or int(g["leader"]) == e.id:
		return Vector2i(-1, -1)
	var leader = w.body_by_id(int(g["leader"]))
	var anchor := Vector2i(int(g["anchor"][0]), int(g["anchor"][1]))
	var h := Vector2i(0, 1)
	if leader != null and leader.heading != Vector2i.ZERO:
		h = leader.heading
	var p := Vector2i(-h.y, h.x)
	var offsets: Array = [-h - p, -h + p, -2 * h]
	var k: int = 0
	for id in g["members"]:
		if int(id) == int(g["leader"]):
			continue
		if int(id) == e.id:
			break
		k += 1
	var tile: Vector2i = anchor + offsets[mini(k, offsets.size() - 1)]
	if not w.is_walkable(tile) or (w.occupancy.has(tile) and w.occupancy[tile] != e.id):
		var free: Vector2i = w._free_near(tile)
		if free.x >= 0:
			tile = free
	return tile


# --- leaving by itself ------------------------------------------------------------

## A member's reasons to leave, checked at each of its decisions (T1).
## True when it left.
static func check_leave(w, e) -> bool:
	var g = w.groups.get(e.group)
	if g == null:
		e.group = -1
		return true
	if int(g["leader"]) == e.id:
		return false
	var leader = w.body_by_id(int(g["leader"]))
	if leader == null or not leader.alive:
		var since: int = int(e.mind.get("gone_since", w.tick))
		e.mind["gone_since"] = since
		if w.tick - since >= GONE_TICKS:
			leave(w, e, "gone")
			return true
		return false
	e.mind.erase("gone_since")
	if not can_team(w, leader, e):
		leave(w, e, "side")
		return true
	if Memory.value(e, leader.id) < MEMORY_LEAVE:
		leave(w, e, "memory")
		return true
	var there = w.zones[w.zone_of(leader.id)]["map"]
	# A map with no level band (0, 0) is nobody's wrong ground.
	if there.levels != Vector2i.ZERO and (e.level < there.levels.x - BAND_GAP or e.level > there.levels.y + BAND_GAP):
		var since_b: int = int(e.mind.get("band_since", w.tick))
		e.mind["band_since"] = since_b
		if w.tick - since_b >= BAND_TICKS:
			leave(w, e, "band")
			return true
	else:
		e.mind.erase("band_since")
	return false
