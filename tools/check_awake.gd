extends SceneTree
## docs/SPEED.md S3: World.check_awake every 20 ticks through 2,400 ticks of
## the bench world (seed 7, or BENCH_SEED). Exits 1 on any sleeper that
## should be awake.
##
##   godot --headless --path . --script res://tools/check_awake.gd
const Base = preload("res://tests/base.gd")

func _init() -> void:
	var seed_value: int = int(OS.get_environment("BENCH_SEED")) if OS.get_environment("BENCH_SEED") != "" else 7
	var w = Base.new().session_world(600, 20.0, seed_value)
	w.far_events = false
	var wrong: Array = []
	var checks := 0
	var most := 0
	for t in range(2400):
		w.step()
		if t % 20 == 19:
			checks += 1
			wrong.append_array(w.check_awake())
			var n := 0
			for zn in w.zones:
				n += w.zones[zn].get("asleep", {}).size()
			most = maxi(most, n)
	print("%d checks over 2,400 ticks, at most %d bodies asleep (or dead and waiting): %d wrong" % [checks, most, wrong.size()])
	for line in wrong.slice(0, 10):
		print("  ", line)
	quit(0 if wrong.is_empty() else 1)
