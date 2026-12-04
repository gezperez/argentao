extends "res://tests/base.gd"
## The client's files (docs/CLIENT.md CL0, CL1): the icon sizes and the
## version numbers packed with the game.

const Wire = preload("res://sim/link/wire.gd")
const Updater = preload("res://view/updater.gd")
const Ground = preload("res://view/ground.gd")
const GroundTiles = preload("res://sim/tiles.gd")
const UpdateClient = preload("res://view/update_client.gd")
const AppUpdate = preload("res://view/app_update.gd")
const UpdateInfo = preload("res://view/update_info.gd")
const Title = preload("res://view/title.gd")
const SettingsScreen = preload("res://view/settings_screen.gd")
const Bindings = preload("res://view/bindings.gd")
const SoundLayer = preload("res://view/sound.gd")
const NpcMemory = preload("res://view/npc_memory.gd")

const TESTS: Array[String] = [
	"test_no_server_files_in_the_client",
	"test_icon_files",
	"test_soft_edge_pieces",
	"test_version_json",
	"test_manifest_signature",
	"test_file_checks",
	"test_what_is_needed",
	"test_openssl_signature",
	"test_pack_update",
	"test_pack_refusals",
	"test_no_server",
	"test_stored_pack",
	"test_app_swap",
	"test_app_rollback",
	"test_app_install_guard",
	"test_update_texts",
	"test_own_user_folder",
	"test_title_screen",
	"test_settings_values",
	"test_sound_layer",
	"test_npc_memory",
	"test_daylight",
	"test_bindings_table",
	"test_bindings_rebinding",
	"test_readme_keys",
]


func test_icon_files() -> void:
	for size in [16, 32, 64, 128, 256, 512, 1024]:
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/icon/icon_%d.png" % size))
		check(img != null and img.get_width() == size and img.get_height() == size, "icon_%d.png is %d px" % [size, size])
	check(FileAccess.file_exists("res://assets/icon/icon.svg"), "the master icon.svg exists")
	check(FileAccess.file_exists("res://assets/icon/IridiumAO.icns"), "IridiumAO.icns exists")
	check(ProjectSettings.get_setting("application/config/icon") == "res://assets/icon/icon.png", "project icon is set")


func test_version_json() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://version.json"))
	check(d is Dictionary, "version.json is a dictionary")
	if not d is Dictionary:
		return
	for k in ["app", "pack", "wire"]:
		check(d.has(k) and int(d[k]) >= 1, "version.json has %s" % k)
	check(int(d.get("wire", 0)) == Wire.VERSION, "version.json wire matches sim/link/wire.gd", "%s vs %d" % [str(d.get("wire")), Wire.VERSION])


func _manifest(app: int, pack: int, pack_bytes: PackedByteArray, min_app: int = 1) -> Dictionary:
	return {"format": 1, "app": app, "pack": pack, "wire": 1, "files": {
		"pack": {"url": "pack-%d.%d.pck" % [app, pack], "size": pack_bytes.size(), "sha256": Updater.sha256_hex(pack_bytes), "min_app": min_app},
		"app": {"url": "app-%d.zip" % app, "size": 3, "sha256": Updater.sha256_hex(PackedByteArray([1, 2, 3]))}}}


func test_manifest_signature() -> void:
	var crypto := Crypto.new()
	var key := crypto.generate_rsa(2048)
	var other := crypto.generate_rsa(2048)
	var pem := key.save_to_string(true)
	var m := JSON.stringify(_manifest(2, 5, PackedByteArray([9, 9]))).to_utf8_buffer()
	var sig := crypto.sign(HashingContext.HASH_SHA256, Updater.sha256_raw(m), key)
	var ok: Dictionary = Updater.read_manifest(m, sig, pem)
	check(ok["ok"] and int(ok["manifest"]["pack"]) == 5, "a signed manifest is read")
	var changed := m.duplicate()
	changed[changed.size() - 3] ^= 1
	check(not Updater.read_manifest(changed, sig, pem)["ok"], "a manifest with one changed byte is refused")
	var bad_sig := crypto.sign(HashingContext.HASH_SHA256, Updater.sha256_raw(m), other)
	check(not Updater.read_manifest(m, bad_sig, pem)["ok"], "a signature by another key is refused")
	check(not Updater.read_manifest(m, PackedByteArray(), pem)["ok"], "no signature is refused")
	check(not Updater.read_manifest(m, sig, "")["ok"], "no public key in the app refuses everything")
	var evil := _manifest(2, 5, PackedByteArray([9, 9]))
	evil["files"]["pack"]["url"] = "../../etc/passwd"
	var eb := JSON.stringify(evil).to_utf8_buffer()
	var es := crypto.sign(HashingContext.HASH_SHA256, Updater.sha256_raw(eb), key)
	check(not Updater.read_manifest(eb, es, pem)["ok"], "a signed manifest pointing outside its folder is refused")
	check(Updater.safe_name("pack-2.5.pck") and not Updater.safe_name("a/b") and not Updater.safe_name(".hidden") and not Updater.safe_name(""), "file names")


