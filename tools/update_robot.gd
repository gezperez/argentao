extends SceneTree
## The update client over real HTTP (docs/CLIENT.md CL7): a local update folder
## served by python3's http.server, version 1 installed and version 2
## published. Checks: the pack updates and shows the new number; a changed
## byte in the pack is refused; a bad signature is refused; no server still
## ends in "offline". (The app swap and the rollback are in tests/test_client.gd
## on fake apps, and were run once on the real app.)
##
##   godot --headless --path . --script res://tools/update_robot.gd
##
## Exit code 0: all checks passed.

const Updater = preload("res://view/updater.gd")
const UpdateClient = preload("res://view/update_client.gd")

var passed := 0
var failed := 0
var work := ""
var pid := -1
var port := 8000 + randi() % 1000


func check(what: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL  %s  %s" % [what, detail])


func _initialize() -> void:
	work = ProjectSettings.globalize_path("user://update_robot_%d" % OS.get_process_id())
	OS.execute("/bin/rm", ["-rf", work])
	DirAccess.make_dir_recursive_absolute(work + "/www")
	var crypto := Crypto.new()
	var key := crypto.generate_rsa(2048)
	var other := crypto.generate_rsa(2048)
	var pack := _make_pack(work + "/www/pack-1.2.pck", "robot content two")
	_publish(key, 1, 2, pack)
	pid = OS.create_process("/bin/bash", ["-c", "exec python3 -m http.server %d --bind 127.0.0.1 --directory '%s/www' > /dev/null 2>&1" % [port, work]])
	OS.delay_msec(800)
	await process_frame
	await _run(key, other, pack)
	OS.kill(pid)
	OS.execute("/bin/rm", ["-rf", work])
	print("%d checks, %d failures" % [passed + failed, failed])
	quit(1 if failed > 0 else 0)


func _client(key: CryptoKey, name: String) -> Node:
	var c = UpdateClient.new()
	c.address = "http://127.0.0.1:%d" % port
	c.dir = "%s/%s" % [work, name]
	c.pem = key.save_to_string(true)
	c.base = {"app": 1, "pack": 1, "wire": 1}
	c.have = c.base.duplicate()
	root.add_child(c)
	return c


func _run(key: CryptoKey, other: CryptoKey, pack: PackedByteArray) -> void:
	var c := _client(key, "u1")
	var r: Dictionary = await c.update()
	check("version 2 is published and the client takes it", r["state"] == "pack" and r["pack"] == 2, str(r))
	check("and now reads version 2's content", FileAccess.get_file_as_string("res://client_test/hello.txt") == "robot content two")
	check("and counts pack 2", c.have["pack"] == 2)
	r = await c.update()
	check("a second check finds nothing newer", r["state"] == "none", str(r))
	c.queue_free()
	# a changed byte in the pack
	var bad := pack.duplicate()
	bad[bad.size() - 1] ^= 1
	var f := FileAccess.open(work + "/www/pack-1.2.pck", FileAccess.WRITE)
	f.store_buffer(bad)
	f.close()
	c = _client(key, "u2")
	r = await c.update()
	check("a changed byte in the pack is refused", r["state"] == "refused", str(r))
	check("and nothing is kept", not FileAccess.file_exists(work + "/u2/pack-1.2.pck"))
	c.queue_free()
	# a bad signature
	c = _client(other, "u3")
	r = await c.update()
	check("a manifest signed by another key is refused", r["state"] == "refused", str(r))
	c.queue_free()
	# no server
	OS.kill(pid)
	OS.delay_msec(300)
	c = _client(key, "u4")
	r = await c.update()
	check("no server at all: offline, the game starts as installed", r["state"] == "offline", str(r))
	c.queue_free()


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


func _publish(key: CryptoKey, app: int, pack_no: int, pack: PackedByteArray) -> void:
	var m := {"format": 1, "app": app, "pack": pack_no, "wire": 1, "files": {
		"pack": {"url": "pack-%d.%d.pck" % [app, pack_no], "size": pack.size(), "sha256": Updater.sha256_hex(pack), "min_app": app},
		"app": {"url": "app-%d.zip" % app, "size": 3, "sha256": Updater.sha256_hex(PackedByteArray([1, 2, 3]))}}}
	var mb := JSON.stringify(m).to_utf8_buffer()
	for pair in [["manifest.json", mb], ["manifest.sig", Crypto.new().sign(HashingContext.HASH_SHA256, Updater.sha256_raw(mb), key)]]:
		var f := FileAccess.open(work + "/www/" + pair[0], FileAccess.WRITE)
		f.store_buffer(pair[1])
		f.close()
