extends RefCounted
## Teams (docs/AI.md 4, step T1): a record on the world that finds its
## members in any zone. w.groups holds them by id:
##   {"id", "kind": "team", "leader", "members" (leader first), "intent",
##    "focus", "anchor": [x, y], "anchor_zone", "hold", "formed"}
## and each member's e.group is the team's id (-1: none). The player always
## leads a team it is in. Never preload sim/world.gd here.

const Data = preload("res://sim/data.gd")
const Combat = preload("res://sim/combat.gd")
const Memory = preload("res://sim/ai/memory.gd")
const Towns = preload("res://sim/towns.gd")
const Recorder = preload("res://sim/recorder.gd")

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
## The health share under which a member is hurt (Profiles.REST_BELOW; this
## file cannot preload profiles.gd's users, so the number is kept here too:
## test_team_roles checks they are equal).
const REST_BELOW := 0.6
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

## A mender heals a teammate under this share of health first (T4).
const WARD_BELOW := 0.6
## Team life (T4): the leader still this long and hurt members sit; a short
## member says so at most this often, and goes to town alone after this
## long; after the player dies, members guard the bag this long.
const STILL_TICKS := 40
const POTIONS_SAY_TICKS := 5 * 60 * 20
const POTIONS_ALONE_TICKS := 2 * 60 * 20
const GUARD_TICKS := 60 * 20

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
	if not Recorder.on:
		return _form(w, leader, member)
	var input := {"tick": w.tick, "next": w._next_group, "leader": Recorder.grp_body(leader), "member": Recorder.grp_body(member), "zone": w.zone_of(leader.id),
		"players": Recorder.grp_players(w, [leader.id, member.id])}
	Recorder.grp_begin(w)
	var gid: int = _form(w, leader, member)
	Recorder.grp_line("form", w, input, "gid=%d;team=%s;groups=%d,%d;next=%d" % [gid, Recorder.grp_team(w.groups[gid]), leader.group, member.group, w._next_group])
	return gid

static func _form(w, leader, member) -> int:
	# Bodies of a team change: their zones are saved again (S7c).
	w.touched(leader)
	w.touched(member)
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
	if not Recorder.on:
		return _join(w, gid, e)
	var g0 = w.groups.get(gid)
	var ids := [e.id]
	if g0 != null:
		ids.append_array(g0["members"])
	var lead = w.body_by_id(int(g0["leader"])) if g0 != null else null
	var input := {"k": Recorder.grp_k(), "gid": gid, "tick": w.tick, "team": Recorder.grp_team(g0), "leader": Recorder.grp_body(lead) if lead != null else null,
		"e": Recorder.grp_body(e), "players": Recorder.grp_players(w, ids)}
	Recorder.grp_begin(w)
	var ok: bool = _join(w, gid, e)
	Recorder.grp_line("join", w, input, "ok=%d;team=%s;group=%d" % [1 if ok else 0, Recorder.grp_team(w.groups.get(gid)), e.group])
	return ok

static func _join(w, gid: int, e) -> bool:
	w.touched(e)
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


## The players in a team, in order of id (SERVER SV2).
static func players_in(w, g) -> Array:
	var out: Array = []
	if g == null:
		return out
	var ids: Array = w.players.keys()
	ids.sort()
	for id in ids:
		if g["members"].has(id):
			out.append(w.players[id])
	return out


## "<Name> joins you." for each player of the team (T5, the Talk filter).
static func _told_join(w, g: Dictionary, e) -> void:
	for pl in players_in(w, g):
		if pl != e:
			Recorder.grp_react(w, "emit_join", [pl.id, e.id])
			w._emit("talk", {"text": "%s joins you." % e.display_name, "to_player": pl.id})


static func _joined(e) -> void:
	e.mind.erase("band_since")
	e.mind.erase("gone_since")