func test_file_checks() -> void:
	var data := PackedByteArray([1, 2, 3, 4])
	var entry: Dictionary = _manifest(1, 2, data)["files"]["pack"]
	check(Updater.file_ok(data, entry), "the right bytes pass")
	var bad := data.duplicate()
	bad[2] = 9
	check(not Updater.file_ok(bad, entry), "one changed byte is refused")
	check(not Updater.file_ok(PackedByteArray([1, 2, 3]), entry), "a short file is refused")


func test_what_is_needed() -> void:
	var d := PackedByteArray([1])
	var have := {"app": 1, "pack": 3, "wire": 1}
	check(Updater.needed(_manifest(1, 3, d), have) == "none", "same version: nothing")
	check(Updater.needed(_manifest(1, 2, d), have) == "none", "an older manifest: nothing")
	check(Updater.needed(_manifest(1, 4, d), have) == "pack", "a newer pack that fits: pack")
	check(Updater.needed(_manifest(2, 4, d, 2), have) == "app", "a newer app: app")
	var m := _manifest(1, 4, d, 2)
	check(Updater.needed(m, have) == "stuck", "a pack that needs a newer app than ours and the manifest has the same app: stuck")


func test_openssl_signature() -> void:
	## The scripts sign with openssl, the game verifies with Crypto: they must agree.
	if not FileAccess.file_exists("/usr/bin/openssl"):
		return
	var dir := "%s/test_client_%d" % [OS.get_user_data_dir(), OS.get_process_id()]
	DirAccess.make_dir_recursive_absolute(dir)
	var root := ProjectSettings.globalize_path("res://")
	var out := []
	var rc := OS.execute("/bin/bash", ["-c", "cd '%s' && UPDATE_KEY_DIR='%s/keys' tools/update_key.sh" % [root, dir]], out)
	check(rc == 0, "update_key.sh makes a key", str(out))
	var again := []
	check(OS.execute("/bin/bash", ["-c", "cd '%s' && UPDATE_KEY_DIR='%s/keys' tools/update_key.sh" % [root, dir]], again) != 0, "update_key.sh never overwrites a key")
	var m := JSON.stringify(_manifest(1, 2, PackedByteArray([5]))).to_utf8_buffer()
	var f := FileAccess.open(dir + "/manifest.json", FileAccess.WRITE)
	f.store_buffer(m)
	f.close()
	rc = OS.execute("/usr/bin/openssl", ["dgst", "-sha256", "-sign", dir + "/keys/update_key.pem", "-out", dir + "/manifest.sig", dir + "/manifest.json"])
	check(rc == 0, "openssl signs")
	var gd := FileAccess.get_file_as_string(dir + "/keys/update_public_key.gd")
	var pem: String = gd.split('"""')[1]  # as the app holds it: with its line breaks around
	var sig := FileAccess.get_file_as_bytes(dir + "/manifest.sig")
	check(Updater.read_manifest(m, sig, pem)["ok"], "Godot verifies an openssl signature")
	var private := FileAccess.get_file_as_string(dir + "/keys/update_key.pem")
	check(not "PRIVATE" in gd, "the generated GDScript holds no private key", private.substr(0, 10))
	OS.execute("/bin/rm", ["-rf", dir])


