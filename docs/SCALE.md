# Scale: what it takes to hold 1,000 players (Server line, 2026-12-04)

The owner's target is **about 1,000 real players at once** (DECISIONS
2026-12-04). This is the measured study that comes before any code: where
every millisecond and megabyte goes today, how each grows with players, what
1,000 would cost on today's code, what each fix gains, and the order to do
them in. Nothing here is built; the experiments that were run changed no
rule and are listed in section 1.

**Marking.** Every number is **[M]** measured, **[E]** estimated (reasoned
from measured ones, or quoted from another line) or **[R]** research
(`docs/SCALE_RESEARCH.md`). **Builds.** All [M] numbers are from one machine,
a **Mac with an Apple M2 Pro, not the cloud machine**, the editor binary
`godot --headless` (4.7.2), the **release** C++ library
(`tools/build_native.sh release`, loaded in place of the debug one) unless a
line says "debug lib". The release and debug libraries gave the same server
numbers within noise (the snapshot path is GDScript, and the world's C++ is
small today), so the library choice is not what matters yet. Window: 60 s per
size after 8 s of warm-up, bots over a real WebSocket on localhost (walk to
a gate, fight what they meet, chat every 20 to 60 s, ask for friends), world
profiler on (two clock reads a body: it adds about 3 to 5% to the world line).
The bots and the server share the Mac, so the server's numbers are if
anything a little worse than a dedicated machine's.

## 1. What was run

`tools/load_test.sh` (bots: `tools/load_bots.gd`) starts a headless server
and N bots, resets the server's counters when the measuring starts and reads
them at its end. The server's admin `stats` and `stats prof` (new;
`--profile 1` turns the world profiler on) give tick percentiles, bytes sent,
and the tick split below. `BENCH_ALLNEAR=1 tools/ai_bench.gd` (new switch)
runs the bench world with every zone at full rules.

Experiment switches added for the study, off by default: `--send-every n`
(a snapshot every n-th tick per player; section 6.3), `LOAD_BURST`,
`LOAD_CITIES`, `LOAD_SEND_EVERY`.

## 2. Where a tick goes, measured

Budget: one tick is 50 ms (20 per second). Players are spread over two
cities (`thornhold`, `saltmere`) and walk out of them, so they end up in a
dozen zones; "1 city" puts them all in `thornhold`.

| players | tick p50 / p99 / max (ms) [M] | world | intents | snapshots | bodies in each snapshot | down per player |
|---|---|---|---|---|---|---|
| 3 | 12.5 / 23.2 / 30.1 | 5.2 ms | 0.16 ms | 7.6 ms | 31 | 11.9 kB/s |
| 24 | 76.5 / 86.9 / 107.9 | 3.6 ms | 1.05 ms | 69.6 ms | 52 | 7.2 kB/s |
| 55 | 233.8 / 262.9 / 267.3 | 4.4 ms | 6.3 ms | 212.0 ms | 69 | 5.2 kB/s |
| 25, 1 city | 40.5 / 63.2 / 72.3 | 2.3 ms | 1.5 ms | 38.0 ms | 22 | 22.4 kB/s |
| 55, 1 city | 250.9 / 270.4 / 276.8 | 2.2 ms | 7.4 ms | 228.9 ms | 64 | 8.9 kB/s |

At 15 players (debug lib, 1 city, earlier run) the p50 was 17.9 ms and p99
32.7 ms [M]: **about 15 to 25 players fit under 50 ms on one core today**,
depending on how many share a zone.

**The tick is the snapshots.** From 24 players up, 90 to 97% of the tick is
the per-player snapshot; the world is 2 to 5 ms and does not grow with
players.

### 2.1 The snapshot, split (ms per tick, all players together) [M]

| players (spread) | build | state | diff | send | history |
|---|---|---|---|---|---|
| 3 | 2.44 | 3.67 | 0.72 | 0.55 (send+history) | |
| 25 (every tick) | 23.8 | 36.8 | 4.9 | 4.0 | 1.4 |
| 55 | 65.9 | 102.0 | 17.9 | 21.4 (send+history) | |

- **build**: `LocalLink._build`, one `Body` object per entity of the
  player's zone (about 60 field copies each) and `_relate` per body.
- **state**: `Wire.snapshot_to_state`, every `Body` turned into a sparse
  dictionary by 60 `obj.get(field)` reflection calls.
- **diff**: `Wire.diff` against the last acknowledged state (also a
  dictionary compare per body).
- **send**: `_send` (encode, WebSocket `put_packet`) and the events.
- **history**: keeping the last 64 states per player.