## Takes `e` out of its team, saying why when the player is in it
## ("team_leave_<why>"). A team left with one member is disbanded; a team
## that loses its leader is led by the next member (the player first).
static func leave(w, e, why: String) -> void:
	if not Recorder.on:
		_leave(w, e, why)
		return
	var g0 = w.groups.get(e.group)
	var players := []
	var found := []
	if g0 != null:
		for pl in players_in(w, g0):
			players.append(pl.id)
		for id in g0["members"]:
			found.append(w.body_by_id(int(id)) != null)
	var input := {"tick": w.tick, "e": Recorder.grp_body(e), "why": why, "go_home": e.mind.get("go_home", false), "from_zone": e.mind["from"].get("zone", "") if e.mind.has("from") else null,
		"zone_now": w.zone_of(e.id), "has_line": not Data.SPEECH.get("team_leave_" + why, []).is_empty(),
		"team": null if g0 == null else {"id": int(g0["id"]), "leader": int(g0["leader"]), "members": g0["members"].duplicate()},
		"players": players, "found": found}
	Recorder.grp_begin(w)
	_leave(w, e, why)
	var after = w.groups.get(int(g0["id"])) if g0 != null else null
	Recorder.grp_line("leave", w, input, "%s/%d,%d,%d" % ["-" if after == null else "%d:%s" % [int(after["leader"]), ",".join(PackedStringArray(after["members"].map(func(m): return str(m)))) ],
			e.group, e.session_end, 1 if e.mind.get("go_home", false) else 0])


static func _leave(w, e, why: String) -> void:
	w.touched(e)
	var g = w.groups.get(e.group)
	e.group = -1
	e.mind.erase("band_since")
	e.mind.erase("gone_since")
	if g == null:
		return
	var team_players: Array = players_in(w, g)
	g["members"].erase(e.id)
	if not team_players.is_empty() and e.kind == "adventurer":
		# "<Name> leaves: <why, in its words>." (T5)
		var lines: Array = Data.SPEECH.get("team_leave_" + why, [])
		if not lines.is_empty():
			var line: String = str(lines[absi(hash("%s|%s" % [e.display_name, why])) % lines.size()])
			for pl in team_players:
				Recorder.grp_react(w, "emit_leave", [pl.id, why])
				w._emit("talk", {"text": "%s leaves: %s" % [e.display_name, line], "pos": e.pos, "id": e.id, "to_player": pl.id})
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
		var team_pl: Array = players_in(w, g)
		if not team_pl.is_empty():
			next = team_pl[0].id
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
	if not Recorder.on:
		_say(w, e, situation)
		return
	var g0 = w.groups.get(e.group)
	var input := {"e": e.id, "situation": situation, "has_lines": not Data.SPEECH.get(situation, []).is_empty(), "players": Recorder.grp_players(w, g0["members"] if g0 != null else [])}
	Recorder.grp_begin(w)
	_say(w, e, situation)
	Recorder.grp_line("say", w, input, "")

static func _say(w, e, situation: String) -> void:
	var lines: Array = Data.SPEECH.get(situation, [])
	if lines.is_empty():
		return
	var line: String = str(lines[absi(hash("%s|%s" % [e.display_name, situation])) % lines.size()])
	var g = w.groups.get(e.group)
	var mine: Array = players_in(w, g)
	if mine.is_empty():
		Recorder.grp_react(w, "emit_say", [-1, e.id, situation])
		w._emit("talk", {"text": "%s: %s" % [e.display_name, line], "pos": e.pos, "id": e.id})
	else:
		for pl in mine:
			Recorder.grp_react(w, "emit_say", [pl.id, e.id, situation])
			w._emit("talk", {"text": "%s: %s" % [e.display_name, line], "pos": e.pos, "id": e.id, "to_player": pl.id})


# --- asking -----------------------------------------------------------------------

## Whether `them` would join `asker` now, with the term that held it back:
## {"score", "reason"}. No dice: the same state gives the same answer.
static func willing(w, asker, them) -> Dictionary:
	if not Recorder.on:
		return _willing(w, asker, them)
	var mine = w.groups.get(asker.group)
	var input := {"k": Recorder.grp_k(), "tick": w.tick, "asker": Recorder.grp_body(asker), "them": Recorder.grp_body(them), "asker_team": mine["members"].size() if mine != null else -1}
	Recorder.grp_begin(w)
	var r: Dictionary = _willing(w, asker, them)
	Recorder.grp_line("willing", w, input, "%d,%s" % [Recorder._bits(float(r["score"])), r["reason"]])
	return r


static func _willing(w, asker, them) -> Dictionary:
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
	if not Recorder.on:
		return _ask(w, asker, them)
	var input := {"k": Recorder.grp_k(), "asker": asker.id, "them": them.id, "asker_group": asker.group}
	Recorder.grp_begin(w)
	var ok: bool = _ask(w, asker, them)
	Recorder.grp_line("ask", w, input, "1" if ok else "0")
	return ok