## A tiny content pack: res://client_test/hello.txt holding `text`.
func _make_pack(path: String, text: String) -> PackedByteArray:
	var src := path + ".src"
	var f := FileAccess.open(src, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	var packer := PCKPacker.new()
	packer.pck_start(path)
	packer.add_file("res://client_test/hello.txt", src)
	packer.flush()
	DirAccess.remove_absolute(src)
	return FileAccess.get_file_as_bytes(path)


## A signed update folder in memory: name -> bytes.
func _folder(key: CryptoKey, app: int, pack: int, pack_bytes: PackedByteArray, min_app: int = 1) -> Dictionary:
	var m := _manifest(app, pack, pack_bytes, min_app)
	var mb := JSON.stringify(m).to_utf8_buffer()
	return {"manifest.json": mb, "manifest.sig": Crypto.new().sign(HashingContext.HASH_SHA256, Updater.sha256_raw(mb), key),
		m["files"]["pack"]["url"]: pack_bytes}


func _client(folder: Dictionary, key: CryptoKey, dir: String) -> Node:
	var c = UpdateClient.new()
	c.dir = dir
	c.pem = key.save_to_string(true)
	c.address = "http://test"
	c.base = {"app": 1, "pack": 1, "wire": 1}
	c.have = c.base.duplicate()
	c.fetcher = func(url: String, _max: int) -> Dictionary:
		var name: String = url.get_file()
		return {"ok": folder.has(name), "body": folder.get(name, PackedByteArray())}
	return c


func _tmp(name: String) -> String:
	var dir := "%s/test_client_%s_%d" % [OS.get_user_data_dir(), name, OS.get_process_id()]
	OS.execute("/bin/rm", ["-rf", dir])
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


func test_pack_update() -> void:
	var dir := _tmp("pack")
	var key := Crypto.new().generate_rsa(2048)
	var pack := _make_pack(dir + "/p.pck", "version two")
	var c := _client(_folder(key, 1, 2, pack), key, dir + "/updates")
	var r: Dictionary = await c.update()
	check(r["state"] == "pack" and r["pack"] == 2, "a newer pack is downloaded and loaded", str(r))
	check(FileAccess.get_file_as_string("res://client_test/hello.txt") == "version two", "its content is what the game now reads")
	check(c.have["pack"] == 2, "the client now counts pack 2")
	check(FileAccess.file_exists(dir + "/updates/pack-1.2.pck"), "the pack is kept in user://updates")
	r = await c.update()
	check(r["state"] == "none", "asking again: nothing newer", str(r))
	c.free()
	OS.execute("/bin/rm", ["-rf", dir])


func test_pack_refusals() -> void:
	var dir := _tmp("refuse")
	var key := Crypto.new().generate_rsa(2048)
	var pack := _make_pack(dir + "/p.pck", "version three")
	# a changed byte in the pack
	var folder := _folder(key, 1, 3, pack)
	var bad := pack.duplicate()
	bad[bad.size() - 1] ^= 1
	folder["pack-1.3.pck"] = bad
	var c := _client(folder, key, dir + "/u1")
	var r: Dictionary = await c.update()
	check(r["state"] == "refused", "a changed byte in the pack is refused", str(r))
	check(not FileAccess.file_exists(dir + "/u1/pack-1.3.pck"), "and nothing is kept")
	check(c.have["pack"] == 1, "the installed number stays")
	c.free()
	# a bad signature
	var other := Crypto.new().generate_rsa(2048)
	c = _client(_folder(other, 1, 3, pack), key, dir + "/u2")
	r = await c.update()
	check(r["state"] == "refused", "a manifest signed by another key is refused", str(r))
	c.free()
	# an app needed
	c = _client(_folder(key, 2, 3, pack, 2), key, dir + "/u3")
	r = await c.update()
	check(r["state"] == "app", "a newer app is reported, the pack is not loaded", str(r))
	c.free()
	OS.execute("/bin/rm", ["-rf", dir])


## The client does not ship server/ (the export leaves it out): nothing the
## screen or the shared simulation loads may come from there.
func test_no_server_files_in_the_client() -> void:
	var found: Array = []
	for dir in ["res://view", "res://sim", "res://scenes"]:
		_scan_for_server(dir, found)
	check(found.is_empty(), "no file of view/, sim/ or scenes/ loads from server/", ", ".join(found))
	check(FileAccess.file_exists("res://sim/link/account_rules.gd"), "the account rules the screen checks live in sim/link/")


func _scan_for_server(dir: String, found: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") or f.ends_with(".tscn"):
			if FileAccess.get_file_as_string(dir + "/" + f).contains("res://server/"):
				found.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		_scan_for_server(dir + "/" + d, found)


func test_no_server() -> void:
	var dir := _tmp("none")
	var key := Crypto.new().generate_rsa(2048)
	var c := _client({}, key, dir + "/updates")
	var r: Dictionary = await c.update()
	check(r["state"] == "offline", "no answer from the address: offline, the game starts as installed", str(r))
	c.free()
	var c2 = UpdateClient.new()
	c2.address = "http://127.0.0.1:1"
	check((await c2.update())["state"] == "offline", "without a scene tree it still ends in offline")
	c2.free()
	OS.execute("/bin/rm", ["-rf", dir])


func test_stored_pack() -> void:
	var dir := _tmp("stored")
	var key := Crypto.new().generate_rsa(2048)
	var pack := _make_pack(dir + "/p.pck", "version four")
	var c := _client(_folder(key, 1, 4, pack), key, dir + "/updates")
	await c.update()
	c.free()
	# a later start: the kept pack loads before any network
	var c2 := _client({}, key, dir + "/updates")
	check(c2.load_stored(), "the kept pack is loaded at the next start")
	check(c2.have["pack"] == 4, "and counted")
	c2.free()
	# the kept file is damaged: forgotten, never loaded
	var f := FileAccess.open(dir + "/updates/pack-1.4.pck", FileAccess.READ_WRITE)
	f.seek_end(-1)
	f.store_8(0x55)
	f.close()
	var c3 := _client({}, key, dir + "/updates")
	check(not c3.load_stored(), "a damaged kept pack is not loaded")
	check(not FileAccess.file_exists(dir + "/updates/state.json"), "and forgotten")
	c3.free()
	# the app was replaced by a newer one: the old pack is dropped
	var c4 := _client(_folder(key, 1, 5, pack), key, dir + "/u4")
	await c4.update()
	c4.free()
	var c5 := _client({}, key, dir + "/u4")
	c5.base = {"app": 2, "pack": 1, "wire": 1}
	check(not c5.load_stored(), "a pack made for an older app is dropped")
	c5.free()
	OS.execute("/bin/rm", ["-rf", dir])


## A fake app folder with a marker saying which version it is.
func _fake_app(path: String, version: String) -> void:
	DirAccess.make_dir_recursive_absolute(path + "/Contents/MacOS")
	var f := FileAccess.open(path + "/Contents/MacOS/IridiumAO", FileAccess.WRITE)
	f.store_string(version)
	f.close()


func _version_of(app: String) -> String:
	return FileAccess.get_file_as_string(app + "/Contents/MacOS/IridiumAO")


## A launcher that records which app it was asked to start.
func _launcher(dir: String) -> String:
	var path := dir + "/launch.sh"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("#!/bin/bash\necho \"$1\" >> '%s/started.txt'\n" % dir)
	f.close()
	OS.execute("/bin/chmod", ["+x", path])
	return path


func _wait_for(path: String) -> void:
	for i in 100:
		if FileAccess.file_exists(path):
			return
		OS.delay_msec(100)


func test_app_swap() -> void:
	var dir := _tmp("swap")
	AppUpdate.verify_signature = false
	var shipped := dir + "/shipped"
	_fake_app(shipped + "/IridiumAO.app", "new app 2")
	OS.execute("/usr/bin/ditto", ["-c", "-k", "--keepParent", shipped + "/IridiumAO.app", dir + "/app-2.zip"])
	var installed := dir + "/Applications/IridiumAO.app"
	_fake_app(installed, "old app 1")
	var launcher := _launcher(dir)
	var why := AppUpdate.install(dir + "/u", dir + "/app-2.zip", 2, installed, launcher, 999999)
	check(why == "", "the new app is unzipped and the helper starts", why)
	_wait_for(dir + "/started.txt")
	check(_version_of(installed) == "new app 2", "the new app is in place")
	check(_version_of(dir + "/Applications/IridiumAO.previous.app") == "old app 1", "the old app is kept as a backup")
	check(FileAccess.get_file_as_string(dir + "/started.txt").strip_edges() == installed, "and the new app is started")
	check(AppUpdate.read_state(dir + "/u")["pending"], "the swap is pending until the new app has run")
	AppUpdate.verify_signature = true
	OS.execute("/bin/rm", ["-rf", dir])


func test_app_rollback() -> void:
	var dir := _tmp("rollback")
	var installed := dir + "/Applications/IridiumAO.app"
	var backup := dir + "/Applications/IridiumAO.previous.app"
	_fake_app(installed, "broken new app")
	_fake_app(backup, "good old app")
	var launcher := _launcher(dir)
	var u := dir + "/u"
	AppUpdate.write_state(u, {"pending": true, "tries": 0, "backup": backup, "app": installed, "target": 2, "attempts": 1})
	check(AppUpdate.check_start(u, launcher, 999999) == "pending", "first start of the new app: counted")
	check(AppUpdate.check_start(u, launcher, 999999) == "pending", "second start: counted")
	check(AppUpdate.check_start(u, launcher, 999999) == "rollback", "it never got to the main scene twice: roll back")
	_wait_for(dir + "/started.txt")
	check(_version_of(installed) == "good old app", "the backup is back in place")
	check(AppUpdate.check_start(u, launcher, 999999) == "none", "and nothing is pending any more")
	# a good app confirms itself
	AppUpdate.write_state(u, {"pending": true, "tries": 1, "backup": backup, "app": installed, "target": 3, "attempts": 1})
	AppUpdate.confirm(u)
	check(AppUpdate.check_start(u, launcher, 999999) == "none", "a confirmed app is never rolled back")
	OS.execute("/bin/rm", ["-rf", dir])


func test_app_install_guard() -> void:
	var dir := _tmp("guard")
	AppUpdate.verify_signature = false
	check(AppUpdate.install(dir + "/u", dir + "/none.zip", 2, "") != "", "not running from an app: nothing is installed")
	var installed := dir + "/Applications/IridiumAO.app"
	_fake_app(installed, "old")
	check(AppUpdate.install(dir + "/u", dir + "/none.zip", 2, installed, "/usr/bin/true", 999999) != "", "a zip that is not there is not usable")
	AppUpdate.write_state(dir + "/u", {"pending": false, "target": 2, "attempts": 2})
	check("twice" in AppUpdate.install(dir + "/u", dir + "/none.zip", 2, installed, "/usr/bin/true", 999999), "an update that failed twice is not tried again")
	check(_version_of(installed) == "old", "the installed app is untouched")
	AppUpdate.verify_signature = true
	OS.execute("/bin/rm", ["-rf", dir])


func test_update_texts() -> void:
	check(UpdateInfo.downloading(3355443, 8388608) == "Downloading 3.2 of 8.0 MB", "the progress line", UpdateInfo.downloading(3355443, 8388608))
	var lines := UpdateInfo.lines()
	check(lines.size() == 2 and "app" in lines[0] and "content" in lines[0] and "network" in lines[0], "settings: installed versions", str(lines))
	check("http" in lines[1], "settings: the update address", str(lines))


## The installed app keeps its data in its own folder, the dev runs and the
## tests in Godot's own: the override is only for export templates, and the
## client's files reach disk through user:// alone.
func test_own_user_folder() -> void:
	var cfg := ConfigFile.new()
	check(cfg.load("res://project.godot") == OK, "project.godot reads")
	check(cfg.get_value("application", "config/use_custom_user_dir.template", false) == true, "the export template uses a custom user dir")
	check(cfg.get_value("application", "config/custom_user_dir_name.template", "") == "IridiumAO", "the template's folder is IridiumAO")
	check(not cfg.has_section_key("application", "config/use_custom_user_dir"), "dev runs and tests keep the default user dir")
	for f in ["boot", "updater", "update_client", "app_update", "update_info"]:
		var text := FileAccess.get_file_as_string("res://view/%s.gd" % f)
		check(text.find("Application Support") < 0 and text.find("app_userdata") < 0 and text.find("get_user_data_dir") < 0, "view/%s.gd names no fixed data folder" % f)


## Just enough of the game's main for the title screen to fill.
class StubMain extends Node:
	var _layer := Control.new()


## POLISH PO4: the crest, the name's tagline, the buttons and the version
## line; no Settings button until the settings screen exists.
func test_title_screen() -> void:
	var main := StubMain.new()
	var panel := PanelContainer.new()
	var box := VBoxContainer.new()
	panel.add_child(box)
	main._layer.add_child(panel)
	var fired: Array = []
	var ui: Dictionary = Title.fill(main, box, func(): fired.append("online"), func(): fired.append("offline"))
	check(ui["crest"].texture != null, "the crest loads")
	check(box.get_child(0) == ui["crest"], "the crest comes first")
	ui["online"].pressed.emit()
	ui["offline"].pressed.emit()
	check(fired == ["online", "offline"], "the play buttons do what they were given")
	check(ui.has("quit") and ui["quit"].text == "Quit", "there is a Quit button")
	check(not ui.has("settings"), "no Settings button before the settings screen")
	check(ui["version"].text.contains("IridiumAO app"), "the version line shows the installed numbers")
	check(main._layer.get_child(0) is ColorRect, "a plain dark backdrop sits behind")
	panel.free()
	main._layer.free()
	main.free()


## POLISH PO5: what settings.cfg holds, with defaults and limits.
func test_settings_values() -> void:
	var path := "user://test_settings_values_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var v: Dictionary = SettingsScreen.read(path)
	check(v == SettingsScreen.DEFAULTS, "no file: every default (windowed, 100%, full volume)")
	SettingsScreen.write(path, "display", "fullscreen", true)
	SettingsScreen.write(path, "display", "scale", 9.0)
	SettingsScreen.write(path, "audio", "music", 0.4)
	SettingsScreen.write(path, "audio", "effects", -3.0)
	SettingsScreen.write(path, "audio", "sound_on", true)
	v = SettingsScreen.read(path)
	check(v["fullscreen"] == true, "fullscreen is read back")
	check(v["scale"] == 2.0, "a scale out of range is clamped")
	check(is_equal_approx(v["music"], 0.4) and v["effects"] == 0.0 and v["master"] == 1.0, "volumes are read, clamped, and default when missing")
	var cfg := ConfigFile.new()
	cfg.load(path)
	check(cfg.get_value("audio", "sound_on", false) == true, "other keys in the file are kept")
	for bus in SettingsScreen.BUSES:
		check(v.has(bus), "a volume for " + bus)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## POLISH PO1: buses, volumes, positional voices, the limit on copies.
func test_sound_layer() -> void:
	var layer: Node2D = SoundLayer.new()
	layer.setup()
	for key in SoundLayer.BUS_NAMES:
		check(AudioServer.get_bus_index(SoundLayer.BUS_NAMES[key]) != -1, "a bus for " + key)
	SoundLayer.apply_volumes({"master": 1.0, "music": 0.5, "effects": 0.0, "ambience": 1.0, "interface": 1.0})
	check(AudioServer.is_bus_mute(SoundLayer.bus_index("effects")), "volume 0 mutes a bus")
	check(not AudioServer.is_bus_mute(SoundLayer.bus_index("music")) and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(SoundLayer.bus_index("music"))), 0.5), "a volume sets the bus")
	SoundLayer.apply_volumes(SettingsScreen.DEFAULTS)
	check(not AudioServer.is_bus_mute(SoundLayer.bus_index("effects")), "full volume unmutes it")
	check(layer.tone("hit").get_length() > 0.05 and layer.tone("hit") == layer.tone("hit"), "a placeholder tone is made once, with no file")
	# Copies: three of one sound at once, a fourth refused; another sound is free.
	var t := 1000
	check(layer.play("death", "effects", Vector2.ZERO, null, t), "a sound plays")
	check(not layer.play("death", "effects", Vector2.ZERO, null, t + 10), "the same sound again within the gap is refused")
	check(layer.play("death", "effects", Vector2.ZERO, null, t + 50) and layer.play("death", "effects", Vector2.ZERO, null, t + 100), "up to three copies play")
	check(not layer.play("death", "effects", Vector2.ZERO, null, t + 150), "a fourth copy is refused")
	check(layer.play("miss", "effects", Vector2.ZERO, null, t + 150), "another sound is not limited by it")
	check(layer.play("death", "effects", Vector2.ZERO, null, t + 2000), "when the copies have ended it plays again")
	# Distance: placed at the offset, and far ones are not heard.
	check(layer.play("coin", "interface", Vector2(3, -2), null, t + 3000) and layer.voices[layer._name.find("coin")].position == Vector2(3, -2), "a voice sits where it happened")
	check(layer.voices[layer._name.find("coin")].bus == "Interface", "on the bus asked for")
	check(not layer.play("spell", "effects", Vector2(SoundLayer.HEARD_TILES + 1, 0), null, t + 3000), "too far to be heard")
	# The pool is bounded.
	for i in range(30):
		layer.play("n%d" % i, "effects", Vector2.ZERO, null, t + 4000)
	check(layer.voices.size() == SoundLayer.VOICES, "the pool never grows")
	# PO2: footsteps by ground, ambience by place, loops that close.
	var Tiles = preload("res://sim/tiles.gd")
	check(SoundLayer.step_for(Tiles.GRASS) == "step_grass" and SoundLayer.step_for(Tiles.SAND) == "step_sand" and SoundLayer.step_for(Tiles.SNOW) == "step_snow", "ground steps by tile")
	check(SoundLayer.step_for(Tiles.FLOOR) == "step_stone" and SoundLayer.step_for(Tiles.ROAD) == "step_stone" and SoundLayer.step_for(Tiles.WATER) == "step_water", "stone, road and water too")
	for ground in ["grass", "dirt", "sand", "snow", "stone", "water"]:
		check(SoundLayer.TONES.has("step_" + ground), "a footstep tone for " + ground)
	check(SoundLayer.ambience_for("floor", true) == "cave" and SoundLayer.ambience_for("area", true) == "sea" and SoundLayer.ambience_for("area", false) == "wind", "cave, sea and wind by place")
	check(SoundLayer.ambience_for("area", true, true) == "crowd" and SoundLayer.ambience_for("floor", false, true) == "cave", "a town murmurs, a dungeon still drips")
	for kind in SoundLayer.AMBIENCE:
		var lp: AudioStreamWAV = layer.loop(kind)
		check(lp.loop_mode == AudioStreamWAV.LOOP_FORWARD and lp.loop_end == lp.data.size() / 2 and layer.loop(kind) == lp, "an ambience loop for " + kind + ", made once")
		var first: int = lp.data.decode_s16(0)
		var last: int = lp.data.decode_s16(lp.data.size() - 2)
		check(absi(first - last) < 9000, "the " + kind + " loop closes without a jump")
	layer.ambience("sea")
	check(layer.ambience_kind() == "sea", "the ambience is set")
	for name in SoundLayer.FILES:
		var files = SoundLayer.FILES[name]
		for f in (files if files is Array else [files]):
			check(ResourceLoader.exists(f) and load(f).get_length() > 0.0, "the recorded file loads: " + f.get_file())
	check(layer.recorded("hit") != layer.recorded("hit"), "several files of one sound are taken in turn")
	check(FileAccess.file_exists("res://assets/audio/CREDITS.md") and "Kenney" in FileAccess.get_file_as_string("res://assets/audio/CREDITS.md"), "the credits file names the pack")
	for name in ["arrow", "whoosh", "click", "coin"]:
		check(layer.tone(name).get_length() > 0.0, "a tone for " + name)
	check(SoundLayer.music_kind("floor", false, false) == "dungeon" and SoundLayer.music_kind("area", true, false) == "town" and SoundLayer.music_kind("area", false, false) == "wilds" and SoundLayer.music_kind("floor", true, true) == "boss" and SoundLayer.music_kind("area", false, false, true) == "isle", "music by place, the boss track first")
	check(SoundLayer.hit_sound("blade", false) == "hit_blade" and SoundLayer.hit_sound("blunt", false) == "hit_blunt" and SoundLayer.hit_sound("staff", false) == "hit_staff" and SoundLayer.hit_sound("bow", false) == "hit_bow" and SoundLayer.hit_sound("thrown", false) == "hit_thrown", "a blow sounds by its weapon")
	check(SoundLayer.hit_sound("wolf", false) == "hit_creature" and SoundLayer.hit_sound("creature", false) == "hit_creature" and SoundLayer.hit_sound("undead", false) == "hit_creature", "a creature family or none sounds like a creature")
	check(SoundLayer.hit_sound("", false) == "hit" and SoundLayer.hit_sound("fists", false) == "hurt" and SoundLayer.hit_sound("blade", true) == "hurt", "no weapon keeps the plain hit; being hit always hurts")
	for w in ["blade", "blunt", "staff", "bow", "fists", "thrown", "", "beast", "creature"]:
		var nm: String = SoundLayer.hit_sound(w, false)
		check(SoundLayer.FILES.has(nm) or SoundLayer.TONES.has(nm), "hit sound for '%s' exists (%s)" % [w, nm])
	for need in SoundLayer.MUSIC:
		check(ResourceLoader.exists(SoundLayer.MUSIC[need]) and load(SoundLayer.MUSIC[need]).get_length() > 20.0, "the " + need + " track loads and is a real piece")
	layer.stop_all()
	layer.free()


