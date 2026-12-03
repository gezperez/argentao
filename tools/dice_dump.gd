extends SceneTree
## The GDScript half of the dice test (docs/ENGINE.md E2): the calls
## engine/apps/dice_dump.cpp makes, through sim/dice.gd, printed the same way
## (result as 8 bytes of a double in hex, then the state).
##   SEED=7 DRAWS=2000 godot --headless --path . --script res://tools/dice_dump.gd

const Dice = preload("res://sim/dice.gd")


func _hex(v: float) -> String:
	return PackedFloat64Array([v]).to_byte_array().hex_encode()


func _init() -> void:
	var seed_value := int(OS.get_environment("SEED"))
	var n := int(OS.get_environment("DRAWS"))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out := PackedStringArray()
	out.append("seed %d state %d" % [seed_value, rng.state])
	for i in range(n):
		out.append("between %s %d" % [_hex(float(Dice.between(rng, -3, 9 + i % 50))), rng.state])
		out.append("between1 %s %d" % [_hex(float(Dice.between(rng, 1, 6))), rng.state])
		out.append("unit %s %d" % [_hex(Dice.unit(rng)), rng.state])
		out.append("unit_between %s %d" % [_hex(Dice.unit_between(rng, 0.5, 3.25 + i % 7)), rng.state])
		out.append("normal %s %d" % [_hex(Dice.normal(rng, 10.0, 2.5)), rng.state])
	print("\n".join(out))
	quit()
