extends Node
## The update client (docs/CLIENT.md CL4): before the game starts it asks the
## update address for the signed manifest and, when a newer content pack fits
## this app, downloads it, checks it and loads it, so the new scripts and
## content are what the main scene then loads. It never stops the game from
## starting: no network, a refused file or a pack that will not load all end
## in "start with what is installed".
##
## Where files go: user://updates/ holds the last pack that worked
## (state.json says which). A pack made for an older app is dropped.
##
## update() returns {"state": ...}:
##   "none"     nothing newer
##   "pack"     a newer pack was loaded ("pack" is its number)
##   "app"      a new app is needed ("manifest" is the signed manifest)
##   "stuck"    the pack needs a newer app and the manifest offers none
##   "offline"  the address did not answer
##   "refused"  signature, size, hash or file name did not pass ("error")
##   "failed"   the pack would not load; the last good one is still used

const Updater = preload("res://view/updater.gd")
const PublicKey = preload("res://view/update_public_key.gd")

signal progress(what: String, got: int, total: int)

const DEFAULT_ADDRESS := "http://localhost:8000"
const MAX_MANIFEST := 1 << 20

var address: String = DEFAULT_ADDRESS
## The key manifests must be signed by (tests set their own).
var pem: String = PublicKey.PEM
var dir := "user://updates"
## Tests: a Callable(url, max_bytes) -> {"ok": bool, "body": PackedByteArray}
## used in place of HTTP. It may be a coroutine.
var fetcher: Callable = Callable()
## What this app ships with (before any pack): {"app", "pack", "wire"}.
var base: Dictionary = {}
## What is in use now: the shipped numbers, or the loaded pack's.
var have: Dictionary = {}


func _init() -> void:
	base = Updater.installed()
	have = base.duplicate()


## The address from the settings (user://client.cfg), or IRIDIUM_UPDATE_URL.
static func configured_address() -> String:
	var env := OS.get_environment("IRIDIUM_UPDATE_URL")
	if env != "":
		return env
	var cfg := ConfigFile.new()
	if cfg.load("user://client.cfg") == OK:
		return str(cfg.get_value("update", "address", DEFAULT_ADDRESS))
	return DEFAULT_ADDRESS


## Loads the pack kept from last time, if it is still good and fits this app.
## Returns true when one was loaded.
func load_stored() -> bool:
	var st = _read_state()
	if st.is_empty():
		return false
	var file: String = "%s/%s" % [dir, str(st.get("file", ""))]
	var ok: bool = Updater.safe_name(str(st.get("file", ""))) and FileAccess.file_exists(file) \
			and int(st.get("app", -1)) == int(base["app"]) and int(st.get("pack", 0)) > int(base["pack"])
	if ok:
		ok = Updater.sha256_hex(FileAccess.get_file_as_bytes(file)) == str(st.get("sha256", ""))
	if ok:
		ok = ProjectSettings.load_resource_pack(file, true)
	if not ok:
		_forget(st)
		return false
	have["pack"] = int(st["pack"])
	return true


func update() -> Dictionary:
	var m = await _fetch(address.rstrip("/") + "/manifest.json", MAX_MANIFEST)
	if not m["ok"]:
		return {"state": "offline"}
	var s = await _fetch(address.rstrip("/") + "/manifest.sig", 4096)
	if not s["ok"]:
		return {"state": "offline"}
	var read: Dictionary = Updater.read_manifest(m["body"], s["body"], pem)
	if not read["ok"]:
		return {"state": "refused", "error": read["error"]}
	var manifest: Dictionary = read["manifest"]
	var need: String = Updater.needed(manifest, have)
	if need == "stuck":
		return {"state": "stuck", "manifest": manifest}
	if need == "app":
		return {"state": "app", "manifest": manifest}
	if need == "none":
		return {"state": "none"}
	var entry: Dictionary = manifest["files"]["pack"]
	var got = await _fetch("%s/%s" % [address.rstrip("/"), entry["url"]], int(entry["size"]), "pack")
	if not got["ok"]:
		return {"state": "offline"}
	if not Updater.file_ok(got["body"], entry):
		return {"state": "refused", "error": "pack does not match the manifest"}
	DirAccess.make_dir_recursive_absolute(dir)
	var old = _read_state()
	var path := "%s/%s" % [dir, entry["url"]]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"state": "failed", "error": "cannot write the pack"}
	f.store_buffer(got["body"])
	f.close()
	if not ProjectSettings.load_resource_pack(path, true):
		DirAccess.remove_absolute(path)
		return {"state": "failed", "error": "the pack would not load"}
	var st := {"file": entry["url"], "app": int(base["app"]), "pack": int(manifest["pack"]), "sha256": entry["sha256"]}
	_write_state(st)
	if not old.is_empty() and old.get("file") != st["file"] and Updater.safe_name(str(old.get("file", ""))):
		DirAccess.remove_absolute("%s/%s" % [dir, old["file"]])
	have["pack"] = int(manifest["pack"])
	return {"state": "pack", "pack": int(manifest["pack"])}


## Downloads the app zip the manifest offers and checks it. Returns
## {"ok": true, "zip": path} or {"ok": false, "error": ...}.
func fetch_app(manifest: Dictionary) -> Dictionary:
	var entry: Dictionary = manifest["files"]["app"]
	var got = await _fetch("%s/%s" % [address.rstrip("/"), entry["url"]], int(entry["size"]), "app")
	if not got["ok"]:
		return {"ok": false, "error": "offline"}
	if not Updater.file_ok(got["body"], entry):
		return {"ok": false, "error": "the app does not match the manifest"}
	DirAccess.make_dir_recursive_absolute(dir)
	var path := "%s/%s" % [dir, entry["url"]]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "cannot write the app"}
	f.store_buffer(got["body"])
	f.close()
	return {"ok": true, "zip": path}


func _read_state() -> Dictionary:
	var f := FileAccess.open(dir + "/state.json", FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


func _write_state(st: Dictionary) -> void:
	var f := FileAccess.open(dir + "/state.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(st))
	f.close()


func _forget(st: Dictionary) -> void:
	if Updater.safe_name(str(st.get("file", ""))):
		DirAccess.remove_absolute("%s/%s" % [dir, st["file"]])
	DirAccess.remove_absolute(dir + "/state.json")


## {"ok": bool, "body": bytes}. Never throws; a failure is {"ok": false}.
func _fetch(url: String, max_bytes: int, what: String = "") -> Dictionary:
	if fetcher.is_valid():
		var r = await fetcher.call(url, max_bytes)
		return r
	if not is_inside_tree():
		return {"ok": false, "body": PackedByteArray()}
	var req := HTTPRequest.new()
	req.timeout = 15.0
	req.body_size_limit = max_bytes + 1024
	add_child(req)
	if req.request(url) != OK:
		req.queue_free()
		return {"ok": false, "body": PackedByteArray()}
	var done := [false, []]
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		done[1] = [result, code, body]
		done[0] = true)
	while not done[0]:
		if what != "":
			progress.emit(what, req.get_downloaded_bytes(), req.get_body_size())
		await get_tree().process_frame
	req.queue_free()
	var r: Array = done[1]
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		return {"ok": false, "body": PackedByteArray()}
	if what != "":
		progress.emit(what, r[2].size(), r[2].size())
	return {"ok": true, "body": r[2]}