class Body:
	extends RefCounted
	var kind := "npc"
	var hostile := false
	var alive := true
	var pos := Vector2i.ZERO
	var display_name := ""

	func _init(n: String, p: Vector2i, k := "npc", h := false) -> void:
		display_name = n
		pos = p
		kind = k
		hostile = h


## PO12: night is a view tint by the hour: none by day, about 40% darker
## and blue at full night, fading at dusk and dawn; lights undo it.
func test_daylight() -> void:
	var D = preload("res://view/daylight.gd")
	check(D.tint(12.0) == Color.WHITE, "noon is not tinted")
	check(D.tint(0.0) == D.NIGHT and D.tint(23.0) == D.NIGHT and D.tint(4.0) == D.NIGHT, "full night from 21 to 5")
	var lum: float = D.NIGHT.r * 0.3 + D.NIGHT.g * 0.59 + D.NIGHT.b * 0.11
	check(lum > 0.55 and lum < 0.65, "full night is about 40%% darker (%.2f)" % lum)
	check(D.NIGHT.b > D.NIGHT.r, "night is blue")
	var dusk: float = D.darkness(19.5)
	check(dusk > 0.0 and dusk < 1.0 and D.darkness(19.0) < dusk and D.darkness(20.5) > dusk, "dusk fades in")
	var dawn: float = D.darkness(6.5)
	check(dawn > 0.0 and dawn < 1.0 and D.darkness(6.0) > dawn and D.darkness(7.5) < dawn, "dawn fades out")
	check(D.darkness(26.0) == D.darkness(2.0), "the hour wraps")
	var u: Color = D.undo(0.0)
	check(absf(u.r * D.NIGHT.r - 1.0) < 0.001 and absf(u.b * D.NIGHT.b - 1.0) < 0.001, "lights undo the tint")


