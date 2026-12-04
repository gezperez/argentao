extends "res://tests/base.gd"
## FACTIONS 12, step 1 (docs/FACTIONS.md 12.8): the pure rules of who may
## fight whom, which kills count, and rank from kills. No world needed.

const Rules = preload("res://sim/link/rules.gd")

const TESTS: Array[String] = [
	"test_standings_who_may_attack",
	"test_standings_floor_and_city",
	"test_standings_kill_rule",
	"test_standings_rank_from_kills",
]


class Who:
	var kind := "player"
	var side := "concord"
	var army := ""
	var level := 20
	var safe_mode := false

	func _init(k: String, s: String, l: int = 20, safe: bool = false) -> void:
		kind = k
		side = s
		level = l
		safe_mode = safe


func test_standings_who_may_attack() -> void:
	var c = Who.new("player", "concord")
	var c2 = Who.new("player", "concord")
	var u = Who.new("player", "unsworn")
	var h = Who.new("player", "host")
	check(Rules.standing(c) == "concord" and Rules.standing(u) == "unsworn" and Rules.standing(h) == "host", "the three standings")
	check(Rules.standing(Who.new("npc", "concord")) == "", "a creature has none")
	check(Rules.may_attack(c, u, false) == "yes" and Rules.may_attack(c, h, false) == "yes", "a Concord may hit Unsworn and Ember")
	check(Rules.may_attack(u, c, false) == "yes" and Rules.may_attack(h, c, false) == "yes", "and they may hit a Concord")
	check(Rules.may_attack(u, u, false) == "yes" and Rules.may_attack(h, h, false) == "yes" and Rules.may_attack(u, h, false) == "yes" and Rules.may_attack(h, u, false) == "yes", "Unsworn and Ember hit everyone, Ember too")
	check(Rules.may_attack(c, c2, false) == "unsworn", "a Concord striking a Concord with safe mode off becomes Unsworn")
	c.safe_mode = true
	check(Rules.may_attack(c, c2, false) == "no", "with safe mode on the blow is not allowed")
	check(Rules.may_attack(Who.new("adventurer", "concord"), Who.new("adventurer", "concord"), false) == "unsworn", "adventurers too")


func test_standings_floor_and_city() -> void:
	var u = Who.new("player", "unsworn", 40)
	var young = Who.new("player", "concord", 9)
	var ten = Who.new("player", "concord", 10)
	check(Rules.may_attack(u, young, false) == "no", "nobody under level 10 can be attacked by another player")
	check(Rules.may_attack(u, ten, false) == "yes", "level 10 can")
	check(Rules.may_attack(Who.new("adventurer", "unsworn", 40), young, false) == "no", "computer-run adventurers may not attack them either")
	check(Rules.may_attack(u, Who.new("adventurer", "concord", 5), false) == "yes", "the floor protects players only")
	check(Rules.may_attack(u, ten, true) == "no" and Rules.may_attack(Who.new("player", "host"), Who.new("player", "concord"), true) == "no", "in a city nobody fights")


func test_standings_kill_rule() -> void:
	var k = Who.new("player", "unsworn", 30)
	var counts: Dictionary = Rules.kill_counts(k, Who.new("adventurer", "unsworn", 25))
	check(counts["army"] and counts["ember"], "an Unsworn adventurer counts for both")
	counts = Rules.kill_counts(k, Who.new("adventurer", "concord", 25))
	check(not counts["army"] and counts["ember"], "a Concord one counts for the Ember counter only")
	counts = Rules.kill_counts(k, Who.new("adventurer", "host", 25))
	check(counts["army"] and counts["ember"], "an Ember one counts for both")
	counts = Rules.kill_counts(k, Who.new("adventurer", "unsworn", 21))
	check(counts["ember"], "nine levels below still counts")
	counts = Rules.kill_counts(k, Who.new("adventurer", "unsworn", 20))
	check(not counts["army"] and not counts["ember"], "ten levels below does not count")
	check(not Rules.kill_counts(k, Who.new("npc", "concord", 25))["ember"], "creatures do not count")
	check(not Rules.kill_counts(k, k)["ember"], "nor oneself")


func test_standings_rank_from_kills() -> void:
	check(Rules.rank_from_kills("dawn_guard", 299) == 0 and Rules.rank_from_kills("dawn_guard", 300) == 1, "the Dawn Guard starts at 300")
	check(Rules.rank_from_kills("dawn_guard", 600) == 4, "600 kills is rank 4 at once")
	check(Rules.rank_from_kills("dawn_guard", 1200) == 10 and Rules.rank_from_kills("dawn_guard", 5000) == 10, "10 at 1,200 and no more")
	check(Rules.rank_from_kills("ember_host", 499) == 0 and Rules.rank_from_kills("ember_host", 500) == 1 and Rules.rank_from_kills("ember_host", 1400) == 10, "the Host: 1 at 500, 10 at 1,400")
	check(Rules.rank_from_kills("nobody", 900) == 0, "an unknown army has none")
