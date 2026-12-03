extends "res://tests/base.gd"
const Armies = preload("res://sim/armies.gd")
## The town's services and the rules around them: the bank, the merchant,
## the healer, the armies, the law, the harbour and quests (docs/PARALLEL.md
## 3.C). Each check says what it proves.

const TESTS: Array[String] = [
	"test_town_bank",
	"test_town_trade",
	"test_town_healer",
	"test_town_armies",
	"test_town_law",
	"test_town_harbour",
	"test_town_quests",
	"test_town_fixes",
]


## A new character in an open field facing a person of `template` to the east.
func facing(template: String):
	var w = open_world()
	var p = w.player
	p.newcomer = false
	w.spawn_npc(template, p.pos + Vector2i(1, 0))
	p.heading = Vector2i(1, 0)
	return w


## Fills the bag to Data.MAX_STACKS stacks with items it can hold.
func fill_bag(p) -> void:
	var i := 0
	while p.inventory.size() < Data.MAX_STACKS:
		p.inventory["filler_%d" % i] = 1
		i += 1


## The bank (world.gd "bank"): gold and items move exactly, never below
## zero, survive death, and a town that will not serve you will not bank.
func test_town_bank() -> void:
	var w = facing("banker")
	var p = w.player
	p.gold = 100
	p.bank_gold = 0
	# Gold moves exactly, and the total never changes.
	check(w.deposit_gold(p, 100) and p.gold == 0 and p.bank_gold == 100, "depositing the whole purse moves all of it (%d / %d)" % [p.gold, p.bank_gold])
	check(not w.deposit_gold(p, 1) and p.gold == 0 and p.bank_gold == 100, "an empty purse deposits nothing")
	check(w.withdraw_gold(p, 37) and p.gold == 37 and p.bank_gold == 63, "withdrawing 37 moves exactly 37")
	check(not w.withdraw_gold(p, 64) and p.gold == 37 and p.bank_gold == 63, "one more than is banked is refused, nothing moves")
	check(not w.deposit_gold(p, 0) and not w.withdraw_gold(p, 0) and p.gold == 37 and p.bank_gold == 63, "an amount of nothing is refused")
	check(not w.deposit_gold(p, -50) and not w.withdraw_gold(p, -50) and p.gold == 37 and p.bank_gold == 63,
		"a negative amount is refused: neither side can go below zero (%d / %d)" % [p.gold, p.bank_gold])
	# Items: one at a time, both ways.
	p.inventory["red_potion"] = 2
	check(w.deposit(p, "red_potion") and w.deposit(p, "red_potion") and not p.inventory.has("red_potion") and int(p.bank["red_potion"]) == 2,
		"the last potion leaves the bag entirely, the vault holds both")
	check(not w.deposit(p, "red_potion") and int(p.bank["red_potion"]) == 2, "nothing left to deposit, nothing moves")
	# A full vault takes more of a stack it has, never a new stack.
	for i in range(Data.BANK_STACKS - p.bank.size()):
		p.bank["filler_%d" % i] = 1
	p.inventory["blue_potion"] = 1
	p.inventory["red_potion"] = 1
	check(not w.deposit(p, "blue_potion") and int(p.inventory["blue_potion"]) == 1 and not p.bank.has("blue_potion"),
		"a vault of %d stacks refuses a new kind of item, which stays in the bag" % Data.BANK_STACKS)
	check(w.deposit(p, "red_potion") and int(p.bank["red_potion"]) == 3, "but still takes one more of a kind it holds")
	# A full bag withdraws only onto a stack it has.
	fill_bag(p)
	p.bank["leather_cap"] = 1
	check(not w.withdraw(p, "leather_cap") and int(p.bank["leather_cap"]) == 1 and not p.inventory.has("leather_cap"),
		"a full bag cannot take a new item from the vault; the vault keeps it")
	check(not w.withdraw(p, "dawn_sword_1") and not p.inventory.has("dawn_sword_1"), "a kind the vault does not hold cannot be withdrawn")
	# A town that will not serve you will not bank for you.
	var t = facing("banker")
	var q = t.player
	q.gold = 50
	q.bank_gold = 50
	q.inventory["red_potion"] = 1
	q.bank["blue_potion"] = 1
	t.map.side = "concord"
	q.side = "unsworn"
	check(t.enemy_town(q), "a renegade in a Concord town is in an enemy town")
	check(not t.deposit_gold(q, 10) and not t.withdraw_gold(q, 10) and not t.deposit(q, "red_potion") and not t.withdraw(q, "blue_potion"),
		"its banker will not deposit or withdraw gold or items")
	check(q.gold == 50 and q.bank_gold == 50 and int(q.inventory["red_potion"]) == 1 and int(q.bank["blue_potion"]) == 1, "and nothing moved")
	q.side = "concord"
	check(t.deposit_gold(q, 10) and q.bank_gold == 60, "the same banker serves a citizen")
	q.ghost = true
	check(not t.withdraw_gold(q, 10) and q.bank_gold == 60 and q.gold == 40, "a ghost cannot bank either")
	q.ghost = false
	# Banked gold and items survive death; the purse carried does not.
	var d = facing("banker")
	var r = d.player
	r.gold = 400
	check(d.deposit_gold(r, 300), "300 gold banked before dying")
	r.inventory["red_potion"] = 1
	d.deposit(r, "red_potion")
	d._kill(r, r)
	check(not r.alive and r.bank_gold == 300 and int(r.bank.get("red_potion", 0)) == 1, "after death the vault still holds 300 gold and the potion (%d)" % r.bank_gold)


