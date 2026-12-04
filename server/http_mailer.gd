extends "res://server/mailer.gd"
## A mailer that hands each mail to a sending service's HTTPS API (docs/SERVER.md
## 6.6: Godot has no SMTP client). One POST per mail with the service's key.
## `send` only queues the mail and returns true ("handed on"); a worker thread
## does the request, so the tick never waits for the network, and `poll()` (the
## server calls it every beat) reports the outcome in the log and starts the next.
##
## Settings, a JSON file the owner makes (`<data>/mail.json`; never committed,
## never in a backup, the key is never logged):
##   {"provider": "brevo" | "resend", "key": "...", "from": "no-reply@yourdomain",
##    "from_name": "IridiumAO"}
## and for tests only "base_url": "http://127.0.0.1:<port>" (no TLS, no real
## service). The two providers' request shapes are the ones their public API
## documents; they were written without an account, so the first live send is
## the real test (`tools/server_admin.sh "mailtest <address>"`). The owner chose
## Resend (docs/DECISIONS.md 106ad7c6): its setup is in docs/DEPLOY.md.

const PROVIDERS := {
	"brevo": {"host": "api.brevo.com", "path": "/v3/smtp/email"},
	"resend": {"host": "api.resend.com", "path": "/emails"},
}
## How long one request may take, and how many tries a mail gets.
const TIMEOUT_MS := 10000
const TRIES := 3

var provider := ""
var key := ""
var from_address := ""
var from_name := "IridiumAO"
var base_url := ""
## Between tries (tests set 0).
var retry_delay_ms := 3000
## Counted, for `describe` and the tests.
var delivered := 0
var failed := 0

var _queue: Array = []
var _thread: Thread = null
var _mutex := Mutex.new()
var _done: Array = []
var _abort := false


## A mailer from the settings file, or null with `error` filled in.
static func from_file(path: String, error: Array):
	if not FileAccess.file_exists(path):
		return null
	var raw = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(raw) != TYPE_DICTIONARY:
		error.append("%s is not a JSON object" % path)
		return null
	var m = load("res://server/http_mailer.gd").new()
	var why: String = m.configure(raw)
	if why != "":
		error.append("%s: %s" % [path, why])
		return null
	return m


## Takes the settings; returns "" or what is wrong with them.
func configure(cfg: Dictionary) -> String:
	provider = str(cfg.get("provider", "")).to_lower()
	if not PROVIDERS.has(provider):
		return "provider must be one of %s" % ", ".join(PROVIDERS.keys())
	key = str(cfg.get("key", "")).strip_edges()
	if key == "":
		return "no key"
	from_address = str(cfg.get("from", "")).strip_edges()
	if not from_address.contains("@") or from_address.contains(" ") or from_address.length() > 254:
		return "\"from\" must be an address"
	from_name = str(cfg.get("from_name", "IridiumAO")).strip_edges().replace("\n", " ").replace("\r", " ").substr(0, 60)
	base_url = str(cfg.get("base_url", "")).trim_suffix("/")
	return ""


func describe() -> String:
	return "%s as %s (%d sent, %d failed)" % [provider, from_address, delivered, failed]


func send(to: String, subject: String, body: String) -> bool:
	if provider == "" or to == "" or to.contains("\n") or to.contains("\r") or to.contains(" "):
		return false
	_queue.append({"to": to, "subject": subject.replace("\n", " ").replace("\r", " "), "body": body})
	poll()
	return true


## The server's beat: collect what the worker finished, start the next mail.
func poll() -> void:
	_mutex.lock()
	var done: Array = _done
	_done = []
	_mutex.unlock()
	for d in done:
		if d["ok"]:
			delivered += 1
			_say("info", "mail to %s sent (%s)" % [_mask(d["to"]), d["note"]])
		else:
			failed += 1
			_say("warn", "mail to %s failed: %s" % [_mask(d["to"]), d["note"]])
	if _thread != null and not _thread.is_alive():
		_thread.wait_to_finish()
		_thread = null
	if _thread == null and not _queue.is_empty() and not _abort:
		var job: Dictionary = _queue.pop_front()
		_thread = Thread.new()
		_thread.start(_work.bind(job))


## Mails still waiting or being sent.
func pending() -> int:
	return _queue.size() + (1 if _thread != null else 0)


