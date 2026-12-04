extends RefCounted
## A password kept only as a slow salted hash (docs/SERVER.md SV4).
##
## The scheme is written in the stored text, so a stronger one can come
## later and old hashes still verify (and are made again at the next login,
## `needs_rehash`). Two schemes (docs/SERVER.md section 15):
##
## - **Argon2id**, from `native/` (the class `ArgentaoPassword`, the Argon2
##   reference code): `argon2id$v=19$m=<KiB>,t=<passes>,p=<lanes>$<salt>$<hash>`,
##   salt and hash in base64 without padding, as the reference writes them.
##   Used for new hashes when the extension is loaded.
## - **PBKDF2** with HMAC-SHA-256 from Godot's own `Crypto` (no library):
##   `pbkdf2-sha256$<rounds>$<salt, base64>$<hash, base64>`. Used when the
##   extension is not loaded, and for the old hashes until their owner logs in.
##
## `rounds` is the cost the caller asks for: the real one (`ROUNDS`) means the
## best scheme there is; anything lower is PBKDF2 at that many rounds (the
## tests use it to stay fast).

const SCHEME := "pbkdf2-sha256"
const ROUNDS := 200000
const SALT_BYTES := 16
const KEY_BYTES := 32

const ARGON := "argon2id"
## 64 MiB, 4 passes, 1 lane: about 150 to 200 ms a hash on the dev Mac
## (measured 2026-12-03, 175 ms at a load of 16). Far above OWASP's minimum
## (19 MiB, 2 passes, which the reference code does in 17 ms here).
const ARGON_M := 65536
const ARGON_T := 4
const ARGON_P := 1
const ARGON_BYTES := 32
## What a stored hash may ask for before it is refused as damaged.
const ARGON_MAX_M := 1048576
const ARGON_MAX_T := 20
const ARGON_MAX_P := 16

## Tests: pretend the extension is not loaded. ARGENTAO_NATIVE=0 does it for a
## whole process too (the load test, like the engine's own switch in World).
static var native_off := OS.get_environment("ARGENTAO_NATIVE") == "0"


## Whether the Argon2id library is loaded.
static func native_available() -> bool:
	return not native_off and ClassDB.class_exists("ArgentaoPassword")


## One line for the server's log at start.
static func describe() -> String:
	if native_available():
		return "passwords: Argon2id (m=%d KiB, t=%d, p=%d) for new hashes; PBKDF2 hashes verify and are made again at the next login" % [ARGON_M, ARGON_T, ARGON_P]
	return "passwords: PBKDF2 only (the native library is not loaded: tools/build_native.sh); Argon2id hashes cannot be checked"


static func hash_password(password: String, rounds: int = ROUNDS) -> String:
	if rounds == ROUNDS and native_available():
		return hash_argon2id(password)
	var salt: PackedByteArray = Crypto.new().generate_random_bytes(SALT_BYTES)
	assert(not password.is_empty(), "an empty password has no hash")
	var key: PackedByteArray = _pbkdf2(password.to_utf8_buffer(), salt, rounds)
	return "%s$%d$%s$%s" % [SCHEME, rounds, Marshalls.raw_to_base64(salt), Marshalls.raw_to_base64(key)]


static func verify(password: String, stored: String) -> bool:
	if stored.begins_with(ARGON + "$"):
		return _verify_argon(password, stored)
	var parts: PackedStringArray = stored.split("$")
	if parts.size() != 4 or parts[0] != SCHEME or not parts[1].is_valid_int():
		return false
	var rounds: int = int(parts[1])
	if rounds < 1 or password.is_empty():
		return false
	var salt: PackedByteArray = Marshalls.base64_to_raw(parts[2])
	var want: PackedByteArray = Marshalls.base64_to_raw(parts[3])
	var got: PackedByteArray = _pbkdf2(password.to_utf8_buffer(), salt, rounds)
	return _same(got, want)