## Buying and selling (world.gd try_buy, try_sell): prices follow
## Combat.buy_price and sell_price; a full bag refuses; no_sell items stay;
## a bundle gives its count.
func test_town_trade() -> void:
	var w = facing("merchant")
	var p = w.player
	# Every item on the list costs exactly Combat.buy_price times its bundle.
	var wrong: Array = []
	for item_id in w.shop_list(p):
		p.gold = 1000000
		p.inventory.clear()
		var bundle: int = int(Data.ITEMS[item_id].get("bundle", 1))
		var price: int = Combat.buy_price(p, item_id) * bundle
		if not w.try_buy(p, item_id) or p.gold != 1000000 - price or int(p.inventory.get(item_id, 0)) != bundle:
			wrong.append(item_id)
	check(wrong.is_empty(), "every item on the list costs buy_price per piece and gives its bundle (%s)" % str(wrong))
	p.inventory.clear()
	p.gold = 1000000
	check(w.try_buy(p, "throwing_knife") and int(p.inventory["throwing_knife"]) == 10, "a bundle of throwing knives gives 10")
	check(w.try_buy(p, "throwing_knife") and int(p.inventory["throwing_knife"]) == 20, "a second bundle adds 10 more to the same stack")
	# Not on the list, not enough gold.
	var off_list := ""
	for item_id in Data.ITEMS:
		if not w.shop_list(p).has(item_id) and int(Data.ITEMS[item_id].get("price", 0)) > 0:
			off_list = item_id
			break
	p.gold = 1000000
	check(off_list != "" and not w.try_buy(p, off_list) and p.gold == 1000000 and not p.inventory.has(off_list), "an item not on the list is not sold (%s)" % off_list)
	var sword_price: int = Combat.buy_price(p, "iron_sword")
	p.gold = sword_price - 1
	check(not w.try_buy(p, "iron_sword") and p.gold == sword_price - 1 and not p.inventory.has("iron_sword"), "one gold short buys nothing and costs nothing")
	p.gold = sword_price
	check(w.try_buy(p, "iron_sword") and p.gold == 0, "the exact price buys it, down to zero")
	# A full bag refuses a new kind of item; a stack it has still grows.
	p.gold = 1000
	p.inventory.clear()
	p.inventory["red_potion"] = 1
	fill_bag(p)
	check(not w.try_buy(p, "blue_potion") and p.gold == 1000 and not p.inventory.has("blue_potion"), "a full bag refuses a new item and keeps the gold")
	check(w.try_buy(p, "red_potion") and p.gold == 1000 - Combat.buy_price(p, "red_potion") * int(Data.ITEMS["red_potion"].get("bundle", 1)),
		"but buys more of a stack it already holds")
	# Selling pays Combat.sell_price, one piece at a time.
	p.inventory.clear()
	p.inventory["leather_cap"] = 2
	p.gold = 0
	var value: int = Combat.sell_price(p, "leather_cap")
	check(w.try_sell(p, "leather_cap") and p.gold == value and int(p.inventory["leather_cap"]) == 1, "selling one cap pays sell_price (%d) and takes one" % value)
	check(w.try_sell(p, "leather_cap") and p.gold == 2 * value and not p.inventory.has("leather_cap"), "the second empties the stack")
	check(not w.try_sell(p, "leather_cap") and p.gold == 2 * value, "nothing left to sell, nothing paid")
	# no_sell items cannot be sold.
	p.inventory["arrow"] = 20
	p.inventory["dawn_sword_1"] = 1
	check(not w.try_sell(p, "arrow") and int(p.inventory["arrow"]) == 20 and not w.try_sell(p, "dawn_sword_1") and int(p.inventory["dawn_sword_1"]) == 1 and p.gold == 2 * value,
		"arrows and faction gear (no_sell) are refused and kept")
	# Selling never pays more than buying, at the best charisma a race has
	# and with full reputation (no gold from nothing).
	var best := 0
	for race in Data.RACES:
		best = maxi(best, int(Data.RACES[race]["mods"].get("charisma", 0)))
	p.attrs["charisma"] = Data.BASE_ATTRIBUTE + best
	p.side = "concord"
	p.reputation = {"concord": Data.REPUTATION_FULL}
	var loops: Array = []
	for item_id in Data.ITEMS:
		if int(Data.ITEMS[item_id].get("price", 0)) > 0 and not Data.ITEMS[item_id].get("no_sell", false) and Combat.sell_price(p, item_id) > Combat.buy_price(p, item_id):
			loops.append(item_id)
	check(loops.is_empty(), "no item sells for more than it costs, even at charisma %d and full reputation (%s)" % [p.attrs["charisma"], str(loops)])
	# A town that will not serve you neither buys nor sells.
	var t = facing("merchant")
	var q = t.player
	t.map.side = "concord"
	q.side = "unsworn"
	q.gold = 1000
	q.inventory["leather_cap"] = 1
	check(not t.try_buy(q, "red_potion") and not t.try_sell(q, "leather_cap") and q.gold == 1000 and int(q.inventory["leather_cap"]) == 1,
		"an enemy town's merchant neither sells to nor buys from a renegade")


