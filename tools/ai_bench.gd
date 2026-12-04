extends SceneTree
## The AI bench (docs/AI.md, step A0; docs/SPEED.md S0): the full world,
## timed tick by tick, so every later step can prove it is no slower.
##
##   godot --headless --path . --script res://tools/ai_bench.gd
##
## Builds the world with `session_world` of tests/base.gd, warms up, then
## measures MEASURE_TICKS ticks twice: once with the profiler on (the
## per-part lines; every body then costs two clock reads), once with it off
## (the honest average). The budgets apply to the unprofiled run: the
## average and the 99th-percentile tick. The worst single tick is printed
## but not budgeted: it is noise. Lower the budgets as steps land.
##
##   BENCH_SEED=8           another world (the log uses 7)
##   BENCH_SEEDS=7,8,9      each in turn, then the median of their averages
##   BENCH_PROFILE=0        only the unprofiled run; =1 only the profiled one
##   BENCH_WORLD=quiet      online peak 100 at 4 am: an empty night
##   BENCH_WORLD=big        every zone twice (`<name>_b`, its exits to the
##                          copies) and online peak 1,200: how the cost grows
##   BENCH_ALLNEAR=1        every zone at full rules (far tier and outline off)
##   BENCH_OUTLINE=1        the far world in outline (S7) on; =0 off

const World = preload("res://sim/world.gd")
const Sessions = preload("res://sim/sessions.gd")
const MapLoader = preload("res://sim/map_loader.gd")
## The tests' helpers: the bench's world is their session_world.
const Base = preload("res://tests/base.gd")

const BUDGET_AVG_US := 18000
const BUDGET_P99_US := 25000
const WARMUP_TICKS := 1200
const MEASURE_TICKS := 2400
## Keys of w.prof that are a maximum or a label, not a sum over ticks.
const NOT_SUMS := ["zone_max", "zone_max_name", "finish_max", "steps"]


func _init() -> void:
	var seeds: Array[int] = []
	var listed: String = OS.get_environment("BENCH_SEEDS")
	if listed != "":
		for part in listed.split(","):
			seeds.append(int(part))
	else:
		seeds.append(int(OS.get_environment("BENCH_SEED")) if OS.get_environment("BENCH_SEED") != "" else 7)
	var kind: String = OS.get_environment("BENCH_WORLD")
	var mode: String = OS.get_environment("BENCH_PROFILE")
	var code := 0
	var averages: Array[int] = []
	for seed_value in seeds:
		if seeds.size() > 1:
			print("\n==== seed %d" % seed_value)
		var r: Dictionary = _bench(seed_value, kind, mode)
		averages.append(int(r["avg"]))
		code = maxi(code, int(r["code"]))
	if seeds.size() > 1:
		var sorted := averages.duplicate()
		sorted.sort()
		print("\n==== seeds %s: averages %s us, median %d us" % [str(seeds), str(averages), sorted[sorted.size() / 2]])
	quit(code)


