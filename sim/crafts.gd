extends RefCounted
## Gathering, crafting, meditation, hiding, herbs and thrown weapons (docs/PLAN.md 7.3, 7.9).
## Moved out of sim/world.gd (docs/SPLIT.md); no rule changed. Static and
## node-free; `w` is the world.

const Combat = preload("res://sim/combat.gd")
const Data = preload("res://sim/data.gd")
const Events = preload("res://sim/events.gd")
const Dice = preload("res://sim/dice.gd")


## Works the tile the entity faces: chops a tree, mines a rock or fishes.
static func try_gather(w, e) -> bool:
	if not e.alive or w.tick < e.attack_at:
		return false
	if w._blocked(e, "gather"):
		return false
	# Digging up an event's Relic (FACTIONS 7) is gathering too.
	if Events.try_dig(w, e):
		return true
	var tile: int = w.map.get_tile(e.pos + e.heading)
	if not w.GATHER.has(tile) or not w.map.in_bounds(e.pos + e.heading):
		return false
	var g: Dictionary = w.GATHER[tile]
	e.attack_at = w._after(e, e.attack_at, w.GATHER_DELAY)
	if e.sta < w.GATHER_STAMINA:
		w._tell(e, "You are too tired to work.")
		return false
	if int(e.inventory.get(g["tool"], 0)) <= 0:
		w._tell(e, "You need a %s for that." % Data.ITEMS[g["tool"]]["name"].to_lower())
		return false
	var skill: int = int(e.skills.get(g["skill"], 0))
	var face: Vector2i = e.pos + e.heading
	if skill < int(g.get("min", 0)):
		w._tell(e, "This rock is too hard for you: it needs Mining %d." % int(g["min"]))
		return false
	var worked: Dictionary = w.zones[w.map.name].get("worked", {})
	if w.tick < int(worked.get(face, 0)):
		w._tell(e, "This face is worked out for now. Try another, or come back later.")
		return false
	var cost: int = int(g.get("stamina", w.GATHER_STAMINA))
	if e.sta < cost:
		w._tell(e, "You are too tired to work.")
		return false
	e.sta -= cost
	Combat.try_raise(w.rng, e, "survival", true, true)  # R8b: effort, a quarter of a blow
	e.skills[g["skill"]] = skill
	var base: float = float(g.get("chance", 0.35))
	var found: bool = Dice.unit(w.rng) < clampf(base + skill * 0.006, 0.0, 0.95)
	if found and g.has("rest"):
		worked[face] = w.tick + int(g["rest"])
		w.zones[w.map.name]["worked"] = worked
	Combat.try_raise(w.rng, e, g["skill"], found)
	if not found:
		w._emit("gather", {"pos": e.pos + e.heading, "text": "..."})
		return true
	var got_item: String = g["item"]
	if got_item == "herb":
		got_item = _pick_herb(w, e)
	if not w.add_item(e, got_item):
		w._tell(e, "Your bag is full.")
		return true
	var extra := 0
	if Dice.unit(w.rng) < mini(int(e.skills.get("luck", 0)), Combat.SKILL_CAP) * 0.002:
		if w.add_item(e, got_item):
			extra = 1
	Combat.try_raise(w.rng, e, "luck", extra > 0)
	w._emit("gather", {"pos": e.pos + e.heading, "text": "+%d %s" % [1 + extra, Data.ITEMS[got_item]["name"]]})
	return true


static func facing_crafter(w, e) -> bool:
	var target = w.entity_at(e.pos + e.heading)
	return target != null and target.alive and target.crafter


## Forges an item at the smith the entity is facing.
static func craft(w, e, item_id: String) -> bool:
	if not w.serves(e):
		return false
	if not facing_crafter(w, e) or not Data.RECIPES.has(item_id):
		return false
	var recipe: Dictionary = Data.RECIPES[item_id]
	# Each artisan works one trade (PLAN 7.3), trained by its own skill.
	var trade: String = crafter_trade(w, e)
	if str(recipe.get("trade", "smithing")) != trade:
		return false
	var verb: String = str(Data.TRADES[trade]["verb"])
	var label: String = Data.ITEMS[item_id]["name"]
	if int(e.skills.get(trade, 0)) < int(recipe["skill"]):
		w._emit("info", {"text": "You need %s %d to %s a %s." % [Data.SKILL_LABELS[trade], int(recipe["skill"]), verb, label]})
		return false
	for need in recipe["needs"]:
		if int(e.inventory.get(need, 0)) < int(recipe["needs"][need]):
			w._emit("info", {"text": "You lack the materials for a %s." % label})
			return false
	for need in recipe["needs"]:
		for i in range(int(recipe["needs"][need])):
			w._take(e, need)
	var made: int = int(recipe.get("makes", 1))
	if not w.add_item(e, item_id, made):
		w.drop_on_ground(e.pos, item_id, made, 0)
	Combat.try_raise(w.rng, e, trade, true)
	if made > 1:
		w._emit("info", {"text": "You %s %d %ss." % [verb, made, label.to_lower()]})
	else:
		w._emit("info", {"text": "You %s a %s." % [verb, label.to_lower()]})
	return true


