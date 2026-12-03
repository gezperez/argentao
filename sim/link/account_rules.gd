extends RefCounted
## What a name, an address and a password must look like, and how many
## characters an account holds: the rules the screen checks before it sends
## and the server checks again. Pure and shared (sim/link/), so the client
## does not need anything from server/ (docs/CLIENT.md).

const MAX_CHARACTERS := 10
const MIN_PASSWORD := 8


## 3 to 20 letters, digits or underscores.
static func valid_name(name: String) -> bool:
	if name.length() < 3 or name.length() > 20:
		return false
	for c in name:
		if not (c == "_" or (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9")):
			return false
	return true


static func valid_email(email: String) -> bool:
	var at: int = email.find("@")
	return at > 0 and at == email.rfind("@") and email.find(".", at) > at + 1 and not email.ends_with(".") and not email.contains(" ") and email.length() <= 254
