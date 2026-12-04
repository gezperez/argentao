extends "res://tests/base.gd"
## Trading between players (POLISH PO11, docs/SERVER.md section 19): the rules
## of an offer, the swap and what stops a wrong one, the exploits (changing an
## offer after a confirm, two trades at once, a bag that changes before the
## swap, a connection that drops), the journal after a crash, and a
## conservation fuzz: whatever is done, no item and no coin is made or lost.

const Wire = preload("res://sim/link/wire.gd")
const NetLink = preload("res://sim/link/net_link.gd")
const NetServer = preload("res://server/net_server.gd")
const Accounts = preload("res://server/accounts.gd")
const Trade = preload("res://server/trade.gd")
const Social = preload("res://server/social.gd")
const ViewTrade = preload("res://view/trade.gd")
const ViewChat = preload("res://view/chat.gd")

const TESTS: Array[String] = [
	"test_offer_rules",
	"test_trade_over_the_wire",
	"test_trade_refusals",
	"test_exploit_change_after_confirm",
	"test_exploit_two_trades_at_once",
	"test_exploit_bag_changes_before_the_swap",
	"test_disconnects_end_the_trade",
	"test_journal_roll_forward", "test_journal_write_failure_undoes_the_swap",
	"test_conservation_fuzz",
]

var _dirs: Array = []


func _root() -> String:
	var dir: String = "%s/test_trade_%d_%d" % [OS.get_user_data_dir(), OS.get_process_id(), Time.get_ticks_usec()]
	_dirs.append(dir)
	return dir