static func _ask(w, asker, them) -> bool:
	var answer: Dictionary = willing(w, asker, them)
	Recorder.grp_react(w, "answer", [], "%d,%s" % [Recorder._bits(float(answer["score"])), str(answer["reason"])])
	if float(answer["score"]) < Data.TEAM_ACCEPT:
		var b0: int = w.rng.state
		say(w, them, "team_no_" + str(answer["reason"]))
		Recorder.grp_react(w, "say", [them.id, "team_no_" + str(answer["reason"])], "", b0)
		return false
	var ok := false
	var b: int = w.rng.state
	if asker.group >= 0:
		ok = join(w, asker.group, them)
		Recorder.grp_react(w, "join", [asker.group, them.id], "1" if ok else "0", b)
	else:
		var gid: int = form(w, asker, them)
		Recorder.grp_react(w, "form", [asker.id, them.id], str(gid), b)
		ok = true
	if ok:
		b = w.rng.state
		say(w, them, "team_yes")
		Recorder.grp_react(w, "say", [them.id, "team_yes"], "", b)
	return ok


# --- roles and team life (T4) ------------------------------------------------------

## Short of potions or carrying a full bag, with a town here that serves it
## (the town option's test; here so the team's intent can use it too).
static func needs_town(w, e) -> bool:
	if w.map.town == "" or w.enemy_town(e) or not Towns.town_spots(w).has("merchant"):
		return false
	var full: bool = e.inventory.size() >= Data.MAX_STACKS - 3
	var price: int = Combat.buy_price(e, "red_potion")
	return (short_of_potions(e) and e.gold >= price * 3) or full


## Fewer red potions than a third of its kit (at least 2).
static func short_of_potions(e) -> bool:
	return int(e.inventory.get("red_potion", 0)) < maxi(2, int(e.kit.get("red", 6)) / 3)


## A line from a teammate: to your console when you are in its team, else a
## bubble (World.speak) so others' teams do not fill your console.
static func tell(w, e, situation: String) -> void:
	var before: int = w.rng.state
	var g = w.groups.get(e.group)
	if g != null and not players_in(w, g).is_empty():
		say(w, e, situation)
	else:
		w.speak(e, situation)
	Recorder.grp_react(w, "tell", [situation], "", before)


## What a member notes for itself at each decision (T4): it says it is
## ready when a team rest has put it back above REST_UNTIL; short of potions
## in the field, it says so (once in 5 minutes) and starts counting the two
## minutes after which it goes to town alone.
static func member_notes(w, e, rest_until: float) -> void:
	if not Recorder.on:
		_member_notes(w, e, rest_until)
		return
	var input := {"k": Recorder.grp_k(), "tick": w.tick, "rest_until": Recorder._bits(rest_until), "hp": e.hp, "max_hp": e.max_hp,
		"team_resting": e.mind.get("team_resting", false), "short_since": e.mind.get("short_since"), "potions_said": e.mind.get("potions_said"),
		"red": int(e.inventory.get("red_potion", 0)), "kit_red": int(e.kit.get("red", 6)), "safe": w.map.is_safe(e.pos)}
	Recorder.grp_begin(w)
	_member_notes(w, e, rest_until)
	Recorder.grp_line("member_notes", w, input, "%d,%s,%s" % [1 if e.mind.get("team_resting", false) else 0, str(e.mind.get("short_since", "-")), str(e.mind.get("potions_said", "-"))])


static func _member_notes(w, e, rest_until: float) -> void:
	if e.mind.get("team_resting", false) and e.hp >= e.max_hp * rest_until:
		e.mind.erase("team_resting")
		tell(w, e, "team_ready")
	if short_of_potions(e) and not w.map.is_safe(e.pos):
		if not e.mind.has("short_since"):
			e.mind["short_since"] = w.tick
		if w.tick - int(e.mind.get("potions_said", -POTIONS_SAY_TICKS)) >= POTIONS_SAY_TICKS:
			e.mind["potions_said"] = w.tick
			tell(w, e, "team_potions")
	elif not short_of_potions(e):
		e.mind.erase("short_since")


