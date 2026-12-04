# content/

The game's tables as JSON: one file per table of `sim/data.gd`, plus
`outline.json` (the duel table), `outline_meta.json` and `areas.json`
(`world_spec.gd`'s AREAS). GDScript (`sim/content.gd`) and the C++ engine
(`engine/`) read the same files. Comments that stood inside the old tables are
in `NOTES.md`.

## Writing numbers by hand

JSON has one number type, and Godot's parser returns every number as a
float, so these files say which is which:

| You mean | Write | Example |
|---|---|---|
| a whole number (an integer) | plainly | `45` |
| a fraction | as itself | `0.45` |
| a whole number that must be a float | `{"$f": n}` | `{"$f": 3}` |

A bare `3.0` is read as the integer 3. Use `{"$f": 3}` only where the rules
need a float that happens to be whole (a multiplier of exactly 3, say).
`outline.json` is the exception: all its numbers are floats as written
(`tools/build_outline.sh` writes it; do not edit it).

## Order matters

**The key order of every object is meaningful.** The rules walk tables in
file order (`for id in Data.ITEMS`), and the C++ engine numbers creatures,
items and the rest in that order. Add a new entry where you want it in the
walk (normally at the end of its group), never alphabetise, and never let a
tool re-sort a file.

## Format

Keys are strings. Files are written by `Content.encode` (`sim/content.gd`),
tab-indented, tables and entries one per line down to a fixed depth, the
rest inline. `tests/test_content_files` fails when a file is not in that
form: after editing by hand, run `TESTS=test_content_files` and, if it
complains only about layout, re-write the file with `tools/export_content.gd`'s
`Content.encode` (or fix the spacing by hand).