## SCALE S4: a body missing from the snapshot is out of view, not dead.
func test_npc_memory() -> void:
	var mem := NpcMemory.new()
	var smith := Body.new("Smith", Vector2i(10, 10))
	var wolf := Body.new("Wolf", Vector2i(12, 10), "npc", true)
	mem.update("greywood", {1: smith, 2: wolf}, Vector2i(11, 10))
	check(mem.of("greywood").has(1) and not mem.of("greywood").has(2), "a friendly NPC is remembered, a hostile one is not")
	# The player walks far away: the smith is no longer sent. The map still has him.
	mem.update("greywood", {}, Vector2i(60, 10))
	check(mem.of("greywood").has(1) and mem.of("greywood")[1]["pos"] == Vector2i(10, 10), "out of view is not gone: his last place stays")
	# Back near: he is sent again, at a new place.
	smith.pos = Vector2i(14, 10)
	mem.update("greywood", {1: smith}, Vector2i(30, 10))
	check(mem.of("greywood")[1]["pos"] == Vector2i(14, 10), "seen again: the new place")
	# Near him and he is not sent: he is gone (died, left).
	mem.update("greywood", {}, Vector2i(14, 12))
	check(not mem.of("greywood").has(1), "missing inside the box: forgotten")
	# One that dies in view is forgotten at once.
	var cook := Body.new("Cook", Vector2i(5, 5))
	mem.update("greywood", {3: cook}, Vector2i(5, 6))
	cook.alive = false
	mem.update("greywood", {3: cook}, Vector2i(5, 6))
	check(not mem.of("greywood").has(3), "a dead one in view is forgotten")
	# Zones are kept apart.
	mem.update("thornhold", {4: Body.new("Guard", Vector2i(1, 1))}, Vector2i(1, 2))
	check(mem.of("thornhold").has(4) and not mem.of("greywood").has(4) and mem.of("nowhere").is_empty(), "each zone has its own memory")