## When the player dies in a team: its members guard the bag for a minute,
## then wait at the nearest safe ground of the zone (T4).
static func leader_died(w, leader) -> void:
	if not Recorder.on:
		_leader_died(w, leader)
		return
	var r: Rect2i = w.map.safe_rect
	var input := {"k": Recorder.grp_k(), "tick": w.tick, "team": w.groups.has(leader.group), "x": leader.pos.x, "y": leader.pos.y, "rect": [r.position.x, r.position.y, r.size.x, r.size.y], "zone": w.map.name}
	Recorder.grp_begin(w)
	_leader_died(w, leader)
	var g = w.groups.get(leader.group)
	var gd = g["guard"] if g != null else null
	Recorder.grp_line("leader_died", w, input, "-" if gd == null else "%d,%d,%d,%d,%d,%s" % [int(gd["at"][0]), int(gd["at"][1]), int(gd["safe"][0]), int(gd["safe"][1]), int(gd["until"]), str(gd["zone"])])

static func _leader_died(w, leader) -> void:
	var g = w.groups.get(leader.group)
	if g == null:
		return
	var safe: Vector2i = leader.pos
	var r: Rect2i = w.map.safe_rect
	if r.size.x > 0 and r.size.y > 0:
		var near := Vector2i(clampi(leader.pos.x, r.position.x, r.end.x - 1), clampi(leader.pos.y, r.position.y, r.end.y - 1))
		var free: Vector2i = w._free_near(near)
		Recorder.grp_react(w, "free_near", [near.x, near.y], "%d/%d" % [free.x, free.y])
		safe = free if free.x >= 0 else near
	g["guard"] = {"at": [leader.pos.x, leader.pos.y], "safe": [safe.x, safe.y], "until": w.tick + GUARD_TICKS, "zone": w.map.name}


## The team's intent, written by an AI leader (T4): "rest" when a member is
## under REST_BELOW and none is fighting; "resupply" when half of them need
## a town; else "hunt". A team the player leads keeps "hunt": you decide.
static func team_intent(w, g: Dictionary, leader, rest_below: float) -> String:
	if not Recorder.on:
		return _team_intent(w, g, leader, rest_below)
	var input: Dictionary = intent_input(w, g, leader, rest_below)
	Recorder.grp_begin(w)
	var intent: String = _team_intent(w, g, leader, rest_below)
	Recorder.grp_line("team_intent", w, input, intent)
	return intent


## What the intent reads: the leader's kind and each member's state.
static func intent_input(w, g: Dictionary, leader, rest_below: float) -> Dictionary:
	var members := []
	for id in g["members"]:
		var m = w.entities.get(int(id))
		if m == null or not m.alive:
			members.append({"here": m != null, "alive": false})
		else:
			members.append({"here": true, "alive": true, "activity": m.activity, "hp": m.hp, "max_hp": m.max_hp, "needs_town": needs_town(w, m)})
	return {"leader_kind": leader.kind, "rest_below": Recorder._bits(rest_below), "members": members}


static func _team_intent(w, g: Dictionary, leader, rest_below: float) -> String:
	if leader.kind == "player":
		return "hunt"
	var hurt := false
	var fighting := false
	var needy := 0
	var here := 0
	for id in g["members"]:
		var m = w.entities.get(int(id))
		if m == null or not m.alive:
			continue
		here += 1
		if m.activity == "fight":
			fighting = true
		if m.hp < m.max_hp * rest_below:
			hurt = true
		if needs_town(w, m):
			needy += 1
	if hurt and not fighting:
		return "rest"
	if here > 0 and needy * 2 >= here:
		return "resupply"
	return "hunt"


# --- roles (T4) ------------------------------------------------------------------

## A character's place in a team, from its class: "front", "back", "mender".
static func role(e) -> String:
	return str(Data.CLASSES.get(e.class_id, {}).get("role", "front"))


## For a back member fighting `t` in the player's zone: how far the nearest
## front teammate here is from `t`, or -1 (not in a team, not back, no front
## teammate here, or another zone: there the old rule holds, docs/AI.md A7).
static func front_distance(w, e, t) -> int:
	var g = w.groups.get(e.group)
	if g == null or role(e) != "back" or not w._zone_has_player(w.map.name):
		return -1
	var best := -1
	for id in g["members"]:
		var m = w.entities.get(int(id))
		if m == null or m == e or not m.alive or role(m) != "front":
			continue
		var d: int = w.distance(m.pos, t.pos)
		if best < 0 or d < best:
			best = d
	return best


