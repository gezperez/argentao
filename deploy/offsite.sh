#!/bin/bash
# Copies the newest backup off this machine (docs/DEPLOY.md "Backups off the
# machine"). A backup on the same disk is lost with the disk.
#
#   deploy/offsite.sh <backup folder> <destination> [keep]
#
# <destination> is a folder (a second disk, a synced cloud folder such as
# iCloud Drive or Dropbox) or `user@host:/path` (needs ssh keys; uses scp).
# The copy is checked against a SHA-256 of the file made before it left; a
# folder destination is then pruned to the newest `keep` (default 14), a
# remote one is left to its owner. Run it from cron after backup.sh.
set -e
src="${1:?usage: offsite.sh <backup folder> <destination> [keep]}"
dest="${2:?usage: offsite.sh <backup folder> <destination> [keep]}"
keep="${3:-14}"
newest="$(ls -1 "$src"/argentao-*.tar.gz 2>/dev/null | sort | tail -n 1)"
[ -n "$newest" ] || { echo "no backup in $src" >&2; exit 1; }
sum() { if command -v sha256sum >/dev/null; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }
want="$(sum "$newest")"
name="$(basename "$newest")"
case "$dest" in
	*:*)
		scp -q "$newest" "$dest/$name.part"
		ssh "${dest%%:*}" "mv '${dest#*:}/$name.part' '${dest#*:}/$name'"
		got="$(ssh "${dest%%:*}" "sha256sum '${dest#*:}/$name' 2>/dev/null || shasum -a 256 '${dest#*:}/$name'" | cut -d' ' -f1)"
		;;
	*)
		mkdir -p "$dest"
		cp "$newest" "$dest/$name.part"
		mv "$dest/$name.part" "$dest/$name"
		got="$(sum "$dest/$name")"
		ls -1 "$dest"/argentao-*.tar.gz 2>/dev/null | sort -r | tail -n +"$((keep + 1))" | while read -r old; do rm -f "$old"; done
		;;
esac
[ "$got" = "$want" ] || { echo "the copy of $name does not match (sha256 $got, expected $want)" >&2; exit 1; }
echo "$dest/$name"