## The trade of the artisan the character faces ("" when none).
static func crafter_trade(w, e) -> String:
	var target = w.entity_at(e.pos + e.heading)
	if target == null or not target.alive or not target.crafter:
		return ""
	return str(Data.NPCS.get(target.template, {}).get("trade", "smithing"))


## Which herb a patch gives: mostly redleaf, often bluebell, rarely sunroot
## (a little likelier with Herbalism).
static func _pick_herb(w, e) -> String:
	var skill: int = mini(int(e.skills.get("herbalism", 0)), Combat.SKILL_CAP)
	var roll: float = Dice.unit(w.rng) * 100.0
	var rare: float = 5.0 + skill * 0.05
	if roll < rare:
		return "sunroot"
	if roll < rare + 35.0:
		return "bluebell"
	return "redleaf"


## Throws a knife or an axe from the bag at whoever stands on `target_pos`:
## no bow needed, short range, its own skill (Throwing).
static func try_throw(w, e, item_id: String, target_pos: Vector2i) -> bool:
	if not e.alive or w.tick < e.attack_at or w._blocked(e, "shoot"):
		return false
	var item: Dictionary = Data.ITEMS.get(item_id, {})
	if not item.get("throw", false) or int(e.inventory.get(item_id, 0)) <= 0:
		return false
	if e.level < int(item.get("level", 1)):
		w._tell(e, "You need level %d to throw that well." % int(item["level"]))
		return false
	var target = w.entity_at(target_pos)
	if target == null or not target.alive or not w._can_harm(e, target):
		return false
	if w.distance(e.pos, target.pos) > int(item.get("range", 4)):
		w._tell(e, "Too far to throw.")
		return false
	if not w.has_los(e.pos, target.pos):
		w._tell(e, "You cannot see the target.")
		return false
	if w.peaceful(e, target):
		w._tell(e, "You cannot fight inside the town.")
		return false
	if e.sta < w.ATTACK_STAMINA:
		w._tell(e, "You are too tired to fight.")
		return false
	e.sta -= w.ATTACK_STAMINA
	Combat.try_raise(w.rng, e, "survival", true, true)  # R8b: effort, a quarter of a blow
	e.attack_at = w._after(e, e.attack_at, w.ATTACK_DELAY)
	_act_breaks_stillness(w, e)
	w._take(e, item_id)
	var d: Vector2i = target.pos - e.pos
	e.heading = Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
	if w._heard():
		w._emit("shot", {"from": e.pos, "to": target.pos})
	var skill: int = mini(int(e.skills.get("throwing", 0)), Combat.SKILL_CAP)
	var chance: float = clampf(Data.THROW_BASE + skill * Data.THROW_PER_SKILL + float(Data.CLASSES.get(e.class_id, {}).get("throw", 0.0)) - Combat.evasion_power(target) * 0.002, 0.1, 0.95)
	var hit: bool = Dice.unit(w.rng) < chance
	Combat.try_raise(w.rng, e, "throwing", hit)
	if not hit:
		if w._heard():
			w._emit("miss", {"pos": target.pos, "attacker": e.display_name, "target": target.display_name, "weapon": "thrown"})
		return true
	if w._shield_stops(target, e):
		return true
	var dmg: int = Dice.between(w.rng, int(item["min_hit"]), int(item["max_hit"])) + skill / 10 + e.level / 4
	w._damage(target, maxi(1, dmg), e, false, "thrown")
	return true


