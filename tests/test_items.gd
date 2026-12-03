extends "res://tests/base.gd"
const Quests = preload("res://sim/quests.gd")
const Rules = preload("res://sim/link/rules.gd")
## Shops, gear, loot, the bank, trades and crafting, quests, the bestiary, quick slots.

const TESTS: Array[String] = [
	"test_vendor",
	"test_potion",
	"test_equipment",
	"test_selling_and_bag_limit",
	"test_drops",
	"test_ground_loot",
	"test_bank",
	"test_trades",
	"test_new_quests",
	"test_kill_quests",
	"test_fetch_quest",
	"test_crafting",
	"test_item_rules",
	"test_item_sources",
	"test_drop_rules",
	"test_item_ladder",
	"test_item_lines",
	"test_jewellery",
	"test_magician",
	"test_warding_knot",
	"test_bestiary",
	"test_item_tiers_and_traits",
	"test_everyone_starts_dressed",
	"test_quick_slots",
	"test_gathering",
]


func test_vendor() -> void:
	var w = open_world()
	var p = w.player
	check(not w.try_buy(p, "red_potion"), "cannot buy from thin air")
	w.spawn_npc("merchant", Vector2i(6, 5))
	p.heading = Vector2i(1, 0)
	p.gold = 25
	check(w.try_buy(p, "red_potion"), "buying from the merchant works")
	check(p.gold == 5 and p.inventory["red_potion"] == 4, "gold and stock are updated")
	check(not w.try_buy(p, "red_potion"), "cannot buy without gold")


func test_potion() -> void:
	var w = open_world()
	var p = w.player
	p.hp = 20
	check(w.use_item(p, "red_potion"), "potion is used")
	check(p.hp == 55 and p.inventory["red_potion"] == 2, "potion heals and is consumed")
	p.inventory["red_potion"] = 0
	check(not w.use_item(p, "red_potion"), "cannot use a potion you do not have")


func test_equipment() -> void:
	var w = open_world()
	var p = w.player
	check(p.equipment["weapon"] == "rusty_sword", "player starts with a sword in hand")
	# The starting kit (TWEAKS R5) is taken off: these checks start bare.
	p.equipment = {"weapon": "rusty_sword"}
	p.level = 20
	var base_max: int = Combat.attack_max(p)
	w.add_item(p, "iron_sword")
	check(w.activate_item(p, "iron_sword"), "gear is equipped from the bag")
	check(p.equipment["weapon"] == "iron_sword", "the new weapon is worn")
	check(p.inventory.get("rusty_sword", 0) == 1 and not p.inventory.has("iron_sword"), "the old weapon goes back to the bag")
	check(Combat.attack_max(p) > base_max + 8, "a better weapon raises damage a lot")
	check(Combat.weapon_range(p) == Vector2i(4, 7), "the weapon's own range is what is rolled")
	var armor_before: Vector2i = Combat.body_defense(p)
	var evasion_before: float = Combat.evasion_power(p)
	w.add_item(p, "chain_mail")
	w.equip(p, "chain_mail")
	check(Combat.body_defense(p) == armor_before + Vector2i(3, 6), "armor adds its defense range")
	check(Combat.evasion_power(p) == evasion_before - 5.0, "heavy armor lowers evasion")
	w.add_item(p, "wooden_shield")
	w.equip(p, "wooden_shield")
	check(Combat.body_defense(p) == armor_before + Vector2i(4, 8), "a shield stacks with armor on the body")
	check(Combat.head_defense(p) == Vector2i.ZERO, "but neither protects the head")
	w.unequip(p, "shield")
	check(w.unequip(p, "armor"), "gear can be removed")
	check(Combat.body_defense(p) == armor_before and p.inventory["chain_mail"] == 1, "removing gear restores stats and returns it")
	check(not w.unequip(p, "armor"), "an empty slot cannot be removed")
	check(not w.use_item(p, "iron_sword"), "gear is not a consumable")
	check(not w.equip(p, "red_potion"), "a potion cannot be worn")


func test_selling_and_bag_limit() -> void:
	var w = open_world()
	var p = w.player
	w.add_item(p, "leather_cap")
	check(not w.try_sell(p, "leather_cap"), "cannot sell without a merchant")
	w.spawn_npc("merchant", Vector2i(6, 5))
	p.heading = Vector2i(1, 0)
	var gold: int = p.gold
	check(w.try_sell(p, "leather_cap"), "selling to the merchant works")
	check(p.gold == gold + 17 and not p.inventory.has("leather_cap"), "half price is paid and the item is gone")
	p.inventory = {}
	for i in range(Data.MAX_STACKS):
		p.inventory["filler_%d" % i] = 1
	check(not w.add_item(p, "leather_cap"), "a full bag refuses a new stack")
	p.gold = 500
	check(not w.try_buy(p, "leather_cap") and p.gold == 500, "buying with a full bag costs nothing")
	check(not w.unequip(p, "weapon") and p.equipment.has("weapon"), "gear stays on when the bag is full")


func test_drops() -> void:
	var found_item := false
	for seed_value in range(1, 60):
		var w = open_world(seed_value)
		var p = w.player
		p.skills["melee"] = 100
		p.inventory = {}
		p.gold = 0
		var bandit = w.spawn_npc("bandit", Vector2i(6, 5))
		bandit.hp = 1
		p.heading = Vector2i(1, 0)
		for i in range(200):
			if not bandit.alive:
				break
			w.try_attack(p)
			w.step()
		check(p.gold == 0 and p.inventory.is_empty(), "loot never goes straight into the bag")
		check(w.ground.has(Vector2i(6, 5)), "a bandit always leaves gold where it died")
		if w.ground.has(Vector2i(6, 5)) and not w.ground[Vector2i(6, 5)]["items"].is_empty():
			found_item = true
			break
	check(found_item, "creatures sometimes drop items")


func test_ground_loot() -> void:
	var w = open_world()
	var p = w.player
	p.gold = 0
	p.inventory = {}
	check(not w.try_pickup(p), "nothing to pick up on an empty tile")
	w.drop_on_ground(Vector2i(6, 5), "iron_sword", 1, 25)
	w.drop_on_ground(Vector2i(6, 5), "red_potion", 2, 5)
	check(not w.try_pickup(p), "loot on another tile is out of reach")
	w.try_move(p, Vector2i(1, 0))
	check(w.try_pickup(p), "loot under your feet is picked up")
	check(p.gold == 30, "piles of gold add up")
	check(p.inventory.get("iron_sword", 0) == 1 and p.inventory.get("red_potion", 0) == 2, "items go to the bag")
	check(not w.ground.has(Vector2i(6, 5)), "an emptied pile is removed")
	for i in range(Data.MAX_STACKS - p.inventory.size()):
		p.inventory["filler_%d" % i] = 1
	w.drop_on_ground(p.pos, "leather_cap", 1, 7)
	check(w.try_pickup(p) and p.gold == 37, "gold is still collected with a full bag")
	check(w.ground.has(p.pos) and w.ground[p.pos]["items"].has("leather_cap"), "items that do not fit stay on the ground")
	run(w, World.LOOT_TICKS + World.TICKS_PER_SECOND)
	check(not w.ground.has(p.pos), "loot disappears after a while")


func test_bank() -> void:
	var w = open_world()
	var p = w.player
	p.gold = 100
	check(not w.deposit_gold(p, 50), "no banking without a banker")
	w.spawn_npc("banker", Vector2i(6, 5))
	p.heading = Vector2i(1, 0)
	check(w.deposit_gold(p, 60) and p.gold == 40 and p.bank_gold == 60, "gold is deposited")
	check(not w.deposit_gold(p, 41), "cannot deposit more than you carry")
	check(w.withdraw_gold(p, 10) and p.gold == 50 and p.bank_gold == 50, "gold is withdrawn")
	check(not w.withdraw_gold(p, 51), "cannot withdraw more than is stored")
	check(w.deposit(p, "red_potion") and w.deposit(p, "red_potion"), "items are deposited")
	check(p.inventory["red_potion"] == 1 and p.bank["red_potion"] == 2, "counts move between bag and vault")
	check(w.withdraw(p, "red_potion") and p.bank["red_potion"] == 1, "items are withdrawn")
	check(not w.deposit(p, "iron_sword"), "cannot deposit what you do not have")
	# A purse of 10,000 or more is kept whole; the vault is never touched.
	p.gold = 12000
	p.hp = 1
	p.skills["evasion"] = 0
	p.heading = Vector2i(0, 1)
	var wolf = w.spawn_npc("wolf", Vector2i(5, 6))
	wolf.skills["melee"] = 100
	for i in range(400):
		if not p.alive:
			break
		w.step()
	check(not p.alive and p.gold == 12000 and p.bank_gold == 50, "a purse of 10,000 or more and the vault are safe from death")
	var text: String = JSON.stringify(w.save_state())
	var w2 = open_world()
	w2.load_state(JSON.parse_string(text))
	check(w2.player.bank_gold == 50 and w2.player.bank.get("red_potion", 0) == 1, "the vault is saved")


