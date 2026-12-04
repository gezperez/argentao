extends "res://tests/base.gd"
## Argon2id passwords next to PBKDF2 (docs/SERVER.md section 15). The tests
## that need the native library say so and pass when it is not built; the
## fallback test runs everywhere.

const Password = preload("res://server/password.gd")
const Accounts = preload("res://server/accounts.gd")

const TESTS: Array[String] = [
	"test_argon2id_reference_hash",
	"test_argon2id_hash_and_verify",
	"test_login_moves_pbkdf2_to_argon2id",
	"test_timing_in_range",
	"test_without_the_library",
	"test_damaged_argon2id_hashes",
]

## The reference implementation's own vector ("password", "somesalt").
const REFERENCE := "argon2id$v=19$m=256,t=2,p=1$c29tZXNhbHQ$nf65EOgLrQMR/uIPnA4rEsF5h7TKyQwu9U1bMCHGi/4"

var _dirs: Array = []


func _native() -> bool:
	Password.native_off = false
	if not Password.native_available():
		print("    note: the native library is not built (tools/build_native.sh): Argon2id is not tested here")
		check(true, "skipped without the library")
		return false
	return true


func _root() -> String:
	var dir: String = "%s/test_pw_%d_%d" % [OS.get_user_data_dir(), OS.get_process_id(), Time.get_ticks_usec()]
	_dirs.append(dir)
	return dir


func _cleanup() -> void:
	for dir in _dirs:
		_rm(dir)
	_dirs.clear()