## POLISH PO6: the table of actions.
func test_bindings_table() -> void:
	var seen := {}
	var ids := {}
	for row in Bindings.ACTIONS:
		check(not ids.has(row[0]), "action %s is listed once" % row[0])
		ids[row[0]] = true
		check(row[2].size() >= 1 and row[2].size() <= Bindings.MAX_KEYS, "%s has one or two default keys" % row[0])
		for code in row[2]:
			check(not seen.has(code), "default key %s is on one action only" % Bindings.key_name(code))
			seen[code] = row[0]
			check(not code in Bindings.RESERVED, "%s is not a reserved key" % Bindings.key_name(code))
	var main_text := FileAccess.get_file_as_string("res://view/main.gd")
	for row in Bindings.ACTIONS:
		var id: String = row[0]
		if not id.begins_with("hot_"):
			check(main_text.contains('"%s"' % id), "view/main.gd handles %s" % id)
	var b = Bindings.new()
	check(b.action_for(KEY_W) == "move_up" and b.action_for(KEY_UP) == "move_up", "W and Up are Move up")
	check(b.action_for(KEY_1) == "hot_1" and b.action_for(KEY_0) == "hot_10", "1 and 0 are the first and last quick slots")
	check(b.action_for(KEY_ESCAPE) == "", "Esc is no action's key")
	check(b.text("move_up") == "W / Up", "the text of a binding")