## Healing for gold (world.gd _heal_for_gold): one gold per two health
## missing, rounded up; nothing charged at full health; too little gold
## changes nothing.
func test_town_healer() -> void:
	var w = facing("healer")
	var p = w.player
	p.gold = 100
	p.hp = p.max_hp - 41
	check(World.heal_price(p) == 21, "41 health missing costs 21 gold (one per two, rounded up)")
	check(w.talk(p) and p.hp == p.max_hp and p.gold == 79, "and the healer takes exactly 21 and mends it all (%d gold left)" % p.gold)
	p.hp = p.max_hp - 1
	w.talk(p)
	check(p.hp == p.max_hp and p.gold == 78, "one health missing costs one gold")
	check(World.heal_price(p) == 0 and w.talk(p) and p.gold == 78 and p.hp == p.max_hp, "at full health nothing is charged")
	# Too little gold: nothing changes, not even the poison.
	p.hp = p.max_hp - 40
	p.gold = 19
	w.apply_effect(p, "poisoned", 100, 3)
	var poisoned: bool = p.effects.has("poisoned")
	w.talk(p)
	check(p.hp == p.max_hp - 40 and p.gold == 19 and p.effects.has("poisoned") == poisoned, "19 gold for a 20-gold mending: no health, no gold taken, the poison stays")
	p.gold = 20
	w.talk(p)
	check(p.hp == p.max_hp and p.gold == 0 and not p.effects.has("poisoned") and not p.effects.has("bleeding"), "with exactly 20 the poison and bleeding go too, purse down to zero")
	# A town that will not serve you will not heal you.
	var t = facing("healer")
	var q = t.player
	t.map.side = "concord"
	q.side = "unsworn"
	q.gold = 100
	q.hp = q.max_hp - 40
	t.talk(q)
	check(q.hp == q.max_hp - 40 and q.gold == 100, "an enemy town's healer turns a renegade away")