## The trades (PLAN 7.3): Herbalism and Alchemy, Carpentry, Tailoring,
## Cooking, and Throwing.
func test_trades() -> void:
	var maps: Dictionary = all_maps()
	var seen := {}
	for name in maps:
		for s2 in maps[name].spawns:
			seen[s2["template"]] = true
	check(seen.has("carpenter") and seen.has("tailor") and seen.has("alchemist") and seen.has("cook"), "every artisan works in some town")
	var vm = maps["valemoor"]
	var herbs := 0
	for y in range(vm.height):
		for x in range(vm.width):
			if vm.get_tile(Vector2i(x, y)) == Tiles.HERB:
				herbs += 1
	check(herbs >= 10 and not Tiles.blocks(Tiles.HERB), "herb patches grow in the fields and can be walked over (%d in Valemoor)" % herbs)
	# Herbalism: a sickle, a herb, then the patch rests.
	var w = open_world()
	var p = w.player
	var patch: Vector2i = p.pos + Vector2i(0, 1)
	w.map.set_tile(patch, Tiles.HERB)
	p.heading = Vector2i(0, 1)
	check(not w.try_gather(p), "herbs need a sickle")
	p.inventory["sickle"] = 1
	var got := {}
	for i in range(200):
		w.zones[w.map.name]["worked"] = {}
		p.attack_at = 0
		p.sta = p.max_sta
		w.try_gather(p)
	for h in ["redleaf", "bluebell", "sunroot"]:
		got[h] = int(p.inventory.get(h, 0))
	check(got["redleaf"] > got["bluebell"] and got["bluebell"] > got["sunroot"] and got["sunroot"] > 0, "redleaf is common, bluebell less, sunroot rare (%s)" % str(got.values()))
	check(int(p.practice.get("herbalism", 0)) > 0 or int(p.skills["herbalism"]) > 0, "and gathering trains Herbalism")
	# Alchemy at the alchemist, not at the smith.
	var smith = artisan(w, "smith")
	var reds: int = int(p.inventory.get("red_potion", 0))
	check(not w.craft(p, "red_potion"), "the smith brews no potions")
	w.occupancy.erase(smith.pos)
	w.entities.erase(smith.id)
	artisan(w, "alchemist")
	p.inventory["redleaf"] = 4
	check(w.craft(p, "red_potion") and int(p.inventory.get("red_potion", 0)) == reds + 2 and int(p.inventory["redleaf"]) == 2,
		"two redleaf brew two red potions at the alchemist")
	check(int(p.practice.get("alchemy", 0)) > 0 or int(p.skills["alchemy"]) > 0, "brewing trains Alchemy")
	check(not w.craft(p, "greater_red_potion"), "the greater potions need more Alchemy")
	# No antidote (owner, docs/FIXES.md F9): Cure Poison does it. A save
	# that still holds one loads without it, in the bag, vault and slots.
	check(not Data.ITEMS.has("antidote") and not Data.RECIPES.has("antidote"), "there is no antidote to buy or brew")
	var old: Dictionary = p.to_dict()
	old["inventory"]["antidote"] = 2
	old["bank"] = {"antidote": 1, "red_potion": 3}
	old["hotbar"] = [{"kind": "item", "id": "antidote"}, {"kind": "item", "id": "red_potion"}]
	var back = p.get_script().new()
	back.from_dict(old)
	check(not back.inventory.has("antidote") and not back.bank.has("antidote") and int(back.bank.get("red_potion", 0)) == 3,
		"an old save's antidotes are dropped on load; the rest stays")
	check(back.hotbar.size() == 2 and back.hotbar[0].is_empty() and back.hotbar[1]["id"] == "red_potion", "and its quick slot is emptied")
	# Carpentry and Tailoring each at their own bench.
	var c = open_world()
	var q = c.player
	artisan(c, "carpenter")
	q.inventory["wood"] = 3
	check(c.craft(q, "arrow") and int(q.inventory.get("arrow", 0)) >= 15, "the carpenter makes the arrows now")
	check(int(q.practice.get("carpentry", 0)) > 0 or int(q.skills["carpentry"]) > 0, "training Carpentry")
	var t = open_world()
	var r = t.player
	artisan(t, "tailor")
	r.inventory["hide"] = 3
	r.inventory["iron_ore"] = 1
	check(t.craft(r, "dark_dyed_hood") and int(r.inventory.get("dark_dyed_hood", 0)) == 1, "the tailor sews a hood from hides")
	# Cooking: food restores stamina; the stew leaves you well fed.
	var k = open_world()
	var cook = k.player
	artisan(k, "cook")
	cook.skills["cooking"] = 30
	cook.inventory["raw_fish"] = 2
	cook.inventory["raw_meat"] = 2
	cook.inventory["redleaf"] = 1
	check(k.craft(cook, "hunters_stew") and int(cook.inventory.get("hunters_stew", 0)) == 1, "the cook makes a hunter's stew")
	cook.sta = 0
	cook.item_at = 0
	k.use_item(cook, "hunters_stew")
	check(cook.sta >= 60 and cook.effects.has("well_fed"), "eating it restores stamina and leaves you well fed")
	cook.hp = 10
	run(k, World.TICKS_PER_SECOND * 3)
	check(cook.hp >= 13, "well fed, health comes back each second")
	check(Data.NPCS["wolf"]["drops"].any(func(d): return d[0] == "raw_meat"), "beasts leave meat to cook")
	# Throwing: knives from the bag, no bow.
	var h = open_world()
	var thrower = h.player
	thrower.inventory["throwing_knife"] = 20
	var mark = h.spawn_npc("wolf", thrower.pos + Vector2i(3, 0))
	mark.max_hp = 100000
	mark.hp = 100000
	thrower.item_at = 0
	check(not h.use_item(thrower, "throwing_knife") and int(thrower.inventory["throwing_knife"]) == 20, "a thrown weapon is not used up as an item")
	for i in range(15):
		thrower.attack_at = 0
		thrower.sta = thrower.max_sta
		h.try_throw(thrower, "throwing_knife", mark.pos)
	check(int(thrower.inventory["throwing_knife"]) == 5 and mark.hp < 100000, "knives are thrown and some hit (%d hp lost)" % (100000 - mark.hp))
	check(int(thrower.practice.get("throwing", 0)) > 0 or int(thrower.skills["throwing"]) > 0, "throwing trains Throwing")
	var far = h.spawn_npc("wolf", thrower.pos + Vector2i(8, 0))
	thrower.attack_at = 0
	check(not h.try_throw(thrower, "throwing_knife", far.pos), "out of throwing range")


## Quests of the new towns, and the factions' quartermasters (points and
## reputation, one faction only, repeatable).
func test_new_quests() -> void:
	var w = shipped_world()
	var p = w.player
	p.newcomer = false
	p.level = 30
	w.travel("southwood", w.zones["southwood"]["map"].spawn)
	check(face_npc(w, "ranger") and w.talk(p) and p.quests.has("sw_weavers"), "Southwatch's ranger has work in Southwood")
	for i in range(8):
		w._count_kill(p, "cave_weaver")
	var gold: int = p.gold
	w.talk(p)
	check(p.quests["sw_weavers"]["state"] == "done" and p.gold == gold + 300, "eight weavers later, the ranger pays")
	w.travel("obsidian_coast", w.zones["obsidian_coast"]["map"].spawn)
	check(face_npc(w, "steward") and w.talk(p) and p.quests.has("br_drakes"), "Blackreach's steward has work on the Obsidian Coast")
	check(Data.QUESTS["br_matriarch"]["target"] == "obsidian_matriarch" and Data.QUESTS["sw_rootwarden"]["target"] == "rootwarden", "and the new bosses are quest targets")
	# The Concord's quartermaster in Saltmere.
	p.side = "concord"
	p.points = {"concord": 0}
	p.reputation = {}
	w.travel("saltmere", w.zones["saltmere"]["map"].spawn)
	check(face_npc(w, "concord_quartermaster") and w.talk(p) and p.quests.has("fq_concord_captain"), "the Concord's quartermaster gives its people a war quest")
	w._count_kill(p, "ember_captain")
	w.talk(p)
	check(int(p.points["concord"]) == 120 and int(p.reputation.get("concord", 0)) == 60, "paid in faction points and reputation (%s, %s)" % [str(p.points), str(p.reputation)])
	w.talk(p)
	check(p.quests.has("fq_concord_soldiers"), "then the standing order: five Ember soldiers")
	for i in range(5):
		w._count_kill(p, "ember_soldier")
	w.talk(p)
	check(p.quests["fq_concord_soldiers"]["state"] == "done" and int(p.points["concord"]) == 180, "done once")
	w.talk(p)
	check(p.quests.has("fq_concord_soldiers") and p.quests["fq_concord_soldiers"]["state"] == "active", "and it can be taken again")
	# One of the Host gets nothing from the Concord.
	var h = shipped_world()
	h.player.side = "host"
	h.travel("saltmere", h.zones["saltmere"]["map"].spawn)
	face_npc(h, "concord_quartermaster")
	h.talk(h.player)
	check(not h.player.quests.has("fq_concord_captain") and not h.player.quests.has("fq_concord_soldiers"), "the Concord's quartermaster has no work for the Host")
	h.travel("cinder_coast", h.zones["cinder_coast"]["map"].spawn)
	check(face_npc(h, "host_quartermaster") and h.talk(h.player) and h.player.quests.has("fq_host_captain"), "the Host's quartermaster is in Ashgate")