Per (player, body) pair at 25 players: build 18 µs, state 28 µs, diff 4 µs,
send 3 µs, history 1 µs: **about 55 µs a pair** [M]. At 3, 24 and 55 players
the whole snapshot cost per pair is 81, 54 and 56 µs; in one city 69 and
65 µs. So **snapshot cost = about 60 µs × Σ over players of (bodies in that
player's zone)** [M model, fits the five runs within 30%].

**Encoding and sending is only about 5 to 10% of it.** The WebSocket is not
the problem; building and flattening the world around each player, in
GDScript, once per player per tick, is.

### 2.2 The world tick (µs per tick, profiler on) [M]

| players | step | creatures | adventurers | townsfolk | the rest |
|---|---|---|---|---|---|
| 3 | 5,176 | 1,423 | 1,719 | 348 | 1,687 |
| 24 | 3,598 | 976 | 1,258 | 254 | 1,110 |
| 55 | 4,369 | 1,260 | 1,586 | 264 | 1,258 |

"The rest" is the zone loop, timers, grid rebuilds, teams, events, the
outline; effects are inside each body's turn and are not separable without a
per-effect profiler (not built: they are small in the profile). The world is
about 30% creatures, 38% adventurers, 7% townsfolk, 25% rest, and is flat in
players: it grows with the number of **zones with a player near**, not with
the players (3 players in 3 zones cost more than 24 in a few).

**All zones awake** (`BENCH_ALLNEAR=1`, the bench world: 96 zones, 600
adventurers, 2,928 creatures, 142 townsfolk, one player, far tier and
outline off) [M, release lib]: **17.6 ms average** a tick, p99 38 ms,
adventurers 10.7 ms, creatures 3.7 ms, townsfolk 0.9 ms. With the normal
tiers and outline the same world costs **2.0 ms** (p99 3.9 ms). So the
outline tiers save 15.6 ms (8.7 times); with players everywhere, they are
gone, and the world costs up to 17.6 ms on today's GDScript. **That is the
ceiling of the world on today's code: about 18 ms, flat after the first
dozens of occupied zones** [M, one world seed].

### 2.3 Memory [M, RSS from `ps`]

| | |
|---|---|
| Server with nobody connected, 2 s after start | **308 MB** |
| Peak at 3 / 24 / 55 players (spread) | 321 / 403 / 848 MB |
| Peak at 25 / 55 players, 1 city | 524 / 955 MB |
| Marginal per player | **3.4 to 12 MB**, growing with the bodies per snapshot |

The 953 MB seen before was a one-city run: 308 MB is the world, the other
645 MB is 55 players, **about 12 MB each, not 17**. The growth with bodies
per snapshot points at `Conn.history` (64 full state dictionaries per
player, 60 fields per body, nothing shared between ticks): 69 bodies × 64
states × about 1.5 kB [E] is about 6.5 MB a player, and the rest is each
player's `Snapshot` and `Body` objects and GC slack. A snapshot with 2 s of
history (`HISTORY` 64 is 3.2 s) holds ten times more than a client's round
trip needs.

The 308 MB base is the 96 zones, their entities and the loaded content; the
Engine line expects 1 to 2 kB a body in C++ (section 7) [E].

### 2.4 Not measured separately (said plainly)

Intents are 0.2 ms at 3 players and 6 to 7 ms at 55: roughly **linear in
players** (about 0.12 ms each), mostly the intent queue and the `flush`;
**saves** (`save_all` every 1200 ticks) and **logins** (hashing on 2 worker
threads, then entering the world) were not given their own timers: the max
tick in each 60 s window (267 ms at 55, against a p99 of 263) shows no
spike a save would add on top. Burst of 5 logins at 55 players took 0.5 to
0.8 s, almost all of it waiting for 230 ms ticks. Both belong to step S0
(section 11). Bytes: 5 to 12 kB/s a player down in spread runs, 9 to 22 in
one city [M]; up is small.

## 3. How each cost grows

| cost | grows with | at 1,000 players |
|---|---|---|
| snapshot build, state, diff | **players × bodies in their zone**, so in a zone with P players of B = npcs + P bodies it is P × (npcs + P): **per player squared** | the whole problem |
| send, history | players × bodies (the same product, small factor) | 10 to 15% of the above |
| memory: history, snapshots | players × bodies in their zone × 64 | the second problem |
| intents | players (linear) | 0.12 ms × 1,000 = 120 ms [E] |
| world tick | occupied zones (flat above about 20) | ≤ 18 ms [M ceiling] |
| outline, tiers | flat | none: nothing is outline once players are everywhere |
| bytes down | players × bodies changing near them | see 4 |

## 4. 1,000 players on today's code [E from the model in 2.1]

Cost per pair 60 µs; tick budget 50 ms = 833 pairs a tick on one core.

- **Realistic peak**: 400 players in 4 cities (100 each, each city zone
  holds about 35 npcs, so B = 135) and 600 over 60 zones (10 each, B = 40):
  4 × 100 × 135 + 600 × 40 = 78,000 pairs → **4.7 s a tick**, **94 times
  the budget**; world 18 ms; memory 308 MB + 1,000 × about 8 MB = **8 GB**;
  down 1,000 × 7 kB = **7 MB/s (56 Mbit/s)**.
- **Worst case**, an event with all 1,000 in one zone: B = 1,035,
  1.04 million pairs → **62 s a tick**, memory in the tens of GB.
- The ratio between realistic and worst is the squared term: **a city event
  is 13 times worse than the realistic peak**, and nothing in the engine
  limits it today.

So: **today's server cannot hold 1,000 by a factor of about 100, and the
factor is almost entirely one thing: building a private snapshot for every
player out of every body in the zone, in GDScript.** The world itself, the
part the Engine line is porting, is worth 18 ms at most.

## 5. Where the research is right and wrong for us (SCALE_RESEARCH.md)

| # | idea | applies? | what it gains here |
|---|---|---|---|
| 1 | One thread per zone, several zones per process (Albion about 190 players a core, native) | **Yes**, our zones own their state (SV3); the number is a native number. In GDScript the same layout gives about 15 a core today. | E10 plus the snapshot phase on the pool: ×(cores−1) [E] |
| 2 | Interest management, shared per-cell lists | **Yes, the biggest one**, and it matters for us twice: it removes the squared term and it is what lets a block be built once and copied. Section 8. | 4× in a 100-player city, unbounded in an event [E] |
| 3 | Small deltas, compact fields (WoW 2.6 kB/s) | **Partly.** We already diff against the acked state. The wire is a Variant dictionary, not bits: 5 to 12 kB/s is 2 to 4× WoW, not 8× (the research used the 22 kB/s of the one-city 25-player run). Quantised binary deltas get to 2 to 3 kB/s. | bytes ÷3 [E], CPU small |
| 4 | Send less often than you simulate | **Yes and measured**: section 6.3. Snapshot CPU is per snapshot, so 10 Hz halves it. | **−47% tick measured** at 25 and 55 players. Bytes did not fall (the delta spans two ticks). |
| 5 | AI level of detail | **Little, today.** The world is 4 ms of a 230 ms tick; the outline already is the far level. It matters after the snapshot is fixed, for the all-zones-awake 17.6 ms ceiling (and it changes rules: owner's yes, after E9, Engine line). | ≤ 10 ms [E] |
| 6 | Staggered reasoner | **Not worth it now.** Whole world reasoners (creatures + adventurers + townsfolk) are 3.0 of 4.4 ms; halving them frees 1.5 ms of a 230 ms tick. Rules change, same_world differs. | ≤ 1.5 ms (at 17.6 ms ceiling: up to 5 ms) [E] |
| 7 | Wake, don't poll | Already there (E5e sleeping). Part of the world cost. | none new |
| 8 | Data-oriented native layout | **Yes**: the engine hot rows (E2) are the arrays the native snapshot reads. Memory: the 17 MB per player in the research is **12 MB marginal** [M], and most of it is snapshots and history, not bodies. | memory ÷10 with S1 and S4 |
| 9 | Shared paths | Path search is 0.2 per tick in the bench [M]. **No.** | none |
| 10 | Time dilation, zone caps, copies | **Yes, as a safety valve**, cheap, because every zone has its own tick. | bounds the worst case |

Where the research is wrong for us: it ranks "the C++ world" eighth, as if
it were the main cost; **measured, the world is 2 to 4% of the tick today and
a ceiling of 18 ms**. The ranking should be: shared snapshot and interest
(server's own, not blocked), native snapshot (server's own), threads, then
the engine port.

## 6. Experiments that were quick

### 6.1 History and memory
Not changed. Estimated, see S1.

### 6.2 Staggered reasoner
Not run: the whole reasoner is 3.0 ms of the world's 4.4 and the world is
2% of the tick. It becomes worth measuring after S4, when the world is what
is left.

### 6.3 Snapshot every second tick (`--send-every 2`) [M]

| players | every tick (p50 / snapshots) | every 2nd tick (p50 / snapshots) | change |
|---|---|---|---|
| 25 | 79.4 ms / 73.6 ms | 41.8 ms / 34.9 ms | **−47%** tick, −53% snapshot |
| 55 | 233.8 ms / 212.0 ms | 124.0 ms / 105.7 ms | **−47%** tick, −50% snapshot |

Exactly the half the model predicts. Bytes per second did not fall (6.7 →
11.2 kB/s at 25, 5.2 → 5.4 at 55; the delta now spans two ticks and the
base is the last acknowledged state). It is a **flat 2× in GDScript**,
cheap (one line on the server), but the client must interpolate between
10 Hz snapshots (the view moves tile by tile, so this is a client change)
and it does not fix the squared term. It is a stopgap, not the answer.

## 7. What the Engine line removes, and when

Engine line's schedule (its message, 2026-12-04, **estimates**): E6 done mid
December, E7 mid January, E8 end January, **E9 (the flip) mid February**,
E10 (zones on cores) end February or early March 2027, holidays and reviews
could add two weeks. Their expectation for the rules in C++ over flat rows is
20 to 50× faster than GDScript: the 3.8 ms of creatures, adventurers,
townsfolk and "rest" at 30 to 55 players would be about **0.1 to 0.3 ms**,
and the all-zones-awake ceiling of 17.6 ms about **0.4 to 0.9 ms** [E]. Memory
target 1 to 2 kB a body.

**What E9 does not do**: it flips the tick and the world state, **not** the
per-player snapshot, diff and wire path (their answer, point 3). That path
is 90 to 97% of today's tick and is the server's own cost; so after E9 on
today's server **a tick at 55 players would still be about 230 ms**, and at
1,000 players several seconds. Engine's advice, which this study adopts: write
the encoder in `native/` against flat arrays (id, kind, pos, heading, hp,
flags per body per zone), filled in bulk from the GDScript bodies now and
read straight from the engine's hot rows after E9; the interest grid shared
per cell. Their offer: the exact row layout (docs/ENGINE.md) with stable field
names. E10: the snapshot phase can run on the pool after a zone's step (a
barrier, then per-player snapshots grouped by zone; per-player diff state
private to the player; hot rows only, no GDScript on pool threads).

## 8. The fixes, each with its gain (all [E] unless marked)

### F1. History and memory (small, GDScript, no rule change)
`HISTORY` 64 → 16 (a client that does not acknowledge within 0.8 s gets a
full state, as today after 3.2 s), and each state keeps the **same body
dictionary object as the previous one when the body did not change** (a
comparison already done by the diff; Godot dictionaries are shared by
reference). Memory per player: ÷4 to ÷8, about **1 to 2 MB** instead of 4 to
12. CPU: history 1 to 2 ms of 75, no change. Gain at 1,000 players: 8 GB →
about 2 GB.

### F2. One block per zone per tick (GDScript, no rule change)
Build and flatten each entity **once per tick per zone** (the
`to_sparse` result of its fields), and give every player in the zone the
same dictionary objects, adding only what is truly private (the player's own
body, `_relate`, the player's quests, spells, shop…). Build+state is **75%**
of the snapshot [M]; it becomes B × 45 µs per zone instead of P × B × 45 µs.
For a zone with 10 players, about 3×; with 100, about 7×; the diff (4 µs a
pair), the send and the private part (about 10 µs a pair) stay. Whole
snapshot: **about 3× at 10 per zone, 5× at 100** [E]. Gain for the realistic
peak: 4.7 s → about 1.1 s a tick. Still 22× over budget: GDScript alone does
not reach 1,000. Needs a check that Godot's `==` on dictionaries holds an
identity shortcut (else the diff costs the same); it is the first thing to
measure in S2.

### F3. Per-cell interest grid (GDScript first, then native; client change)
Each tile cell (say 8×8) keeps the list of bodies in it, and a player's
snapshot is the cells within a radius (inner radius 20 tiles in, outer 24
out, so bodies do not flicker); bodies further away are sent at 1/4 the rate
or not at all (the map and the minimap need only places). With the view
about 28 × 17 tiles, **a snapshot carries 20 to 35 bodies however many
players the zone holds**: the squared term is gone, pairs are
1,000 × 30 = 30,000 regardless of an event. Realistic peak 78,000 → 30,000
pairs (2.6×), **event 1.04 million → 30,000 (35×)**. With F2's shared blocks
per cell: build once per cell, the private part per player. **Needs the
client to cope with bodies appearing and leaving** (the diff already deletes
absent keys; the view must not treat a missing body as dead) and the server's
chat/team/social paths do not read snapshots. Size: 2 weeks, Server + Client.

### F4. Native snapshot encoder in `native/` (C++)
Everything in build, state, diff and encode over flat arrays: the
`obj.get()` loops and dictionary compares become memcmp over packed rows and
a binary delta (quantised positions, 1 to 2 bytes per field; Gaffer's
numbers [R]). Cost per pair: **1 to 2 µs** instead of 55 [E: about 30×; typical
for this kind of port, Engine line quotes 20 to 50× for rules code]. With F3's
30 pairs per player: 1,000 × 30 × 2 µs = **60 ms a tick on one core, 8 to
10 ms on 8** [E]. Bytes: **2 to 3 kB/s a player**, one third of today. It
depends on F3 for its size and, for its best form, on E9 (hot rows read in
place); before E9 it is filled from the GDScript bodies in bulk, which
costs about 5 µs a body [E]: 4,000 bodies = 20 ms a tick, and it is shared
by all players of a cell. Size: 3 to 4 weeks, Server line with the Engine
line's row layout. The "send" line (encode the diff dictionary and hand it to the
WebSocket) is **about 160 µs per packet** at 25 players (4.0 ms / 25) [M],
mostly Variant encoding of the diff dictionary, which the binary delta
replaces; the WebSocket `put_packet` alone is not separated yet (S0) and is
guessed at 10 to 20 µs [E]: 20,000 packets a second at 1,000 players and 20 Hz
is then 0.2 to 0.4 of a core. Godot's WebSocket service runs on the main
thread, so at 1,000 connections it is the one thing that cannot move to the
pool without moving connections to a second process (the gateway, F7).

### F5. Zones and snapshots on several cores (E10)
After a zone's step the world is read-only. Zones in parallel (needs SV3,
already done) and then the snapshot phase in parallel. The world's cost per
zone is small; the gain is mostly in snapshots. ×(cores−1) with 8 cores
[E]. Engine line, end of February.