## Armies and ranks (world.gd "armies"): what joining needs, the starting
## rank, gear given once, leaving and joining again (docs/FACTIONS.md 5, 11).
func test_town_armies() -> void:
	var w = facing("marshal")
	var p = w.player
	# The army's body armour for this class (its "army_body"): a wanderer's is mail.
	var armour: String = "dawn_%s_1" % Data.CLASSES[p.class_id]["army_body"]
	p.quests["crypt"] = {"state": "done", "progress": 1}
	p.side = "concord"
	raise_to(p, 45)
	# What joining needs: the side, the level and the points, each alone.
	p.points = {"concord": 1999}
	w.talk(p)
	check(w.question().is_empty() and not w.join_army(p, "dawn_guard") and p.army == "", "1999 points are not enough")
	p.points = {"concord": 2000}
	p.side = "host"
	p.points = {"host": 5000, "concord": 2000}
	w.talk(p)
	check(w.question().is_empty() and not w.join_army(p, "dawn_guard") and p.army == "", "one of the Host cannot join the Dawn Guard")
	p.side = "concord"
	p.level = 44
	check(not w.join_army(p, "dawn_guard") and p.army == "", "level 44 cannot join")
	p.level = 45
	# Points beyond the entry start you higher, with that rank's gear only.
	p.points = {"concord": Armies.points_for_rank("dawn_guard", 4)}
	w.talk(p)
	check(w.question().get("text", "").contains(World.rank_title("dawn_guard", 4)), "the Marshal offers rank 4 for rank 4's points")
	check(w.answer("yes") and p.army == "dawn_guard" and p.rank == 4, "and joining starts at rank 4")
	check(int(p.inventory.get("dawn_sword_2", 0)) == 1 and not p.inventory.has("dawn_sword_1") and int(p.inventory.get(armour, 0)) == 1,
		"with the second-tier sword and the first armour, not the first sword (%s)" % str(p.inventory.keys()))
	# Gear is given once: not again from the bag, the body or the vault.
	check(World.gear_due(p).is_empty() and not w.hand_gear(p), "nothing more is owed")
	check(w.equip(p, armour), "the member can wear the army's armour")
	p.bank["dawn_sword_2"] = 1
	p.inventory.erase("dawn_sword_2")
	check(World.gear_due(p).is_empty() and not w.hand_gear(p) and not p.inventory.has("dawn_sword_2"), "worn or in the vault, it still counts as given")
	w.talk(p)
	var options: Array = []
	for o in w.question().get("options", []):
		options.append(o[0])
	check(not options.has("gear"), "and the Marshal does not offer to hand it out again (%s)" % str(options))
	w.answer("later")
	# Ranks stop at the last one.
	p.points["concord"] = 1000000
	check(World.rank_for_points(p, "dawn_guard") == Data.MAX_RANK, "a fortune of points is worth rank %d, no more" % Data.MAX_RANK)
	# One army at a time.
	var h = w.spawn_npc("warlord", p.pos + Vector2i(0, 1))
	p.heading = Vector2i(0, 1)
	w.talk(p)
	check(w.question().is_empty() and p.army == "dawn_guard" and not w.join_army(p, "ember_host"), "a member of one army cannot join another")
	h.alive = false
	p.heading = Vector2i(1, 0)
	# Leaving with a full bag: the worn gear goes to the vault, never lost.
	p.points["concord"] = Armies.points_for_rank("dawn_guard", 4)
	p.bank.erase("dawn_sword_2")
	fill_bag(p)
	var xp_before: int = total_xp(p)
	check(w.leave_army(p) and p.army == "" and p.rank == 0 and p.side == "concord", "leaving is allowed; still a citizen")
	check(not p.equipment.values().has(armour) and int(p.bank.get(armour, 0)) == 1, "the worn armour, with no room in the bag, goes to the vault")
	check(int(p.points["concord"]) == Armies.points_for_rank("dawn_guard", 4), "leaving costs no points")
	# Rejoining: the rank comes from the points again; no joining experience twice.
	p.inventory.clear()
	p.points["concord"] = Armies.points_for_rank("dawn_guard", 2)
	check(w.join_army(p, "dawn_guard") and p.rank == 2, "rejoining starts at the rank the points give now (%d)" % p.rank)
	check(total_xp(p) == xp_before, "and grants no joining experience again (%d)" % (total_xp(p) - xp_before))
	check(not p.inventory.has(armour), "the armour in the vault counts as held: no second one")
	# The Ember Host's army is for the Host (FACTIONS 11).
	var e = facing("warlord")
	var c = e.player
	raise_to(c, 45)
	c.side = "concord"
	c.points = {"concord": 5000, "host": 5000}
	check(not e.join_army(c, "ember_host") and c.army == "", "a citizen of the Concord cannot join the Ember Host")
	c.side = "unsworn"
	check(not e.join_army(c, "ember_host") and c.army == "", "nor can a renegade")
	c.side = "host"
	check(e.join_army(c, "ember_host") and c.army == "ember_host", "one of the Host can")