## The teammate here a mender heals first: under 60% health, in reach and
## sight, the lowest share of health (then nearer, then lower id). Null if
## none.
static func ward_of(w, e, reach: int):
	if not Recorder.on:
		return _ward_of(w, e, reach)
	var g0 = w.groups.get(e.group)
	var members := []
	if g0 != null:
		for id in g0["members"]:
			var m = w.entities.get(int(id))
			if m == null:
				members.append(null)
			else:
				var d: int = w.distance(m.pos, e.pos)
				members.append({"id": m.id, "hp": m.hp, "max_hp": m.max_hp, "alive": m.alive, "ghost": m.ghost, "dist": d, "los": d <= reach and w.has_los(e.pos, m.pos)})
	var input := {"id": e.id, "reach": reach, "ward_below": Recorder._bits(WARD_BELOW), "team": g0 != null, "members": members}
	Recorder.grp_begin(w)
	var best = _ward_of(w, e, reach)
	Recorder.grp_line("ward_of", w, input, str(best.id if best != null else -1))
	return best


static func _ward_of(w, e, reach: int):
	var g = w.groups.get(e.group)
	if g == null:
		return null
	var best = null
	var best_share := 2.0
	for id in g["members"]:
		var m = w.entities.get(int(id))
		if m == null or m == e or not m.alive or m.ghost or w.distance(m.pos, e.pos) > reach:
			continue
		var share: float = float(m.hp) / float(maxi(1, m.max_hp))
		if share >= WARD_BELOW or not w.has_los(e.pos, m.pos):
			continue
		if best == null or share < best_share or (share == best_share and (w.distance(m.pos, e.pos) < w.distance(best.pos, e.pos) \
				or (w.distance(m.pos, e.pos) == w.distance(best.pos, e.pos) and m.id < best.id))):
			best = m
			best_share = share
	return best


# --- they ask (T3) ------------------------------------------------------------

## The one `e` would ask: the nearest character within ASK_RANGE it may team
## with, within ASK_LEVELS levels, not fighting nor on a town errand, alone
## or leading a team with room; remembered at ASK_LIKED or more (anyone when
## `e` is very sociable); not asked by `e` in ASK_AGAIN_TICKS. Null if none.
## `near`: the characters within ASK_RANGE (Senses.near; this file cannot
## preload senses.gd, which preloads it). Ties: the lower id.
static func invitee(w, e, near: Array):
	if not Recorder.on:
		return _invitee(w, e, near)
	var cands := []
	for c in near:
		var d: Dictionary = Recorder.grp_body(c)
		var g = w.groups.get(c.group) if c.group >= 0 else null
		d["team"] = null if c.group < 0 else {"exists": g != null, "leader": int(g["leader"]) if g != null else -1, "size": g["members"].size() if g != null else 0}
		cands.append(d)
	var input := {"k": Recorder.grp_k(), "tick": w.tick, "e": Recorder.grp_body(e), "near": cands}
	Recorder.grp_begin(w)
	var best = _invitee(w, e, near)
	Recorder.grp_line("invitee", w, input, str(best.id if best != null else -1))
	return best


static func _invitee(w, e, near: Array):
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
	if not Recorder.on:
		_update(w, g)
		return
	var leader0 = w.body_by_id(int(g["leader"]))
	var input := {"k": Recorder.grp_k(), "tick": w.tick, "zone": w.map.name, "team": {"leader": int(g["leader"]), "members": g["members"].duplicate(), "guard": g.has("guard")},
		"leader": null if leader0 == null else _leader_view(w, leader0), "creatures": []}
	if leader0 != null:
		input["intent"] = intent_input(w, g, leader0, REST_BELOW)
		for id in w.entities:
			var c = w.entities[id]
			if c.kind == "npc" and c.alive and c.target_id >= 0 and g["members"].has(c.target_id):
				input["creatures"].append({"id": c.id, "x": c.pos.x, "y": c.pos.y})
	Recorder.grp_begin(w)
	_update(w, g)
	Recorder.grp_line("update", w, input, "-" if leader0 == null else "%d,%d,%s,%s,%d,%d" % [g["anchor"][0], g["anchor"][1], g["anchor_zone"], g["intent"], 1 if g.has("guard") else 0, g["focus"]])