### F6. The world with nobody near
Measured: outline and tiers make the world 2.0 ms instead of 17.6 ms with one
player [M]. With players across many zones they switch off, and the world
costs up to 17.6 ms (flat). After E9: 0.4 to 0.9 ms [E, Engine's 20 to 50×].
**Not a scaling problem; the outline is the thing that protects an empty
night**, not the thing that protects 1,000.

### F7. One process or several?
With F2 to F5 the per-tick work for 1,000 players is about: snapshots 10 ms on
8 cores, world 1 to 2 ms, intents about 0.1 ms × 1,000 = 100 ms [E, linear,
GDScript: this one needs its own look; it is `flush` and the queue per
connection] , WebSocket 1 core. **One process on an 8-core machine is
plausible** [E]. A split into a gateway (WebSockets, login, accounts, chat,
social) and zone servers would be needed only if (a) the WebSocket service
on one thread saturates before 1,000, or (b) one machine's cores run out.
Size of that change: large, **6 to 10 weeks** [E], because chat, friends,
trading, reports, mail and saves are all in the server process today and
cross-zone things become messages (SV3's queue is the start; Engine says E10
does not build it). Recommendation: **do not plan it; measure after F4 and
decide**.

### F8. Safety valves
A per-zone player cap with copies of a zone (a "second Thornhold") when a
city event overloads one map, and per-zone time dilation (a zone that
misses its budget runs its tick at 10 Hz rather than dropping the whole
server) [R, EVE, Guild Wars 2]. Cheap once zones have their own tick; it is
what bounds the worst case. Size: 1 week, Server.

## 9. Intents, saves and logins at 1,000

Not measured at that scale; honest estimates, to be measured in S0: intents
0.12 ms per player-tick → 120 ms [E, GDScript] and must also be cut
(the `flush` per connection each tick; batching by zone, or native);
autosave 1 character a 1200 ticks each = 1,000 saves a minute: write cost
about 1 ms each [E] = 1 s a minute, to be spread over the minute, not done in
one tick; logins: Argon2id 64 MiB on two threads, about 0.1 s each [E, not timed here]: a restart with 1,000 players coming back in a minute is about 100 s of
hash CPU on 2 threads: **raise MAX_JOBS to the core count** when the machine
has the cores.

## 10. Order, owners, and players per core after each step

"Players per core" is **spread, 50 ms tick, GDScript until S4** [E from
the model in 2.1; 15 today is measured].

| step | what | owner | size | players per core after |
|---|---|---|---|---|
| S0 | measuring: timers for saves, logins, intents; `stats prof`; the all-zones and city-event load runs (bots in one zone ×200) | Server | done (partly), 1 week | 15 (today, M) |
| S1 | F1 history cut + shared dictionaries; memory | Server | 3 days | 15, memory ÷4–8 |
| S2 | F2 one block per zone per tick | Server | 1 week | 40 to 45 |
| S3 | send at 10 Hz (6.3) as a stopgap if the owner wants a quick demo | Server + Client | 2 days + client | 80 (×2) |
| S4 | F3 interest grid, near/far rates | Server + Client | 2 weeks | 150 to 250, event-proof |
| S5 | F4 native snapshot encoder over flat arrays, binary delta | Server (native/) + Engine for the row layout | 3 to 4 weeks | 500 to 800 (WebSocket limited) |
| S6 | E7 to E9 the world in C++ (Engine's schedule: Feb 2027) | Engine | in progress | world ≤ 1 ms |
| S7 | E10 zones + snapshot phase on the pool | Engine + Server | 1 to 2 weeks, end Feb/Mar 2027 | ×(cores−1) → **1,000 on 8 cores** |
| S8 | F8 zone caps, time dilation, MAX_JOBS | Server | 1 week | bounds the event |
| S9 | gateway + zone servers, only if S5/S7 measured short | Server | 6 to 10 weeks | not planned |

### Results as each step lands (measured, same setup: `LOAD_BURST=0 SECONDS_EACH=60 tools/load_test.sh 25 55`, M2 Pro, debug library, spread over two cities)

**S1 (commit 7b3f9dc8): history 64 → 16, unchanged dictionaries shared between states.**

| | before | after |
|---|---|---|
| 25 players, peak RSS | 326 MB | **189 MB** |
| 55 players, peak RSS | 678 MB | **310 MB** |
| server alone | 159 MB | 159 MB |
| marginal per player (peak − alone) / players | 6.7 MB | **1.2 MB at 25, 2.7 MB at 55** |
| tick p50, 25 / 55 players | 52.7 / 273 ms | 63.9 / 285 ms (noise, see below) |
| diff per (player, body) pair | 9.8 µs | 11.4 µs |

Memory is the gain: **÷1.7 at 25 and ÷2.2 at 55 in peak RSS, and 2.5 to 5×
in what each player adds** [M]. The 55-player run was shorter than planned
in both runs (the tick is 5× over, so 60 s gave only 200 ticks). CPU is
unchanged within the noise of a shared machine (the second run had a 2 s
stall at 25 players that is not in any code path of the change; p50 moved
the wrong way by 10 to 20%, and the diff pair cost rose about 1.6 µs from
the extra identity pass, which is real and small). The measured tick did
not move because S1 is memory, not CPU (SCALE 8, F1). Tests: server, net,
link and hardening groups 447 checks green; the full suite parts 1 to 8
green; the native replays pass once the debug library is rebuilt after the
merge (a stale library shows E6 "differs"); online robot 68 checks, 0
failed. No rule change: the sim is not touched.

**S2 (commit 2970b85a): one block of body dictionaries per zone per tick.**
`LocalLink.wire_snapshot` builds each other body once per zone per tick
(`_body` plus `to_sparse`) and every player in the zone gets the same
dictionary object; only `friend`, `enemy`, `mate`, `ghost_friend` and
`ignores_me` are worked out per viewer (a copy only when one is true).
`Wire.snapshot_to_state` takes the bodies from `Snapshot.other_sparse`.
The state a player gets is equal to the plain snapshot's: the new test
`test_wire_snapshot_shared_equals_plain` compares 5 players (friend, enemy
faction, ghost, hidden, another zone) over 12 ticks. Same setup as S1,
after S1:

| | S1 only | S1 + S2 |
|---|---|---|
| 25 players, tick p50 / p99 / max | 63.9 / 223 / 2186 ms (noisy) | **23.4 / 37.7 / 52.4 ms**, 1 tick of 1,201 over 50 |
| 55 players, tick p50 / p99 | 284.5 / 484.6 ms | **61.2 / 82.3 ms** |
| snapshots per tick, 25 / 55 | 63.9 / 264.7 ms | 20.8 / 55.4 ms |
| build per tick, 25 / 55 | 17.5 / 68.6 ms | 5.6 / 18.0 ms |
| state per tick, 25 / 55 | 27.2 / 110.4 ms | **1.4 / 3.4 ms** |
| diff per tick, 25 / 55 | 9.1 / 41.3 ms | 7.0 / 16.4 ms |
| send per tick, 25 / 55 | 7.4 / 34.3 ms | 5.8 / 14.4 ms |
| bodies in each snapshot, 25 / 55 | 31.8 / 64.0 | 21.0 / 39.2 |
| build + state per (player, body) pair, 25 / 55 | 49.7 / 53.8 µs (S1 baseline) | **13.3 / 9.9 µs** |
| peak RSS, 25 / 55 | 189 / 310 MB | 189 / 255 MB |

Read it by the per-pair line: the bodies in each snapshot are fewer now
because the bots spread out when the server keeps its tick (when it ran at
5× over they stood in the city), so the p50 gain mixes two things; the
per-pair cost fell **3.7× at 25 players and 5.4× at 55** [M], which is
what the plan said (3× at 10 per zone, 5× at 100). The diff and the send are
now the largest parts: **diff 7 + send 6 = 12.8 of 20.8 ms at 25 players**,
which is where S3 (rate), S4 (grid) and S5 (native encoder) work. Bytes per
player per second rose (25.8 kB/s at 25) only because the server now keeps
all 20 snapshots a second (before it kept about 14). Fits under 50 ms with
p99 38 ms at 25; 55 players run at 61 ms, so **about 40 to 45 players per
core** [M, from p50 61 ms at 55 and 23 ms at 25], as planned. Tests:
net, server, link, hardening, social and trade groups 732 checks green; the
full suite 8 parts green (exit 0); online robot 68 checks passed, 0 failed
(its own teardown, `main._players` in `view/main.gd` from the merge of
`server-round`, throws after the checks and the 300 s watchdog then marks the
run failed: not this change, the S1 run showed the same). No rule change:
the sim is not touched.

S1 to S4 are **all server-side, none changes a rule or waits for the
engine port**, and take the server from 15 to about 150 to 250 players a
core in GDScript (spread, and the city event no longer squared). S5 is the
step that makes 1,000 reachable. **Nothing before S1 is needed; S1 and S2 can
start the day the owner agrees.**

## 11. Machine and monthly cost for 1,000 [E, to be confirmed from price pages]

After S1 to S7 a machine for 1,000 players needs, [E]: **8 vCPU (shared
is fine for a tile game, dedicated safer), 8 to 16 GB** (308 MB world +
1,000 × about 1 to 2 MB + headroom), and bandwidth: 1,000 × 2.5 kB/s =
2.5 MB/s = 20 Mbit/s at peak; if peak is held round the clock 6.5 TB a
month, **realistically 25 to 40% of that, 2 to 3 TB** [E]. A host with
generous or unmetered transfer matters more than the CPU: Lightsail São
Paulo's 1.5 TB at the $12 level (SERVER 6.6) would be passed (overage $0.09
per GB: $45 to $135 a month on 0.5 to 1.5 TB over), while Hetzner includes
20 TB but is in Europe (about 250 ms to Argentina, SERVER 6.6). I have not
re-read the 8 vCPU price pages today; my estimate is **$40 to $120 a month for
the machine plus transfer $0 to $135**, and the owner's choice between
latency and traffic. The earlier ~$15/month recommendation (SERVER 6.6) is
for **tens of players** and stays as the launch machine; **do not size for
1,000 until S4 numbers exist.**

## 12. Open questions for the owner

1. Is the 10 Hz send for a first demo acceptable (client interpolates)?
2. Interest radius: the view is about 28 × 17 tiles; may far things (a boss
   across the map) be invisible until near? Party members and the minimap
   need their own channel.
3. A zone player cap, with copies, when a city holds a crowd: yes or no?
4. Hosting latency against traffic cost (section 11).

## 13. S4 design note: the interest grid (2026-12-04, Server line, for the Client line)

Owner's answer (DECISIONS 54b3021d): a player gets what is within, or a
little beyond, the view (about 28 × 17 tiles, margin so nothing pops in),
plus party members, plus the minimap on its own channel.

**Server (all in `wire_snapshot`; the offline game and the rules are not touched).**
1. The zone block (S2) also keeps a hash of its bodies by 8 × 8 cell, built
   once per zone per tick, O(bodies).
2. A viewer's bodies are the cells under a box round them: **enters** inside
   half-sizes 20 × 15 tiles (view half 14 × 8.5, margin 6; also covers the
   minimap's 14-tile dot radius), **stays** until 24 × 18 (hysteresis, so an
   edge walker does not flicker); the per-connection set of ids in view is
   the one extra thing kept (a few dozen ids). Always in: the player, and
   the player's teammates in the same zone (the `mate` bodies; team rows
   carry no position).