## The law (world.gd "sides and the law"): striking your own side makes a
## renegade; safe mode stops the blow; a pardon costs what the Keeper says
## and takes its time (docs/FACTIONS.md 11).
func test_town_law() -> void:
	var w = open_world()
	var p = w.player
	p.newcomer = false
	raise_to(p, 30)
	p.side = "concord"
	p.points = {"concord": 500}
	var friend = stand_in(w, p.pos + Vector2i(1, 0), "concord")
	p.heading = Vector2i(1, 0)
	var foe = stand_in(w, p.pos + Vector2i(0, 1), "host")
	# Safe mode on: no blow on your own, whatever the dice.
	for i in range(20):
		set_timer(w, p, "attack", 0)
		p.sta = p.max_sta
		w.try_attack(p)
	check(friend.hp == friend.max_hp and p.side == "concord" and p.safe_mode, "with safe mode on, twenty swings at a Concord character do nothing")
	# Safe mode on still lets you strike the enemy, and that is no crime.
	p.heading = Vector2i(0, 1)
	for i in range(20):
		set_timer(w, p, "attack", 0)
		p.sta = p.max_sta
		w.try_attack(p)
	check(foe.hp < foe.max_hp and p.side == "concord", "striking one of the Host is allowed and keeps you in the Concord")
	# Safe mode off: the first blow that lands on your own makes a renegade.
	w.toggle_safe_mode(p)
	p.heading = Vector2i(1, 0)
	for i in range(40):
		if friend.hp < friend.max_hp:
			break
		set_timer(w, p, "attack", 0)
		p.sta = p.max_sta
		w.try_attack(p)
	check(friend.hp < friend.max_hp and p.side == "unsworn" and p.former_side == "concord", "striking a Concord character with safe mode off makes a renegade of the Concord")
	check(int(p.points.get("concord", 0)) == 500 and p.pardon_left == -1 and p.concord_kills == 0, "its wallet is left as it was, and no pardon is under way")
	# The pardon: the wait the Keeper names, and its price.
	w.spawn_npc("pardoner", p.pos + Vector2i(-1, 0))
	p.heading = Vector2i(-1, 0)
	p.concord_kills = 2
	w.talk(p)
	check(w.question().get("speaker", "") == "Keeper", "the Keeper offers the pardon")
	w.answer("yes")
	var wait: int = Data.PARDON_TICKS + 2 * Data.PARDON_PER_KILL
	check(p.pardon_left == wait and World.pardon_wait(p) == wait, "two soldiers killed: the wait is the base plus two (%d)" % p.pardon_left)
	run(w, 7)
	check(p.pardon_left == wait - 7, "the wait runs one per tick of play (%d)" % p.pardon_left)
	w.talk(p)
	var q: Dictionary = w.question()
	var hours: int = ceili(float(p.pardon_left) / (3600.0 * World.TICKS_PER_SECOND))
	var price: int = hours * Data.PARDON_GOLD_PER_HOUR
	check(q.get("options", [[""]])[0][0] == "pay" and str(q["options"][0][1]) == "Pay %d gold" % price, "the Keeper names the price: %d gold for %d hours left (%s)" % [price, hours, str(q.get("options", []))])
	p.gold = price - 1
	check(not w.answer("pay") and p.gold == price - 1 and p.side == "unsworn" and p.pardon_left > 0, "one gold short: no pardon, no gold taken")
	w.talk(p)
	p.gold = price + 5
	check(w.answer("pay") and p.gold == 5 and p.side == "concord" and p.former_side == "" and p.pardon_left == -1,
		"paying the named price pardons at once and takes exactly that (%d left)" % p.gold)
	check(int(p.points.get("concord", 0)) == 500 and p.home_zone == Data.SIDE_HOMES["concord"][0], "back to the old wallet and the Concord's home")
	# Waiting it out costs nothing.
	p.side = "unsworn"
	p.former_side = "concord"
	p.pardon_left = 2
	p.gold = 50
	run(w, 2)
	w.talk(p)
	check(p.side == "concord" and p.gold == 50, "once the wait is over the pardon is free")
	# The wait has a ceiling.
	p.concord_kills = 100000
	check(World.pardon_wait(p) == Data.PARDON_MAX_TICKS, "however many soldiers, the wait stops at its cap")
	# Killing a soldier of the faction left lengthens a wait under way.
	var k = open_world()
	var r = k.player
	r.newcomer = false
	raise_to(r, 18)
	r.side = "unsworn"
	r.former_side = "concord"
	r.pardon_left = 1000
	var t0: int = k.tick
	kill_in_front(k, "concord_patrol")
	check(r.concord_kills == 1 and r.pardon_left == 1000 + Data.PARDON_PER_KILL - (k.tick - t0), "killing a Concord patrol adds %d to the wait (%d)" % [Data.PARDON_PER_KILL, r.pardon_left])
	# A renegade of the Concord is not pardoned by the Host's confessor.
	var c = facing("ember_confessor")
	var s = c.player
	s.side = "unsworn"
	s.former_side = "concord"
	s.pardon_left = 0
	c.talk(s)
	check(s.side == "unsworn" and c.question().is_empty(), "the Ember Confessor will not pardon a renegade of the Concord")
	s.former_side = "host"
	c.talk(s)
	check(s.side == "host" and s.former_side == "", "but pardons one of the Host whose wait is over")


