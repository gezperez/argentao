extends RefCounted
## The admin channel (docs/SERVER.md section 11): lines of text over TCP on
## 127.0.0.1 only, so only someone on the machine (or with a shell on it) can
## use it. One command a line, the answer then a line `ok`. `tools/server_admin.sh`
## sends one. The commands are `GameServer.command`.
##
## The first line of a connection must be `auth <token>`, the secret in the
## file `<data>/admin_token` (made on first start, mode 0600: only the server's
## user can read it). No answer to a good one; to a wrong one or to a command
## before it the line `denied` then `ok`, and the connection is closed.

const MAX_CLIENTS := 4
const MAX_LINE := 512

var game
var token := ""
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
		_clients.append({"peer": peer, "buf": "", "authed": false})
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
			if not c["authed"]:
				if token != "" and line.begins_with("auth ") and _same(line.substr(5).strip_edges(), token):
					c["authed"] = true
					continue
				game.log.warn("admin: refused a connection without the right token")
				peer.put_data("denied\nok\n".to_utf8_buffer())
				peer.disconnect_from_host()
				_clients.erase(c)
				break
			if line.to_lower() == "quit":
				peer.disconnect_from_host()
				_clients.erase(c)
				break
			var answer: String = game.command(line)
			peer.put_data((answer + "\nok\n" if answer != "" else "ok\n").to_utf8_buffer())


## Same text, in time that does not depend on where they differ.
static func _same(a: String, b: String) -> bool:
	var x: PackedByteArray = a.to_utf8_buffer()
	var y: PackedByteArray = b.to_utf8_buffer()
	var diff: int = x.size() ^ y.size()
	for i in range(mini(x.size(), y.size())):
		diff |= int(x[i]) ^ int(y[i])
	return diff == 0
