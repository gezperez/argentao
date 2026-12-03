extends RefCounted
## The bank: a banker's vault for items and gold (docs/PLAN.md, the bank;
## docs/SPLIT.md W1). Moved out of sim/world.gd, no rule changed. Static and
## node-free; `w` is the world.

const Data = preload("res://sim/data.gd")


static func facing_banker(w, e) -> bool:
	var target = w.entity_at(e.pos + e.heading)
	return target != null and target.alive and target.banker


## Moves one item from the bag into the vault.
static func deposit(w, e, item_id: String) -> bool:
	if not w.serves(e):
		return false
	if not facing_banker(w, e) or int(e.inventory.get(item_id, 0)) <= 0:
		return false
	if not e.bank.has(item_id) and e.bank.size() >= Data.BANK_STACKS:
		w._emit("info", {"text": "Your vault is full."})
		return false
	w._take(e, item_id)
	e.bank[item_id] = int(e.bank.get(item_id, 0)) + 1
	return true


## Moves one item from the vault into the bag.
static func withdraw(w, e, item_id: String) -> bool:
	if not w.serves(e):
		return false
	if not facing_banker(w, e) or int(e.bank.get(item_id, 0)) <= 0:
		return false
	if not w.add_item(e, item_id):
		w._emit("info", {"text": "Your bag is full."})
		return false
	var left: int = int(e.bank[item_id]) - 1
	if left > 0:
		e.bank[item_id] = left
	else:
		e.bank.erase(item_id)
	return true


static func deposit_gold(w, e, amount: int) -> bool:
	if not w.serves(e):
		return false
	if not facing_banker(w, e) or amount <= 0 or amount > e.gold:
		return false
	e.gold -= amount
	e.bank_gold += amount
	w._emit("info", {"text": "You deposit %d gold." % amount})
	return true


static func withdraw_gold(w, e, amount: int) -> bool:
	if not w.serves(e):
		return false
	if not facing_banker(w, e) or amount <= 0 or amount > e.bank_gold:
		return false
	e.bank_gold -= amount
	e.gold += amount
	w._emit("info", {"text": "You withdraw %d gold." % amount})
	return true