3. `ground` (loot piles) and `marked_ground` cut to the same box (today the
   whole zone's piles are copied for each player every tick).
4. Events with a position (hits, misses, shots, spells, sounds) reach only
   players whose box holds it (today every player of the zone gets every
   event); events with no position and `to_player` ones are unchanged.
5. Behind a server option (`--interest 0|1`, default 0 until the client is
   ready), so it can be merged and measured before it is switched on. The
   wire format does not change: a body outside the box is simply not in the
   state (the diff already sends removal), so old and new clients both work.

**Client changes (Client line), none of them a new packet:**
- *Out of view is not dead.* Anything that holds a body id (target,
  friend, the friend's ghost, trade partner) must treat "not in
  `snap.bodies`" as "gone from view", not as a death message. Target range
  is at most a bow's range, inside the box, so a target never leaves it
  while valid.
- *Full map screen* draws non-hostile NPC labels from `snap.bodies`
  (`view/map_screen.gd` about line 235): they would vanish beyond the box.
  Proposal: the client remembers where it last saw each named NPC per zone
  (a dictionary kept while the zone is open) and draws those; no protocol.
- *Minimap* (`map_screen.gd` about line 326) draws dots within 14 tiles: the
  box covers it, nothing to do. If the owner wants a wider minimap later it
  needs its own channel: one compact zone list at 1 Hz built once per zone
  and shared (about 6 bytes a body); not built now.
- *Pop-in:* the 6-tile margin is 2 to 3 seconds of walking for a creature,
  so figures are in before the screen edge; zoom-out beyond 28 × 17 needs
  the box widened (one constant).
- *Party markers:* teammates are always in, so on-screen markers need no
  change; off-screen arrows can use their body position. Teammates in
  other zones stay in the team rows as now.
- *Tests and robots:* the online robot and the playtest that count bodies
  in a snapshot must stand within the box.

**Expected gain** [E, to be measured when built, 25 and 55 players and the
200-in-one-city event]: after S2 the snapshot per player is about
13 µs × bodies for build/state, 10 µs for diff, 8 µs for send. Spread play
has 21 to 39 bodies a snapshot now, about 15 to 25 inside the box: **1.5 to
2×** on the snapshot (diff and send fall with the body count, plus the
ground and the events). In one crowded zone (the event) a snapshot goes
from 200 to 1,000 bodies to **25 to 35 whatever the crowd: 8 to 35×** on
the squared term, which is the part that makes an event impossible today.
Players per core [E]: 40 to 45 spread → **100 to 150**, and an event of 200
stays under one core.

**Order.** 1 server box with `--interest` (3 days, I start now); 2 Client
line's changes above (they can start from this note; the server can ship
dark meanwhile); 3 measure, flip the default, update the robot.

### S4 server part, measured (`--interest 1`, off by default; build: this commit)

Setup as S1/S2 (`LOAD_BURST=0 SECONDS_EACH=60`; `LOAD_INTEREST=0|1`; spread
= `LOAD_CITIES=thornhold,saltmere`, city = `thornhold`). The machine was
shared with other sessions' runs, so read the per-pair line.

| | interest off | interest on |
|---|---|---|
| 25 spread: tick p50 / p99 | 33.9 / 123 ms | **21.2 / 33.8 ms** |
| 25 spread: bodies in a snapshot | 49.1 | **25.0** |
| 55 spread: tick p50 / p99 | 67.9 / 197 ms | **46.7 / 60.9 ms** |
| 55 spread: bodies in a snapshot | 61.6 | **33.7** |
| 55 in one city: tick p50 / p99 | 65.1 / 191 ms | **44.9 / 85.8 ms** |
| 55 in one city: bodies in a snapshot | 43.5 | **21.3** |
| 55 spread: diff / send per tick | 18.0 / 11.7 ms | 10.8 / 7.2 ms |
| 120 in one city: tick p50 / bodies | could not be run (registration "server busy", setup never finished) | 163.8 ms / 47.3 |
| snapshot cost per (player, body) pair, 25 spread | 25 µs | 27 µs |

So the box does what it says: **bodies in a snapshot fall 1.7 to 2.0× and the
snapshot with them (p50 −24 to −38%, p99 −3.6× at 25 players)**; the cost of
one pair does not change (25 to 30 µs: build 13, diff 8, send 6, in a
crowded zone). **Correction of the estimate above**: "100 to 150 players
a core" was too high. Measured: 55 spread players fit under 50 ms (p50
46.7), about **55 to 70 players a core spread**, and **about 35 in a crowded
city** (120 players, 47 bodies each, 1.4 ms a player). What the box removes
is the **square**: a snapshot is 21 to 47 bodies however many are in the
zone (the city's own townsfolk are most of those), so 120 players cost
120 × 1.4 ms and 1,000 would cost 1,000 × 1.4 ms, not 1,000 × 1,000 × 13 µs.
The next cost is the pair itself: diff + send are 14 of 25 µs, the target of
S3 (rate) and S5 (native encoder). Without the box the 120-player run did
not finish setting up, which is its own finding: at that load the server
refuses sign-ups ("busy") before it fails any tick.

Tests: `test_interest_box` (inner box, hysteresis, teammates, loot, events;
the bodies that are in equal the plain snapshot's), server, net, link,
hardening groups; the full suite 8 parts green (after rebuilding the native
library for the E6g merge and importing the new audio files in this
worktree: environment, not code); `same_world` 44,532 body-checkpoints
identical. Switched off by default; `load_test.sh` takes `LOAD_INTEREST`
and `LOAD_MAXCONN` (the server's 64-connection cap is a limit of its own).

### S3 measured: 10 Hz sending (`--send-every 2`, default 1 = 20 Hz)

The rules stay at 20 Hz; each player gets a snapshot every second tick
(phase `(tick + connection id) % 2`, so half the players are sent on each
tick and the load is flat, not a spike every other tick). Events told to a
player between sends wait in the player's inbox and go with the next send,
in order (`test_send_every_two_loses_no_event`: 20 events, 20 heard, in
order). A client that does not ack within 16 states (1.6 s at 10 Hz) is sent
a whole state, as before. The first snapshot at login is sent at once.
**The client must interpolate between snapshots 100 ms apart** (movement
smoothing: the Client line).

With S4 on too (`--interest 1 --send-every 2`), spread over two cities:

| | S4 only | S3 + S4 |
|---|---|---|
| 25 players: tick p50 / p99 | 21.2 / 33.8 ms | **18.5 / 42.5 ms** |
| 55 players: tick p50 / p99 | 46.7 / 60.9 ms | **32.5 / 58.3 ms** |
| snapshots per tick, 25 / 55 | 16.9 / 38.9 ms | 12.6 / 26.9 ms (half the players a tick) |
| diff per pair, 25 / 55 | 10 / 7 µs | 10.0 / 7.6 µs |
| send per pair, 25 / 55 | 6 / 6 µs | 5.7 / 5.0 µs |
| down per player | 11.2 kB/s (25) | 8.3 kB/s (25), 9.8 (55) |

The cost of **one pair is unchanged** (diff 8 to 10 µs, send 5 to 6 µs): the
gain is that each player is processed half as often, so diff + send per
tick halve at both sizes and the whole tick falls 13% at 25 players and 30%
at 55 (the world, intents and the build of the shared block do not halve; the
cost of building each player's private part and the sparse dictionaries is
per send too, so the snapshot as a whole is about 0.65×). Bytes per player
fell 26% (the delta spans two ticks, so it is not half). Players per core,
both on [M, p50 under 50 ms]: **55 spread fit with room (32 ms), about 80**.
The test machine was shared, as before.

## 14. S5 plan: the native snapshot encoder (2026-12-04, Server line; nothing built yet)

### 14.1 The crowd bench (new: `tools/snapshot_bench.gd`)

N players standing in one zone (a plaza 61 × 61 tiles, or spread over 500 ×
500), the server's whole per-player pipeline timed in-process, no sockets:
snapshot, state, diff, encode. ms for **all N players, one tick** [M, M2 Pro,
20 ticks; `BENCH_N`, `BENCH_SPREAD`, `BENCH_MODES`]:

| N in one plaza | plain (before S2) | shared (S2) | shared + box (S4) | bodies a snapshot with box | bytes a snapshot |
|---|---|---|---|---|---|
| 25 | 108 | 32 | **18** | 20 | 1,065 |
| 55 | 335 | 84 | **34** | 25 | 1,151 |
| 200 | 2,979 | 583 | **230** | 61 | 1,804 |
| 500 | n/a | n/a | **1,153** | 138 | 8,808 |
| 1,000 | n/a | 16,203 | **4,677** | 260 | 14,796 |
| 1,000 spread over 500 × 500 | n/a | n/a | **554** | 6 | 2,078 |

So the 200-in-one-zone event: **2,979 → 583 → 230 ms** a tick (13× from S2 and
S4, still 4.6× over the budget); 1,000 in one plaza is 4.7 s (93× over), the
same 1,000 spread out 554 ms (11× over). Two findings that shape S5:

1. **In a crowd the cost per pair is encode-bound.** At 200 (box): snapshot
   9 µs, diff 3.7 µs, **encode 4.7 µs** a pair; at 1,000: snapshot 8, diff 1.8,
   **encode 7.3 µs**. The encoder (`Wire.pack`, GDScript, per player, over
   every body in the box) is the biggest single cost once S2 and S4 are in.
2. **There is a fixed cost per player independent of the crowd: about 0.25 to
   0.4 ms** (1,000 spread players with 2 to 6 bodies each cost 0.55 ms
   each). Measured on one player, warm block: the whole `wire_snapshot`
   122 µs, of which `world.marked_ground()` **66 µs** (rain marks, computed
   per player, same answer for the zone), the player's own body 22 µs, then
   `snapshot_to_state` 42 µs (+ `to_sparse` of the own body 60 µs in the
   first run), diff and encode of the private part. At 1,000 players that is
   **250 to 400 ms a tick before a single other body is sent**. S5 must not
   leave it: it is now the larger bill for a spread zone.

### 14.2 Step P1 first (GDScript, 3 days, no new wire format)

- `marked_ground` once per zone per tick, in the block (−66 µs a player).
- The player's private part (own body, spells, quests, tracked, team, shop,
  visited/explored) rebuilt only when something it reads changed: the
  world already marks entities changed for saves (`mark_all_changed`); a
  per-entity revision counter bumped by the same writes gives "unchanged
  since last send" and the previous state's dictionaries are reused (S1
  already shares unchanged ones, so the diff is then identity-fast).
- Expected [E]: fixed cost 0.3 → about **0.1 ms a player**; measured with the
  bench at 1,000 spread (554 ms now).

### 14.3 What moves to `native/` (S5 proper)

A `SnapshotBuilder` class (GDExtension, `native/src/snapshot.cpp`), run once
per tick after the zone step, reading the engine's rows (Engine line,
`engine/include/engine/rows.h`, ROWS_VERSION 1, Hot 352 bytes, and the
warm block they will version at the end of E7a: equipment, effects and
cooldowns, interned identity ids, threat, reputation, next_blow, gate_at, and
`enemies / ignores / friend` as functions in a header I include; the
private part of a player stays a cold record, one call a player a tick).

