# Testing: run what a change needs, and run it fast

Written 2026-12-03 on `server-round`. The owner asked whether every merge
needs the full suite and the full robot, and how to make testing faster.
Settled with the owner one question at a time.

## What it costs today (measured 2026-12-03)

- **The suite:** 245 tests that add up to 444 s, run as 7 Godot processes
  (`tools/test_all.sh`: 5 slow parts, 2 quick halves).
  - On a quiet Mac it takes **94 s**. That is set by one test,
    `test_far_fairness` (93.5 s). The next longest are
    `test_save_old_and_odd` (41 s), `test_far_progress` (34 s) and
    `test_adventurers` (25 s).
  - Each quick half holds about 118 tests and takes about 85 s.
- **With three lines at once**, each runs 7 processes on a 10-core Mac
  (load average 10 to 15), so a run takes **200 s or more**. The robot's
  windows flake when runs overlap: the Engine line's R7 robot failed one
  window twice "while overlapping other work".
- **The robot:** about 2 minutes for one full run over 4 windows.
  `tools/robot_changed.sh` already picks only the sections a change can
  affect.
- **The coordinator** ran the full suite after every merge, including
  merges that only added docs.

## The rules (owner, 2026-12-03)

### Inside a line, before sending a tip: test by what changed

| Changed | Run |
|---|---|
| `sim/`, `content/`, `tests/base.gd`, `tests/run_tests.gd`, `project.godot` | the full suite |
| `server/`, `sim/link/` | the groups `link net server players accounts hardening forged update zones password standings`, plus the online robot |
| `view/` | the view's groups and `tools/robot_changed.sh` |
| `engine/`, `native/` | `tools/native_test.sh` and the native group (plus the full suite if a rule now runs in C++) |
| client build and update files | the `client` and `update` groups |
| one test file | that file's group |
| only `docs/`, `*.md` | nothing |

- The robot runs only through `tools/robot_changed.sh`, never the full
  robot by habit.
- `same_world` runs when a step means to leave the game unchanged (speed
  steps, moves, tidying), to prove it.
- `tools/test_changed.sh` (TS1) reads the changed files and runs the right
  set; until it exists, use the table.

### At a merge (the coordinator)

- **Fast-forward:** nothing. The tree is the one the line tested.
- **A real merge** (two lines' work combined): only the groups for the files
  that changed on either side since the last full run (`test_changed.sh`
  against that commit), and the robot only if the screen can change.
- **The full suite once per batch:** after every 3 merges, or once an hour
  if anything merged, and always before anything goes to `main`. If it
  fails, the merges since the last full run are checked one by one.

## Making a run faster (steps TS1 to TS5)

Small; one commit each; built by the **Server line** after POLISH PO20.

- **TS1. `tools/test_changed.sh`.**
  - *Done (Server line, 2026-12-03):* `tools/test_changed.sh` with `TEST_DRY=1` and
    `TEST_FILES="..."`; test group `changed` (`tests/test_changed.gd`).
    `view/` runs the groups `link client update`; the online robot runs after
    the groups for `server/` and `sim/link/`.
  - It works like `robot_changed.sh`: it maps changed files (against HEAD or
    a given commit) to test groups, using the table above.
  - Anything it doesn't know means the full suite.
  - It prints what it chose and why.
  - A test checks that every group in `run_tests.gd` is reachable from some
    path.
- **TS2. Shorten the long tests without weakening them.**
  - *Done (Server line, 2026-12-03), measured on a quiet Mac:*
    `test_far_fairness` 91 s to 17 s (the test clears every creature in both
    fields, so its worlds are now made without them: 20 ms a zone; same 600
    duels, same checks and tolerances; the result is still 600 of 600 won,
    about 50 ticks a duel in both). `test_save_old_and_odd` 30 s to 16 s +
    13 s (the missing-part loop is dealt over two tests,
    `test_save_old_and_odd` and `test_save_old_and_odd_rest`, the same
    parts). `test_far_progress` (17 s) and `test_adventurers` (13 s) were
    already under 30 s when run alone, so they are unchanged: the 34 s and
    25 s above were measured with other runs going.
  - Targets: `test_far_fairness` (93 s), `test_save_old_and_odd` (41 s),
    `test_far_progress` (34 s), `test_adventurers` (25 s).
  - Split each into parts that check one thing (the parts can then run side
    by side), or reach the same state in fewer ticks.
  - Each part should take 30 s or less, with the same checks and the same
    tolerances.
- **TS3. Shards by measured time.**
  - *Done (Server line, 2026-12-03):* `run_tests.gd` takes `TEST_TIMES`
    (a file of `test seconds` lines) and deals its share by them, longest first;
    `TEST_TIMES_OUT` is where it writes its own times. `test_all.sh` keeps the
    store in the shared git folder (`test_times.txt`, so every worktree learns
    from every run, not under `user://`), gives every process the same
    snapshot and merges the new times afterwards. Processes: cores minus the
    load average, 2 to 8 (`TEST_PROCS=n` to choose). Never-timed tests count 20 s
    if in `SLOW`, else 1 s. Measured on a Mac at load 40: 8 processes ended
    within 45 to 53 s of each other (the first run, with no times, 37 to 70 s).
  - `run_tests.gd` writes each test's time to a file under `user://`, not
    committed.
  - `test_all.sh` deals the tests out longest first over its processes.
  - It uses as many processes as the Mac has free cores (at most 8). With
    TS2 done, a quiet run should take about 40 s.
- **TS4. One heavy run at a time on this Mac.**
  - *Done (Server line, 2026-12-03):* `tools/heavy_lock.sh` (sourced by
    `test_all.sh`, `robot_all.sh` and the online robot step of
    `test_changed.sh`): the lock is the folder `heavy.lock` in the shared git
    folder, holding the owner's pid and a line saying what and where. A waiter
    says "waiting for <run>, <worktree>, started <time>" and takes over a
    lock whose pid is gone. A run started by one that holds the lock skips it;
    `HEAVY_LOCK=0` skips it by hand. The lock is let go on exit and on Ctrl-C.
  - `test_all.sh` and `robot_all.sh` take a shared lock, in the repository's
    shared git folder so every worktree sees it. A second run waits and
    says whose run it is waiting for.
  - Three runs one after another, each with the whole machine (about 40 s
    each), beat three at once (200 s each), and the robot stops flaking from
    overlap.
  - `test_changed.sh` runs of one or two groups don't take the lock.
- **TS5. Don't test the same tree twice.**
  - *Done (Server line, 2026-12-03):* a green `test_all.sh` on a clean tree
    (nothing uncommitted, no new files) appends the tree id (`HEAD^{tree}`)
    to `test_green_trees` in the shared git folder; `test_all.sh` on a clean
    tree already listed prints who and when and exits 0. A dirty tree always
    runs. `FORCE=1` runs anyway. The tree id is the files' content alone, so
    a fast-forward, or a merge whose result equals a tree that passed,
    skips.
  - A green full run records its tree (`git write-tree`, with nothing
    uncommitted) in the shared git folder.
  - `test_all.sh` on a tree already recorded says so and skips, unless
    `FORCE=1` is set.
  - This covers fast-forwards, and re-runs after merges that changed
    nothing.

## Expected

| | Today | After |
|---|---|---|
| A step in a line | about 1.5 to 4 min suite, plus about 2 min robot | 10 to 40 s for most steps; about 40 s when rules change; robot only for the screen it touches |
| A merge | 1.5 to 4 min | seconds; about 40 s every 3 merges |
| Three lines testing at once | 200 s or more each, with robot flakes | queued, about 40 s each, no overlap flakes |