func test_kill_quests() -> void:
	var w = open_world()
	var p = w.player
	check(not w.talk(p), "nobody to talk to in an empty field")
	w.spawn_npc("warden", Vector2i(5, 4))
	p.heading = Vector2i(0, -1)
	check(w.has_quest_for(p), "the warden has work")
	kill_in_front(w, "wolf")
	p.heading = Vector2i(0, -1)
	check(w.talk(p) and p.quests["wolves"]["state"] == "active", "talking takes the first quest")
	check(p.quests["wolves"]["progress"] == 0, "kills before taking the quest do not count")
	var gold: int = p.gold
	for i in range(4):
		kill_in_front(w, "wolf")
	kill_in_front(w, "bandit")
	check(p.quests["wolves"]["progress"] == 4, "only the right creature counts")
	p.heading = Vector2i(0, -1)
	w.talk(p)
	check(p.quests["wolves"]["state"] == "active", "an unfinished quest cannot be handed in")
	kill_in_front(w, "wolf")
	kill_in_front(w, "wolf")
	check(p.quests["wolves"]["progress"] == 5, "progress stops at the goal")
	p.heading = Vector2i(0, -1)
	var level: int = p.level
	var xp: int = p.xp
	gold = p.gold
	w.talk(p)
	check(p.quests["wolves"]["state"] == "done", "a finished quest is handed in")
	check(p.gold == gold + 40 and (p.xp != xp or p.level != level), "the reward is paid")
	check(not p.quests.has("pack"), "the next quest is not taken automatically")
	w.talk(p)
	check(p.quests.has("pack") and p.quests["pack"]["state"] == "active", "talking again offers the next quest")
	kill_in_front(w, "greymane")
	p.heading = Vector2i(0, -1)
	w.talk(p)
	check(p.quests["pack"]["state"] == "done", "Greymane's quest is handed in")
	# "Iron and fire" is a visit, handed in to the smith; mark it done here.
	p.quests["smithy"] = {"state": "done", "progress": 1}
	w.talk(p)
	check(p.quests.has("bandits") and p.quests["bandits"]["state"] == "active", "then the bandits")
	for i in range(4):
		kill_in_front(w, "bandit")
	p.heading = Vector2i(0, -1)
	var shields: int = int(p.inventory.get("wooden_shield", 0))
	w.talk(p)
	check(int(p.inventory.get("wooden_shield", 0)) == shields + 1, "item rewards are handed over")
	var text: String = JSON.stringify(w.save_state())
	var w2 = open_world()
	w2.load_state(JSON.parse_string(text))
	check(w2.player.quests["wolves"]["state"] == "done" and w2.player.quests["bandits"]["state"] == "done", "the quest log is saved")
	check(typeof(w2.player.quests["wolves"]["progress"]) == TYPE_INT, "quest progress comes back as an integer")


func test_fetch_quest() -> void:
	var w = open_world()
	var p = w.player
	w.spawn_npc("smith", Vector2i(6, 5))
	p.heading = Vector2i(1, 0)
	check(w.facing_crafter(p) and w.has_quest_for(p), "the smith has a job before lending the forge")
	w.talk(p)
	check(p.inventory.get("pickaxe", 0) == 1, "taking the quest gives a pickaxe")
	w.add_item(p, "iron_ore", 3)
	w.talk(p)
	check(p.quests["ore"]["state"] == "active" and p.inventory["iron_ore"] == 3, "three lumps are not enough")
	w.add_item(p, "iron_ore", 3)
	w.talk(p)
	check(p.quests["ore"]["state"] == "done" and p.inventory["iron_ore"] == 2, "four lumps are taken, the rest kept")
	check(not w.has_quest_for(p), "the smith has nothing more to ask")
	check(w.talk(p), "the smith still answers")


func test_crafting() -> void:
	var w = open_world()
	var p = w.player
	w.add_item(p, "wood", 10)
	w.add_item(p, "iron_ore", 30)
	check(not w.craft(p, "blackened_blades"), "no forging away from the smith")
	w.spawn_npc("smith", Vector2i(6, 5))
	p.heading = Vector2i(1, 0)
	check(not w.craft(p, "blackwood_staff"), "a staff is the carpenter's work (PLAN 7.3)")
	check(w.craft(p, "blackened_blades"), "the first fine piece is forged at Smithing 0")
	check(p.inventory["wood"] == 10 and p.inventory["iron_ore"] == 26 and p.inventory["blackened_blades"] == 1, "materials are consumed")
	check(int(p.practice.get("smithing", 0)) == Data.PRACTICE_SUCCESS and p.skills["smithing"] == 0, "each piece forged is practice toward Smithing")
	check(not w.craft(p, "blackened_sword") and not p.inventory.has("blackened_sword"), "the rest of the fine line needs skill")
	check(p.inventory["iron_ore"] == 26, "a refused craft costs nothing")
	p.skills["smithing"] = 10
	check(w.craft(p, "blackened_sword") and p.inventory["iron_ore"] == 18 and p.inventory["wood"] == 9, "with skill it works")
	p.inventory["wood"] = 0
	check(not w.craft(p, "blackened_sword"), "missing materials stop the craft")
	check(not w.craft(p, "red_potion"), "only known recipes can be forged")
	check(not w.craft(p, "steel_sword"), "a piece the merchants sell has no recipe (ITEMS I4)")
	p.level = 20
	check(w.equip(p, "blackened_sword") and Combat.weapon_range(p) == Vector2i(6, 10), "forged gear can be worn")
	for id in Data.RECIPES:
		check(Data.ITEMS.has(id), "recipe %s makes a real item" % id)
		for need in Data.RECIPES[id]["needs"]:
			check(Data.ITEMS.has(need), "recipe %s uses a real material" % id)
	for qid in Data.QUESTS:
		var q: Dictionary = Data.QUESTS[qid]
		check(Data.NPCS.has(q["target"]) if q["kind"] in ["kill", "visit"] else Data.ITEMS.has(q["target"]), "quest %s has a real target" % qid)
		check(str(q.get("hint", "")) != "", "quest %s has a line for the quest card" % qid)


