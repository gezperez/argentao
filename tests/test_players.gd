extends "res://tests/base.gd"
## Many players in one world (docs/SERVER.md SV2): a registry of players,
## each with their own records, zones, questions and events.

const LocalLink = preload("res://sim/link/local_link.gd")

const TESTS: Array[String] = [
	"test_two_players_two_zones",
	"test_two_players_one_zone",
	"test_player_logs_out",
	"test_players_own_records",
	"test_questions_per_player",
	"test_teams_two_players",
	"test_two_links",
	"test_events_per_player",
	"test_tiers_all_players",
	"test_nobody_connected",
	"test_safe_mode_and_factions",
]


func test_two_players_two_zones() -> void:
	var w = linked_world()
	var a = w.player
	var b = w.add_player("cave", Vector2i(5, 5), "mage", "elf", "Bea")
	check(w.players.size() == 2 and w.player == a and w.players[b.id] == b, "two players; `player` stays the first")
	check(b.zone == "cave" and a.zone == "overworld" and w.map.name == "overworld", "each in their own zone, the first's zone in use")
	check(w.zones["cave"]["entities"].has(b.id) and not w.zones["overworld"]["entities"].has(b.id), "the second is in the cave's bodies only")
	check(w.where[b.id] == "cave" and w.where[a.id] == "overworld", "the world knows where each is")
	for i in range(60):
		w.step()
	check(a.alive and b.alive and w.map.name == "overworld", "the world runs with both")


func test_two_players_one_zone() -> void:
	var w = open_world()
	var a = w.player
	var b = w.add_player("overworld", Vector2i(8, 8), "warrior", "human", "Bo")
	check(w.entity_at(Vector2i(8, 8)) == b and w.entity_at(a.pos) == a, "both stand in the field")
	check(a.id != b.id, "with their own ids")


func test_player_logs_out() -> void:
	var w = linked_world()
	var a = w.player
	var b = w.add_player("cave", Vector2i(5, 5), "mage", "elf", "Bea")
	var saved: Dictionary = w.remove_player(b.id)
	check(not saved.is_empty() and saved.has("class_id"), "logging out hands back the character")
	check(w.players.size() == 1 and not w.zones["cave"]["entities"].has(b.id) and not w.where.has(b.id), "the body is gone from its zone")
	for i in range(100):
		w.step()
	check(a.alive and w.player == a, "the world carries on with one player")
	w.remove_player(a.id)
	check(w.player == null and w.players.is_empty(), "and with none")
	for i in range(100):
		w.step()
	check(w.tick >= 200, "nobody connected: the world still runs")


func test_players_own_records() -> void:
	var w = linked_world()
	var a = w.player
	var b = w.add_player("cave", Vector2i(5, 5), "mage", "elf", "Bea")
	check(a.visited.has("overworld") and not a.visited.has("cave"), "the first has seen the field only")
	check(b.visited.has("cave") and not b.visited.has("overworld"), "the second has seen the cave only")
	check(w.visited == a.visited, "the world's records are the first player's")
	check(a.explored.has("overworld") and b.explored.has("cave") and not b.explored.has("overworld"), "tiles seen are kept per player")
	check(w.is_explored(Vector2i(5, 5)) and not w.is_explored(Vector2i(19, 19)), "is_explored answers for the first by default")
	a.ask = {"kind": "renounce"}
	check(b.ask.is_empty() and w.ask == a.ask, "an open question belongs to one player")


func test_questions_per_player() -> void:
	var w = open_world()
	var a = w.player
	var b = w.add_player("overworld", Vector2i(8, 8), "warrior", "human", "Bo")
	a.ask = {"kind": "renounce"}
	b.harbour_ask = {"step": "side"}
	check(w.question(a)["speaker"] == "Free Speaker" and w.question(b)["speaker"] == "Harbour Master", "each sees their own question")
	check(w.question().get("speaker", "") == "Free Speaker", "the default is the first player's")
	w.answer("later", b)
	check(w.question(b).is_empty() and not w.question(a).is_empty(), "answering one leaves the other's open")
	w.answer("later", a)
	check(w.question(a).is_empty(), "and then theirs")


## Teams are per player: one in a team, the other not; safe mode and sides
## are each their own.
func test_teams_two_players() -> void:
	var w = open_world()
	var a = w.player
	var b = w.add_player("overworld", Vector2i(8, 8), "warrior", "human", "Bo", "host")
	check(w.team_rows(a).is_empty() and w.team_rows(b).is_empty(), "nobody starts in a team")
	var g: int = Group.form(w, a, b)
	check(a.group == b.group and a.group >= 0, "two players can form a team")
	var rows: Array = w.team_rows(b)
	check(rows.size() == 2 and rows[1]["you"] == true and rows[0]["you"] == false, "each sees the team with themselves marked")
	check(w.set_team_hold(true, b) and w.groups[g]["hold"], "either may give an order")
	check(w.leave_team(b) and b.group < 0, "one leaves")
	check(a.safe_mode and b.safe_mode, "safe mode is on for each")
	a.safe_mode = false
	check(b.safe_mode, "and each their own")
	check(a.side == "concord" and b.side == "host", "sides are their own")