## The leader as the blackboard reads it: tile, state, its target and its last blow (alive or not).
static func _leader_view(w, leader) -> Dictionary:
	var t = w.entities.get(leader.target_id) if leader.target_id >= 0 else null
	var h = w.entities.get(leader.last_hit) if leader.last_hit >= 0 else null
	return {"x": leader.pos.x, "y": leader.pos.y, "alive": leader.alive, "ghost": leader.ghost, "kind": leader.kind, "last_hit": leader.last_hit,
		"last_hit_tick": leader.last_hit_tick, "target": t.id if t != null and t.alive else -1, "hit": h.id if h != null and h.alive else -1,
		"here": w.zone_of(leader.id) == w.map.name}


static func _update(w, g: Dictionary) -> void:
	var leader = w.body_by_id(int(g["leader"]))
	if leader == null:
		return
	g["anchor"] = [leader.pos.x, leader.pos.y]
	g["anchor_zone"] = w.map.name
	g["intent"] = team_intent(w, g, leader, REST_BELOW)
	# The guard after the player's death ends when it is up again here.
	if g.has("guard") and leader.alive and not leader.ghost:
		g.erase("guard")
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
	if not Recorder.on:
		return _focus_now(w, g)
	var leader0 = w.body_by_id(int(g["leader"]))
	var input := {"k": Recorder.grp_k(), "tick": w.tick, "focus": int(g["focus"]), "leader": null if leader0 == null else _leader_view(w, leader0)}
	Recorder.grp_begin(w)
	var f: int = _focus_now(w, g)
	Recorder.grp_line("focus_now", w, input, str(f))
	return f


static func _focus_now(w, g: Dictionary) -> int:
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



# --- leaving by itself ------------------------------------------------------------

## A member's reasons to leave, checked at each of its decisions (T1).
## True when it left.
static func check_leave(w, e) -> bool:
	if not Recorder.on:
		return _check_leave(w, e)
	var g0 = w.groups.get(e.group)
	var leader0 = w.body_by_id(int(g0["leader"])) if g0 != null else null
	var band = null
	if leader0 != null and leader0.alive:
		var lv: Vector2i = w.zones[w.zone_of(leader0.id)]["map"].levels
		band = [lv.x, lv.y]
	var input := {"k": Recorder.grp_k(), "tick": w.tick, "e": Recorder.grp_body(e), "gone_since": e.mind.get("gone_since"), "band_since": e.mind.get("band_since"),
		"team": null if g0 == null else {"leader": int(g0["leader"])}, "leader": null if leader0 == null else Recorder.grp_body(leader0), "band": band}
	Recorder.grp_begin(w)
	var left: bool = _check_leave(w, e)
	Recorder.grp_line("check_leave", w, input, "%d,%d,%s,%s" % [1 if left else 0, e.group, str(e.mind.get("gone_since", "-")), str(e.mind.get("band_since", "-"))])
	return left


static func _check_leave(w, e) -> bool:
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
			_left(w, e, "gone")
			return true
		return false
	e.mind.erase("gone_since")
	if not can_team(w, leader, e):
		_left(w, e, "side")
		return true
	if Memory.value(e, leader.id) < MEMORY_LEAVE:
		_left(w, e, "memory")
		return true
	var there = w.zones[w.zone_of(leader.id)]["map"]
	# A map with no level band (0, 0) is nobody's wrong ground.
	if there.levels != Vector2i.ZERO and (e.level < there.levels.x - BAND_GAP or e.level > there.levels.y + BAND_GAP):
		var since_b: int = int(e.mind.get("band_since", w.tick))
		e.mind["band_since"] = since_b
		if w.tick - since_b >= BAND_TICKS:
			_left(w, e, "band")
			return true
	else:
		e.mind.erase("band_since")
	return false


## check_leave's call of Group.leave, as a reaction of its line.
static func _left(w, e, why: String) -> void:
	Recorder.grp_react(w, "leave", [why])
	leave(w, e, why)


# --- the player's team (moved from sim/world.gd, docs/SPLIT.md W7) -----------