## The harbour (world.gd _harbour, sail): a ticket costs its route's price
## (Data.TICKET_PRICES); no ticket without the gold; you land on a free tile.
func test_town_harbour() -> void:
	var w = shipped_world()
	var p = w.player
	p.newcomer = false
	p.side = "concord"
	p.reputation = {}
	w.travel("thornhold_harbour", w.zones["thornhold_harbour"]["map"].spawn)
	# Thornhold's ships leave from its Harbour district (docs/MAPS.md 8).
	check(face_npc(w, "harbour_master"), "Thornhold has a harbour master")
	# The fares the harbour master names are the route prices.
	p.gold = 5000
	w.talk(p)
	var labels := {}
	for o in w.question().get("options", []):
		labels[o[0]] = o[1]
	check(str(labels.get("valemoor", "")).ends_with("(%d gold)" % Data.TICKET_PRICES["isle|mainland"]), "to Valemoor on the Isle: %d (%s)" % [Data.TICKET_PRICES["isle|mainland"], str(labels)])
	check(str(labels.get("black_isles", "")).ends_with("(%d gold)" % Data.TICKET_PRICES["black_isles|mainland"]), "to the Black Isles: %d" % Data.TICKET_PRICES["black_isles|mainland"])
	# No ticket without the gold.
	p.gold = Data.TICKET_PRICES["black_isles|mainland"] - 1
	check(not w.answer("black_isles") and p.zone == "thornhold_harbour" and p.gold == Data.TICKET_PRICES["black_isles|mainland"] - 1, "one gold short of the fare: no passage, no gold taken")
	# Someone stands where ships land; arriving puts you beside them.
	var landing: Vector2i = w.zones["black_isles"]["map"].spawn
	w.travel("black_isles", landing)
	var other = w.spawn_npc("citizen", w._free_near(landing) if w.occupancy.has(landing) else landing)
	var blocked: Vector2i = other.pos
	w.travel("thornhold_harbour", w.zones["thornhold_harbour"]["map"].spawn)
	face_npc(w, "harbour_master")
	p.gold = 1000
	w.talk(p)
	check(w.answer("black_isles") and p.zone == "black_isles" and p.gold == 1000 - Data.TICKET_PRICES["black_isles|mainland"], "with the fare it sails, paying %d" % Data.TICKET_PRICES["black_isles|mainland"])
	check(p.pos != blocked and not w.map.is_blocked(p.pos) and w.occupancy.get(p.pos, -1) == p.id and w.occupancy.get(blocked, -1) == other.id,
		"it lands on a free tile, not on the one taken (%s, taken %s)" % [str(p.pos), str(blocked)])
	# From the Isle to the Black Isles, the dearest route.
	w.travel("valemoor", w.zones["valemoor"]["map"].spawn)
	check(face_npc(w, "harbour_master"), "Valemoor has a harbour master")
	p.gold = 2000
	w.talk(p)
	check(w.answer("black_isles") and p.gold == 2000 - Data.TICKET_PRICES["black_isles|isle"], "the Isle to the Black Isles costs %d (%d left)" % [Data.TICKET_PRICES["black_isles|isle"], p.gold])


