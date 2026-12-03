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