## Wait here (true) or Follow me (false) for the whole team. False when the
## player is in no team.
static func set_team_hold(w, on: bool, e = null) -> bool:
	if not Recorder.on:
		return _set_team_hold(w, on, e)
	var pl = e if e != null else w.player
	var g0 = w.groups.get(pl.group)
	var mem := []
	if g0 != null:
		for id in g0["members"]:
			var m = w.entities.get(int(id))
			var b = w.body_by_id(int(id))
			mem.append([int(id), m != null, b != null, m.pos.x if m != null else 0, m.pos.y if m != null else 0])
	var input := {"on": on, "pl": pl.id, "team": g0 != null, "members": mem}
	Recorder.grp_begin(w)
	var ok: bool = _set_team_hold(w, on, e)
	var out := PackedStringArray()
	if ok:
		for row in mem:
			if row[1] and row[0] != pl.id:
				var m = w.entities[row[0]]
				out.append("%d=%s" % [row[0], "%d,%d" % [m.mind["hold_at"][0], m.mind["hold_at"][1]] if m.mind.has("hold_at") else "-"])
	Recorder.grp_line("set_team_hold", w, input, "%d;%s;%d" % [1 if ok else 0, ",".join(out), 1 if g0 != null and g0["hold"] else 0])
	return ok

static func _set_team_hold(w, on: bool, e = null) -> bool:
	var pl = e if e != null else w.player
	var g = w.groups.get(pl.group)
	if g == null:
		return false
	g["hold"] = on
	_mark_hold(w, g, on, pl)
	for id in g["members"]:
		var m = w.body_by_id(int(id))
		if m != null and m != pl:
			var b: int = w.rng.state
			say(w, m, "team_hold" if on else "team_follow")
			Recorder.grp_react(w, "say", [m.id, "team_hold" if on else "team_follow"], "", b)
			break
	return true


## Where each member in the player's zone was told to wait (FIXES F3), or
## forgotten on Follow me: e.mind["hold_at"].
static func _mark_hold(w, g: Dictionary, on: bool, e = null) -> void:
	var pl = e if e != null else w.player
	for id in g["members"]:
		var m = w.entities.get(int(id))
		if m == null or m == pl:
			continue
		if on:
			m.mind["hold_at"] = [m.pos.x, m.pos.y]
		else:
			m.mind.erase("hold_at")


## Leave the team. The rest stay together if two or more are left.
static func leave_team(w, e = null) -> bool:
	if not Recorder.on:
		return _leave_team(w, e)
	var pl = e if e != null else w.player
	var input := {"pl": pl.id, "group": pl.group}
	Recorder.grp_begin(w)
	var ok: bool = _leave_team(w, e)
	Recorder.grp_line("leave_team", w, input, "1" if ok else "0")
	return ok

static func _leave_team(w, e = null) -> bool:
	var pl = e if e != null else w.player
	if pl.group < 0:
		return false
	var b: int = w.rng.state
	leave(w, pl, "dismissed")
	Recorder.grp_react(w, "leave", [pl.id, "dismissed"], "", b)
	Recorder.grp_react(w, "emit_you_leave", [pl.id])
	w._emit("talk", {"text": "You leave the team.", "to": pl.id})
	return true


## The player's team for the team window, leader first: one Dictionary per
## member (name, level, class, health, mana, zone when elsewhere, leader,
## is the player). Empty when the player is in no team.
static func team_rows(w, e = null) -> Array:
	var rows: Array = _team_rows(w, e)
	if not Recorder.on:
		return rows
	var pl = e if e != null else w.player
	var g = w.groups.get(pl.group)
	var bodies := {}
	if g != null:
		for id in g["members"]:
			var m = w.body_by_id(int(id))
			if m == null:
				bodies[str(id)] = null
				continue
			var there: String = w.zone_of(int(id))
			bodies[str(id)] = [m.display_name, m.level, str(Data.CLASSES[m.class_id]["name"]), m.hp, m.max_hp, m.mana, m.max_mana, 1 if m.alive else 0,
				w.place_name(w.zones[there]["map"]) if there != w.map.name and w.zones.has(there) else ""]
	var input := {"pl": pl.id, "team": null if g == null else {"leader": int(g["leader"]), "members": g["members"].duplicate()}, "bodies": bodies}
	var out := PackedStringArray()
	for r in rows:
		out.append("/".join(PackedStringArray([str(r["id"]), str(r["name"]), str(r["level"]), str(r["class"]), str(r["hp"]), str(r["max_hp"]), str(r["mana"]),
			str(r["max_mana"]), "1" if r["alive"] else "0", str(r["zone"]), "1" if r["leader"] else "0", "1" if r["you"] else "0"])))
	Recorder.grp_begin(w)
	Recorder.grp_line("team_rows", w, input, ";".join(out))
	return rows