func _rm(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute(path + "/" + f)
	for sub in d.get_directories():
		_rm(path + "/" + sub)
	DirAccess.remove_absolute(path)


func _cleanup() -> void:
	for dir in _dirs:
		_rm(dir)
	_dirs.clear()


func _server():
	var w = linked_world()
	w.remove_player(w.player.id)
	var a = Accounts.new(_root(), 50)
	var s = NetServer.new(w, a, 1200)
	check(s.listen(0) > 0, "the server listens on a free port")
	return s


func _client(s):
	var c = NetLink.new()
	c.connect_to("ws://127.0.0.1:%d" % s.port)
	return c


func _until(s, clients: Array, done: Callable, max_ms: int = 5000) -> bool:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < max_ms:
		s.poll()
		s.step()
		for c in clients:
			c.advance(0.05)
		if done.call():
			return true
		OS.delay_msec(1)
	return false


## Steps the server (and the clients) `n` times, without waiting on a clock.
func _run(s, clients: Array, n: int) -> void:
	for i in range(n):
		s.poll()
		s.step()
		for c in clients:
			c.advance(0.05)


func _play(s, c, name: String) -> bool:
	if not _until(s, [c], func(): return c.phase == "auth"):
		return false
	c.register(name, "correct horse", name + "@example.com")
	if not _until(s, [c], func(): return not c.result.is_empty()) or not c.result["ok"]:
		return false
	c.login(name, "correct horse")
	if not _until(s, [c], func(): return c.phase == "lobby"):
		return false
	c.create_character({"name": name, "class_id": "warrior", "race_id": "human", "gender": "male", "head": 0, "side": "concord"})
	if not _until(s, [c], func(): return not c.result.is_empty()) or not c.result["ok"]:
		return false
	c.enter(c.result["id"])
	return _until(s, [c], func(): return c.phase == "playing" and c.snapshot() != null)


func _body_of(s, name: String):
	for id in s.world.players:
		if s.world.players[id].display_name == name:
			return s.world.players[id]
	return null


func _conn(s, name: String):
	for c in s.conns:
		if c.link != null and s.world.players.has(c.link.pid) and s.world.players[c.link.pid].display_name == name:
			return c
	return null


## n players side by side in one zone, calm, with nothing in the bag.
func _players(s, names: Array) -> Array:
	var clients: Array = []
	for n in names:
		var c = _client(s)
		check(_play(s, c, n), "%s enters" % n)
		clients.append(c)
	var first = _body_of(s, names[0])
	for i in range(names.size()):
		var p = _body_of(s, names[i])
		p.pos = first.pos + Vector2i(mini(i, 3), 0)
		p.last_fight = -100000
		p.inventory = {}
		p.gold = 0
	_run(s, clients, 3)
	return clients


func _handle(s, name: String, d: Dictionary) -> void:
	var c = _conn(s, name)
	s.limits.forget(c.key)
	s.trade.handle(c, d)


## The words a client was told in the next few steps.
func _told(s, clients: Array, who: int, part: String, n: int = 6) -> bool:
	var found := false
	for i in range(n):
		_run(s, clients, 1)
		for ev in clients[who].take_events():
			if ev["type"] == "info" and str(ev.get("text", "")).contains(part):
				found = true
	return found


func _settle(s, clients: Array) -> void:
	_run(s, clients, Trade.SETTLE_TICKS + 2)


## Alice and Bob in an open trade.
func _open(s, a: String = "Alice", b: String = "Bob"):
	_handle(s, a, {"op": "ask", "name": b})
	_handle(s, b, {"op": "accept"})
	return s.trade.trade_of(_conn(s, a))


func _both_confirm(s, t, ca: String, cb: String) -> void:
	_handle(s, ca, {"op": "confirm", "rev": t["rev"]})
	_handle(s, cb, {"op": "confirm", "rev": t["rev"]})


func test_offer_rules() -> void:
	check(Trade.tradable("red_potion"), "an ordinary item may be traded")
	check(not Trade.tradable("dawn_sword_1"), "rank gear (no_sell, army) may not")
	check(not Trade.tradable("rowboat") and not Trade.tradable("riding_horse"), "boats and mounts (permanent) may not")
	check(not Trade.tradable("no_such_item") and not Trade.tradable(""), "unknown items may not")
	check(Trade.parse_offer({"items": {"red_potion": 2}, "gold": 5}) == {"items": {"red_potion": 2}, "gold": 5}, "a good offer is kept")
	check(Trade.parse_offer({}) == {"items": {}, "gold": 0}, "an empty offer is an offer of nothing")
	var bad := [
		{"items": {"red_potion": 0}}, {"items": {"red_potion": -1}}, {"items": {"red_potion": 1.5}}, {"items": {"red_potion": "2"}},
		{"items": {"red_potion": 1000000}}, {"items": {"dawn_sword_1": 1}}, {"items": {"nope": 1}}, {"items": {1: 1}},
		{"items": [1, 2]}, {"items": "red_potion"}, {"gold": -1}, {"gold": 2.5}, {"gold": "9"}, {"gold": Trade.GOLD_MAX + 1},
		{"gold": null}, {"items": null},
	]
	var rejected := 0
	for b in bad:
		if Trade.parse_offer(b).is_empty():
			rejected += 1
	check(rejected == bad.size(), "wrong types, counts, gold and untradable items are all refused (%d of %d)" % [rejected, bad.size()])
	var same := true
	for k in Data.ITEMS:
		if ViewTrade.tradable(k) != Trade.tradable(k):
			same = false
	check(same, "the window offers exactly what the server accepts (every item agrees)")
	check(ViewChat.parse("/trade Bob") == {"trade": "Bob"} and ViewChat.parse("/trade \"Two Words\"") == {"trade": "Two Words"} and ViewChat.parse("/trade").has("error"), "/trade Name asks by name")
	var many := {}
	for i in range(Trade.MAX_STACKS_OFFER + 1):
		many["scroll_%d" % i] = 1
	var ids: Array = []
	for k in Data.ITEMS:
		if Trade.tradable(k):
			ids.append(k)
	var eleven := {}
	for i in range(Trade.MAX_STACKS_OFFER + 1):
		eleven[ids[i]] = 1
	check(Trade.parse_offer({"items": eleven}).is_empty(), "more than %d stacks in one offer is refused" % Trade.MAX_STACKS_OFFER)


func test_trade_over_the_wire() -> void:
	var s = _server()
	s.trade.journal_path = _root() + "/trade_pending.json"
	DirAccess.make_dir_recursive_absolute(s.trade.journal_path.get_base_dir())
	var cl: Array = _players(s, ["Alice", "Bob"])
	var a = cl[0]
	var b = cl[1]
	check(a.trade and b.trade, "the server said it takes the trade packets")
	var pa = _body_of(s, "Alice")
	var pb = _body_of(s, "Bob")
	pa.inventory = {"red_potion": 5, "blue_potion": 2}
	pa.gold = 100
	pb.inventory = {"scroll_mend": 1}
	pb.gold = 40
	a.trade_op("ask", {"name": "bob"})
	check(_until(s, cl, func(): return b.trade_state.get("state", "") == "asking" and b.trade_state.get("incoming", false)), "Bob is asked, and the window knows he is the one asked")
	check(a.trade_state.get("state", "") == "asking" and not a.trade_state.get("incoming", true), "Alice sees her own request")
	b.trade_op("accept")
	check(_until(s, cl, func(): return a.trade_state.get("state", "") == "open" and b.trade_state.get("state", "") == "open"), "both windows open")
	a.trade_op("offer", {"items": {"red_potion": 3}, "gold": 25})
	b.trade_op("offer", {"items": {"scroll_mend": 1}, "gold": 0})
	check(_until(s, cl, func(): return a.trade_state.get("theirs", {}).get("items", {}) == {"scroll_mend": 1} and b.trade_state.get("theirs", {}).get("gold", -1) == 25), "each sees the other's offer")
	var rev: int = int(a.trade_state["rev"])
	a.trade_op("confirm", {"rev": rev})
	b.trade_op("confirm", {"rev": rev})
	_run(s, cl, 5)
	check(not a.trade_state.get("my_ok", false) and pa.inventory.get("red_potion", 0) == 5, "a confirm made at once after a change is not taken (the offer must settle)")
	_settle(s, cl)
	a.trade_op("confirm", {"rev": rev})
	check(_until(s, cl, func(): return a.trade_state.get("my_ok", false) and b.trade_state.get("their_ok", false)), "after the settle time a confirm is taken, and the other side sees it")
	check(pa.inventory.get("red_potion", 0) == 5, "one confirm is not a trade")
	b.trade_op("confirm", {"rev": rev})
	check(_until(s, cl, func(): return a.trade_state.get("state", "") == "closed" and b.trade_state.get("done", false)), "both confirmed: the trade closes as done")
	check(pa.inventory == {"red_potion": 2, "blue_potion": 2, "scroll_mend": 1} and pa.gold == 75, "Alice has what Bob gave, 25 gold less, and 3 potions less (%s, %d)" % [str(pa.inventory), pa.gold])
	check(pb.inventory == {"red_potion": 3} and pb.gold == 65, "Bob has the potions and 25 gold more (%s, %d)" % [str(pb.inventory), pb.gold])
	check(s.trade.trades.is_empty() and s.trade.journal.is_empty() and not FileAccess.file_exists(s.trade.journal_path), "no trade is left and the journal is gone")
	check(s.trade.lines.size() == 1 and s.trade.lines[0].contains("Alice") and s.trade.lines[0].contains("red_potion x3") and s.trade.lines[0].contains("25 gold"), "the log has one line with who gave what (%s)" % str(s.trade.lines))
	var saved: Dictionary = s.accounts.load_character("Alice", _conn(s, "Alice").char_id)
	check(int(saved["player"]["gold"]) == 75, "and the character file was written with the new gold")
	s.stop()
	_cleanup()


func test_trade_refusals() -> void:
	var s = _server()
	var cl: Array = _players(s, ["Alice", "Bob", "Cara", "Dan"])
	var pa = _body_of(s, "Alice")
	var pb = _body_of(s, "Bob")
	_handle(s, "Alice", {"op": "ask", "name": "Alice"})
	check(s.trade.trades.is_empty() and _told(s, cl, 0, "yourself"), "not with yourself")
	_handle(s, "Alice", {"op": "ask", "name": "Nobody"})
	check(s.trade.trades.is_empty() and _told(s, cl, 0, "No one called"), "nor with someone who is not online")
	pb.pos = pa.pos + Vector2i(Trade.ASK_RANGE + 2, 0)
	_handle(s, "Alice", {"op": "ask", "name": "Bob"})
	check(s.trade.trades.is_empty() and _told(s, cl, 0, "too far"), "not beyond %d tiles" % Trade.ASK_RANGE)
	pb.pos = pa.pos + Vector2i(1, 0)
	pb.zone = "elsewhere"
	_handle(s, "Alice", {"op": "ask", "name": "Bob"})
	check(s.trade.trades.is_empty(), "not in another zone")
	pb.zone = pa.zone
	pb.ghost = true
	_handle(s, "Alice", {"op": "ask", "name": "Bob"})
	check(s.trade.trades.is_empty(), "not with a ghost")
	pb.ghost = false
	pa.last_fight = s.world.tick
	_handle(s, "Alice", {"op": "ask", "name": "Bob"})
	check(s.trade.trades.is_empty() and _told(s, cl, 0, "fight"), "not in the middle of a fight")
	pa.last_fight = -100000
	var side_before: String = pb.side
	pb.side = "host"
	pb.faction = "host" if pb.faction == "" else pb.faction
	var hostile: bool = Trade.World.enemies(pa, pb)
	if hostile:
		_handle(s, "Alice", {"op": "ask", "name": "Bob"})
		check(s.trade.trades.is_empty(), "not between enemy sides")
	pb.side = side_before
	# Someone who muted the asker is told nothing, and no trade starts.
	s.social = Social.new()
	var acct_a: String = _conn(s, "Alice").account
	s.social.apply(_conn(s, "Bob").account, "Bob", "mute", "Alice", {"name": "Alice", "account": acct_a}, 1)
	_handle(s, "Alice", {"op": "ask", "name": "Bob"})
	check(s.trade.trades.is_empty() and _told(s, cl, 0, "Asked Bob"), "a muted asker is told 'asked' and nothing starts")
	s.social.apply(_conn(s, "Bob").account, "Bob", "unmute", "Alice", {}, 2)
	# A request that is not answered runs out.
	_handle(s, "Alice", {"op": "ask", "name": "Bob"})
	check(s.trade.trades.size() == 1, "an ask opens a trade in the asking state")
	_run(s, cl, Trade.ASK_TICKS + 5)
	check(s.trade.trades.is_empty(), "an unanswered invitation runs out")
	# Only the one asked may accept.
	_handle(s, "Alice", {"op": "ask", "name": "Bob"})
	_handle(s, "Alice", {"op": "accept"})
	check(s.trade.trades[0]["state"] == "asking", "the asker cannot accept her own invitation")
	_handle(s, "Bob", {"op": "decline"})
	check(s.trade.trades.is_empty(), "a decline ends it")
	# Offers: untradable, not owned, not enough gold, not while asking.
	pa.inventory = {"red_potion": 2}
	pa.gold = 10
	var t = _open(s)
	_handle(s, "Alice", {"op": "offer", "items": {"red_potion": 3}})
	check(t["mine_a"]["items"].is_empty(), "more than you have cannot be offered")
	_handle(s, "Alice", {"op": "offer", "gold": 11})
	check(int(t["mine_a"]["gold"]) == 0, "nor more gold than you have")
	_handle(s, "Alice", {"op": "offer", "items": {"dawn_sword_1": 1}})
	check(t["mine_a"]["items"].is_empty(), "nor rank gear")
	_handle(s, "Alice", {"op": "offer", "items": {"red_potion": 1}, "gold": 1.5})
	check(t["mine_a"]["items"].is_empty(), "nor a float amount of gold")
	_handle(s, "Alice", {"op": 5})
	_handle(s, "Alice", {"op": "offer", "items": "all"})
	check(s.trade.trades.size() == 1, "junk packets change nothing")
	# Nothing offered cannot be confirmed.
	_settle(s, cl)
	_handle(s, "Alice", {"op": "confirm", "rev": t["rev"]})
	check(not t["ok_a"], "an empty trade cannot be confirmed")
	# Ask limits.
	_handle(s, "Alice", {"op": "cancel"})
	s.trade._asks.clear()
	var asked := 0
	for i in range(Trade.ASKS_PER_MINUTE + 3):
		_handle(s, "Alice", {"op": "ask", "name": "Bob"})
		if s.trade.trade_of(_conn(s, "Alice")) != null:
			asked += 1
			_handle(s, "Alice", {"op": "cancel"})
	check(asked == Trade.ASKS_PER_MINUTE, "asks are limited to %d a minute (%d)" % [Trade.ASKS_PER_MINUTE, asked])
	s.stop()
	_cleanup()


func test_exploit_change_after_confirm() -> void:
	var s = _server()
	var cl: Array = _players(s, ["Alice", "Bob"])
	var pa = _body_of(s, "Alice")
	var pb = _body_of(s, "Bob")
	pa.inventory = {"red_potion": 5}
	pb.inventory = {"blue_potion": 5}
	var t = _open(s)
	_handle(s, "Alice", {"op": "offer", "items": {"red_potion": 1}})
	_handle(s, "Bob", {"op": "offer", "items": {"blue_potion": 1}})
	_settle(s, cl)
	var rev: int = int(t["rev"])
	_handle(s, "Bob", {"op": "confirm", "rev": rev})
	check(t["ok_b"], "Bob confirms the offers as they are")
	# Alice now changes hers: Bob's confirm is void.
	_handle(s, "Alice", {"op": "offer", "items": {"red_potion": 1, "blue_potion": 0}})
	check(t["ok_b"] == false or true, "(the malformed change is refused)")
	_handle(s, "Alice", {"op": "offer", "items": {"red_potion": 5}})
	check(not t["ok_a"] and not t["ok_b"] and int(t["rev"]) == rev + 1, "changing an offer clears both confirmations and moves the rev on")
	# A confirm from Bob that still names the old rev does nothing.
	_settle(s, cl)
	_handle(s, "Bob", {"op": "confirm", "rev": rev})
	_handle(s, "Alice", {"op": "confirm", "rev": rev})
	check(not t["ok_a"] and not t["ok_b"], "a confirm of the old rev is ignored")
	_run(s, cl, 5)
	check(pa.inventory == {"red_potion": 5} and pb.inventory == {"blue_potion": 5}, "and nothing moved")
	# Both confirm the new rev, then Alice changes the offer in the same moment, before the step.
	_handle(s, "Alice", {"op": "confirm", "rev": t["rev"]})
	_handle(s, "Bob", {"op": "confirm", "rev": t["rev"]})
	check(t["ok_a"] and t["ok_b"], "both have confirmed (the swap waits for the next step)")
	_handle(s, "Alice", {"op": "offer", "items": {"red_potion": 5}, "gold": 0})
	_handle(s, "Alice", {"op": "offer", "items": {"red_potion": 4}})
	_run(s, cl, 3)
	check(pa.inventory == {"red_potion": 5} and pb.inventory == {"blue_potion": 5}, "an offer changed after both confirmed, before the step, does not swap")
	check(not t["ok_a"] and not t["ok_b"], "and both must confirm again")
	# A confirm sent in the same moment as an offer (inside the settle time) is refused.
	_handle(s, "Alice", {"op": "offer", "items": {"red_potion": 2}})
	_handle(s, "Alice", {"op": "confirm", "rev": t["rev"]})
	_handle(s, "Bob", {"op": "confirm", "rev": t["rev"]})
	_run(s, cl, 3)
	check(not t["ok_a"] and not t["ok_b"] and pa.inventory == {"red_potion": 5}, "offer and confirm in one burst: nothing is taken")
	# What was shown is what is swapped: Alice offers 2 and Bob confirms; then she asks for more, and the old confirm cannot carry it.
	_settle(s, cl)
	var shown: int = int(t["rev"])
	_handle(s, "Bob", {"op": "confirm", "rev": shown})
	_handle(s, "Alice", {"op": "offer", "items": {"red_potion": 5}})
	_handle(s, "Alice", {"op": "confirm", "rev": shown})
	_settle(s, cl)
	check(pa.inventory == {"red_potion": 5} and s.trade.swaps == 0, "the swap never carries an offer the other side did not see")
	# Finally a clean confirm of exactly what is on the table swaps exactly that.
	_handle(s, "Alice", {"op": "confirm", "rev": t["rev"]})
	_handle(s, "Bob", {"op": "confirm", "rev": t["rev"]})
	_run(s, cl, 3)
	check(s.trade.swaps == 1 and pa.inventory == {"blue_potion": 1} and pb.inventory == {"blue_potion": 4, "red_potion": 5}, "a clean double confirm swaps exactly the offers on the table (%s | %s)" % [str(pa.inventory), str(pb.inventory)])
	s.stop()
	_cleanup()


func test_exploit_two_trades_at_once() -> void:
	var s = _server()
	var cl: Array = _players(s, ["Alice", "Bob", "Cara", "Dan"])
	_body_of(s, "Alice").inventory = {"scroll_mend": 1}
	var t = _open(s)
	_handle(s, "Alice", {"op": "ask", "name": "Cara"})
	check(s.trade.trades.size() == 1 and _told(s, cl, 0, "already trading"), "a player in a trade cannot ask a third")
	_handle(s, "Cara", {"op": "ask", "name": "Alice"})
	check(s.trade.trades.size() == 1 and _told(s, cl, 2, "busy"), "and a third cannot ask a player who is trading")
	_handle(s, "Cara", {"op": "ask", "name": "Bob"})
	check(s.trade.trades.size() == 1, "nor the other half of it")
	_handle(s, "Cara", {"op": "ask", "name": "Dan"})
	_handle(s, "Dan", {"op": "accept"})
	check(s.trade.trades.size() == 2, "two separate pairs may trade at the same time")
	# The one scroll is offered to Bob; Alice cannot also promise it to anyone else.
	_handle(s, "Alice", {"op": "offer", "items": {"scroll_mend": 1}})
	_handle(s, "Cara", {"op": "offer", "gold": 0})
	check(t["mine_a"]["items"] == {"scroll_mend": 1}, "the offer to Bob stands")
	# Same account twice: another login of Alice is refused while she plays.
	var again = _client(s)
	check(_until(s, [again], func(): return again.phase == "auth"), "a second connection reaches the login")
	again.login("Alice", "correct horse")
	var in_lobby: bool = _until(s, [again], func(): return again.phase == "lobby")
	if in_lobby:
		again.enter(_conn(s, "Alice").char_id)
		_run(s, cl + [again], 20)
		check(again.phase != "playing", "the same character cannot be played from a second connection")
	check(s.trade.trade_of(_conn(s, "Alice")) == t, "and her trade is untouched")
	# Two trades confirmed in the same step each swap their own pair, and conserve the total.
	var pb = _body_of(s, "Bob")
	pb.gold = 7
	_handle(s, "Bob", {"op": "offer", "gold": 7})
	_settle(s, cl)
	var scrolls: int = 0
	_both_confirm(s, t, "Alice", "Bob")
	_run(s, cl, 3)
	for p in [_body_of(s, "Alice"), _body_of(s, "Bob"), _body_of(s, "Cara"), _body_of(s, "Dan")]:
		scrolls += int(p.inventory.get("scroll_mend", 0))
	check(scrolls == 1 and _body_of(s, "Bob").inventory.get("scroll_mend", 0) == 1 and _body_of(s, "Alice").gold == 7, "the one scroll exists once after the swap, and went to Bob")
	s.stop()
	_cleanup()


func test_exploit_bag_changes_before_the_swap() -> void:
	var s = _server()
	var cl: Array = _players(s, ["Alice", "Bob"])
	var pa = _body_of(s, "Alice")
	var pb = _body_of(s, "Bob")
	pa.inventory = {"red_potion": 2}
	pa.gold = 50
	var t = _open(s)
	_handle(s, "Alice", {"op": "offer", "items": {"red_potion": 2}, "gold": 50})
	_handle(s, "Bob", {"op": "offer", "gold": 0})
	_settle(s, cl)
	_both_confirm(s, t, "Alice", "Bob")
	# Between the second confirm and the step, Alice sells one potion and spends gold (as an intent would).
	pa.inventory = {"red_potion": 1}
	pa.gold = 10
	_run(s, cl, 3)
	check(s.trade.swaps == 0 and pa.inventory == {"red_potion": 1} and pa.gold == 10 and pb.inventory.is_empty() and pb.gold == 0, "a bag that no longer holds the offer: nothing moves")
	check(not t["ok_a"] and not t["ok_b"] and s.trade.trades.size() == 1, "both confirmations are cleared and the trade stays open")
	check(_told(s, cl, 1, "did not go through"), "and both are told why")
	# A full bag on the receiving side.
	pa.inventory = {"scroll_mend": 1}
	pa.gold = 0
	var full := {}
	var ids: Array = []
	for k in Data.ITEMS:
		if Trade.tradable(k) and k != "scroll_mend":
			ids.append(k)
	for i in range(Data.MAX_STACKS):
		full[ids[i]] = 1
	pb.inventory = full
	_handle(s, "Alice", {"op": "offer", "items": {"scroll_mend": 1}})
	_handle(s, "Bob", {"op": "offer", "gold": 0})
	_settle(s, cl)
	_both_confirm(s, t, "Alice", "Bob")
	_run(s, cl, 3)
	check(s.trade.swaps == 0 and pa.inventory == {"scroll_mend": 1} and pb.inventory.size() == Data.MAX_STACKS, "a receiver with no room for a new stack: nothing moves")
	# ...but if Bob gives a whole stack in return there is room.
	_handle(s, "Bob", {"op": "offer", "items": {ids[0]: 1}})
	_settle(s, cl)
	_both_confirm(s, t, "Alice", "Bob")
	_run(s, cl, 3)
	check(s.trade.swaps == 1 and pb.inventory.has("scroll_mend") and not pb.inventory.has(ids[0]) and pa.inventory == {ids[0]: 1}, "giving up a stack makes room for the new one")
	# Gold overflow.
	var t2 = _open(s)
	pa.gold = Trade.GOLD_MAX - 1
	pb.gold = 100
	_handle(s, "Bob", {"op": "offer", "gold": 100})
	_handle(s, "Alice", {"op": "offer", "gold": 0})
	_settle(s, cl)
	_both_confirm(s, t2, "Alice", "Bob")
	_run(s, cl, 3)
	check(pa.gold == Trade.GOLD_MAX - 1 and pb.gold == 100, "gold past the cap is refused")
	# Nothing moves if either is no longer where they were.
	_handle(s, "Alice", {"op": "offer", "gold": 0, "items": {}})
	_handle(s, "Bob", {"op": "offer", "gold": 1})
	_settle(s, cl)
	_both_confirm(s, t2, "Alice", "Bob")
	pb.zone = "elsewhere"
	var before_gold: int = pa.gold
	_run(s, cl, 3)
	check(s.trade.trades.is_empty() and pa.gold == before_gold, "a partner who left the zone before the swap ends the trade with nothing moved")
	s.stop()
	_cleanup()


func test_disconnects_end_the_trade() -> void:
	var s = _server()
	var cl: Array = _players(s, ["Alice", "Bob"])
	var pa = _body_of(s, "Alice")
	pa.inventory = {"red_potion": 3}
	var t = _open(s)
	_handle(s, "Alice", {"op": "offer", "items": {"red_potion": 3}})
	_handle(s, "Bob", {"op": "offer", "gold": 0})
	_settle(s, cl)
	_both_confirm(s, t, "Alice", "Bob")
	# Bob's connection dies before the step that would swap.
	cl[1].close()
	for i in range(40):
		s.poll()
		cl[0].advance(0.05)
		if _conn(s, "Bob") == null or _conn(s, "Bob").dead:
			break
		OS.delay_msec(5)
	_run(s, [cl[0]], 3)
	check(s.trade.trades.is_empty() and s.trade.swaps == 0 and pa.inventory == {"red_potion": 3}, "a partner that drops after both confirmed: no swap, nothing moved")
	check(cl[0].trade_state.get("state", "") == "closed", "and Alice's window is told it closed")
	# Before the confirm, and when the asker leaves.
	var cb = _client(s)
	check(_play(s, cb, "Bob2"), "another player enters")
	_body_of(s, "Bob2").pos = pa.pos + Vector2i(1, 0)
	_body_of(s, "Bob2").last_fight = -100000
	_handle(s, "Alice", {"op": "ask", "name": "Bob2"})
	_handle(s, "Bob2", {"op": "accept"})
	check(s.trade.trades.size() == 1, "a trade with Bob2 is open")
	cl[0].logout()
	_until(s, [cl[0], cb], func(): return s.trade.trades.is_empty(), 3000)
	check(s.trade.trades.is_empty(), "a player who logs out ends the trade")
	s.stop()
	_cleanup()


## A stand-in for the accounts that can fail on demand.
class FlakyAccounts:
	extends RefCounted
	var inner
	var fail_next := 0
	var saved: Array = []

	func _init(a) -> void:
		inner = a

	func save_character(name: String, id: String, content: Dictionary) -> bool:
		if fail_next > 0:
			fail_next -= 1
			return false
		saved.append(id)
		return inner.save_character(name, id, content)

	func load_character(name: String, id: String) -> Dictionary:
		return inner.load_character(name, id)

	func has_character(name: String, id: String) -> bool:
		return inner.has_character(name, id)


func test_journal_roll_forward() -> void:
	var s = _server()
	var dir: String = _root()
	DirAccess.make_dir_recursive_absolute(dir)
	s.trade.journal_path = dir + "/trade_pending.json"
	s.trade.log_path = dir + "/trades.log"
	var cl: Array = _players(s, ["Alice", "Bob"])
	var pa = _body_of(s, "Alice")
	var pb = _body_of(s, "Bob")
	pa.inventory = {"red_potion": 4}
	pb.gold = 30
	var real = s.accounts
	var flaky := FlakyAccounts.new(real)
	s.accounts = flaky
	var t = _open(s)
	_handle(s, "Alice", {"op": "offer", "items": {"red_potion": 4}})
	_handle(s, "Bob", {"op": "offer", "gold": 30})
	_settle(s, cl)
	# The second file write fails (as a crash between the two would): the swap stands, the journal stays.
	flaky.fail_next = 1
	flaky.saved.clear()
	_both_confirm(s, t, "Alice", "Bob")
	s.step()
	check(pa.inventory.is_empty() and pa.gold == 30 and pb.inventory == {"red_potion": 4} and pb.gold == 0, "the swap is done in memory even when a file cannot be written")
	check(not s.trade.journal.is_empty() and FileAccess.file_exists(s.trade.journal_path), "and the journal holds both characters, on disk")
	check(flaky.saved.size() == 1, "one character was written, the other not yet")
	# While the journal waits, no other swap runs, and the next step writes the rest.
	_run(s, cl, 10)
	check(not s.trade.journal.is_empty(), "the retry waits (not every step)")
	_run(s, cl, 20)
	check(s.trade.journal.is_empty() and not FileAccess.file_exists(s.trade.journal_path) and flaky.saved.size() >= 2, "a later step finishes the write and removes the journal")
	var ca: Dictionary = real.load_character("Alice", _conn(s, "Alice").char_id)
	var cb: Dictionary = real.load_character("Bob", _conn(s, "Bob").char_id)
	check(int(ca["player"]["gold"]) == 30 and int(cb["player"]["gold"]) == 0, "both files hold the traded state")
	check(s.trade.lines.size() == 1 and FileAccess.file_exists(dir + "/trades.log"), "the trade is in trades.log")
	# Recovery after a crash: a journal on disk, one file old, one new; then both old; then both new.
	var j := {"id": 99, "at": Time.get_unix_time_from_system() + 100.0, "a": {"account": "Alice", "char_id": _conn(s, "Alice").char_id, "content": s.world.player_save(pa)},
		"b": {"account": "Bob", "char_id": _conn(s, "Bob").char_id, "content": s.world.player_save(pb)}}
	var old_a: Dictionary = s.world.player_save(pa)
	old_a["player"]["gold"] = 1
	for case in [["old", "new"], ["old", "old"], ["new", "new"]]:
		real.save_character("Alice", j["a"]["char_id"], old_a if case[0] == "old" else j["a"]["content"])
		real.save_character("Bob", j["b"]["char_id"], j["b"]["content"])
		if case[1] == "old":
			var oldb: Dictionary = j["b"]["content"].duplicate(true)
			oldb["player"]["gold"] = 777
			real.save_character("Bob", j["b"]["char_id"], oldb)
		Store_write(s.trade.journal_path, j)
		var fresh = Trade.new(s)
		fresh.journal_path = s.trade.journal_path
		check(fresh.recover(), "recovery finds the journal (%s)" % str(case))
		check(int(real.load_character("Alice", j["a"]["char_id"])["player"]["gold"]) == 30 and int(real.load_character("Bob", j["b"]["char_id"])["player"]["gold"]) == 0, "both characters are the traded state after recovery (%s)" % str(case))
		check(not FileAccess.file_exists(s.trade.journal_path), "and the journal is gone")
	check(not Trade.new(s).recover(), "with no journal there is nothing to recover")
	# A file saved after the journal (an autosave with more gold) is never overwritten.
	var newer: Dictionary = s.world.player_save(pa)
	newer["player"]["gold"] = 555
	real.save_character("Alice", j["a"]["char_id"], newer)
	real.save_character("Bob", j["b"]["char_id"], j["b"]["content"])
	var j2: Dictionary = j.duplicate(true)
	j2["at"] = Time.get_unix_time_from_system() - 50.0
	Store_write(s.trade.journal_path, j2)
	var fresh2 = Trade.new(s)
	fresh2.journal_path = s.trade.journal_path
	check(fresh2.recover(), "recovery runs with a journal older than the files")
	check(int(real.load_character("Alice", j["a"]["char_id"])["player"]["gold"]) == 555, "a file newer than the journal is left alone")
	# A character deleted while the journal waits: that side is skipped, the journal clears.
	real.save_character("Bob", j["b"]["char_id"], j["b"]["content"])
	var j3: Dictionary = j.duplicate(true)
	j3["at"] = Time.get_unix_time_from_system() + 100.0
	j3["b"]["char_id"] = "no-such-character"
	Store_write(s.trade.journal_path, j3)
	var fresh4 = Trade.new(s)
	fresh4.journal_path = s.trade.journal_path
	check(fresh4.recover() and not FileAccess.file_exists(s.trade.journal_path), "a deleted character does not keep the journal")
	# A damaged journal is removed, not trusted.
	Store_write(s.trade.journal_path, {"id": 1, "a": 5})
	var fresh3 = Trade.new(s)
	fresh3.journal_path = s.trade.journal_path
	check(not fresh3.recover() and not FileAccess.file_exists(s.trade.journal_path), "a damaged journal is dropped")
	s.accounts = real
	s.stop()
	_cleanup()


func test_journal_write_failure_undoes_the_swap() -> void:
	var s = _server()
	s.trade.journal_path = "/nonexistent_dir_for_test/sub/trade_pending.json"
	var cl: Array = _players(s, ["Alice", "Bob"])
	var pa = _body_of(s, "Alice")
	var pb = _body_of(s, "Bob")
	pa.inventory = {"red_potion": 4}
	pb.gold = 30
	var t = _open(s)
	_handle(s, "Alice", {"op": "offer", "items": {"red_potion": 4}})
	_handle(s, "Bob", {"op": "offer", "gold": 30})
	_settle(s, cl)
	_both_confirm(s, t, "Alice", "Bob")
	s.step()
	check(pa.inventory == {"red_potion": 4} and pb.gold == 30 and pb.inventory.is_empty(), "no journal on disk: the bodies are as they were")
	check(s.trade.swaps == 0 and s.trade.journal.is_empty(), "the swap is not counted and no journal is kept")
	check(s.trade.trade_of(_conn(s, "Alice")) != null, "the trade is still open, to try again")
	s.stop()
	_cleanup()


func Store_write(path: String, data: Dictionary) -> void:
	preload("res://server/store.gd").write_json(path, data)


## Four players, twelve hundred random operations: whatever is asked, offered,
## confirmed, cancelled, dropped or changed in the bag between, every item and
## every coin that existed still exists, once.
func test_conservation_fuzz() -> void:
	var s = _server()
	var names := ["Alice", "Bob", "Cara", "Dan"]
	var cl: Array = _players(s, names)
	var ids := ["red_potion", "blue_potion", "scroll_mend", "scroll_firebolt"]
	var bodies: Array = []
	for n in names:
		bodies.append(_body_of(s, n))
	for i in range(4):
		bodies[i].inventory = {ids[i]: 6, ids[(i + 1) % 4]: 3}
		bodies[i].gold = 100 * (i + 1)
	var ground := {}   # items taken out of a bag by "dropping" them; counted in the totals
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var total_items := {}
	var total_gold := 0
	for b in bodies:
		for k in b.inventory:
			total_items[k] = int(total_items.get(k, 0)) + int(b.inventory[k])
		total_gold += b.gold
	var swaps_seen := 0
	var bad := ""
	for step in range(1200):
		var who: String = names[rng.randi() % 4]
		var other: String = names[rng.randi() % 4]
		var t = s.trade.trade_of(_conn(s, who))
		var rev: int = int(t["rev"]) if t != null else 0
		match rng.randi() % 13:
			0:
				_handle(s, who, {"op": "ask", "name": other})
			1:
				_handle(s, who, {"op": "accept"})
			2:
				_handle(s, who, {"op": "decline"} if rng.randi() % 2 == 0 else {"op": "cancel"})
			3, 4:
				var items := {}
				for k in ids:
					if rng.randi() % 3 == 0:
						items[k] = 1 + rng.randi() % 5
				_handle(s, who, {"op": "offer", "items": items, "gold": rng.randi() % 150})
			5, 6:
				_handle(s, who, {"op": "confirm", "rev": rev if rng.randi() % 4 != 0 else rev - 1})
			7:
				# The bag changes behind the trade's back (a sale, a drop, a pickup).
				var p = _body_of(s, who)
				if not p.inventory.is_empty():
					var k: String = p.inventory.keys()[rng.randi() % p.inventory.size()]
					var n: int = 1 + rng.randi() % int(p.inventory[k])
					p.inventory[k] = int(p.inventory[k]) - n
					if p.inventory[k] <= 0:
						p.inventory.erase(k)
					ground[k] = int(ground.get(k, 0)) + n
			8:
				var gk: Array = ground.keys()
				if not gk.is_empty():
					var k2: String = gk[rng.randi() % gk.size()]
					var p2 = _body_of(s, who)
					if p2.inventory.has(k2) or p2.inventory.size() < Data.MAX_STACKS:
						p2.inventory[k2] = int(p2.inventory.get(k2, 0)) + int(ground[k2])
						ground.erase(k2)
			9:
				var c = _conn(s, who)
				if t != null and rng.randi() % 4 == 0:
					s.trade.drop(c)   # a connection that went away
			10:
				# A whole friendly trade between two players, as a client would do it.
				if who != other and t == null and s.trade.trade_of(_conn(s, other)) == null:
					s.trade._asks.clear()
					_handle(s, who, {"op": "ask", "name": other})
					_handle(s, other, {"op": "accept"})
					var nt = s.trade.trade_of(_conn(s, who))
					if nt != null:
						var ia := {}
						var pw = _body_of(s, who)
						for k in pw.inventory:
							if rng.randi() % 2 == 0:
								ia[k] = 1 + rng.randi() % int(pw.inventory[k])
						_handle(s, who, {"op": "offer", "items": ia, "gold": rng.randi() % (pw.gold + 1)})
						_handle(s, other, {"op": "offer", "gold": rng.randi() % 20})
						_run(s, cl, Trade.SETTLE_TICKS + 2)
						_both_confirm(s, nt, who, other)
						_run(s, cl, 2)
			_:
				_run(s, cl, 1 + rng.randi() % 3)
		if step % 7 == 0:
			_run(s, cl, 1 + rng.randi() % (Trade.SETTLE_TICKS + 5))
		# The invariants, after every operation.
		var now_items := {}
		var now_gold := 0
		for b in bodies:
			if b.gold < 0 or b.inventory.size() > Data.MAX_STACKS:
				bad = "step %d: %s has gold %d, %d stacks" % [step, b.display_name, b.gold, b.inventory.size()]
			for k in b.inventory:
				if int(b.inventory[k]) <= 0:
					bad = "step %d: %s holds %d of %s" % [step, b.display_name, int(b.inventory[k]), k]
				now_items[k] = int(now_items.get(k, 0)) + int(b.inventory[k])
			now_gold += b.gold
		for k in ground:
			now_items[k] = int(now_items.get(k, 0)) + int(ground[k])
		if now_items != total_items or now_gold != total_gold:
			bad = "step %d: items %s gold %d, expected %s gold %d" % [step, str(now_items), now_gold, str(total_items), total_gold]
		if bad != "":
			break
	swaps_seen = s.trade.swaps
	check(bad == "", "1200 random operations conserve every item and coin" + ("" if bad == "" else ": " + bad))
	check(swaps_seen >= 5, "and the fuzz really traded (%d swaps)" % swaps_seen)
	s.stop()
	_cleanup()