func test_item_rules() -> void:
	var w = new_char("mage")
	var p = w.player
	w.add_item(p, "chain_mail")
	w.add_item(p, "wooden_shield")
	w.add_item(p, "leather_cap")
	check(not w.equip(p, "chain_mail") and p.equipment["armor"] == "cloth_robe", "a mage cannot wear chain mail")
	check(p.inventory.get("chain_mail", 0) == 1, "refused gear stays in the bag")
	check(not w.equip(p, "wooden_shield"), "or carry a shield")
	check(w.equip(p, "leather_cap"), "but light gear is fine")
	var k = new_char("warrior")
	k.add_item(k.player, "oak_staff")
	k.add_item(k.player, "chain_mail")
	k.player.level = 20
	check(not k.equip(k.player, "oak_staff") and k.equip(k.player, "chain_mail"), "a warrior is the other way round")
	# ITEMS I1 (3.3): gear its class may no longer use stays on until taken
	# off, and then cannot be put back on.
	var g = new_char("gladiator")
	var gp = g.player
	gp.equipment["shield"] = "wooden_shield"
	for t in range(20):
		g.step()
	check(gp.equipment.get("shield", "") == "wooden_shield", "a gladiator keeps on a shield it may no longer use")
	check(g.unequip(gp, "shield") and not gp.equipment.has("shield") and not g.equip(gp, "wooden_shield"), "but once it is off, it cannot put it back on")
	for id in Data.ITEMS:
		var item: Dictionary = Data.ITEMS[id]
		check(not item.has("armor"), "%s uses a defense range, not a flat number" % id)
		if item.has("slot"):
			check(Data.SLOTS.has(item["slot"]), "%s goes in a real slot" % id)
			if item["slot"] == "weapon":
				check(int(item["min_hit"]) <= int(item["max_hit"]), "%s has a sane damage range" % id)
			elif item["slot"] in JEWELLERY:
				check(not item.get("attrs", {}).is_empty() and item["attrs"].keys().all(func(k): return k in Data.ATTRIBUTES), "%s raises real attributes" % id)
			else:
				check(int(item["min_def"]) <= int(item["max_def"]), "%s has a sane defense range" % id)
			check(str(item.get("family", "")) in Data.FAMILIES[item["slot"]], "%s has a family that exists for its slot" % id)
	for id in Data.CLASSES:
		var lists: Dictionary = Data.CLASSES[id].get("gear", {})
		for slot in Data.SLOTS:
			check(lists.has(slot), "%s lists the families it may use as %s" % [id, slot])
			for f in lists.get(slot, []):
				check(str(f) in Data.FAMILIES[slot], "%s lists %s, a %s family that exists" % [id, f, slot])
		var prefers: String = str(Data.CLASSES[id].get("prefers", ""))
		check(prefers == "" or prefers in Data.FAMILIES["weapon"], "%s prefers a weapon family that exists" % id)
		var hero = new_char(id).player
		for slot in hero.equipment:
			check(Combat.can_use(hero, hero.equipment[slot]), "%s can use its own starting %s" % [id, slot])
		# What an army hands this class it may use (World.gear_due).
		for army in Data.ARMIES:
			var prefix: String = Data.ARMIES[army]["prefix"]
			var given: Array = []
			for t in range(1, Data.WEAPON_TIER_RANKS.size() + 1):
				given.append("%s_%s_%d" % [prefix, Data.CLASSES[id]["army_weapon"], t])
			for t in range(1, Data.ARMOUR_TIER_RANKS.size() + 1):
				given.append("%s_%s_%d" % [prefix, Data.CLASSES[id]["army_body"], t])
			for item_id in given:
				check(Data.ITEMS.has(item_id) and Combat.can_use(hero, item_id), "%s may use %s, which its army gives it" % [id, item_id])
		for spell in Data.CLASSES[id]["spells"]:
			check(Data.SPELLS.has(spell), "%s knows a real spell" % id)
		# Owner (2026-11-30, docs/AI.md H3): warrior classes have spells too,
		# paid in health and stamina; mana goes with spells that cost mana.
		var mana_spells := 0
		for spell in Data.CLASSES[id]["spells"]:
			if Data.SPELLS[spell].has("mana"):
				mana_spells += 1
		check((hero.max_mana > 0) == (mana_spells > 0), "%s has mana exactly when it has a spell that costs mana" % id)


## ITEMS I2 (docs/ITEMS.md 3.1, 5 I2): every item says where it comes from
## ("source") and every worn piece which line it belongs to ("line"). The
## three sets of gear are kept apart: a sold piece is never crafted or
## dropped, a crafted one never sold or dropped, a dropped one never sold or
## crafted (worn gear only: potions, arrows and materials may come from
## several places, ITEMS 3.5). Since I4 any offender fails.
const SOURCES: Array[String] = ["shop", "craft", "drop", "army", "quest", "kit", "material"]
const LINES := {"plain": ["shop", "kit"], "fine": ["craft"], "signature": ["drop"], "boss": ["drop"], "army": ["army"]}


func test_item_sources() -> void:
	var sold := {}
	for id in Data.SHOP:
		sold[id] = true
	for town in Data.SHOPS:
		for id in Data.SHOPS[town]:
			sold[id] = true
	for n in Data.NPCS:
		for id in Data.NPCS[n].get("sells", []):
			sold[id] = true
	var dropped := {}
	for n in Data.NPCS:
		for d in Data.NPCS[n].get("drops", []):
			dropped[d[0]] = true
	var offenders: Array = []
	for id in Data.ITEMS:
		var item: Dictionary = Data.ITEMS[id]
		var source: String = str(item.get("source", ""))
		check(source in SOURCES, "%s says where it comes from (%s)" % [id, source])
		check((source == "army") == (item.has("army") and item.has("rank")), "%s is army gear exactly when it has an army and a rank" % id)
		check(source != "material" or not item.has("slot"), "%s: a material is not worn" % id)
		if item.has("slot"):
			var line: String = str(item.get("line", ""))
			check(LINES.has(line) and source in LINES[line], "%s: its line (%s) goes with its source (%s)" % [id, line, source])
		if sold.has(id) and int(item.get("level", 1)) > 40:
			offenders.append("%s: sold above level 40" % id)
		if not item.has("slot"):
			continue
		var made: bool = Data.RECIPES.has(id)
		match source:
			"shop", "kit":
				if made:
					offenders.append("%s: %s, but has a recipe" % [id, source])
				if dropped.has(id):
					offenders.append("%s: %s, but dropped" % [id, source])
				if source == "shop" and not sold.has(id):
					offenders.append("%s: shop, but in no shop list" % id)
			"craft":
				if not made:
					offenders.append("%s: craft, but has no recipe" % id)
				if sold.has(id) or dropped.has(id):
					offenders.append("%s: craft, but sold or dropped" % id)
			"drop":
				if not dropped.has(id):
					offenders.append("%s: drop, but in no drop table" % id)
				if sold.has(id) or made:
					offenders.append("%s: drop, but sold or crafted" % id)
			"army", "quest":
				if sold.has(id) or made or dropped.has(id):
					offenders.append("%s: %s, but sold, crafted or dropped" % [id, source])
	# Owner (2026-12-01, open question 5): "every city needs to sell
	# equipment for every range of levels"; which pieces may differ from
	# town to town. Each town's list has a weapon and a body armour in each
	# band. The Isle's merchant (Data.SHOP) only up to the Isle's cap.
	var lists := {"(Data.SHOP)": Data.SHOP}
	for town in Data.SHOPS:
		lists[town] = Data.SHOPS[town]
	for town in lists:
		for band in [[1, 9], [10, 19], [20, 29], [30, 40]]:
			if town == "(Data.SHOP)" and band[0] > Data.ISLE_LEVEL_CAP:
				continue
			for slot in ["weapon", "armor"]:
				var has := false
				for id in lists[town]:
					var lv: int = int(Data.ITEMS[id].get("level", 1))
					if Data.ITEMS[id].get("slot", "") == slot and lv >= band[0] and lv <= band[1]:
						has = true
				check(has, "%s sells a %s of level %d to %d" % [town, slot, band[0], band[1]])
	check(offenders.is_empty(), "every item keeps to its one source (%d break it)" % offenders.size(), ", ".join(offenders))


## ITEMS I3 and I5 (docs/ITEMS.md 3.5): what creatures drop. No piece a
## merchant sells, an artisan makes or a class starts with; a signature per
## creature family, dropped by that family alone within ten levels above
## it; each of the eight bosses two tier 6 pieces and a rare material; the
## chances as written; the bestiary names found gear only once found.
const TIER6_BOSSES: Array[String] = ["sand_king", "obsidian_matriarch", "rime_wyrm", "ashen_dragon", "leviathan",
	"concord_general", "ember_general", "corsair_captain"]
const RARE_MATERIALS: Array[String] = ["grave_salt", "obsidian_shard", "rime_heart", "dragon_scale", "abyssal_pearl", "banner_thread"]


