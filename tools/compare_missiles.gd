extends SceneTree
## TWEAKS R3: what a shield does to arrows and thrown weapons. For a hunter
## with a bow and for a thrower (knives, then axes) against a warrior of the
## same level in the stage's gear (shield included): the damage per second
## the missiles do, before the change (every hit lands) and after (a hit can
## be stopped on the shield), and how long the target lasts. Nothing in the
## game is changed by this tool; it prints numbers for the owner.
##
##   godot --headless --path . --script res://tools/compare_missiles.gd

const World = preload("res://sim/world.gd")
const GameMap = preload("res://sim/game_map.gd")
const Data = preload("res://sim/data.gd")
const Combat = preload("res://sim/combat.gd")

const N := 6000
const STAGES := [
	{"level": 6, "bow": "long_bow", "throw": "throwing_knife", "gear": {"weapon": "iron_sword", "armor": "chain_mail", "helmet": "iron_helm", "shield": "wooden_shield"}},
	{"level": 12, "bow": "hunting_bow", "throw": "throwing_axe", "gear": {"weapon": "steel_sword", "armor": "plate_armor", "helmet": "iron_helm", "shield": "tower_shield"}},
	{"level": 20, "bow": "thornwood_bow", "throw": "throwing_axe", "gear": {"weapon": "steel_sword", "armor": "plate_armor", "helmet": "iron_helm", "shield": "tower_shield"}},
	{"level": 25, "bow": "composite_bow", "throw": "throwing_axe", "gear": {"weapon": "knight_sword", "armor": "full_plate", "helmet": "great_helm", "shield": "kite_shield"}},
]


func train(e, keys: Array) -> void:
	for key in keys:
		e.skills[key] = Combat.skill_cap(e, key)


func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	print("level  shooter  per-second before  after   target blocks  target lasts (s) before -> after")
	for st in STAGES:
		var w = World.new(3, GameMap.new(20, 20))
		w.spawn_player(Vector2i(5, 5), "hunter", "human", "")
		var h = w.player
		h.level = st["level"]
		train(h, ["archery", "throwing"])
		var foe = w.spawn_adventurer({"class": "warrior", "race": "human", "name": "Guard", "level": st["level"], "side": "host",
			"bold": 0.5, "greedy": 0.5, "loyal": 1.0, "rich": false, "newcomer": false}, Vector2i(9, 5))
		foe.level = st["level"]
		for slot in st["gear"]:
			foe.equipment[slot] = st["gear"][slot]
		train(foe, ["defense", "evasion"])
		var guard: float = Combat.block_chance(foe)
		# Bow.
		h.equipment["weapon"] = st["bow"]
		h.inventory["arrow"] = 100000
		var total := 0
		for i in range(N):
			total += maxi(0, Combat.roll_shot(rng, h, foe, "arrow"))
		var per_shot: float = float(total) / N
		var rate: float = 20.0 / float(w.ATTACK_DELAY)
		_row(st["level"], "bow", per_shot * rate, guard, foe.max_hp)
		# Thrown.
		var item: Dictionary = Data.ITEMS[st["throw"]]
		var skill: int = mini(int(h.skills["throwing"]), Combat.SKILL_CAP)
		var chance: float = clampf(Data.THROW_BASE + skill * Data.THROW_PER_SKILL + float(Data.CLASSES["hunter"].get("throw", 0.0)) - Combat.evasion_power(foe) * 0.002, 0.1, 0.95)
		var thrown := 0
		for i in range(N):
			if rng.randf() < chance:
				thrown += maxi(1, rng.randi_range(int(item["min_hit"]), int(item["max_hit"])) + skill / 10 + h.level / 4)
		_row(st["level"], st["throw"], float(thrown) / N * rate, guard, foe.max_hp)
	quit()


func _row(level: int, what: String, dps: float, guard: float, hp: int) -> void:
	var after: float = dps * (1.0 - guard)
	print("%5d  %-14s %6.2f -> %6.2f (-%.0f%%)  blocks %4.1f%%  lasts %6.1f -> %6.1f" % [level, what, dps, after, guard * 100.0, guard * 100.0, hp / maxf(dps, 0.01), hp / maxf(after, 0.01)])
