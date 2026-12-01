#!/bin/bash
# One line naming the current change to sim/ against the last commit (its
# diff and any new files), for tools/same_world.sh and tools/robot_changed.sh.
cd "$(dirname "$0")/.." || exit 1
{ git diff HEAD -- sim; git ls-files --others --exclude-standard -- sim | sort | while read -r f; do echo "$f"; cat "$f"; done; } | shasum | cut -d' ' -f1
