extends "res://sim/link/game_link.gd"
## The in-process link: wraps a World exactly as the view used it. Intents
## are queued and applied at the start of a tick, just before `step_begin`
## (where the view's held keys were applied), so the world does not change.
## Owns the clock for now (ENGINE T4): `advance` is the loop that lived in
## `view/main.gd`'s `_process`.

const World = preload("res://sim/world.gd")
const Data = preload("res://sim/data.gd")
const Snapshot = preload("res://sim/link/snapshot.gd")
const Body = preload("res://sim/link/body.gd")

## Microseconds of one frame a tick's zones may use (was FRAME_SLICE_US).
var slice_us := 2500
var world: World
var _acc := 0.0
var _zones := {}


func _init(w: World) -> void:
	world = w


func flush() -> int:
	var n := queue.size()
	var p = world.player
	for it in queue:
		_apply(p, it["name"], it["args"])
	queue.clear()
	return n


func _apply(p, name: String, a: Array) -> void:
	match name:
		"move": world.try_move(p, a[0])
		"attack": world.try_attack(p)
		"shoot": world.try_shoot(p, a[0])
		"throw_item": world.try_throw(p, a[0], a[1])
		"cast": world.try_cast(p, a[0], a[1])
		"use_item": world.activate_item(p, a[0])
		"gather": world.try_gather(p)
		"pickup":
			if not world.try_pickup(p):
				_note("There is nothing here to pick up.")
		"talk":
			if not world.talk(p):
				_note("There is nobody to talk to here.")
		"hide": world.try_hide(p)
		"meditate": world.try_meditate(p)
		"ride": world.try_ride(p)
		"buy": world.try_buy(p, a[0])
		"sell": world.try_sell(p, a[0])
		"craft": world.craft(p, a[0])
		"deposit": world.deposit(p, a[0])
		"withdraw": world.withdraw(p, a[0])
		"deposit_gold": world.deposit_gold(p, a[0])
		"withdraw_gold": world.withdraw_gold(p, a[0])
		"equip": world.equip(p, a[0])
		"unequip": world.unequip(p, a[0])
		"set_hot":
			if world.set_hot(p, a[0], a[1], a[2]):
				var label: String = Data.ITEMS[a[2]]["name"] if a[1] == "item" else Data.SPELLS[a[2]]["name"]
				_note("%s is on quick slot %d." % [label, (int(a[0]) + 1) % 10])
		"clear_hot": world.clear_hot(p, a[0])
		"answer": world.answer(a[0])
		"toggle_safe_mode": world.toggle_safe_mode(p)
		"accept_invite": world.accept_invite()
		"leave_team": world.leave_team()
		"set_team_hold": world.set_team_hold(a[0])
		"touch_priest": world.touch_priest(p, a[0])
		"say": pass
		_: push_error("LocalLink: unknown intent " + name)


## A message the world has no event for (an intent that found nothing to
## do): handed to the screen like any `info` event.
func _note(text: String) -> void:
	world.events.append({"type": "info", "text": text, "zone": world.map.name})


## One whole tick: queued intents, then the world's tick. For tests and
## anything that wants no frame slicing.
func step() -> void:
	flush()
	world.step()


func advance(delta: float) -> float:
	_acc += delta
	var dt: float = 1.0 / World.TICKS_PER_SECOND
	var steps := 0
	if world.mid_tick():
		world.step_some(slice_us)
	while _acc >= dt and steps < 5:
		if world.mid_tick():
			world.step_some(-1)
		if before_tick.is_valid():
			before_tick.call()
		flush()
		world.step_begin()
		world.step_some(slice_us)
		_acc -= dt
		steps += 1
	if steps == 5:
		_acc = 0.0
	return _acc


func snapshot():
	var s := Snapshot.new()
	var p = world.player
	s.tick = world.tick
	s.zone = _zone_info(world.map)
	for id in world.entities:
		var e = world.entities[id]
		if e.hidden and e != p:
			continue
		s.bodies[id] = _body(e, false)
	if not s.bodies.has(p.id):
		s.bodies[p.id] = _body(p, true)
	s.me = _body(p, true)
	for at in world.ground:
		s.ground[at] = world.ground[at]
	s.question = world.question()
	s.facing = {"vendor": world.facing_vendor(p), "crafter": world.crafter_trade(p), "banker": world.facing_banker(p)}
	s.events = take_events()
	return s


func take_events() -> Array:
	var out: Array = []
	for ev in world.events:
		if str(ev.get("zone", world.map.name)) == world.map.name or ev.get("global", false):
			out.append(ev)
	world.events.clear()
	return out


func _zone_info(m):
	var zi = _zones.get(m.name)
	if zi == null:
		zi = Snapshot.ZoneInfo.new()
		_zones[m.name] = zi
		zi.name = m.name
		zi.title = m.title
		zi.kind = m.kind
		zi.biome = m.biome
		zi.landmass = m.landmass
		zi.dungeon = m.dungeon
		zi.floor = m.floor
		zi.width = m.width
		zi.height = m.height
		zi.exits = m.exits
		zi.safe_rect = m.safe_rect
	# Tiles and props change in play (ore, trees): handed on each time.
	zi.cells = m.cells
	zi.props = m.props
	return zi


func _body(e, mine: bool):
	var b := Body.new()
	b.id = e.id
	b.kind = e.kind
	b.template = e.template
	b.class_id = e.class_id
	b.race_id = e.race_id
	b.display_name = e.display_name
	b.gender = e.gender
	b.head = e.head
	b.side = e.side
	b.group = e.group
	b.army = e.army
	b.rank = e.rank
	b.color = e.color
	b.tint = e.tint
	b.pos = e.pos
	b.prev_pos = e.prev_pos
	b.heading = e.heading
	b.hp = e.hp
	b.max_hp = e.max_hp
	b.level = e.level
	b.alive = e.alive
	b.ghost = e.ghost
	b.hidden = e.hidden
	b.hostile = e.hostile
	b.sailing = e.sailing
	b.mounted = e.mounted
	b.meditating = e.meditating
	b.carrying = e.carrying
	b.activity = e.activity
	b.errand = e.errand
	b.booked = e.booked
	b.moved_tick = e.moved_tick
	b.move_delay = e.move_delay
	b.target_id = e.target_id
	b.zone = e.zone
	b.equipment = e.equipment.duplicate()
	for which in b.cooldown:
		b.cooldown[which] = world.cooldown_left(e, which)
	for name in e.effects:
		b.effects[name] = world.effect_left(e, name)
	if mine:
		b.private = true
		b.mana = e.mana
		b.max_mana = e.max_mana
		b.sta = e.sta
		b.max_sta = e.max_sta
		b.xp = e.xp
		b.gold = e.gold
		b.attrs = e.attrs.duplicate()
		b.skills = e.skills.duplicate()
		b.inventory = e.inventory.duplicate()
		b.bank = e.bank.duplicate()
		b.bank_gold = e.bank_gold
		b.hotbar = e.hotbar.duplicate(true)
		b.bestiary = e.bestiary.duplicate(true)
		b.points = e.points.duplicate()
		b.reputation = e.reputation.duplicate()
		b.quests = e.quests.duplicate(true)
		b.home_zone = e.home_zone
		b.origin = e.origin
		b.pardon_left = e.pardon_left
		b.former_side = e.former_side
		b.gate_at = e.gate_at
		b.safe_mode = e.safe_mode
		b.newcomer = e.newcomer
		b.spell_ready = e.spell_ready.duplicate()
		b.claimed_by = e.claimed_by
		b.rich = e.rich
	return b