func test_bindings_rebinding() -> void:
	var path := "user://test_bindings_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var b = Bindings.new(path)
	check(b.is_default(), "no file: the defaults")
	check(b.try_set("map", 0, KEY_Z) == "", "a free key is taken")
	check(b.action_for(KEY_Z) == "map" and b.action_for(KEY_N) == "", "the old key is let go")
	check(b.try_set("ride", 0, KEY_Z).contains("already Map"), "a key another action has is refused, naming it")
	check(b.action_for(KEY_J) == "ride" and b.keys_of("ride") == [KEY_J], "a refused key changes nothing")
	check(b.try_set("ride", 0, KEY_ESCAPE) != "" and b.try_set("ride", 0, KEY_ENTER) != "", "Esc and Enter are refused")
	check(b.try_set("sound", 1, KEY_C) == "" and b.keys_of("sound") == [KEY_M, KEY_C], "a second key can be added")
	check(b.try_set("sound", 2, KEY_C) == "" and b.keys_of("sound").size() == 2, "never more than two keys")
	b.clear_slot("hide", 0)
	check(b.keys_of("hide").is_empty() and b.text("hide") == "unbound", "a slot can be emptied")
	var again = Bindings.new(path)
	check(again.keys_of("map") == [KEY_Z] and again.keys_of("sound") == [KEY_M, KEY_C] and again.keys_of("hide").is_empty(), "the choices are read back")
	check(again.keys_of("attack") == [KEY_SPACE], "what was not changed stays the default")
	var cfg := ConfigFile.new()
	cfg.load(path)
	check(not cfg.has_section_key("keys", "attack") and cfg.has_section_key("keys", "map"), "only changes are written")
	cfg.set_value("keys", "save", "Z,Q")
	cfg.set_value("keys", "bestiary", "Escape,Nonsense")
	cfg.save(path)
	var odd = Bindings.new(path)
	check(odd.action_for(KEY_Z) == "map", "a key written twice by hand stays with the first action")
	check(odd.keys_of("save") == [KEY_Q] and odd.keys_of("bestiary").is_empty(), "reserved and unknown keys in the file are dropped")
	b.reset_all()
	check(b.is_default() and Bindings.new(path).is_default(), "reset puts every default back, in the file too")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_readme_keys() -> void:
	var text := FileAccess.get_file_as_string("res://README.md")
	var a := text.find("<!-- keys:start")
	var b := text.find("<!-- keys:end -->")
	check(a >= 0 and b > a, "the README has the keys markers")
	var inside: String = text.substr(a, b - a)
	inside = inside.substr(inside.find("\n") + 1)
	check(inside == Bindings.readme_table(), "the README's Controls table is the one the bindings make (run tools/readme_keys.gd)")