## F6: sit and meditate, or stand up. Only with mana to recover and no fight
## in the last few seconds.
static func try_meditate(w, e) -> bool:
	if not e.alive or e.ghost:
		return false
	if e.mounted != "":
		w._tell(e, "Not on horseback.")
		return false
	if e.meditating:
		e.meditating = false
		w._tell(e, "You stop meditating.")
		w._emit("meditate", {"pos": e.pos, "id": e.id, "on": false})
		return true
	if e.max_mana <= 0:
		w._tell(e, "You have no mana to gather.")
		return false
	if e.mana >= e.max_mana:
		w._tell(e, "Your mana is already full.")
		return false
	if w.tick - e.last_fight < Data.CALM_TICKS / 2:
		w._tell(e, "Not in the middle of a fight.")
		return false
	e.meditating = true
	end_hide(w, e)
	w._tell(e, "You sit down and meditate (+%d mana a second)." % Combat.meditation_gain(e))
	w._emit("meditate", {"pos": e.pos, "id": e.id, "on": true})
	return true


static func _meditate_second(w, e) -> void:
	e.mana = mini(e.max_mana, e.mana + Combat.meditation_gain(e))
	Combat.try_raise(w.rng, e, "meditation", true)
	if e.mana >= e.max_mana:
		e.meditating = false
		w._tell(e, "Your mana is full. You stand up.")
		w._emit("meditate", {"pos": e.pos, "id": e.id, "on": false})


## O: one try at hiding. It may fail; every try trains the skill. Not in a
## fight's thick, not while carrying the Relic, and not too fast.
static func try_hide(w, e) -> bool:
	if not e.alive or e.ghost or e.hidden or e.mounted != "":
		return false
	if e.effects.has("veiled"):
		return false
	if w.tick < e.hide_ready:
		# After a hide ends there is a rest (TWEAKS R7): say how long is left.
		if e.hide_ready - w.tick > Data.HIDE_TRY_TICKS:
			w._tell(e, "You cannot hide again for %d seconds." % int(ceil(float(e.hide_ready - w.tick) / w.TICKS_PER_SECOND)))
		return false
	e.hide_ready = w.tick + Data.HIDE_TRY_TICKS
	if e.carrying != "":
		w._tell(e, "Not with the Relic.")
		return false
	if e.sta < Data.HIDE_STAMINA:
		w._tell(e, "You are too tired to hide.")
		return false
	e.sta -= Data.HIDE_STAMINA
	Combat.try_raise(w.rng, e, "survival", true, true)  # R8b: effort, a quarter of a blow
	var ok: bool = Dice.unit(w.rng) < Combat.hide_chance(e)
	Combat.try_raise(w.rng, e, "hiding", ok)
	if not ok:
		w._tell(e, "You fail to hide.")
		return false
	e.hidden = true
	e.meditating = false
	var skill: int = mini(int(e.skills.get("hiding", 0)), Combat.SKILL_CAP)
	var lasts: int = Data.HIDE_MIN_TICKS + (Data.HIDE_MAX_TICKS - Data.HIDE_MIN_TICKS) * skill / Combat.SKILL_CAP
	e.effects["hidden"] = w._due(e, lasts)
	# Whatever was after it loses track.
	for id in w.entities:
		var c = w.entities[id]
		if c.target_id == e.id:
			c.target_id = -1
			c.threat.erase(e.id)
	w._tell(e, "You are hidden for %d seconds. Acting or being hit gives you away; you may walk, slowly." % (lasts / w.TICKS_PER_SECOND))
	w._emit("hide", {"pos": e.pos, "id": e.id, "on": true})
	return true


## Attacking, shooting or casting: meditation ends; from hiding, the blow is
## an ambush (it hits harder) and gives you away.
static func _act_breaks_stillness(w, e) -> void:
	if e.meditating:
		e.meditating = false
		w._emit("meditate", {"pos": e.pos, "id": e.id, "on": false})
	if e.hidden:
		e.ambush = true
		# The caster's own act ends a Veil (SPELLS S3).
		e.effects.erase("veiled")
		end_hide(w, e)
	w._gate_closes(e)


## A hide ends, for any reason (TWEAKS R7): seen again, and no hiding for a
## while after one that was a hide (a Veil's end carries no rest).
static func end_hide(w, e) -> void:
	if not e.hidden:
		return
	e.hidden = false
	if e.effects.has("hidden"):
		e.effects.erase("hidden")
		e.hide_ready = maxi(e.hide_ready, w.tick + Data.HIDE_REST_TICKS)
	w._emit("hide", {"pos": e.pos, "id": e.id, "on": false})


static func _still_broken(w, e, why: String) -> void:
	w._gate_closes(e)
	if e.meditating:
		e.meditating = false
		w._tell(e, "Your meditation is broken." if why == "hit" else "You stop meditating.")
		w._emit("meditate", {"pos": e.pos, "id": e.id, "on": false})
	if e.hidden and not e.effects.has("veiled"):
		w._tell(e, "You are seen!")
		end_hide(w, e)
