extends "res://tests/base.gd"
## The client's files (docs/CLIENT.md CL0, CL1): the icon sizes and the
## version numbers packed with the game.

const Wire = preload("res://sim/link/wire.gd")
const Updater = preload("res://view/updater.gd")

const TESTS: Array[String] = [
	"test_icon_files",
	"test_version_json",
	"test_manifest_signature",
	"test_file_checks",
	"test_what_is_needed",
	"test_openssl_signature",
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
	var pem := gd.split('"""')[1].strip_edges() + "\n"
	var sig := FileAccess.get_file_as_bytes(dir + "/manifest.sig")
	check(Updater.read_manifest(m, sig, pem)["ok"], "Godot verifies an openssl signature")
	var private := FileAccess.get_file_as_string(dir + "/keys/update_key.pem")
	check(not "PRIVATE" in gd, "the generated GDScript holds no private key", private.substr(0, 10))
	OS.execute("/bin/rm", ["-rf", dir])