## A second LocalLink on the same world drives the second player; each
## snapshot is its player's (zone, body, records).
func test_two_links() -> void:
	var w = linked_world()
	var a = w.player
	var b = w.add_player("cave", Vector2i(5, 5), "mage", "elf", "Bea")
	var la = LocalLink.new(w)
	var lb = LocalLink.new(w, b.id)
	check(la.pid == a.id and lb.pid == b.id, "each link is for its player")
	check(la.snapshot().zone.name == "overworld" and lb.snapshot().zone.name == "cave", "each snapshot is of its player's zone")
	check(la.snapshot().me.id == a.id and lb.snapshot().me.id == b.id, "and its player's body")
	check(w.map.name == "overworld", "reading a snapshot leaves the first player's zone in use")
	var from_a: Vector2i = a.pos
	var from_b: Vector2i = b.pos
	lb.move(Vector2i(1, 0))
	lb.flush()
	la.move(Vector2i(0, 1))
	la.step()
	check(a.pos == from_a + Vector2i(0, 1) and b.pos == from_b + Vector2i(1, 0), "each link moves its own player, once")
	check(w.map.name == "overworld", "and the zone in use is back")


func test_events_per_player() -> void:
	var w = linked_world()
	var a = w.player
	var b = w.add_player("cave", Vector2i(5, 5), "mage", "elf", "Bea")
	var la = LocalLink.new(w)
	var lb = LocalLink.new(w, b.id)
	la.take_events()
	lb.take_events()
	w._tell(b, "for Bea")
	w._emit("info", {"text": "in the cave", "zone": "cave"})
	w._emit("info", {"text": "in the field", "zone": "overworld"})
	var ea: Array = la.take_events().map(func(ev): return ev.get("text", ""))
	var eb: Array = lb.take_events().map(func(ev): return ev.get("text", ""))
	check(ea == ["in the field"], "the first hears the field only: %s" % str(ea))
	check(eb == ["for Bea", "in the cave"], "the second hears the cave and her own: %s" % str(eb))
	check(la.take_events().is_empty(), "an event is handed over once")
	# A hit on one player is `on_player` for that player's link only.
	w._emit("hit", {"target_id": a.id, "pos": a.pos, "zone": "overworld", "global": true})
	var ha: Array = la.take_events()
	var hb: Array = lb.take_events()
	check(ha.size() == 1 and ha[0]["on_player"] == true and hb.size() == 1 and hb[0]["on_player"] == false, "viewer-relative flags")


func test_tiers_all_players() -> void:
	var w = shipped_world()
	w.step()
	var far_name := ""
	for z in w.zones:
		if int(w.zones[z].get("tier", 0)) == 2 and z != w.map.name:
			far_name = z
			break
	check(far_name != "", "the shipped world has a zone in outline from the start")
	if far_name == "":
		return
	var b = w.add_player(far_name, w.zones[far_name]["map"].spawn, "mage", "elf", "Bea")
	w.step()
	check(int(w.zones[far_name]["tier"]) == 0, "a second player's zone is near, not outline")
	check(w.zones[w.map.name]["tier"] == 0, "and the first's still is")
	check(w.player_zones().has(far_name) and w.player_zones().has(w.player.zone), "player_zones lists both")
	w.remove_player(b.id)
	w.step()
	check(int(w.zones[far_name]["tier"]) == 2, "when she leaves it is far again")


func test_nobody_connected() -> void:
	var w = shipped_world()
	var a = w.player
	w.step()
	w.remove_player(a.id)
	check(w.players.is_empty() and w.player == null, "nobody connected")
	for i in range(2400):
		w.step()
	var outline := 0
	var near := 0
	for z in w.zones:
		if int(w.zones[z].get("tier", 0)) == 2:
			outline += 1
		elif int(w.zones[z].get("tier", 0)) == 0:
			near += 1
	check(outline == w.zones.size() and near == 0, "every zone is in outline (%d of %d)" % [outline, w.zones.size()])
	check(w.tick >= 2400, "the world ran 2,400 ticks")
	# A player may come back.
	var back = w.add_player(w.start_zone, w.zones[w.start_zone]["map"].spawn, "warrior", "human", "Back")
	for i in range(100):
		w.step()
	check(back.alive and int(w.zones[w.start_zone]["tier"]) == 0, "and the world takes one in again")


func test_safe_mode_and_factions() -> void:
	var w = open_world()
	var a = w.player
	var b = w.add_player("overworld", Vector2i(6, 5), "warrior", "human", "Bo", "host")
	var c = w.add_player("overworld", Vector2i(5, 8), "warrior", "human", "Cy")
	# Under level 10 nobody may be attacked by other characters (FACTIONS 12.8).
	for pl in [a, b, c]:
		pl.level = 10
	check(World.side_group(a.side) == "concord" and World.side_group(b.side) == "host", "two sides")
	check(World.enemies(a, b) and not World.enemies(a, c), "enemies are of another side")
	check(a.safe_mode and c.safe_mode, "safe mode starts on for each")
	check(w._can_harm(a, b) and w._can_harm(b, a), "players of two sides may fight")
	check(not w._can_harm(a, c) and not w._can_harm(c, a), "players of one side do not, safe mode on")
	a.safe_mode = false
	check(w._can_harm(a, c) and not w._can_harm(c, a), "a's own switch is a's alone: c is still safe")
	a.safe_mode = true
	Group.form(w, a, c)
	check(not w._can_harm(a, c), "teammates never")
	# A blow refused by safe mode tells that player only.
	w.leave_team(c)
	a.heading = Vector2i(0, 1)
	a.pos = Vector2i(5, 7)
	w.occupancy.erase(Vector2i(5, 5))
	w.occupancy[a.pos] = a.id
	for pl in [a, b, c]:
		pl.inbox.clear()
	w.try_attack(a)
	check(a.inbox.any(func(ev): return str(ev.get("text", "")).begins_with("Safe mode")) and b.inbox.is_empty() and c.inbox.is_empty(), "the refusal is said to a alone")
