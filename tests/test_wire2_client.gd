extends "res://tests/base.gd"
## The client side of wire v2 (SCALE.md section 15).

const Wire = preload("res://sim/link/wire.gd")
const Wire2 = preload("res://sim/link/wire2.gd")
const LocalLink = preload("res://sim/link/local_link.gd")

const TESTS: Array[String] = [
	"test_wire2_client_pipeline",
]


## Wire v2 on the client side (SCALE.md section 15): bodies kept by applying
## v2 sections, then built into a snapshot as the view does, equal the v1
## snapshot of the same tick, over a walking viewer with a friend, a ghost
## and a hidden body, from the shipped world.
func test_wire2_client_pipeline() -> void:
	var w = shipped_world()
	var here: String = w.map.name
	var at: Vector2i = w.player.pos
	var b = w.add_player(here, at + Vector2i(1, 0), "warrior", "human", "Bea", "concord")
	var c = w.add_player(here, at + Vector2i(0, 1), "mage", "human", "Cid", "host")
	c.ghost = true
	var link = LocalLink.new(w, w.player.id)
	var state := {}
	var body_cache := {}
	var ok := true
	var n := 0
	for t in range(30):
		w.step()
		if t == 8:
			b.hidden = true
		if t == 16:
			b.hidden = false
			b.hp = max(1, b.hp - 2)
		w.player.pos += Vector2i(1 if t % 2 == 0 else 0, 0)
		var cache := {}
		link.invalidate()
		var plain = link.wire_snapshot(cache)
		var want: Dictionary = Wire.snapshot_to_state(plain)
		var sec: PackedByteArray = Wire2.section(state.get("bodies", {}), want["bodies"], cache.get("w2", {}))
		var bodies: Dictionary = state.get("bodies", {}).duplicate()
		if not Wire2.apply(sec, bodies):
			ok = false
			break
		var got: Dictionary = want.duplicate()
		got["bodies"] = bodies
		var snap = Wire.state_to_snapshot(got, plain.zone, body_cache)
		var ref = Wire.state_to_snapshot(want, plain.zone, {})
		if snap.bodies.keys().size() != ref.bodies.keys().size() or snap.me == null or snap.me.pos != ref.me.pos:
			ok = false
		for id in ref.bodies:
			var x = snap.bodies.get(id)
			if x == null or x.pos != ref.bodies[id].pos or x.hp != ref.bodies[id].hp or x.ghost != ref.bodies[id].ghost or x.hidden != ref.bodies[id].hidden:
				ok = false
		state = got
		n += 1
	check(ok and n == 30, "v2 sections applied tick after tick give the viewer's v1 snapshot bodies (%d ticks)" % n)
