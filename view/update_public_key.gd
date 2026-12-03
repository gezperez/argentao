extends RefCounted
## The public half of the update signing key (tools/update_key.sh makes it,
## on the owner's Mac). Empty until the owner runs the script: with no key,
## every update is refused and the game starts with what is installed.

const PEM := ""
