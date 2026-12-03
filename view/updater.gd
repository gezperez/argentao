extends RefCounted
## The update rules without the network (docs/CLIENT.md CL3, CL4): reading
## the signed manifest, checking a file against it, and deciding what is
## needed. Static functions; the boot scene does the downloading.
##
## manifest.json (signed as is by manifest.sig, RSA SHA-256):
##   {"format": 1, "app": 2, "pack": 5, "wire": 1,
##    "files": {"pack": {"url": "pack-2.5.pck", "size": N, "sha256": "...", "min_app": 2},
##              "app":  {"url": "IridiumAO-2.5.zip", "size": N, "sha256": "..."}}}
## "url" is a file name beside the manifest; nothing else is accepted.

const PublicKey = preload("res://view/update_public_key.gd")

const FORMAT := 1


## What is installed: res://version.json (packed with the game).
static func installed() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://version.json"))
	if d is Dictionary:
		return {"app": int(d.get("app", 0)), "pack": int(d.get("pack", 0)), "wire": int(d.get("wire", 0))}
	return {"app": 0, "pack": 0, "wire": 0}


static func sha256_raw(bytes: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish()


static func sha256_hex(bytes: PackedByteArray) -> String:
	return sha256_raw(bytes).hex_encode()


## True when sig is a valid RSA SHA-256 signature of bytes under the PEM key.
static func signature_ok(bytes: PackedByteArray, sig: PackedByteArray, pem: String) -> bool:
	if pem.strip_edges() == "" or sig.is_empty():
		return false
	var key := CryptoKey.new()
	if key.load_from_string(pem.strip_edges() + "\n", true) != OK:
		return false
	return Crypto.new().verify(HashingContext.HASH_SHA256, sha256_raw(bytes), sig, key)


## {"ok": true, "manifest": {...}} or {"ok": false, "error": "why"}. A manifest
## whose signature fails is never even parsed.
static func read_manifest(bytes: PackedByteArray, sig: PackedByteArray, pem: String = PublicKey.PEM) -> Dictionary:
	if not signature_ok(bytes, sig, pem):
		return {"ok": false, "error": "bad signature"}
	var m = JSON.parse_string(bytes.get_string_from_utf8())
	if not m is Dictionary or int(m.get("format", 0)) != FORMAT:
		return {"ok": false, "error": "unreadable manifest"}
	if not (m.get("files") is Dictionary) or int(m.get("app", 0)) < 1 or int(m.get("pack", 0)) < 1:
		return {"ok": false, "error": "incomplete manifest"}
	for kind in m["files"]:
		var f = m["files"][kind]
		if not f is Dictionary or not safe_name(str(f.get("url", ""))) or int(f.get("size", -1)) < 0 \
				or str(f.get("sha256", "")).length() != 64:
			return {"ok": false, "error": "bad file entry: %s" % kind}
	return {"ok": true, "manifest": m}


## A plain file name: no folders, no dots first, so a manifest cannot point
## the game anywhere else.
static func safe_name(name: String) -> bool:
	if name == "" or name.begins_with("."):
		return false
	var re := RegEx.new()
	re.compile("^[A-Za-z0-9._-]+$")
	return re.search(name) != null


## True when bytes are exactly what the manifest entry promises.
static func file_ok(bytes: PackedByteArray, entry: Dictionary) -> bool:
	return bytes.size() == int(entry.get("size", -1)) and sha256_hex(bytes) == str(entry.get("sha256", ""))


## "none", "pack" (content update, no reinstall), "app" (a new app is needed)
## or "stuck" (the pack needs a newer app than the one installed and the
## manifest offers none).
static func needed(manifest: Dictionary, have: Dictionary) -> String:
	var files: Dictionary = manifest.get("files", {})
	if int(manifest.get("app", 0)) > int(have.get("app", 0)):
		return "app" if files.has("app") else "stuck"
	var pack: Dictionary = files.get("pack", {})
	if int(manifest.get("pack", 0)) > int(have.get("pack", 0)):
		if pack.is_empty() or int(pack.get("min_app", 0)) > int(have.get("app", 0)):
			return "stuck"
		return "pack"
	return "none"