## True when the stored hash should be made again now: Argon2id is there and
## the real cost is asked for, but the hash is another scheme or lighter
## parameters; or (no library, or a lighter cost asked) a PBKDF2 hash of
## fewer rounds. An Argon2id hash is never replaced by a PBKDF2 one.
static func needs_rehash(stored: String, rounds: int = ROUNDS) -> bool:
	if stored.begins_with(ARGON + "$"):
		var q: Dictionary = _argon_parts(stored)
		if q.is_empty():
			return false
		return rounds == ROUNDS and native_available() and (int(q["m"]) < ARGON_M or int(q["t"]) < ARGON_T or int(q["p"]) < ARGON_P)
	if rounds == ROUNDS and native_available():
		return true
	var parts: PackedStringArray = stored.split("$")
	return parts.size() != 4 or parts[0] != SCHEME or int(parts[1]) < rounds


## A new Argon2id hash with the parameters above ("" without the library).
static func hash_argon2id(password: String, m: int = ARGON_M, t: int = ARGON_T, p: int = ARGON_P) -> String:
	if not native_available() or password.is_empty():
		return ""
	var salt: PackedByteArray = Crypto.new().generate_random_bytes(SALT_BYTES)
	var key: PackedByteArray = ClassDB.instantiate("ArgentaoPassword").argon2id(password.to_utf8_buffer(), salt, m, t, p, ARGON_BYTES)
	if key.is_empty():
		return ""
	return "%s$v=19$m=%d,t=%d,p=%d$%s$%s" % [ARGON, m, t, p, _b64(salt), _b64(key)]


static func _verify_argon(password: String, stored: String) -> bool:
	var q: Dictionary = _argon_parts(stored)
	if q.is_empty() or password.is_empty() or not native_available():
		return false
	var want: PackedByteArray = q["hash"]
	var got: PackedByteArray = ClassDB.instantiate("ArgentaoPassword").argon2id(password.to_utf8_buffer(), q["salt"], int(q["m"]), int(q["t"]), int(q["p"]), want.size())
	return _same(got, want)


## `argon2id$v=19$m=..,t=..,p=..$salt$hash` read into {m, t, p, salt, hash};
## {} when it is not that, or asks for more than a sane hash would.
static func _argon_parts(stored: String) -> Dictionary:
	var parts: PackedStringArray = stored.split("$")
	if parts.size() != 5 or parts[0] != ARGON or parts[1] != "v=19":
		return {}
	var numbers := {}
	for item in parts[2].split(","):
		var kv: PackedStringArray = item.split("=")
		if kv.size() != 2 or not kv[1].is_valid_int():
			return {}
		numbers[kv[0]] = int(kv[1])
	if not (numbers.has("m") and numbers.has("t") and numbers.has("p")):
		return {}
	var m: int = numbers["m"]
	var t: int = numbers["t"]
	var p: int = numbers["p"]
	if m < 8 * p or m > ARGON_MAX_M or t < 1 or t > ARGON_MAX_T or p < 1 or p > ARGON_MAX_P:
		return {}
	var salt: PackedByteArray = _unb64(parts[3])
	var hash: PackedByteArray = _unb64(parts[4])
	if salt.size() < 8 or hash.size() < 4 or hash.size() > 64:
		return {}
	return {"m": m, "t": t, "p": p, "salt": salt, "hash": hash}


## The same time whether the first byte or the last differs.
static func _same(got: PackedByteArray, want: PackedByteArray) -> bool:
	if got.size() != want.size() or got.is_empty():
		return false
	var diff := 0
	for i in got.size():
		diff |= got[i] ^ want[i]
	return diff == 0


## Base64 without the padding, as the Argon2 reference writes it.
static func _b64(bytes: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(bytes).replace("=", "")


static func _unb64(text: String) -> PackedByteArray:
	var padded: String = text
	while padded.length() % 4 != 0:
		padded += "="
	return Marshalls.base64_to_raw(padded)


## PBKDF2 (RFC 8018) with HMAC-SHA-256, one 32-byte block.
static func _pbkdf2(password: PackedByteArray, salt: PackedByteArray, rounds: int) -> PackedByteArray:
	var crypto := Crypto.new()
	var block: PackedByteArray = salt.duplicate()
	block.append_array(PackedByteArray([0, 0, 0, 1]))
	var u: PackedByteArray = crypto.hmac_digest(HashingContext.HASH_SHA256, password, block)
	var t: PackedByteArray = u.duplicate()
	for r in range(1, rounds):
		u = crypto.hmac_digest(HashingContext.HASH_SHA256, password, u)
		for i in KEY_BYTES:
			t[i] = t[i] ^ u[i]
	return t