## One world: build, warm up, measure; prints the report. Returns the
## budgeted average and an exit code.
func _bench(seed_value: int, kind: String, mode: String) -> Dictionary:
	var t_build: int = Time.get_ticks_msec()
	var w = _world(seed_value, kind)
	# As the game runs it (docs/SPEED.md S1): no events built for zones the
	# player is not in. (The field is checked: the bench also runs on older
	# commits.)
	if "far_events" in w:
		w.far_events = false
	# BENCH_OUTLINE=1 / 0: the far world in outline on or off (SPEED S7).
	if OS.get_environment("BENCH_OUTLINE") != "" and "outline_on" in w:
		w.outline_on = OS.get_environment("BENCH_OUTLINE") == "1"
	# BENCH_ALLNEAR=1: every zone at full rules (no far tier, no outline): what the
	# world costs when players are in all of it (docs/SCALE.md).
	if OS.get_environment("BENCH_ALLNEAR") == "1":
		w.far_zones = false
		w.outline_on = false
	print("built %s world, seed %d, in %.1f s" % [kind if kind != "" else "evening", seed_value, (Time.get_ticks_msec() - t_build) / 1000.0])
	for i in WARMUP_TICKS:
		w.step()
	var profiled: Dictionary = {}
	var plain: Dictionary = {}
	if mode != "0":
		profiled = _measure(w, true)
	if mode != "1":
		plain = _measure(w, false)
	# Budgets and the summary lines use the unprofiled run when there is one.
	var main: Dictionary = plain if not plain.is_empty() else profiled
	var all: Array = main["ticks"]

	print("")
	print("zones: %d" % w.zones.size())
	var counts: Dictionary = _count(w)
	for k in ["player", "adventurer", "creature", "soldier", "townsfolk", "caravan"]:
		print("  %-11s %d" % [k, int(counts.get(k, 0))])
	print("")
	print("ticks measured: %d (after %d warm-up)%s" % [MEASURE_TICKS, WARMUP_TICKS, "" if mode != "" else ", twice: profiled, then not"])
	print("average tick:   %d us (budget %d; %s)" % [main["avg"], BUDGET_AVG_US, "profiler off" if not plain.is_empty() else "profiler on"])
	if not plain.is_empty() and not profiled.is_empty():
		print("profiled average: %d us (the profiler's own cost: %d us)" % [profiled["avg"], int(profiled["avg"]) - int(plain["avg"])])
	print("worst tick:     %d us (not budgeted: noise), at tick %d" % [main["worst"], main["worst_tick"]])
	print("median, 99th:   %d us, %d us (99th budget %d); ticks over 30 ms: %d" % [all[MEASURE_TICKS / 2], all[MEASURE_TICKS * 99 / 100], BUDGET_P99_US, all.filter(func(x): return x > 30000).size()])
	if not profiled.is_empty():
		var prof: Dictionary = profiled["prof"]
		print("")
		print("per tick, microseconds (profiled run, w.prof / %d), largest first:" % MEASURE_TICKS)
		var times: Array = []
		var counters: Array = []
		for key in prof:
			if key in NOT_SUMS:
				continue
			var per: float = float(prof[key]) / MEASURE_TICKS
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
		print("slowest zone: %s, %d us; slowest tick finish: %d us; the player's zone (%s): %.1f us a tick" % [
			str(prof.get("zone_max_name", "?")), int(prof.get("zone_max", 0)), int(prof.get("finish_max", 0)),
			w.player.zone, float(prof.get("zone_player", 0)) / MEASURE_TICKS])

	var code := 0
	if int(main["avg"]) > BUDGET_AVG_US:
		print("OVER BUDGET: average %d us > %d us" % [main["avg"], BUDGET_AVG_US])
		code = 1
	var p99: int = all[MEASURE_TICKS * 99 / 100]
	if p99 > BUDGET_P99_US:
		print("OVER BUDGET: 99th %d us > %d us" % [p99, BUDGET_P99_US])
		code = 1
	if code == 0:
		print("within budget")
	return {"avg": main["avg"], "code": code}


## MEASURE_TICKS ticks, with the profiler on or off.
func _measure(w, profiled: bool) -> Dictionary:
	w.profile = profiled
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
	all.sort()
	return {"avg": total / MEASURE_TICKS, "worst": worst, "worst_tick": worst_tick, "ticks": all, "prof": w.prof.duplicate()}


## The bench's world: the evening (600 online at 8 pm), quiet (100 at
## 4 am), or big (every zone twice, 1,200 online).
func _world(seed_value: int, kind: String):
	if kind == "quiet":
		return Base.new().session_world(100, 4.0, seed_value)
	if kind != "big":
		return Base.new().session_world(600, 20.0, seed_value)
	var index = JSON.parse_string(FileAccess.get_file_as_string("res://maps/world.json"))
	var first = MapLoader.load_file("res://maps/%s.json" % index["start"])
	var w = World.new(seed_value, first)
	w.sessions = true
	# BENCH_PEAK: the online peak (1,200 by default). The roster logs everyone
	# into the original zones (the copies are not in maps/world.json), so
	# 1,200 doubles the crowd near the player; 600 measures the zones alone.
	w.online_peak = int(OS.get_environment("BENCH_PEAK")) if OS.get_environment("BENCH_PEAK") != "" else 1200
	w.hour = 20.0
	w.spawn_player(first.spawn, "warrior")
	w.populate()
	for name in index["maps"]:
		if name != index["start"]:
			w.add_zone(MapLoader.load_file("res://maps/%s.json" % name))
	# The copies: same maps under `<name>_b`, their exits leading to copies.
	for name in index["maps"]:
		var m = MapLoader.load_file("res://maps/%s.json" % name)
		m.name = "%s_b" % name
		for at in m.exits:
			m.exits[at]["to"] = "%s_b" % str(m.exits[at]["to"])
		w.add_zone(m)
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
