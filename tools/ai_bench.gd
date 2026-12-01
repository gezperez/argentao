extends SceneTree
## The AI bench (docs/AI.md, step A0): the full world at the evening peak,
## timed tick by tick, so every later step can prove it is no slower.
##
##   godot --headless --path . --script res://tools/ai_bench.gd
##
## Builds the world as `session_world(600, 20.0)` in tests/run_tests.gd does
## (seed 7), warms up, then profiles MEASURE_TICKS ticks. Exits 1 when the
## average or worst tick is over budget. Lower the budgets as steps land.

const World = preload("res://sim/world.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const Sessions = preload("res://sim/sessions.gd")

const BUDGET_AVG_US := 18000
const BUDGET_WORST_US := 45000
const WARMUP_TICKS := 1200
const MEASURE_TICKS := 2400
## Keys of w.prof that are a maximum or a label, not a sum over ticks.
const NOT_SUMS := ["zone_max", "zone_max_name", "finish_max", "steps"]


func _init() -> void:
	var t_build: int = Time.get_ticks_msec()
	var w = session_world(600, 20.0)
	print("built in %.1f s" % ((Time.get_ticks_msec() - t_build) / 1000.0))
	for i in WARMUP_TICKS:
		w.step()
	w.profile = true
	w.prof = {}
	var total: int = 0
	var worst: int = 0
	var worst_tick: int = 0
	var all: Array[int] = []
	for i in MEASURE_TICKS:
		var t0: int = Time.get_ticks_usec()
		w.step()
		var dt: int = Time.get_ticks_usec() - t0
		total += dt
		all.append(dt)
		if dt > worst:
			worst = dt
			worst_tick = w.tick
	w.profile = false
	var avg: int = total / MEASURE_TICKS
	all.sort()

	print("")
	print("zones: %d" % w.zones.size())
	var counts: Dictionary = _count(w)
	for kind in ["player", "adventurer", "creature", "soldier", "townsfolk", "caravan"]:
		print("  %-11s %d" % [kind, int(counts.get(kind, 0))])
	print("")
	print("ticks measured: %d (after %d warm-up)" % [MEASURE_TICKS, WARMUP_TICKS])
	print("average tick:   %d us (budget %d)" % [avg, BUDGET_AVG_US])
	print("worst tick:     %d us (budget %d), at tick %d" % [worst, BUDGET_WORST_US, worst_tick])
	print("median, 99th:   %d us, %d us; ticks over 30 ms: %d" % [all[MEASURE_TICKS / 2], all[MEASURE_TICKS * 99 / 100], all.filter(func(x): return x > 30000).size()])
	print("")
	print("per tick, microseconds (w.prof / %d), largest first:" % MEASURE_TICKS)
	var times: Array = []
	var counters: Array = []
	for key in w.prof:
		if key in NOT_SUMS:
			continue
		var per: float = float(w.prof[key]) / MEASURE_TICKS
		if String(key).begins_with("n:"):
			counters.append([key, per])
		else:
			times.append([key, per])
	var by_size := func(a, b): return a[1] > b[1] or (a[1] == b[1] and String(a[0]) < String(b[0]))
	times.sort_custom(by_size)
	counters.sort_custom(by_size)
	for row in times:
		print("  %-20s %10.1f" % [row[0], row[1]])
	print("")
	print("per tick, counts:")
	for row in counters:
		print("  %-20s %10.1f" % [row[0], row[1]])
	print("")
	print("slowest zone: %s, %d us; slowest tick finish: %d us" % [
		str(w.prof.get("zone_max_name", "?")), int(w.prof.get("zone_max", 0)), int(w.prof.get("finish_max", 0))])

	var code := 0
	if avg > BUDGET_AVG_US:
		print("OVER BUDGET: average %d us > %d us" % [avg, BUDGET_AVG_US])
		code = 1
	if worst > BUDGET_WORST_US:
		print("OVER BUDGET: worst %d us > %d us" % [worst, BUDGET_WORST_US])
		code = 1
	if code == 0:
		print("within budget")
	quit(code)


## Same body as session_world in tests/run_tests.gd: keep the two in step.
func session_world(peak: int, at_hour: float):
	var index = JSON.parse_string(FileAccess.get_file_as_string("res://maps/world.json"))
	var first = MapLoader.load_file("res://maps/%s.json" % index["start"])
	# BENCH_SEED=n tries another world; the log uses the default, 7.
	var seed_value: int = int(OS.get_environment("BENCH_SEED")) if OS.get_environment("BENCH_SEED") != "" else 7
	var w = World.new(seed_value, first)
	w.sessions = true
	w.online_peak = peak
	w.hour = at_hour
	w.spawn_player(first.spawn, "warrior")
	w.populate()
	for name in index["maps"]:
		if name != index["start"]:
			w.add_zone(MapLoader.load_file("res://maps/%s.json" % name))
	w.start_sessions()
	return w


## Living and dead bodies in every zone, by kind.
func _count(w) -> Dictionary:
	var counts := {}
	for z in w.zones:
		var here: Dictionary = w.zones[z]["entities"]
		for id in here:
			var e = here[id]
			var kind: String = e.kind
			if e.kind == "npc":
				if w.is_townsfolk(e):
					kind = "townsfolk"
				elif e.template in ["caravan", "host_caravan"]:
					kind = "caravan"
				elif e.faction != "":
					kind = "soldier"
				else:
					kind = "creature"
			counts[kind] = int(counts.get(kind, 0)) + 1
	return counts