1. **The zone block.** For every live, non-hidden row of the zone: one
   encoded **body block**, once per tick, in a flat byte buffer: a fixed
   header (id, kind, x, y, prev x/y, hp, max hp, level, flags as bits, side,
   group, target, heading, activity, move delay...) then variable parts
   (equipment ids, effects with ticks left, identity ids) with a length. About
   40 to 90 bytes a body against 130 to 300 as Variant dictionaries today.
   Cost [E from Engine's 1 to 3 µs a body for rules; this is simpler]: about
   0.3 µs a body, once a zone a tick, not per viewer.
2. **The interest grid.** Cells (8 × 8) of row indices from x, y, built in the
   same pass (S4's box rules, same constants, same hysteresis set per
   connection, kept as a bitset by row index).
3. **Change versions.** Each block carries `changed_tick`: the tick its bytes
   last differed from the tick before (a memcmp of the new block against the
   old at the same row, once). A viewer's update = the blocks in its box whose
   `changed_tick > acked_tick`, plus ids that left. **No field-by-field diff
   per viewer**: the S1/S2 diff (3 to 10 µs a pair) becomes an integer
   comparison (0.02 µs).
4. **The per-viewer assembly.** Relations (friend, enemy, mate, ghost_friend,
   ignores_me) as bits in a 1-byte-per-body side list from the Engine's
   functions (0.1 µs a pair); packet = header + private part (GDScript, as
   today, P1-cached, as a Variant blob) + the changed blocks (memcpy) + the
   relation bytes + removals. One `PackedByteArray` returned to GDScript, one
   `put_packet`.
5. **Wire format v2** (a new snapshot message, `Wire.VERSION` bump; old
   clients are refused as today). **A client change**: a decoder for blocks
   into `Body` objects (in GDScript first: about 8 µs a body on the player's own
   machine, fine for 20 to 60 bodies; or the same native class client-side
   later). The Client line owns it; I write the byte layout and a reference
   decoder with tests (round trip against the plain snapshot, as
   `test_wire_snapshot_shared_equals_plain` does now).

### 14.4 Cost per pair, before and after [E]

| per (player, body) pair | now, crowd, box | after S5 |
|---|---|---|
| build + state (once per zone, then shared) | 9 µs | 0.3 µs once per body (not per pair) |
| diff | 2 to 4 µs | 0.02 µs |
| relations | inside build, ~2 µs | 0.1 µs |
| encode | 5 to 7 µs | 0.03 µs (memcpy 50 bytes) |
| send (WebSocket, per packet, not per pair) | 160 µs a player | unchanged (about 15 µs a packet is the transport) |
| **total** | **18 to 25 µs** | **about 0.2 µs** (100×) |

What it does to the bench scenes [E]: 200 in a plaza 230 → about 12 ms;
1,000 in a plaza 4,677 → about 90 ms (260 bodies × 1,000 × 0.2 = 52 ms +
fixed + sends); 1,000 spread 554 → about 130 ms with P1 and S3's 10 Hz
(500 sends × (100 µs fixed + 15 µs send)) **= 58 ms a tick on one core**: close
to the budget, and the part that then parallelises (E10: the snapshot phase on
the pool, if WebSocketPeer may be fed from the thread that owns it; **to be
tested before the plan counts on it**) or shrinks (zone caps F8, a 5 Hz send
for far bodies).

### 14.5 Dependencies and order

- **Rows are live in the C++ world only from E9 (mid-February 2027)**; before
  that the world is GDScript entities and a native builder has nothing to
  read cheaply (copying entities into rows each tick costs what the build
  costs today). So S5 is written and tested now against rows loaded from a
  save (Engine's offer), and **switched on when E9 lands**. Until then the
  gains are P1, S3, S4 (done or small), which take 1,000 players to about
  0.6 s a tick: not 1,000, about 100 to 150 on one core.
- Engine line: the warm-block header at the end of E7a (answered, recorded
  in their `docs/ENGINE.md`).
- Client line: the v2 decoder, and (separately, already asked) the S3 smoothing
  and the S4 list.
- Order: **P1 (3 days)**, byte layout + reference decoder + tests (1 week,
  no native), `SnapshotBuilder` against saved rows (3 weeks, with the Engine's
  warm block), switch-on at E9, then S7 (threads) and S8 (zone caps).
- Not decided here: a 5 Hz tier for far bodies (the box already drops the
  far ones; an outer ring at half the rate would help a zone with 500 players
  in the box; later, measured).

### The flip (2026-12-04)

The Client line's part of S3 and S4 is merged (2a210bb4); its online robot
passed 81/0 with `--interest 1`, and with `--interest 1` plus send every 2nd
tick. **Defaults are now `--interest 1` and `--send-every 2`** (10 Hz) in
`server/game_server.gd`; `--interest 0` and `--send-every 1` give the old
behaviour (the load test reads `LOAD_INTEREST` and `LOAD_SEND_EVERY` and passes
them explicitly). Events carry their `tick` so a client can space what a
10 Hz send batches. Checked after the flip: server, net, hardening, social
and trade groups, the full suite, the online robot 81/0 on the server's own
defaults.

### P1 measured (2026-12-04): rain marks once per zone, and what the fixed cost is made of

`world.marked_ground()` scans **every body of the zone** and was called once
per player per snapshot: a hidden square (1,000 players in one zone = 1,000
scans of 1,000 bodies). It is now in the zone block, once a tick (commit
below). Bench, 1,000 players spread (`BENCH_SPREAD=250`, 30 ticks, box on;
steady state, the first tick's full states excluded by the long run):

| ms a tick, all 1,000 players | before P1 | after P1 |
|---|---|---|
| total | 554 (6 ticks, includes first full states) | **323** (30 ticks) |
| snapshot / state / diff / encode | 388 / 48 / 24 / 92 | 192 / 58 / 32 / 39 |

The same 1,000 players per player and send: **0.32 ms** (was 0.55; the earlier
number included the first, whole, 13 kB state of each). What is left per
player is: own body 22 µs + `to_sparse` of it 60 µs (**the player's 60
private fields read by reflection each send, though they rarely change**),
the box 16 µs, `snapshot_to_state` 58 µs (15 container copies), diff of the
unchanged parts 32 µs, encode of a 40-byte delta 39 µs. At 10 Hz that is
**160 ms a tick for 1,000 spread players on one core**, 3× the budget: this
is the number the native builder (S5) and the pool (E10) must beat. I did **not**
add a revision counter on the player's private fields: they change in many
places (`try_raise` on every blow, xp, gold, loot) and a missed bump would
show stale data; the safe version is the native builder reading rows with
a real changed-flag, which is S5's job. P1 as proposed (private part cached)
is therefore **not done, by choice**; what is done is the rain-mark scan.



## 15. Wire v2: the body section (2026-12-04, Server line; for the Client line's decoder)

**What changes.** Today `SNAPSHOT` carries `{"t","base","d","e"}` where `d` is
a generic dictionary diff and the bodies are inside it as per-id patches. In
v2 the bodies leave `d` and travel as one byte string `"bb"`:
`{"t","base","d","bb","e"}`; `d` is the same diff as now over the state
**without** `"bodies"`. The client keeps `state["bodies"]` (id -> sparse body
dictionary, relation fields included, exactly as now), applies `d` to the rest
and `Wire2.apply(bb, state["bodies"])` to the bodies; everything after
(`state_to_snapshot`, `from_sparse`) is unchanged. Full state (`base = -1`):
`bb` is a section against no bodies, so every body arrives as a full block.

**The section** (all counts and ids are LEB128 varints as `Wire._varint`):
`removed` (n, ids), `full` (n, then id + block each), `delta` (n, then id +
delta each), `rel` (n, then id + one flags byte each).

- A **bitset** is 7 bits to a byte, low bits first, bit 7 set when more bytes
  follow; no bytes past the last set bit (an empty set is one 0 byte).
- A **block** is the bitset of the fields present, then their values in field
  order, each value in `Wire`'s Variant encoding (so `Wire._read` decodes it).
  A full block replaces the body.
- A **delta** is the bitset of fields set, their values, then the bitset of
  fields cleared (back to the default: erase from the dictionary). It changes
  the body the client holds; a delta for an id the client does not hold means
  "ask for a full state".
- **Fields** are numbered by the list the server sends once in the `ZONE`
  message as `"bf"`: the names of `Body`'s fields in declaration order, without
  the five relation fields. (`Wire2.fields()` derives the same list; use the
  sent one when present.)
- **Relations** are not fields of a block: the `rel` flags byte is bit 0
  `friend`, 1 `enemy`, 2 `mate`, 3 `ghost_friend`, 4 `ignores_me`; the client
  stores them as the same boolean keys in the body dictionary (set when the bit
  is on, erased when off). `rel` lists only bodies whose flags changed since the
  base state, and every new body that has any; flags 0 clears.
- Order of work in the decoder: removed, full, delta, rel (a `rel` entry for a
  body that is not there refuses the whole section).

The reference is `sim/link/wire2.gd` (`Wire2.section` makes it, `Wire2.apply`
reads it), tested by `test_wire2_bodies_round_trip` (40 ticks, 3 viewers with
hidden, ghost, friend, moving bodies; delta and full; junk and cut sections
refused). Not on by default: the server still sends v1 until the switch below.

**What the GDScript version measured** (bench, `BENCH_MODES=shared+box,v2`,
ms a tick for all players, one plaza, 10 Hz not applied):

| players | v1 total | v2 total | encode | diff/section | bytes a snapshot |
|---:|---:|---:|---:|---:|---:|
| 55 | 31.2 | 28.6 | 8.8 -> 1.3 | 5.9 -> 10.5 | 1,421 -> 1,196 |
| 200 | 183.8 | 170.8 | 57.4 -> 4.8 | 35.6 -> 80.4 | 2,261 -> 1,768 |

So in GDScript the encode cost moves into the section loop (6 us a pair of
dictionary lookups and appends) and the total gains only about 7%, bytes about
16–22%. **S5a is therefore not worth wiring into the server in GDScript**: the
per-pair loop itself is the cost, and only the native builder removes it (a
pair becomes a version compare and a memcpy, about 0.2 us). The layout stays
because the native `SnapshotBuilder` should emit exactly this (blocks encoded
once per zone per tick, deltas cached per base tick, relations as bits), and
the Client line can write and test its decoder against `wire2.gd` now.

**Switch-on (built).** A client asks in `HELLO` (`"wire2": true`; `NetLink.want_wire2`,
default false); the server answers in `HELLO_OK` (`"wire2"`) per connection, so v1
and v2 clients share a server (`--wire2 0` refuses it). A v2 connection gets
`"bf"` (the field names) in its `ZONE` message and `{"t","base","d","bb","e"}`
snapshots; the client applies `d` to the state without bodies and then
`Wire2.apply(bb, state["bodies"])`, and a refused section is the same resync ACK
as today. The producer is `Wire2.section` (GDScript) for now; the native builder
replaces it at E9 without changing the protocol. Test: `test_wire2_on_the_wire`.
The Client line turns `want_wire2` on and runs the online robot with it.


## 16. S0: the sign-in limit (2026-12-04, Server line)

Measured (Argon2id m=64 MiB, t=4, p=1, M2 Pro): a hash 110 ms, a check 113 ms,
64 MiB of memory each. Sign-ins and sign-ups run on worker threads, never in
the tick, at most `hash_jobs` (default 2) at once, `hash_waiting` (default 8)
waiting, the rest refused "server busy" (they retry).

- **Throughput** is `hash_jobs / 0.11 s`: 2 jobs about 18 sign-ins a second,
  8 jobs about 70 a second; memory `hash_jobs x 64 MiB`.
- **The 120-bot load run** stuck because 120 bots arrived at once: 2 running +
  8 waiting = 10 in flight, 110 refused. That is the queue limit, not a CPU
  limit; the refused bots retry, so the wave clears at 18 a second (about 7
  seconds), but the retry storm is noise.
- **A restart wave of 1,000 players** takes 1000 / 18 = 55 s at 2 jobs, 14 s at
  8 jobs. Waiting is better than refusing: use `--hash-jobs <free cores minus
  the tick's> --hash-waiting 64` on the real machine (a 64-deep wait is 3.5 s at
  18 a second). Both are now options of the server (defaults unchanged, so
  nothing moves until the machine is chosen: SERVER 6.6).
- **Not measured:** saves (a character save is a small file write on the tick,
  `stats` shows autosave ms), and intents (1.9 ms a tick at 25 players in the
  S1 table; it scales with players, not with this limit).


## 17. S5 native builder: first slice (2026-12-04, Server line)

`engine/src/body_block.cpp` (`body_block`, `look_of`) builds the public v2 block
of one body from the rows (Hot, Warm, names) and a `Look`; `engine/apps/body_blocks`
prints the blocks of a save and `tools/body_blocks.gd` (run by
`tools/native_test.sh`) reads each back with `Wire2.read_block` and compares it
field by field with what GDScript shows of the same body (`LocalLink._body`,
`to_sparse`). On the bench world, with reputation, a gate, a readied blow and an
effect added to adventurers: **58 of 58 bodies equal** (equipment, cooldowns,
effects, next_blow, gate_at, reputation, activity, errand, class colour included).
Not yet covered by the data of that world: gender, head, army, rank, mounted,
carrying, booked, tint, sailing, ghost, hidden, meditating, threat, target_id
(encoded the same way, nothing to compare). Facts found: a creature keeps the
entity defaults class `wanderer`, race `human`, side `concord`; `zone` is shown
only for characters; `townsfolk` is set by `LocalLink._build`, not `_body`; a
character's colour is its class colour; `prev_pos` and `moved_tick` are not
restored by the loader (live rows at E9 have them).
Open for the Engine line: the `Look` fields (gender, head, army, rank, color,
tint, carrying, errand, booked, mounted) are read from the save's record
(`Cold.saved`) for now; E9 rows should carry them, and a per-body version so an
unchanged body costs one compare. Next slices: the zone section builder
(per-viewer removed / full / delta / relation bits, interest box and cells) and
the viewer's private part, then the Godot class and the `wire2` switch.

**Section builder** (`engine/src/snapshot.cpp`, `engine/apps/snapshot_check`,
proof `tools/section_check.gd` in `native_test.sh`): `build_section(base, now,
next)` makes the v2 section of what a viewer is shown now against what it was
last sent: ids that left, full blocks for new ones, deltas by comparing the
bodies' field bytes (set and cleared fields), relation flags that changed. The
proof saves the bench world six times while a viewer with the interest box on
walks (bodies enter and leave), builds each section against the one before, and
applies it with `Wire2.apply`: **6 steps, 3,657 bytes, all equal** (enters,
removals, deltas, and relation flags added and removed). Still the caller's, not
built yet: which bodies a viewer is shown (the interest box with hysteresis, the
cells, who sees whom: hidden, ghosts, teammates) and the flags themselves.

**Visibility** (`visible_to`, `build_cells` in `engine/src/snapshot.cpp`): the
interest box with hysteresis over an 8x8-tile grid built once a zone-tick,
teammates from the world's list of teams (as `_ids_in_box` reads it), hidden and
self left out, and the five relation flags (friend, enemy by side group, mate by
group, ghost_friend, ignores_me by level gap). `tools/section_check.gd` now
leaves all of it to the native side and checks the shown set and every flag
against GDScript's: **16 steps (one save a tick, a viewer who walks every third
tick), 4,615 bytes, all equal**, with a hidden adventurer, a ghost, a teammate 40
tiles away and a host-side adventurer in the zone. (Note: a saved body's own
`group` and the world's team list can disagree in a hand-made team; the box reads
the list, the `mate` flag reads the body, in GDScript and here alike.)

**The viewer's own body (private part)** stays GDScript's: it is built by
`to_sparse` of the player's body (mana, xp, gold, inventory, bank, hotbar,
quests, bestiary... live in the Cold record and GDScript objects, in many types)
and handed to the native builder as a finished block; `fields_from_block`
(`engine/src/body_block.cpp`) splits it by walking Wire's Variant encoding, so it
travels in the same section as a delta against the last one sent (a quiet player
costs a few bytes). `tools/section_check.gd` includes it: 16 steps, 4,872 bytes,
all equal. Cost left in GDScript per player per tick is `to_sparse(me)` plus
`Wire2.block` (about 90 us); a changed-flag per player (the Engine's per-body
version, once it covers the cold record) lets even that be skipped on quiet ticks.


## 18. S8 design: zone caps, copies and time dilation (2026-12-04, Server line; for the owner's choice, nothing built)

Three valves, in the order they act: **a cap** (stops the problem coming in),
**copies** (give the crowd more room), **time dilation** (survives what got in).
The owner chooses the five things in 18.6; the rest follows from numbers.

### 18.1 The numbers that drive the cap [M = bench, E = extrapolated]

Budget: one tick is 50 ms; the world's own step is 2 to 10 ms and intents 2 to 9 ms
at 25 to 55 players, so about **40 ms** is left for snapshots on one core. Costs
after P1, S3 (10 Hz send) and S4 (interest box), `tools/snapshot_bench.gd`:

| players in one zone | ms a tick, send every tick [M] | at 10 Hz (half send each tick) [E] | fits 40 ms? |
|---|---:|---:|---|
| 55 in a plaza | 34 | about 17 | yes |
| 200 in a plaza | 230 | about 115 | no, 3x |
| 200 spread over a big zone (scaled from the 1,000 row) | about 65 [E] | about 33 [E] | yes |
| 1,000 spread (whole server) | 323 | about 165 | no, 4x: needs S5/S7 |

So on one core today: **about 100 players in a crowd** (a plaza, a town, an event),
**about 300 spread**. The native builder (S5, E9) is expected to take a crowded
pair from 18 to 25 us to about 0.2 us, which moves the crowd cap to **about 400**
and the spread one past the 1,000 the owner wants; until E9, the cap is what
keeps a city event from missing the tick for the whole server.

### 18.2 The cap

A per-zone limit on **players** (creatures and adventurers do not count; they
are cheap and bounded by the map). Default 100, towns 150, a number per zone in
`content/` (`player_cap`), raised after E9 by measurement, not by hope. The
count is read at the two places a player enters a zone: **login** and **an exit
tile**. When the zone is full:

- *At an exit:* the move is refused like a blocked tile and the player is told
  once: "The way to Thornhold is crowded. Try again in a moment." No queue, no
  loss: they stand where they were.
- *At login:* the character is placed in a **copy** of their zone if it has one
  (18.3), else in the nearest zone with room that is not a danger to them, with
  the same message; never refused outright (a full server is the only refusal,
  `max_connections`, "server busy").
- Teammates, mail and quest turn-ins do not bypass it (one rule, no exceptions
  to test); a character already inside is never removed to make room.

### 18.3 Copies

A copy is a second **Zone record from the same map** with its own bodies, ground,
dice (SV3 gives every zone its own) and clock: "Thornhold (2)". Players meet
only those in their copy. Which zones may have copies is a choice (18.6): **towns
and hubs yes**; lairs, bosses and anything the world's story needs once (the
event's caravan, a named boss's respawn clock, the economy's one market) **no**.
Rules: a copy is opened when the original is full and closed when empty for a
minute; its creatures and townsfolk are repopulated fresh, never saved (only
characters are saved: their zone name loses the copy number, and login puts
them in whichever copy has room); a party member can ask "join" to enter a
friend's copy if it has room; chat's zone channel is per copy, the friends list
shows "Thornhold (2)". A copy costs the memory of one zone's bodies and, once
threads exist (S7, E10), is the natural unit to put on another core: this is
what lets a 1,000-player event run on 4 cores rather than 1.

### 18.4 Time dilation

When a zone's own step plus its viewers' snapshots exceed its share of the tick
(its smoothed cost over the last 20 steps above 60% of 50 ms), the zone **steps
less often**: every 2nd tick (10 Hz), then every 3rd, at most every 4th (5 Hz),
and back when it falls under 30% (the gap stops it flapping). The rest of the
server keeps 20 Hz. What the players see: monsters and townsfolk react later,
spells and blows land on the zone's step instead of the tick (a player's own
cooldowns stay on the tick clock, so fights are not slower, only coarser), their
own steps are taken on the next step (up to 150 ms later at 4x), and a line in
the console: "The area is crowded; things move slowly." Movement stays smooth
because snapshots carry the previous position and the client interpolates.