## Quests (world.gd "quests"): kill, fetch and visit each complete and pay
## once; a quest of the other side is not offered.
func test_town_quests() -> void:
	var w = open_world()
	var p = w.player
	p.newcomer = false
	p.max_hp = 100000
	p.hp = p.max_hp
	var elder = w.spawn_npc("castaway_elder", p.pos + Vector2i(0, -1))
	var to_elder := func():
		p.heading = Vector2i(0, -1)
	# Kill: taken, counted, paid once.
	to_elder.call()
	w.talk(p)
	check(p.quests.has("shore") and p.quests["shore"]["state"] == "active", "the elder gives the crab quest")
	kill_in_front(w, "wolf")
	check(int(p.quests["shore"]["progress"]) == 0, "a wolf does not count for crabs")
	for i in range(6):
		kill_in_front(w, "shore_crab")
	check(int(p.quests["shore"]["progress"]) == 5, "six crabs count five, no more than the quest asks (%d)" % int(p.quests["shore"]["progress"]))
	var gold: int = p.gold
	var potions: int = int(p.inventory.get("red_potion", 0))
	to_elder.call()
	w.talk(p)
	var q: Dictionary = Data.QUESTS["shore"]
	check(p.quests["shore"]["state"] == "done" and p.gold == gold + int(q["gold"]) and int(p.inventory.get("red_potion", 0)) == potions + 1,
		"handing it in pays %d gold and the potion" % int(q["gold"]))
	# The next talk offers the visit; the kill is not paid again.
	gold = p.gold
	w.talk(p)
	check(p.quests.has("to_valemoor") and p.gold == gold, "the next talk gives the next quest and pays nothing")
	w.talk(p)
	check(p.gold == gold and p.quests["shore"]["state"] == "done", "talking again pays nothing more")
	# Visit: done by talking to the one it names, paid once.
	w.spawn_npc("warden", p.pos + Vector2i(-1, 0))
	p.heading = Vector2i(-1, 0)
	w.talk(p)
	check(p.quests["to_valemoor"]["state"] == "done" and p.gold == gold + int(Data.QUESTS["to_valemoor"]["gold"]), "finding the warden completes the visit and pays")
	gold = p.gold
	w.talk(p)
	w.talk(p)
	check(p.gold == gold and p.quests["to_valemoor"]["state"] == "done", "the warden does not pay the visit twice")
	# Fetch: the smith's ore, taken only when all of it is there.
	w.spawn_npc("smith", p.pos + Vector2i(0, 1))
	p.heading = Vector2i(0, 1)
	p.inventory.erase("pickaxe")
	w.talk(p)
	check(p.quests.has("ore") and int(p.inventory.get("pickaxe", 0)) == 1, "the smith gives the ore quest and a pickaxe")
	p.inventory["iron_ore"] = 3
	gold = p.gold
	w.talk(p)
	check(p.quests["ore"]["state"] == "active" and int(p.inventory["iron_ore"]) == 3 and p.gold == gold, "three ore of four: not done, none taken")
	p.inventory["iron_ore"] = 5
	w.talk(p)
	check(p.quests["ore"]["state"] == "done" and int(p.inventory.get("iron_ore", 0)) == 1 and p.gold == gold + int(Data.QUESTS["ore"]["gold"]),
		"five ore: four taken, one kept, paid %d" % int(Data.QUESTS["ore"]["gold"]))
	gold = p.gold
	w.talk(p)
	check(p.gold == gold and int(p.inventory.get("iron_ore", 0)) == 1, "and not paid again")
	# A quest of the other side is not offered.
	var f = facing("host_quartermaster")
	var c = f.player
	c.side = "concord"
	f.talk(c)
	check(not c.quests.has("fq_host_captain") and not c.quests.has("fq_host_soldiers") and last_talk(f).contains("no work for your kind"),
		"the Host's quartermaster offers a citizen of the Concord nothing")
	c.side = "host"
	f.talk(c)
	check(c.quests.has("fq_host_captain"), "but gives one of the Host its first quest")
	# A repeatable quest is offered again once done, and pays each time.
	c.quests["fq_host_captain"] = {"state": "done", "progress": 1}
	f.talk(c)
	check(c.quests.has("fq_host_soldiers"), "then the repeatable one")
	c.quests["fq_host_soldiers"]["progress"] = 5
	var g0: int = c.gold
	var pts0: int = int(c.points.get("host", 0))
	f.talk(c)
	var fq: Dictionary = Data.QUESTS["fq_host_soldiers"]
	check(c.gold == g0 + int(fq["gold"]) and int(c.points.get("host", 0)) == pts0 + int(fq["points"]), "handed in, it pays its gold and points")
	f.talk(c)
	check(c.quests["fq_host_soldiers"]["state"] == "active" and int(c.quests["fq_host_soldiers"]["progress"]) == 0 and c.gold == g0 + int(fq["gold"]),
		"talking again starts it afresh, paying nothing until done again")