static func _team_rows(w, e = null) -> Array:
	var pl = e if e != null else w.player
	var rows: Array = []
	var g = w.groups.get(pl.group)
	if g == null:
		return rows
	var ids: Array = [int(g["leader"])]
	for id in g["members"]:
		if int(id) != int(g["leader"]):
			ids.append(int(id))
	for id in ids:
		var m = w.body_by_id(id)
		if m == null:
			continue
		var there: String = w.zone_of(id)
		rows.append({
			"id": id, "name": m.display_name, "level": m.level, "class": Data.CLASSES[m.class_id]["name"],
			"hp": m.hp, "max_hp": m.max_hp, "mana": m.mana, "max_mana": m.max_mana, "alive": m.alive,
			"zone": w.place_name(w.zones[there]["map"]) if there != w.map.name and w.zones.has(there) else "",
			"leader": id == int(g["leader"]), "you": m == pl,
		})
	return rows


## The living adventurer on a tile next to `e` (not at a diagonal), a
## teammate first, then the lower id; null if none.
static func _adventurer_beside(w, e):
	var best = null
	for d in w.DIRS:
		var o = w.entity_at(e.pos + d)
		if o == null or not o.alive or o.kind != "adventurer":
			continue
		var better: bool = best == null or (mates(o, e) and not mates(best, e)) \
				or (mates(o, e) == mates(best, e) and o.id < best.id)
		if better:
			best = o
	return best


## Y: takes up an adventurer's invitation (docs/AI.md T3): the player leads
## a new team, or the adventurer joins the player's. False when there is
## none, it lapsed, or the one who asked is gone or taken.
static func accept_invite(w, e = null) -> bool:
	if not Recorder.on:
		return _accept_invite(w, e)
	var pl = e if e != null else w.player
	var them = w.entities.get(int(pl.invite["from"])) if not pl.invite.is_empty() else null
	var g0 = w.groups.get(pl.group)
	var lead = w.body_by_id(int(g0["leader"])) if g0 != null else null
	var ids := [pl.id]
	if g0 != null:
		ids.append_array(g0["members"])
	if them != null:
		ids.append(them.id)
	var input := {"k": Recorder.grp_k(), "tick": w.tick, "pl": Recorder.grp_body(pl), "invite": null if pl.invite.is_empty() else [int(pl.invite["from"]), int(pl.invite["until"])],
		"them": Recorder.grp_body(them) if them != null else null, "team": Recorder.grp_team(g0), "leader": Recorder.grp_body(lead) if lead != null else null,
		"players": Recorder.grp_players(w, ids), "next": w._next_group}
	Recorder.grp_begin(w)
	var ok: bool = _accept_invite(w, e)
	Recorder.grp_line("accept_invite", w, input, "1" if ok else "0")
	return ok

static func _accept_invite(w, e = null) -> bool:
	var pl = e if e != null else w.player
	if pl.invite.is_empty() or w.tick >= int(pl.invite["until"]):
		pl.invite = {}
		return false
	var them = w.entities.get(int(pl.invite["from"]))
	pl.invite = {}
	if them == null or not them.alive or them.group >= 0 or not can_team(w, pl, them):
		Recorder.grp_react(w, "emit_too_late", [pl.id])
		w._emit("info", {"text": "Too late: they have gone their own way.", "to": pl.id})
		return false
	var ok := false
	var b: int = w.rng.state
	if pl.group >= 0:
		ok = join(w, pl.group, them)
		Recorder.grp_react(w, "join", [pl.group, them.id], "1" if ok else "0", b)
	else:
		var gid: int = form(w, pl, them)
		Recorder.grp_react(w, "form", [pl.id, them.id], str(gid), b)
		ok = true
	if ok:
		b = w.rng.state
		say(w, them, "team_yes")
		Recorder.grp_react(w, "say", [them.id, "team_yes"], "", b)
	return ok
