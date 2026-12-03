extends RefCounted
## The admin channel (docs/SERVER.md section 11): lines of text over TCP on
## 127.0.0.1 only, so only someone on the machine (or with a shell on it) can
## use it. One command a line, the answer then a line `ok`. `tools/server_admin.sh`
## sends one. The commands are `GameServer.command`.

const MAX_CLIENTS := 4
const MAX_LINE := 512

var game
var tcp := TCPServer.new()
var port := 0
var _clients: Array = []


func _init(g) -> void:
	game = g


func listen(at_port: int) -> int:
	if tcp.listen(at_port, "127.0.0.1") != OK:
		return -1
	port = tcp.get_local_port()
	return port


func stop() -> void:
	for c in _clients:
		c["peer"].disconnect_from_host()
	_clients.clear()
	tcp.stop()
	game = null   # the server holds this, and this held the server


func poll() -> void:
	while tcp.is_connection_available():
		var peer: StreamPeerTCP = tcp.take_connection()
		if _clients.size() >= MAX_CLIENTS:
			peer.disconnect_from_host()
			continue
		_clients.append({"peer": peer, "buf": ""})
	for c in _clients.duplicate():
		var peer: StreamPeerTCP = c["peer"]
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_clients.erase(c)
			continue
		var n: int = peer.get_available_bytes()
		if n > 0:
			c["buf"] += peer.get_utf8_string(n)
		if c["buf"].length() > MAX_LINE and not c["buf"].contains("\n"):
			peer.disconnect_from_host()
			_clients.erase(c)
			continue
		while c["buf"].contains("\n"):
			var at: int = c["buf"].find("\n")
			var line: String = c["buf"].substr(0, at).strip_edges()
			c["buf"] = c["buf"].substr(at + 1)
			if line.to_lower() == "quit":
				peer.disconnect_from_host()
				_clients.erase(c)
				break
			var answer: String = game.command(line)
			peer.put_data((answer + "\nok\n" if answer != "" else "ok\n").to_utf8_buffer())