func test_drop_rules() -> void:
	var dropped_by := {}
	var families := {}
	for n in Data.NPCS:
		var npc: Dictionary = Data.NPCS[n]
		if npc.get("drops", []).is_empty():
			continue
		families[str(npc.get("family", ""))] = true
		for d in npc["drops"]:
			var item: Dictionary = Data.ITEMS[d[0]]
			if not dropped_by.has(d[0]):
				dropped_by[d[0]] = []
			dropped_by[d[0]].append(n)
			if item.has("slot"):
				check(str(item.get("source", "")) == "drop", "%s drops %s, which is %s gear, not found gear" % [n, d[0], item.get("source", "")])
			var line: String = str(item.get("line", ""))
			if line == "signature":
				var lv: int = int(item.get("level", 1))
				check(int(npc["level"]) >= lv and int(npc["level"]) <= lv + 10, "%s (level %d) drops %s (level %d): within ten levels above it" % [n, int(npc["level"]), d[0], lv])
				var mini: bool = (npc.get("boss", false) and int(npc["level"]) < 40) or n == "corsair_captain"
				check(is_equal_approx(float(d[1]), 0.03 if mini else 0.005), "%s drops %s at %s" % [n, d[0], str(d[1])])
			elif line == "boss":
				check(n in TIER6_BOSSES and is_equal_approx(float(d[1]), 0.04), "%s: tier 6 piece %s comes from a boss at 4%%" % [n, d[0]])
	# One signature per creature family, from that family alone.
	var sig_of := {}
	var sig_levels: Array = []
	for id in Data.ITEMS:
		var item: Dictionary = Data.ITEMS[id]
		var line: String = str(item.get("line", ""))
		if line in ["signature", "boss"]:
			check(dropped_by.has(id), "%s drops from some creature" % id)
			check(not Data.RECIPES.has(id) and not Data.SHOP.has(id), "%s is neither made nor sold" % id)
			for town in Data.SHOPS:
				check(not Data.SHOPS[town].has(id), "%s is not sold in %s" % [id, town])
		if line == "signature":
			sig_levels.append(int(item.get("level", 1)))
			var fams := {}
			for n in dropped_by.get(id, []):
				fams[str(Data.NPCS[n].get("family", ""))] = true
			check(fams.size() == 1, "%s comes from one creature family (%s)" % [id, str(fams.keys())])
			# One gear signature per family; a jewel may come besides
			# (owner, 2026-12-01: "a creature can drop more than 1 item").
			for f in fams:
				if item["slot"] in JEWELLERY:
					continue
				check(not sig_of.has(f), "%s has one signature, not two (%s)" % [f, id])
				sig_of[f] = id
	for f in families:
		check(sig_of.has(f), "the %s family has a signature" % f)
	# Creatures of every level have one, the weakest included.
	check(Data.NPCS["rat"]["drops"].any(func(d): return Data.ITEMS[d[0]].get("line", "") == "signature"), "even a rat has a signature to find")
	for band in [[1, 10], [11, 20], [21, 30], [31, 40]]:
		check(sig_levels.any(func(l): return l >= band[0] and l <= band[1]), "a signature of level %d to %d exists" % band)
	# The eight bosses: two tier 6 pieces each, and always a rare material.
	for b in TIER6_BOSSES:
		var drops: Array = Data.NPCS[b]["drops"]
		check(drops.filter(func(d): return Data.ITEMS[d[0]].get("line", "") == "boss").size() >= 2, "%s has two tier 6 pieces" % b)
		check(drops.any(func(d): return d[0] in RARE_MATERIALS and float(d[1]) >= 1.0), "%s always drops a rare material" % b)
	for m in RARE_MATERIALS:
		check(Data.ITEMS[m].get("source", "") == "drop" and not Data.ITEMS[m].has("slot") and dropped_by.has(m), "%s is a rare material that only drops" % m)
	# 10,000 seeded kills of the Broodmother: its signature (3%) within a fifth of 300.
	var w = open_world(3)
	var p = w.player
	var got := 0
	for i in range(10000):
		var prey = w.spawn_npc("broodmother", Vector2i(10, 10))
		w._kill(prey, p)
		if w.ground.has(Vector2i(10, 10)):
			got += int(w.ground[Vector2i(10, 10)]["items"].get("broodfang", 0))
		w.ground.clear()
		w.occupancy.erase(prey.pos)
		w.entities.erase(prey.id)
	check(got >= 240 and got <= 360, "the Broodmother's signature drops about 3 kills in 100 (%d in 10000)" % got)
	# The bestiary: "???" until it first drops for you, then its name; kept in a save.
	var b = open_world(5)
	var q = b.player
	check(Rules.drop_label(q, "broodmother", "broodfang") == "???", "the bestiary hides a signature not yet found")
	check(Rules.drop_label(q, "broodmother", "silk") == str(Data.ITEMS["silk"]["name"]).to_lower(), "but names the rest")
	var tries := 0
	while not q.bestiary.get("broodmother", {}).get("found", []).has("broodfang") and tries < 2000:
		tries += 1
		var prey = b.spawn_npc("broodmother", Vector2i(10, 10))
		b._kill(prey, q)
		b.ground.clear()
		b.occupancy.erase(prey.pos)
		b.entities.erase(prey.id)
	check(Rules.drop_label(q, "broodmother", "broodfang") == "broodfang", "once it has dropped, it is named (after %d kills)" % tries)
	var copy = new_char("wanderer").player
	copy.from_dict(JSON.parse_string(JSON.stringify(q.to_dict())))
	check(copy.bestiary.get("broodmother", {}).get("found", []).has("broodfang"), "a save keeps what was found")
	# Adventurers of level 20 and up: about one in twenty wears a signature
	# of its band that it may use, picked from its name.
	var a = new_char("warrior").player
	raise_to(a, 30)
	var carriers := 0
	var fit := true
	for i in range(400):
		a.equipment = {}
		Adventurers._carry_signature(a, "Adv%d" % i)
		for slot in a.equipment:
			var it: Dictionary = Data.ITEMS[a.equipment[slot]]
			carriers += 1
			fit = fit and it.get("line", "") == "signature" and int(it.get("level", 1)) <= 30 and int(it.get("level", 1)) >= 20 and Combat.can_use(a, a.equipment[slot])
	check(carriers >= 8 and carriers <= 40 and fit, "about one adventurer in twenty wears a signature it may use, of its band (%d of 400)" % carriers)
	a.level = 19
	a.equipment = {}
	for i in range(400):
		Adventurers._carry_signature(a, "Adv%d" % i)
	check(a.equipment.is_empty(), "none below level 20")
	# What adventurers pick for themselves is shop gear, never found gear.
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var picked_found := []
	for cls in Data.CLASSES:
		var hero = new_char(cls).player
		raise_to(hero, 45)
		for slot in Data.SLOTS:
			for i in range(30):
				var id: String = Adventurers._choose_gear(hero, slot, rng)
				if id != "" and not Data.ITEMS[id].get("line", "") in (["plain", "fine"] if hero.rich else ["plain"]):
					picked_found.append(id)
	check(picked_found.is_empty(), "adventurers choose shop gear for themselves, and crafted gear only when rich (%s)" % str(picked_found.slice(0, 5)))


## The jewellery slots (docs/ITEMS.md I6).
const JEWELLERY: Array[String] = ["ring", "amulet"]


## ITEMS I6: rings and amulets raise attributes; every class may wear them;
## what was worked out from constitution and intelligence moves with them,
## and comes back exactly when they are taken off, whatever levels passed.
func test_jewellery() -> void:
	for cls in Data.CLASSES:
		var hero = new_char(cls).player
		for id in ["silver_band", "silver_pendant", "sun_kings_medallion"]:
			check(Combat.can_use(hero, id), "a %s may wear the %s" % [cls, id])
	var w = new_char("cleric")
	var p = w.player
	raise_to(p, 30)
	var before := {"max_hp": p.max_hp, "hp_gain": p.hp_gain, "max_mana": p.max_mana, "mana_gain": p.mana_gain, "max_sta": p.max_sta}
	var str0: int = Combat.attr(p, "strength")
	w.add_item(p, "silver_band")
	check(w.equip(p, "silver_band") and Combat.attr(p, "strength") == str0 + 1, "a silver band adds a point of strength")
	var price0: int = Combat.buy_price(p, "steel_sword")
	w.add_item(p, "gold_signet")
	check(w.equip(p, "gold_signet") and Combat.attr(p, "charisma") == Data.BASE_ATTRIBUTE + int(Data.RACES[p.race_id]["mods"].get("charisma", 0)) + 2, "a gold signet replaces the band and adds two charisma")
	check(Combat.attr(p, "strength") == str0 and int(p.inventory.get("silver_band", 0)) == 1, "the band goes back to the bag, and its strength with it")
	check(Combat.buy_price(p, "steel_sword") < price0, "charisma lowers prices (%d -> %d)" % [price0, Combat.buy_price(p, "steel_sword")])
	# Constitution and intelligence: the stored numbers move, then come back.
	w.add_item(p, "gold_locket")
	check(w.equip(p, "gold_locket"), "a level 30 cleric wears a gold locket")
	check(p.max_hp > int(before["max_hp"]) and p.max_mana > int(before["max_mana"]) and p.max_sta == int(before["max_sta"]) + 2,
		"constitution and intelligence raise health, mana and stamina (%d -> %d hp, %d -> %d mana)" % [before["max_hp"], p.max_hp, before["max_mana"], p.max_mana])
	raise_to(p, 38)
	var twin = new_char("cleric").player
	raise_to(twin, 30)
	raise_to(twin, 38)
	check(w.unequip(p, "amulet") and w.unequip(p, "ring"), "both come off")
	check(p.max_hp == twin.max_hp and p.hp_gain == twin.hp_gain and p.max_mana == twin.max_mana and p.mana_gain == twin.mana_gain and p.max_sta == twin.max_sta,
		"taken off eight levels later, it leaves the character as if never worn (%d/%d hp, %d/%d mana, %d/%d stamina)" % [p.max_hp, twin.max_hp, p.max_mana, twin.max_mana, p.max_sta, twin.max_sta])
	check(p.hp <= p.max_hp and p.mana <= p.max_mana and p.sta <= p.max_sta, "and what was filled stays under the maximums")
	# Saved while worn: the stored numbers already hold the bonus.
	w.add_item(p, "troll_heart_amulet")
	w.equip(p, "troll_heart_amulet")
	var worn_hp: int = p.max_hp
	var copy = new_char("cleric").player
	copy.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	check(copy.max_hp == worn_hp and Combat.attr(copy, "constitution") == Combat.attr(p, "constitution"), "a save keeps the worn amulet and its numbers")
	copy.inventory.clear()
	var cw = new_char("cleric")
	cw.player.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	cw.player.inventory.clear()
	check(cw.unequip(cw.player, "amulet") and cw.player.max_hp == twin.max_hp, "and taking it off after loading gives back the same numbers")
	# A save from before jewellery: no such slots, it loads and can wear one.
	var old = new_char("warrior")
	var d: Dictionary = JSON.parse_string(JSON.stringify(old.player.to_dict()))
	for slot in JEWELLERY:
		d["equipment"].erase(slot)
	d.erase("worn_applied")
	var back = new_char("warrior")
	back.player.from_dict(d)
	raise_to(back.player, 15)
	back.add_item(back.player, "silver_band")
	check(back.player.equipment.size() == old.player.equipment.size() and back.equip(back.player, "silver_band"), "a save from before jewellery loads, and the character can wear a ring")
	# Dying: the ring falls with the rest, and its numbers go with it.
	var hp_before: int = back.player.max_hp
	back.add_item(back.player, "silver_pendant")
	back.equip(back.player, "silver_pendant")
	back.player.zone = "southfields"
	back._kill(back.player, back.player)
	check(not back.player.equipment.has("amulet") and back.player.max_hp == hp_before, "dying drops the pendant, and the health it gave")