## Soft edges (view/ground.gd): the kinds the view ranks, and a picture for every
## side mask and corner the lookup can ask for.
func test_mount_frames_complete() -> void:
	var index = JSON.parse_string(FileAccess.get_file_as_string("res://assets/gear/mount/index.json"))
	check(index is Dictionary and index.size() >= 8, "the mount index lists the mounts")
	var missing: Array = []
	for look in index:
		var info: Dictionary = index[look]
		check(info["seat"].has("short") and info["seat"].has("tall") and int(info["ground"]) <= int(info["size"][1]), "%s: seat and ground row" % look)
		for d in info["dirs"]:
			for n in range(int(info["frames"])):
				for tail in ["", "_over"]:
					var f := "res://assets/gear/mount/%s_%s_%d%s.png" % [look, d, n, tail]
					if not FileAccess.file_exists(f):
						missing.append(f)
	check(missing.is_empty(), "every mount frame exists (%s)" % str(missing.slice(0, 3)))
	for id in Data.ITEMS:
		if Data.ITEMS[id].get("mount", false):
			check(index.has(id), "mount item %s has frames" % id)
			check(FileAccess.file_exists("res://assets/item_%s.png" % id), "mount item %s has a bag icon" % id)


func test_soft_edge_pieces() -> void:
	check(Ground.edge_kind(GroundTiles.GRASS) == "grass" and Ground.edge_kind(GroundTiles.TREE) == "grass" and Ground.edge_kind(GroundTiles.PINE) == "snow", "trees stand on their ground's kind")
	check(Ground.edge_kind(GroundTiles.ROAD) == "road" and Ground.edge_kind(GroundTiles.SAND) == "sand" and Ground.edge_kind(GroundTiles.WATER) == "water" and Ground.edge_kind(GroundTiles.WALL) == "other", "road, sand, water; walls keep hard edges")
	var missing: Array = []
	for kind in ["dirt", "grass", "sand", "snow", "shore"]:
		for mask in range(1, 16):
			if not FileAccess.file_exists("res://assets/world/edges/%s_%d.png" % [kind, mask]):
				missing.append("%s_%d" % [kind, mask])
		for c in ["ne", "se", "sw", "nw"]:
			if not FileAccess.file_exists("res://assets/world/edges/%s_%s.png" % [kind, c]):
				missing.append("%s_%s" % [kind, c])
	check(missing.is_empty(), "every edge piece exists (%s)" % str(missing.slice(0, 5)))
