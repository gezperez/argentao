#!/bin/bash
# Makes the update signing key (docs/CLIENT.md CL3). Run once, by the owner.
#
#   tools/update_key.sh
#
# The PRIVATE key goes to ~/.argentao/update_key.pem (mode 600), outside the
# repository: never commit it, never copy it into the repository. The PUBLIC
# key goes into view/update_public_key.gd, which is committed and built into
# every app. Making a new key means every installed app must be replaced
# once by hand, so this refuses to overwrite an existing key.
#
# UPDATE_KEY_DIR=some/folder  (tests) keeps both files there instead.
cd "$(dirname "$0")/.." || exit 1
dir=${UPDATE_KEY_DIR:-$HOME/.argentao}
key="$dir/update_key.pem"
out=${UPDATE_KEY_DIR:+$UPDATE_KEY_DIR/update_public_key.gd}
out=${out:-view/update_public_key.gd}
if [ -e "$key" ]; then
	echo "update_key: $key exists; not overwriting. Delete it by hand to make a new one."
	exit 1
fi
mkdir -p "$dir" && chmod 700 "$dir"
(umask 077; openssl genrsa -out "$key" 3072 2> /dev/null) || { echo "update_key: openssl failed"; exit 1; }
chmod 600 "$key"
pub=$(openssl rsa -in "$key" -pubout 2> /dev/null)
cat > "$out" << GD
extends RefCounted
## The public half of the update signing key (tools/update_key.sh). Public by
## design: the app only verifies with it. The private half never leaves
## ~/.argentao/update_key.pem.

const PEM := """
$pub
"""
GD
echo "update_key: private key $key (keep it safe, never commit it)"
echo "update_key: public key written to $out; commit that file, then rebuild the app"