## ITEMS I7: spells are bought as scrolls from the magician; a class with
## mana starts with Spark only.
func test_magician() -> void:
	var w = new_char("mage")
	var p = w.player
	check(w.spells_of(p) == ["spark"], "a new mage knows only Spark (%s)" % str(w.spells_of(p)))
	var pal = new_char("paladin").player
	check(w.spells_of(pal) == ["spark"], "a paladin starts with Spark too")
	w.spawn_npc("magician", p.pos + Vector2i(1, 0))
	p.heading = Vector2i(1, 0)
	var offered: Array = w.shop_list(p)
	check(offered.has("scroll_mend") and offered.has("scroll_firebolt") and not offered.has("scroll_purify"),
		"the magician shows a mage only the scrolls it may learn (%s)" % str(offered))
	check(not w.try_buy(p, "scroll_purify") and not p.inventory.has("scroll_purify"), "and does not sell it another class's (Purify, the cleric's)")
	p.gold = 500
	check(w.try_buy(p, "scroll_mend") and int(p.inventory.get("scroll_mend", 0)) == 1, "a mage buys the Scroll of Mend")
	check(w.use_item(p, "scroll_mend") and w.knows(p, "mend") and not p.inventory.has("scroll_mend"), "reads it, learns Mend, and the scroll is used up")
	w.add_item(p, "scroll_purify")
	p.level = 10
	p.skills["magic"] = 50
	p.item_at = 0
	check(not w.use_item(p, "scroll_purify") and not w.knows(p, "purify") and int(p.inventory.get("scroll_purify", 0)) == 1,
		"cannot read the Scroll of Purify (not its class), and keeps it")
	# The merchants sell no scrolls now.
	for town in Data.SHOPS:
		check(not Data.SHOPS[town].any(func(id): return Data.ITEMS[id].has("teaches")), "the merchant of %s sells no scrolls" % town)
	check(not Data.SHOP.any(func(id): return Data.ITEMS[id].has("teaches")), "nor the Isle's")
	# A mage from an older save keeps its spells.
	var old = new_char("mage")
	raise_to(old.player, 5)
	var d: Dictionary = JSON.parse_string(JSON.stringify(old.player.to_dict()))
	d.erase("scrolls")
	d["learned"] = []
	var back = new_char("mage")
	back.player.from_dict(d)
	check(back.knows(back.player, "firebolt") and back.knows(back.player, "mend"), "a level 5 mage from an older save still knows Firebolt and Mend")
	var fresh = new_char("mage")
	raise_to(fresh.player, 5)
	var again = new_char("mage")
	again.player.from_dict(JSON.parse_string(JSON.stringify(fresh.player.to_dict())))
	check(not again.knows(again.player, "firebolt"), "but a new save gives nothing it did not buy")
	# Adventurers know what their class may learn at their level.
	var aw = open_world()
	var cleric = adventurer_at(aw, Vector2i(10, 10), "cleric", 40)
	check(aw.knows(cleric, "greater_mend") and aw.knows(cleric, "purify") and aw.knows(cleric, "mend"), "a level 40 adventurer cleric knows Greater Mend, Purify and Mend (Magic %d)" % int(cleric.skills.get("magic", 0)))
	var young = adventurer_at(aw, Vector2i(12, 10), "mage", 2)
	check(young.learned.has("mend") and not young.learned.has("firebolt"), "a level 2 adventurer mage knows Mend, not yet Firebolt")
	# Every spell but the starting ones and the warriors' has exactly one scroll.
	var starting := {}
	for c in Data.CLASSES:
		for sp in Data.CLASSES[c]["spells"]:
			starting[sp] = true
	for sp in Data.SPELLS:
		if starting.has(sp):
			continue
		var scrolls: Array = Data.ITEMS.keys().filter(func(id): return Data.ITEMS[id].get("teaches", "") == sp)
		check(scrolls.size() == 1, "%s has exactly one scroll (%s)" % [sp, str(scrolls)])


## ITEMS I8: the Warding Knot. A death that would drop your things drops
## nothing, gold included, and one Knot breaks; it works only from the bag.
func test_warding_knot() -> void:
	var knot: Dictionary = Data.ITEMS["warding_knot"]
	check(knot.get("saves_on_death", false) and int(knot["price"]) == 10000 and not knot.has("level") and not knot.has("slot"), "the Knot is a bag item of 10,000 gold, with no level")
	check(Data.NPCS["magician"]["sells"].has("warding_knot") and not Data.SHOP.has("warding_knot") and not Data.RECIPES.has("warding_knot"), "only the magician sells it; nobody makes it")
	for town in Data.SHOPS:
		check(not Data.SHOPS[town].has("warding_knot"), "the merchant of %s does not sell it" % town)
	# Every class is offered it.
	for cls in ["warrior", "mage"]:
		var mw = new_char(cls)
		mw.spawn_npc("magician", mw.player.pos + Vector2i(1, 0))
		mw.player.heading = Vector2i(1, 0)
		check(mw.shop_list(mw.player).has("warding_knot"), "the magician offers a %s the Knot" % cls)
	# Dying in the open with one Knot: everything kept, the Knot gone.
	var w = new_char("warrior")
	var p = w.player
	w.map.landmass = "mainland"
	w.add_item(p, "warding_knot")
	w.add_item(p, "red_potion", 3)
	p.gold = 500
	var bag_before: Dictionary = p.inventory.duplicate()
	var worn_before: Dictionary = p.equipment.duplicate()
	w._kill(p, p)
	bag_before.erase("warding_knot")
	check(not p.inventory.has("warding_knot") and p.inventory == bag_before and p.equipment == worn_before and p.gold == 500,
		"dying in the open with a Knot keeps every item, the gear worn and the gold; the Knot breaks")
	check(w.ground.is_empty(), "and nothing lies where it fell")
	# With two, one is left.
	var w2 = new_char("warrior")
	w2.map.landmass = "mainland"
	w2.add_item(w2.player, "warding_knot", 2)
	w2._kill(w2.player, w2.player)
	check(int(w2.player.inventory.get("warding_knot", 0)) == 1 and w2.ground.is_empty(), "with two Knots, one is left")
	# In a safe town nothing is lost anyway: the Knot is not used.
	var w3 = new_char("warrior")
	w3.map.landmass = "mainland"
	w3.map.safe_rect = Rect2i(0, 0, 14, 14)
	w3.add_item(w3.player, "warding_knot")
	w3._kill(w3.player, w3.player)
	check(int(w3.player.inventory.get("warding_knot", 0)) == 1, "dying in a safe town does not use the Knot")
	# A Knot in the vault does nothing.
	var w4 = new_char("warrior")
	w4.map.landmass = "mainland"
	w4.player.bank["warding_knot"] = 1
	w4.player.gold = 300
	w4._kill(w4.player, w4.player)
	check(int(w4.player.bank.get("warding_knot", 0)) == 1 and w4.player.equipment.is_empty() and w4.player.gold == 0 and not w4.ground.is_empty(),
		"a Knot in the vault does nothing: the bag, the gear and the gold drop")
	# Adventurers never carry one.
	var aw = open_world()
	for i in range(8):
		var a = adventurer_at(aw, Vector2i(4 + i, 10), ["warrior", "mage", "cleric", "hunter"][i % 4], 10 + i * 5, "concord", {"rich": i % 2 == 0, "name": "Knotless%d" % i})
		check(not a.inventory.has("warding_knot"), "an adventurer carries no Knot (%s)" % a.class_id)