## At the server's end: stop trying and join the worker.
func shutdown() -> void:
	_abort = true
	_queue.clear()
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


func _say(level: String, text: String) -> void:
	if log_to.is_valid():
		log_to.call(level, text)


## "a***@example.com": enough to tell in a log, not the whole address.
static func _mask(address: String) -> String:
	var at: int = address.rfind("@")
	if at <= 1:
		return "***"
	return address.substr(0, 1) + "***" + address.substr(at)


# --- the worker thread --------------------------------------------------------

func _work(job: Dictionary) -> void:
	var result := {"ok": false, "to": job["to"], "note": "not sent"}
	for attempt in range(TRIES):
		if _abort:
			result["note"] = "server stopping"
			break
		var r: Dictionary = _request(job)
		result["note"] = r["note"]
		if r["ok"]:
			result["ok"] = true
			break
		# A refusal of the request itself (a wrong key, a bad address) will not
		# change by trying again; a network error or a 5xx or 429 may.
		if not r["retry"]:
			break
		var waited := 0
		while waited < retry_delay_ms and not _abort:
			OS.delay_msec(20)
			waited += 20
	_mutex.lock()
	_done.append(result)
	_mutex.unlock()


func _request(job: Dictionary) -> Dictionary:
	var spec: Dictionary = PROVIDERS[provider]
	var host: String = spec["host"]
	var port := 443
	var tls := true
	if base_url != "":
		var rest: String = base_url
		tls = rest.begins_with("https://")
		rest = rest.trim_prefix("https://").trim_prefix("http://")
		var parts: PackedStringArray = rest.split(":")
		host = parts[0]
		port = int(parts[1]) if parts.size() > 1 else (443 if tls else 80)
	# Resend refuses a request with no User-Agent (HTTPClient adds none).
	var headers: PackedStringArray = ["Content-Type: application/json", "Accept: application/json", "User-Agent: iridiumao-server"]
	var payload: Dictionary
	if provider == "brevo":
		headers.append("api-key: " + key)
		payload = {"sender": {"name": from_name, "email": from_address}, "to": [{"email": job["to"]}],
			"subject": job["subject"], "textContent": job["body"]}
	else:
		headers.append("Authorization: Bearer " + key)
		payload = {"from": "%s <%s>" % [from_name, from_address], "to": [job["to"]], "subject": job["subject"], "text": job["body"]}
	var client := HTTPClient.new()
	if client.connect_to_host(host, port, TLSOptions.client() if tls else null) != OK:
		return {"ok": false, "retry": true, "note": "cannot connect to %s" % host}
	var t0: int = Time.get_ticks_msec()
	while client.get_status() in [HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_RESOLVING]:
		client.poll()
		if _abort or Time.get_ticks_msec() - t0 > TIMEOUT_MS:
			return {"ok": false, "retry": true, "note": "timed out connecting to %s" % host}
		OS.delay_msec(10)
	if client.get_status() != HTTPClient.STATUS_CONNECTED:
		return {"ok": false, "retry": true, "note": "cannot connect to %s (status %d)" % [host, client.get_status()]}
	if client.request(HTTPClient.METHOD_POST, spec["path"], headers, JSON.stringify(payload)) != OK:
		return {"ok": false, "retry": true, "note": "request not sent"}
	while client.get_status() == HTTPClient.STATUS_REQUESTING:
		client.poll()
		if _abort or Time.get_ticks_msec() - t0 > TIMEOUT_MS:
			return {"ok": false, "retry": true, "note": "timed out waiting for %s" % host}
		OS.delay_msec(10)
	if not client.has_response():
		return {"ok": false, "retry": true, "note": "no answer from %s" % host}
	var code: int = client.get_response_code()
	# The body is read (and dropped): the service's words are not logged, they
	# may repeat the address.
	while client.get_status() == HTTPClient.STATUS_BODY:
		client.poll()
		client.read_response_body_chunk()
		if _abort or Time.get_ticks_msec() - t0 > TIMEOUT_MS:
			break
		OS.delay_msec(5)
	client.close()
	if code >= 200 and code < 300:
		return {"ok": true, "retry": false, "note": "HTTP %d" % code}
	return {"ok": false, "retry": code >= 500 or code == 429, "note": "HTTP %d" % code}