func _rm(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute(path + "/" + f)
	for sub in d.get_directories():
		_rm(path + "/" + sub)
	DirAccess.remove_absolute(path)


func test_argon2id_reference_hash() -> void:
	if not _native():
		return
	check(Password.verify("password", REFERENCE), "the reference implementation's own hash verifies")
	check(not Password.verify("passworD", REFERENCE) and not Password.verify("", REFERENCE), "a wrong password does not")
	var other := REFERENCE.replace("c29tZXNhbHQ", "ZGlmZnNhbHQ")
	check(not Password.verify("password", other), "nor does the same password with another salt")


func test_argon2id_hash_and_verify() -> void:
	if not _native():
		return
	var h1: String = Password.hash_password("correct horse")
	var h2: String = Password.hash_password("correct horse")
	check(h1.begins_with("argon2id$v=19$m=%d,t=%d,p=%d$" % [Password.ARGON_M, Password.ARGON_T, Password.ARGON_P]) and h1.split("$").size() == 5, "a new hash is Argon2id in the written format: %s" % h1.substr(0, 40))
	check(h1 != h2, "two hashes of one password differ (the salt)")
	check(Password.verify("correct horse", h1) and Password.verify("correct horse", h2), "the right password verifies")
	check(not Password.verify("correct horsf", h1) and not Password.verify("", h1), "a wrong one does not")
	check(not h1.split("$")[3].contains("=") and not h1.split("$")[4].contains("="), "the base64 has no padding, as the reference writes it")
	check(not Password.needs_rehash(h1), "a hash with today's parameters is kept")
	check(Password.needs_rehash(h1.replace("m=%d," % Password.ARGON_M, "m=%d," % (Password.ARGON_M / 2))), "one with lighter parameters is made again")
	check(Password.needs_rehash(Password.hash_password("x", 5)), "a PBKDF2 hash is made again when the real cost is asked")
	var pbk: String = Password.hash_password("correct horse", 5)
	check(pbk.begins_with("pbkdf2-sha256$5$") and Password.verify("correct horse", pbk), "an asked-for lower cost stays PBKDF2 (the tests' fast hashing)")


func test_login_moves_pbkdf2_to_argon2id() -> void:
	if not _native():
		return
	var accounts = Accounts.new(_root(), Password.ROUNDS)
	# An account made before Argon2id: a PBKDF2 hash, as the old server stored.
	var old_hash: String = Password.hash_password("correct horse", 1000)
	check(old_hash.begins_with("pbkdf2-sha256$"), "the old account has a PBKDF2 hash")
	check(accounts.add_account("Oldie", old_hash, "o@example.com")["ok"], "it is stored")
	var wrong: Dictionary = Accounts.check_password("wrong horse!", accounts.stored_hash("Oldie"), Password.ROUNDS)
	check(not wrong["ok"] and wrong["rehash"] == "", "a wrong password is refused and nothing is rewritten")
	check(accounts.stored_hash("Oldie") == old_hash, "the stored hash is untouched after a refusal")
	var job: Dictionary = Accounts.check_password("correct horse", accounts.stored_hash("Oldie"), Password.ROUNDS)
	check(job["ok"] and str(job["rehash"]).begins_with("argon2id$"), "the right password logs in and brings an Argon2id hash")
	accounts.finish_login("Oldie", job)
	var now: String = accounts.stored_hash("Oldie")
	check(now.begins_with("argon2id$") and Password.verify("correct horse", now) and not Password.verify("wrong horse!", now), "which is saved and checks the same password")
	var again: Dictionary = Accounts.check_password("correct horse", now, Password.ROUNDS)
	check(again["ok"] and again["rehash"] == "", "the next login rewrites nothing")
	_cleanup()


func test_timing_in_range() -> void:
	if not _native():
		return
	var t0: int = Time.get_ticks_msec()
	var h: String = Password.hash_password("correct horse")
	var ms_hash: int = Time.get_ticks_msec() - t0
	t0 = Time.get_ticks_msec()
	Password.verify("correct horse", h)
	var ms_verify: int = Time.get_ticks_msec() - t0
	print("    note: Argon2id m=%d t=%d p=%d: a hash %d ms, a check %d ms" % [Password.ARGON_M, Password.ARGON_T, Password.ARGON_P, ms_hash, ms_verify])
	# Slow on purpose (above 40 ms even on a fast Mac) and not stuck (a busy
	# machine runs it several times slower than a quiet one).
	check(ms_hash >= 40 and ms_hash <= 3000 and ms_verify >= 40 and ms_verify <= 3000, "a hash and a check take 40 ms to 3 s (%d, %d ms)" % [ms_hash, ms_verify])
	# A wrong password costs as much as a right one: the same work is done.
	t0 = Time.get_ticks_msec()
	Password.verify("not the password", h)
	var ms_wrong: int = Time.get_ticks_msec() - t0
	check(ms_wrong >= 40, "a wrong password does the same work (%d ms)" % ms_wrong)


func test_without_the_library() -> void:
	# What a server without native/ does: PBKDF2 for new hashes, the old ones
	# still verify, an Argon2id hash cannot be checked (and never matches).
	var had_native: bool = Password.native_available()
	var argon: String = Password.hash_password("correct horse") if had_native else REFERENCE
	var secret: String = "correct horse" if had_native else "password"
	Password.native_off = true
	check(not Password.native_available(), "the library is switched off")
	check(Password.describe().contains("PBKDF2 only"), "the log line says PBKDF2 only: %s" % Password.describe())
	var h: String = Password.hash_password("correct horse")
	check(h.begins_with("pbkdf2-sha256$%d$" % Password.ROUNDS), "a new hash stays PBKDF2 at the real rounds")
	check(Password.verify("correct horse", h) and not Password.verify("correct horsf", h), "and verifies")
	check(not Password.needs_rehash(h), "no rehash is asked for (nothing better to move to)")
	check(not Password.verify(secret, argon), "an Argon2id hash is not accepted without the library")
	check(not Password.needs_rehash(argon), "and is left as it is")
	var accounts = Accounts.new(_root(), Password.ROUNDS)
	check(accounts.add_account("Nolib", h, "n@example.com")["ok"], "an account with a PBKDF2 hash")
	var job: Dictionary = Accounts.check_password("correct horse", accounts.stored_hash("Nolib"), Password.ROUNDS)
	check(job["ok"] and job["rehash"] == "", "logs in and nothing is rewritten")
	Password.native_off = false
	_cleanup()


func test_damaged_argon2id_hashes() -> void:
	# A hash that asks for more than any real one is refused, not run.
	var greedy := "argon2id$v=19$m=4194304,t=4,p=1$c29tZXNhbHQ$nf65EOgLrQMR/uIPnA4rEsF5h7TKyQwu9U1bMCHGi/4"
	var parts: Array = [greedy, "argon2id$v=19$m=256,t=2$c29tZXNhbHQ$nf65EOgLrQMR/uIPnA4rEsF5h7TKyQwu9U1bMCHGi/4",
		"argon2id$v=18$m=256,t=2,p=1$c29tZXNhbHQ$nf65EOgLrQMR/uIPnA4rEsF5h7TKyQwu9U1bMCHGi/4", "argon2id$v=19$m=256,t=2,p=1$c2$nf65", "argon2id$", "argon2id$v=19$m=x,t=2,p=1$c29tZXNhbHQ$nf65EOgLrQMR/uIPnA4rEsF5h7TKyQwu9U1bMCHGi/4"]
	var ok := true
	for bad in parts:
		ok = ok and not Password.verify("password", bad) and not Password.needs_rehash(bad)
	check(ok, "damaged or greedy Argon2id hashes never verify")