**How it meets the zone clock** (`sim/world.gd` `_step_zone`,
`engine/include/engine/zoneclock.h`, the Engine line's port): each zone already
has its own step count, the tick it last ran, `zone_step` (how many ticks one
step covers) and `decision_steps`; far zones already run every 4th tick and
catch up by the rules of SPEED S2/S5: "ready at" times stay on the tick, per-second
work happens once per boundary crossed, a body ready at tick 101 and acted at 104
is not charged the 3 ticks. A dilated zone is the same thing with a factor that is
**chosen by load instead of by distance**: it needs one more input to
`zoneclock::step` and `order` (a `slow` factor beside `tier`), which is the Engine
line's file: I will ask for it when this is approved, not before.

**Determinism.** Today a run is a pure function of the inputs per tick, and every
zone has its own dice, so zones do not disturb each other's rolls. Dilation makes the
schedule depend on how fast the machine is, which breaks "same inputs, same
world" unless the schedule is itself recorded: each change of a zone's factor is
**logged as an input** (`zone, tick, factor`, in the same recorder stream that
already carries each zone's `steps/last/tier`), so a recording replays with the
very schedule it ran, in GDScript and C++ alike. Tests, recordings and the native
proofs (replays, shadows) run with dilation **off** unless a test scripts a factor.
Bounds that keep it fair: never above 4, never on a zone the player is not in
(far zones are already slow), and a cap on how long a zone may stay dilated
(10 minutes, then it refuses entrants like a full zone and the log says why).

### 18.5 What gets built, in order, once approved (1 week)

1. The cap and the exit/login messages, with a test (a full zone refuses at the
   exit and at login, 5 min). 2. Zone load measurement (EMA of step plus snapshot
   cost per zone, shown by `stats`). 3. Dilation behind a setting, with the
   recorded factor, and the Engine line's `slow` input; test: a dilated zone gives
   the same fight outcomes within 3 points over 200 duels (SPEED S2's test) and
   the replay of its own recording matches. 4. Copies for the zones the owner
   names. 5. A load test with 200 bots in one zone through each valve.

### 18.6 For the owner

1. **The caps**: 100 a zone, 150 for towns, until E9 (then measure again)?
2. **Which zones may have copies**: towns and hubs only?
3. **A full zone**: refuse the exit with a message (my recommendation) or queue?
4. **Login into a full zone**: put them in a copy, else the nearest zone with room?
5. **Dilation**: accept monsters and townsfolk reacting up to 4x slower in a
   crowded zone, instead of everyone's lag, with the message above?