## ITEMS I4: the tiers of gear, by level.
const TIER_BANDS := [[1, 9], [10, 19], [20, 29], [30, 34], [35, 40]]


static func _tier_of(level: int) -> int:
	for t in range(TIER_BANDS.size()):
		if level >= TIER_BANDS[t][0] and level <= TIER_BANDS[t][1]:
			return t + 1
	return 0


## ITEMS I4: every class can dress from the shop at every tier, in every
## slot it may use, and from tier 2 also from an artisan.
func test_item_ladder() -> void:
	for cls in Data.CLASSES:
		var lists: Dictionary = Data.CLASSES[cls]["gear"]
		for slot in Data.SLOTS:
			# Rings and amulets are made or found, never sold (owner,
			# 2026-12-01): not every slot needs a shop piece at every tier.
			if lists.get(slot, []).is_empty() or slot in JEWELLERY:
				continue
			for t in range(1, TIER_BANDS.size() + 1):
				var has := {"plain": false, "fine": false}
				for id in Data.ITEMS:
					var item: Dictionary = Data.ITEMS[id]
					if item.get("slot", "") != slot or not lists[slot].has(item.get("family", "")):
						continue
					if _tier_of(int(item.get("level", 1))) == t and has.has(item.get("line", "")):
						has[item["line"]] = true
				check(has["plain"], "a %s can buy a %s of tier %d" % [cls, slot, t])
				if t >= 2:
					check(has["fine"], "a %s can have a %s of tier %d made" % [cls, slot, t])


## The number that ranks a piece within its family (docs/ITEMS.md I4).
static func _main_number(item: Dictionary) -> int:
	if item.get("slot", "") in JEWELLERY:
		var n := 0
		for k in item.get("attrs", {}):
			n += int(item["attrs"][k])
		return n
	match str(item.get("family", "")):
		"staff", "robe":
			return int(item.get("spell_bonus", 0))
		"circlet":
			return int(item.get("magic_resist", 0))
	if item.get("slot", "") == "weapon":
		return int(item["min_hit"]) + int(item["max_hit"])
	return int(item["min_def"]) + int(item["max_def"])


## The small "better made" points a fine piece may add.
static func _made_points(item: Dictionary) -> int:
	var n := 0
	for k in ["melee", "range", "evasion", "spell_bonus", "magic_resist"]:
		n += int(item.get(k, 0))
	return n


## ITEMS I4: within a family and tier, the shop's piece <= the artisan's <=
## a signature in the main number, and the artisan's always beats the shop's
## (in the main number, or else by its "better made" points). No two items
## of different lines share a name or a look.
func test_item_lines() -> void:
	var by := {}
	for id in Data.ITEMS:
		var item: Dictionary = Data.ITEMS[id]
		if not item.get("line", "") in ["plain", "fine", "signature"]:
			continue
		var key := "%s|%d" % [item["family"], _tier_of(int(item.get("level", 1)))]
		if not by.has(key):
			by[key] = {"plain": [], "fine": [], "signature": []}
		by[key][item["line"]].append(id)
	for key in by:
		var group: Dictionary = by[key]
		for f in group["fine"]:
			var fine: Dictionary = Data.ITEMS[f]
			for pl in group["plain"]:
				var plain: Dictionary = Data.ITEMS[pl]
				check(_main_number(fine) >= _main_number(plain) and (_main_number(fine) > _main_number(plain) or _made_points(fine) > _made_points(plain)),
					"%s beats %s, the shop's piece of its tier (%s)" % [f, pl, key])
			for sg in group["signature"]:
				check(_main_number(Data.ITEMS[sg]) >= _main_number(fine), "%s is at least as good as %s in its main number (%s)" % [sg, f, key])
	var names := {}
	var looks := {}
	for id in Data.ITEMS:
		var item: Dictionary = Data.ITEMS[id]
		if not item.has("slot"):
			continue
		var line: String = str(item.get("line", ""))
		var n: String = str(item["name"]).to_lower()
		check(not names.has(n) or names[n] == line, "%s: no two lines share the name %s" % [id, n])
		names[n] = line
		if item.has("gear"):
			check(not looks.has(item["gear"]) or looks[item["gear"]] == line, "%s: no two lines share the look %s" % [id, item["gear"]])
			looks[item["gear"]] = line


func test_bestiary() -> void:
	var w = open_world()
	var p = w.player
	check(p.bestiary.is_empty(), "the bestiary starts empty")
	var gold: int = p.gold
	var xp_total: int = p.xp
	kill_in_front(w, "wolf")
	check(p.bestiary.has("wolf") and p.bestiary["wolf"]["kills"] == 1, "a kill is written down")
	check(p.bestiary["wolf"]["fast"] and p.bestiary["wolf"]["clean"], "a quick, unhurt kill earns both feats")
	check(p.bestiary["wolf"]["rank"] == 0 and p.gold == gold, "one kill is not a rank")
	for i in range(8):
		kill_in_front(w, "wolf")
	check(p.bestiary["wolf"]["rank"] == 0 and not p.bestiary["wolf"]["spree"], "nine kills are not yet a mark nor a spree")
	kill_in_front(w, "wolf")
	check(p.bestiary["wolf"]["rank"] == 1, "ten kills reach the bronze mark (IAO's)")
	check(p.gold == gold + 5 * int(Data.NPCS["wolf"]["level"]), "which pays gold by the creature's level (%d)" % (p.gold - gold))
	check(p.bestiary["wolf"]["spree"], "ten kills within ten minutes are a spree")
	check(Quests.marks_for("wolf") == [10, 50, 250] and Quests.marks_for("greymane") == Data.BOSS_MARKS, "bosses have their own, lower marks")
	var bw = open_world()
	kill_in_front(bw, "greymane")
	check(bw.player.bestiary["greymane"]["rank"] == 1, "one kill of a boss is its bronze mark")
	check(not p.bestiary.has("bandit"), "other creatures are tracked separately")
	# Feats pay once: three feats on a wolf are three extra wolves' worth of experience.
	var w2 = open_world()
	var q = w2.player
	kill_in_front(w2, "wolf")
	var first: int = total_xp(q)
	var wolf_xp: int = int(Data.NPCS["wolf"]["xp"])
	check(first == wolf_xp * 3, "the first kill paid for itself and two feats (%d)" % first)
	kill_in_front(w2, "wolf")
	check(total_xp(q) == first + wolf_xp, "the second paid only for itself")
	# A slow, bloody kill earns no feat.
	var w3 = open_world()
	var r = w3.player
	r.heading = Vector2i(1, 0)
	var boar = w3.spawn_npc("boar", Vector2i(6, 5))
	r.max_hp = 1000000
	r.hp = r.max_hp
	boar.skills["melee"] = 500
	r.skills["melee"] = 100
	r.skills["evasion"] = 0
	w3.try_attack(r)
	run(w3, Data.FEAT_FAST_TICKS + 20)
	r.hp = r.max_hp
	boar.hp = 1
	for i in range(200):
		if not boar.alive:
			break
		r.hp = r.max_hp
		w3.try_attack(r)
		w3.step()
	check(not boar.alive and r.bestiary["boar"]["kills"] == 1, "the slow fight still counts as a kill")
	check(not r.bestiary["boar"]["fast"] and not r.bestiary["boar"]["clean"], "but earns neither the fast nor the clean feat")
	var text: String = JSON.stringify(w.save_state())
	var w4 = open_world()
	w4.load_state(JSON.parse_string(text))
	var back: Dictionary = w4.player.bestiary["wolf"]
	check(back["kills"] == 10 and back["rank"] == 1 and back["spree"] and typeof(back["kills"]) == TYPE_INT, "the bestiary is saved")
	check(Data.BESTIARY_TIERS.size() == 3 and Data.FEATS.size() == 3, "three ranks and three feats")