## The town bugs Line C found (docs/PLAN.md problem 29) and the owner's
## harbour rule, each fixed and held here.
func test_town_fixes() -> void:
	# 1. A refused trip costs nothing: Saltmere is on Thornhold's landmass.
	var w = shipped_world()
	var p = w.player
	p.newcomer = false
	p.side = "concord"
	w.travel("thornhold_harbour", w.zones["thornhold_harbour"]["map"].spawn)
	p.gold = 1000
	check(not w.sail("saltmere") and p.gold == 1000 and p.zone == "thornhold_harbour", "a trip that cannot be made takes no fare (%d gold)" % p.gold)
	# 2. The harbour master refuses a renegade in an enemy town (owner); a
	# citizen there still sails.
	check(face_npc(w, "harbour_master"), "Thornhold has a harbour master")
	p.side = "unsworn"
	p.former_side = "concord"
	w.ask = {}
	w.talk(p)
	check(w.question().is_empty() and p.zone == "thornhold_harbour" and p.gold == 1000, "it turns a renegade away in an enemy town")
	p.side = "concord"
	p.former_side = ""
	w.talk(p)
	check(w.answer("black_isles") and p.zone == "black_isles", "and still takes a citizen")
	# 3. The healer cures burning (every wound that bites over time), and
	# leaves other effects alone.
	var h = facing("healer")
	var q = h.player
	q.gold = 1000
	q.hp = q.max_hp - 20
	h.apply_effect(q, "burning", 200, 6)
	h.apply_effect(q, "slowed", 200)
	h.talk(q)
	check(not q.effects.has("burning") and not q.effect_power.has("burning"), "the healer cures burning, not only weakens it")
	check(q.effects.has("slowed"), "and leaves an effect that does not bite alone")
	# 4. The pardon names the place for the side the renegade left.
	var r = facing("ember_confessor")
	var rp = r.player
	rp.side = "unsworn"
	rp.former_side = "host"
	rp.pardon_left = 1
	r.events.clear()
	r.step()
	var told := ""
	for ev in r.events:
		if str(ev.get("text", "")).begins_with("Your pardon is ready"):
			told = str(ev["text"])
	check(told.contains("Ember Confessor in Cinderfall"), "a Host renegade's pardon is ready at the Ember Confessor in Cinderfall (%s)" % told)
	# 5. The Ember Confessor asks for the Host's pardon.
	rp.pardon_left = 0
	r.ask = {"kind": "pardon"}
	var qn: Dictionary = r.question()
	check(str(qn.get("text", "")).contains("the Ember Host's pardon") and qn.get("speaker", "") == "Ember Confessor", "the Ember Confessor asks for the Ember Host's pardon (%s)" % str(qn.get("text", "")))
	# 6. The Warlord tells a Concord citizen it takes those of the Ember Host.
	var g = facing("warlord")
	var gp = g.player
	gp.side = "concord"
	g.events.clear()
	g.talk(gp)
	var said := ""
	for ev in g.events:
		said += str(ev.get("text", ""))
	check(said.contains("to follow the Ember Host") and not said.contains("Unsworn"), "the Warlord names the Ember Host (%s)" % said.left(120))
