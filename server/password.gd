extends RefCounted
## A password kept only as a slow salted hash (docs/SERVER.md SV4).
##
## The scheme is written in the stored text, so a stronger one can come
## later and old hashes still verify (and are made again at the next login,
## `needs_rehash`). Today's: PBKDF2 with HMAC-SHA-256, a random 16-byte
## salt, 200,000 rounds, from Godot's own `Crypto` (no download). The plan
## for the port is argon2id in `native/` (docs/SERVER.md SV4, "Hashing").
##
## Stored form: `pbkdf2-sha256$<rounds>$<salt, base64>$<hash, base64>`.

const SCHEME := "pbkdf2-sha256"
const ROUNDS := 200000
const SALT_BYTES := 16
const KEY_BYTES := 32


static func hash_password(password: String, rounds: int = ROUNDS) -> String:
	var salt: PackedByteArray = Crypto.new().generate_random_bytes(SALT_BYTES)
	assert(not password.is_empty(), "an empty password has no hash")
	var key: PackedByteArray = _pbkdf2(password.to_utf8_buffer(), salt, rounds)
	return "%s$%d$%s$%s" % [SCHEME, rounds, Marshalls.raw_to_base64(salt), Marshalls.raw_to_base64(key)]


static func verify(password: String, stored: String) -> bool:
	var parts: PackedStringArray = stored.split("$")
	if parts.size() != 4 or parts[0] != SCHEME or not parts[1].is_valid_int():
		return false
	var rounds: int = int(parts[1])
	if rounds < 1 or password.is_empty():
		return false
	var salt: PackedByteArray = Marshalls.base64_to_raw(parts[2])
	var want: PackedByteArray = Marshalls.base64_to_raw(parts[3])
	var got: PackedByteArray = _pbkdf2(password.to_utf8_buffer(), salt, rounds)
	# The same time whether the first byte or the last differs.
	if got.size() != want.size():
		return false
	var diff := 0
	for i in got.size():
		diff |= got[i] ^ want[i]
	return diff == 0


## True when the stored hash is of another scheme or fewer rounds than now.
static func needs_rehash(stored: String, rounds: int = ROUNDS) -> bool:
	var parts: PackedStringArray = stored.split("$")
	return parts.size() != 4 or parts[0] != SCHEME or int(parts[1]) < rounds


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