func test_item_tiers_and_traits() -> void:
	var w = new_char("warrior")
	var p = w.player
	w.add_item(p, "iron_sword")
	check(not w.equip(p, "iron_sword") and p.equipment["weapon"] == "rusty_sword", "better gear waits for the level it needs")
	check(p.inventory.get("iron_sword", 0) == 1, "and stays in the bag meanwhile")
	p.level = 4
	check(w.equip(p, "iron_sword"), "at that level it can be worn")
	var tiers := 0
	for id in Data.ITEMS:
		if Data.ITEMS[id].has("level"):
			tiers += 1
			# Gear, or a thrown weapon with a level to use it well.
			var leveled: bool = Data.ITEMS[id].has("slot") or Data.ITEMS[id].get("throw", false) or Data.ITEMS[id].get("mount", false) or Data.ITEMS[id].get("boat", false)
			check(leveled and int(Data.ITEMS[id]["level"]) > 1, "%s is gear (or a mount, boat, thrown weapon) with a real level" % id)
	check(tiers >= 10, "gear forms a ladder (%d tiered pieces)" % tiers)
	# Stabbing: only with a stabbing weapon, and far likelier for the classes trained in it.
	check(Combat.stab_chance(p) == 0.0, "a sword does not stab")
	p.equipment["weapon"] = "dagger"
	var plain: float = Combat.stab_chance(p)
	var rogue = new_char("assassin").player
	rogue.equipment["weapon"] = "dagger"
	# Stabbing is a trained skill now (PLAN 7.9): trained the same, the
	# assassin's aptitude makes it far likelier.
	p.skills["stabbing"] = 80
	rogue.skills["stabbing"] = 80
	plain = Combat.stab_chance(p)
	check(plain > 0.0 and Combat.stab_chance(rogue) > plain * 2.5, "trained the same, an assassin stabs far more often than a warrior")
	var rw = new_char("assassin")
	var thief = rw.player
	thief.equipment["weapon"] = "dagger"
	thief.skills["melee"] = 100
	var dummy = rw.spawn_npc("bone_knight", Vector2i(6, 5))
	dummy.skills["evasion"] = 0
	dummy.skills["melee"] = 0
	dummy.min_hit = 0
	dummy.max_hit = 0
	thief.heading = Vector2i(1, 0)
	thief.skills["stabbing"] = 60
	var stabs := 0
	for i in range(1200):
		thief.sta = thief.max_sta
		thief.hp = thief.max_hp
		rw.events.clear()
		rw.try_attack(thief)
		for ev in rw.events:
			if ev["type"] == "stab":
				stabs += 1
		rw.step()
	check(stabs >= 8, "stabs really happen in a long fight (%d)" % stabs)
	# Bane: a weapon made against a family hits it a quarter harder.
	var cw = new_char("cleric")
	var c = cw.player
	c.level = 5
	cw.add_item(c, "blessed_mace")
	check(cw.equip(c, "blessed_mace") and Combat.bane(c) == "undead", "the mace is made against the undead")
	var skeleton = cw.spawn_npc("skeleton", Vector2i(8, 8))
	var bandit = cw.spawn_npc("bandit", Vector2i(9, 9))
	for foe in [skeleton, bandit]:
		foe.skills["evasion"] = -500
		foe.armor = 0
	var rng := RandomNumberGenerator.new()
	var totals := {"undead": 0, "humanoid": 0}
	for foe in [skeleton, bandit]:
		rng.seed = 9
		for i in range(300):
			totals[foe.family] += maxi(0, Combat.roll_melee(rng, c, foe))
	check(totals["undead"] > totals["humanoid"] * 1.15, "it hits the undead harder than the living (%d vs %d)" % [totals["undead"], totals["humanoid"]])
	# Warded gear removes a percentage of magic.
	var mage = new_char("mage").player
	mage.equipment.erase("armor")
	check(Combat.resist(rng, mage, 100) == 100, "no ward, no reduction")
	mage.equipment["armor"] = "mage_robe"
	mage.equipment["helmet"] = "warded_circlet"
	check(Combat.resist(rng, mage, 100) == 82, "robe and circlet together take eighteen percent")


## TWEAKS R5: every class starts with a kit, and no adventurer of any level
## goes without a weapon, a body piece and a head piece.
func test_everyone_starts_dressed() -> void:
	for cls in Data.CLASSES:
		var p = new_char(cls).player
		for slot in ["weapon", "armor", "helmet"]:
			check(p.equipment.has(slot) and Combat.can_use(p, p.equipment[slot]), "a new %s wears a %s it may use" % [cls, slot])
		if Data.CLASSES[cls]["gear"]["shield"].size() > 0 and not Combat.is_ranged(p):
			check(p.equipment.get("shield", "") == "wooden_shield", "a new %s that may use a shield has one" % cls)
	check(not Data.ITEMS["cloth_robe"].has("level") and Data.SHOP.has("cloth_robe") and Data.ITEMS["cloth_robe"]["price"] < Data.ITEMS["wool_robe"]["price"], "the Cloth robe is level 1 and sold on the Isle")
	var w = new_char("warrior")
	var bare := 0
	var made := 0
	for cls in Data.CLASSES:
		for level in range(1, 61):
			var e = adventurer_at(w, Vector2i(3 + level % 8, 3 + level / 8), cls, level, "concord", {"race": "human"})
			made += 1
			if not (e.equipment.has("armor") and e.equipment.has("helmet") and e.equipment.has("weapon")):
				bare += 1
			w.remove_entity(e) if w.has_method("remove_entity") else null
	check(made > 400 and bare == 0, "no adventurer of any class at levels 1 to 60 lacks a weapon, body or head piece (%d of %d)" % [bare, made])


func test_quick_slots() -> void:
	var w = new_char("cleric")
	var p = w.player
	check(p.hotbar.size() == Data.HOTBAR_SLOTS, "there are ten quick slots")
	check(p.hotbar[0] == {"kind": "item", "id": "red_potion"} and p.hotbar[1] == {"kind": "item", "id": "blue_potion"}, "the first two start with the potions")
	var k = new_char("warrior").player
	check(k.hotbar[0].get("id", "") == "red_potion" and k.hotbar[1].is_empty(), "a class with no blue potions leaves that slot empty")
	check(w.first_free_hot(p) == 2, "the next free slot is the third")
	check(w.set_hot(p, 5, "spell", "spark") and p.hotbar[5] == {"kind": "spell", "id": "spark"}, "a known spell can be put on a slot")
	check(not w.set_hot(p, 6, "spell", "firebolt") and p.hotbar[6].is_empty(), "a spell the class does not know is refused")
	check(not w.set_hot(p, 6, "item", "no_such_thing") and not w.set_hot(p, 6, "dance", "spark"), "nonsense is refused")
	check(not w.set_hot(p, 10, "item", "red_potion") and not w.set_hot(p, -1, "item", "red_potion"), "there is no eleventh slot")
	check(w.set_hot(p, 7, "item", "red_potion") and p.hotbar[0].is_empty() and p.hotbar[7]["id"] == "red_potion", "putting something on a new slot moves it")
	check(w.clear_hot(p, 5) and p.hotbar[5].is_empty() and not w.clear_hot(p, 5), "a slot can be emptied once")
	p.learned.append("mend")  # bought from the magician (ITEMS I7)
	w.set_hot(p, 3, "spell", "mend")
	var text: String = JSON.stringify(w.save_state())
	var w2 = new_char("cleric")
	w2.load_state(JSON.parse_string(text))
	var q = w2.player
	check(q.hotbar.size() == Data.HOTBAR_SLOTS and q.hotbar[7] == {"kind": "item", "id": "red_potion"} and q.hotbar[3] == {"kind": "spell", "id": "mend"} and q.hotbar[0].is_empty(), "quick slots are saved exactly")
	# An old save with no quick slots still loads with ten.
	var old: Dictionary = JSON.parse_string(text)
	old["player"].erase("hotbar")
	var w3 = new_char("cleric")
	w3.load_state(old)
	check(w3.player.hotbar.size() == Data.HOTBAR_SLOTS, "a save from before quick slots existed still gets ten")


func test_gathering() -> void:
	var w = open_world()
	var p = w.player
	p.heading = Vector2i(1, 0)
	check(not w.try_gather(p), "nothing to gather from grass")
	w.map.set_tile(Vector2i(6, 5), Tiles.TREE)
	check(not w.try_gather(p) and not p.inventory.has("wood"), "no wood without a hatchet")
	w.add_item(p, "hatchet")
	run(w, World.GATHER_DELAY)
	check(w.try_gather(p), "chopping with a hatchet works")
	check(not w.try_gather(p), "gathering has a cooldown")
	for i in range(60):
		run(w, World.GATHER_DELAY)
		w.try_gather(p)
	check(int(p.inventory.get("wood", 0)) >= 10, "sixty swings give plenty of wood (%d)" % int(p.inventory.get("wood", 0)))
	check(p.skills["woodcutting"] > 0, "woodcutting rises with use")
	w.map.set_tile(Vector2i(6, 5), Tiles.ORE)
	w.add_item(p, "pickaxe")
	w.map.set_tile(Vector2i(5, 6), Tiles.WATER)
	w.add_item(p, "fishing_rod")
	for i in range(40):
		run(w, World.GATHER_DELAY)
		p.heading = Vector2i(1, 0) if i % 2 == 0 else Vector2i(0, 1)
		w.try_gather(p)
	check(p.inventory.has("iron_ore") and p.inventory.has("raw_fish"), "rocks give ore and water gives fish")
	p.hp = 50
	check(w.use_item(p, "raw_fish") and p.hp == 62, "fish can be eaten")
	check(not w.try_move(p, Vector2i(1, 0)), "an ore rock blocks the way")
