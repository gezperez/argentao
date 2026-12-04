extends RefCounted
## The dump format of docs/ENGINE.md 4.3: text both engines write, one line
## per thing, so two engines are compared with a diff and a difference shows
## the tick and the body where it starts. Written from GDScript here; the C++
## engine writes the same lines.
##
## A tick is:
##   tick <n> rng <the world's own dice state (SV3: w.rng is the dice of the zone in use)>
##   zone <name> steps <n> rng <the zone's own dice state, or ->
##   body <id> <kind> <zone> <x>,<y> hp <h> mana <m> alive <0|1> tgt <id>
##        t <move_at>,<attack_at>,<cast_at>,<item_at>,<wait_until>
##        act <activity> bag <hash of the bag and what is worn>
##   event <type> <key>=<value>... (keys sorted)
## Bodies in id order, zones in name order, events in the order emitted.


static func bag_hash(e) -> int:
	var parts: PackedStringArray = []
	var keys: Array = e.inventory.keys()
	keys.sort()
	for k in keys:
		parts.append("%s:%d" % [k, int(e.inventory[k])])
	var worn: Array = e.equipment.keys()
	worn.sort()
	for k in worn:
		parts.append("@%s:%s" % [k, str(e.equipment[k])])
	return hash(",".join(parts))


static func body_line(e, zone: String) -> String:
	return "body %d %s %s %d,%d hp %d mana %d alive %d tgt %d t %d,%d,%d,%d,%d act %s bag %d" % [
		e.id, e.kind, zone, e.pos.x, e.pos.y, e.hp, e.mana, 1 if e.alive else 0, e.target_id,
		e.move_at, e.attack_at, e.cast_at, e.item_at, e.wait_until, str(e.activity), bag_hash(e)]


static func event_line(ev: Dictionary) -> String:
	var keys: Array = ev.keys()
	keys.sort()
	var parts: PackedStringArray = ["event", str(ev.get("type", ""))]
	for k in keys:
		if k != "type":
			parts.append("%s=%s" % [k, str(ev[k])])
	return " ".join(parts)


## The whole state of tick `w.tick` as lines; the events are those emitted
## since `events` was last cleared (the caller clears them after the dump).
static func tick_lines(w) -> PackedStringArray:
	var out := PackedStringArray()
	out.append("tick %d rng %d" % [w.tick, w.world_dice.state])
	var names: Array = w.zones.keys()
	names.sort()
	var bodies: Array = []
	for name in names:
		var z: Dictionary = w.zones[name]
		out.append("zone %s steps %d rng %s" % [name, int(z.get("steps", -1)), str(z["rng"].state) if z.has("rng") else "-"])
		for id in z["entities"]:
			bodies.append([z["entities"][id], name])
	bodies.sort_custom(func(a, b): return a[0].id < b[0].id)
	for b in bodies:
		out.append(body_line(b[0], b[1]))
	for ev in w.events:
		out.append(event_line(ev))
	return out
