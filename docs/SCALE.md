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


## 18. Crowds without caps (2026-12-04, Server line; replaces the first S8 design: caps, copies)

The owner's rules (DECISIONS 670c0bab, 28bdf998): **no per-place population caps and no
copies**; a crowd of any size may stand in one place. The server survives it by making
a crowd cheap, then by giving each player a budget, then by shedding the least
important work in steps, and only last by slowing time. The numbers in 18.1 are the
ones the old design used; they say how big the gap is, not where to cap.

### 18.1 The gap [M = bench, E = extrapolated]

One tick is 50 ms; the world's step and intents take 4 to 19 ms at 25 to 55 players,
so about **40 ms** is left for snapshots on one core. After P1, S3 (10 Hz send) and S4
(interest box), `tools/snapshot_bench.gd`:

| players in one zone | ms a tick, send every tick [M] | at 10 Hz [E] | fits 40 ms? |
|---|---:|---:|---|
| 55 in a plaza | 34 | about 17 | yes |
| 200 in a plaza | 230 | about 115 | no, 3x |
| 200 spread over a big zone | about 65 [E] | about 33 [E] | yes |
| 1,000 spread (whole server) | 323 | about 165 | no, 4x |

A crowd costs by pairs (each viewer sees each other body), so 200 in a plaza is
200 x 200 = 40,000 pairs a send. One core today: about **100 in a crowd, 300 spread**.
The goal for the one-machine milestone is **1,000 to 2,000 players, crowds included**.

### 18.2 Level 0: make the crowd cheap (no behaviour changes)

In the order they pay, each with its own proof tool and no change to what a player sees:

1. **S5 native builder** (E9): per pair 18 to 25 us to about 0.2 us (measured in the
   slices, SCALE 17). A 200 plaza: 230 ms to about 10 ms. This alone moves "a crowd"
   from 100 to about 1,000 on one core.
2. **Shared work per zone, not per viewer** (already done for bodies: the blocks and
   deltas of wire v2, SCALE 15, are made once and copied to every viewer). The same for
   loot, sounds and effects: one encoded section per zone per tick, then a per-viewer
   filter. Cost per viewer becomes the filter plus one copy.
3. **S7 threads** (E10): snapshots for different viewers are independent reads of one
   finished tick, so they are built on all cores from a read-only view and sent in a
   fixed order. **One crowded zone is split by viewers**, not by zone: 8 cores build 8
   shares of the same plaza's per-player updates. This is the piece that makes a single
   hot zone scale with cores, and why it is not just "one zone, one thread".
4. **Send fewer bytes**: the 10 Hz send (S3) is the default; a delta against the last
   acknowledged snapshot and the v2 field bitsets keep the plaza's idle bodies at
   about a byte each.

### 18.3 Level 1: a per-player budget, priority by distance (nothing hidden)

When a viewer's share of the tick is over budget, the server does not remove anyone from
their view. It sends some of them **less often**. Per viewer, each body in view has a
priority class and a send period (in sends; at 10 Hz one send is 100 ms):

| class | who | period |
|---|---|---:|
| 0 | the viewer's attackers, whoever they attack, their target, anyone in their party fighting | every send |
| 1 | bodies within 6 tiles, and enemies of the viewer's side | every send |
| 2 | 7 to 12 tiles | every 2nd |
| 3 | beyond 12 tiles, inside the interest box | every 3rd to 4th |

Bodies that did not change cost nothing either way; the period only matters for ones in
motion. A body sent late carries its latest state (a delta against what that viewer
last had), and the client keeps interpolating, so a far body in a crowd moves in 200 to
400 ms steps instead of 100. Hit points, deaths and spell effects of a body are
**never** held back (class 0 behaviour applies to any body whose combat state changed).
The budget is measured in microseconds spent building one viewer's update (EMA, shown
by `stats`), with a per-tick total ceiling; classes 2 and 3 stretch first, class 1 only
beyond the last overload step below. Nothing is hidden: the interest box (S4) is the only
thing that removes a body, as it does now.

### 18.4 Level 2: the overload ladder

If level 1 is not enough the server sheds work in the order that costs players least,
**one step at a time, with a hysteresis (up above 85% of the tick for 2 seconds, down
below 60% for 10)**, and says so in `stats` and the log, not to the players:

| step | what is reduced | what a player may notice |
|---|---|---|
| 1 | ambient AI: townsfolk, adventurers and creatures far from any player decide every 2nd to 4th step | far crowds of NPCs move more coarsely (the zone clock already has tiers for this) |
| 2 | far pathfinding: searches budget per tick lowered (`searches_left`), long paths queued | far NPCs and mounts take a moment longer to start a long walk |
| 3 | environment: ground items' decay, plant growth, weather and light work moved to every 10th tick | none in a minute of play |
| 4 | far replication: class 3 bodies every 6th send; sounds and effects beyond the interest box dropped | far bodies jump |

**Each step's change is logged as an input (made concrete in 18.12)** (`step, tick, level`) in the recorder
stream that already carries each zone's `steps/last/tier`, so a recording replays with
the very schedule it ran, in GDScript and C++ alike (same rule as 18.5). Tests, replays and
the native proofs run with the ladder at 0 unless a test scripts a level.

### 18.5 Last: time dilation, as an emergency only

If step 4 of the ladder still leaves a zone over budget, the zone steps every 2nd tick
(10 Hz), then every 3rd, at most every 4th (5 Hz) and back at 30%, while the rest keeps
20 Hz. The zone's clock already works this way for distance (`_step_zone`,
`engine/include/engine/zoneclock.h`: "ready at" times stay on the tick, per-second work
happens once per boundary); a dilated zone is the same thing with a factor chosen by load,
which needs one more input beside `tier` (a `slow` factor). That is the Engine line's file:
I ask for it only when the ladder is built and measured to be reached. Players see the
console line "The area is crowded; things move slowly." Dilation is logged as an input
like the ladder (`zone, tick, factor`) so replays match, is never above 4, and there is
no cap on how long it may last: that would be a cap by another name. It is expected to
stay unreached once S5 and S7 are in.

### 18.6 The whole-server limit and the login queue

The only refusal is the machine's: `max_connections` (default 64 today; set from the
benchmark of 18.8) and, past it, a **login queue**: instead of "server busy" the screen
shows "Waiting for a place: N ahead" and the connection holds its position (a number
sent every few seconds); a queued connection costs a socket and no tick time. A connected
player who goes idle is not queued out (that would be a cap on play). Entering a zone is
never refused: a gate always works, however many are on the other side.

**Built (2026-12-04).** `NetServer`: a connection that arrives when `conns.size() >= max_connections` joins `waiting_room` (first
come, first served) instead of being refused; it is told `Wire.QUEUE {ahead, total}` when its socket opens and every
`QUEUE_EVERY` (60 ticks, 3 s); what it sent (its HELLO) stays in its socket until it has a place, then it goes into `conns` and
HELLO_OK ends the wait. A waiting connection is not in `conns` (no idle kick, no per-tick work beyond its socket poll and the
small packet every 3 s), and one that closes leaves the line. Only past `max_queue` (4,096) is it told "full" as before. Admin
`status` and the log line show "N waiting for a place". Client side: `NetLink.queue_ahead` (-1 when not waiting) and
`queue_total` are set from the message; **the screen text "Waiting for a place: N ahead" is the Client line's** (view/online.gd).
Test `test_net_login_queue` (max_connections 2, five clients: places 0, 1, 2; one leaves and the first goes in; one gives up
and the next moves up; not kicked as idle).

### 18.7 What is built, in order

1. **Level 0** is the E9/E10 work already planned (S5 native producer swap-in, S7 threads),
   plus the shared-per-zone loot/sound/effect sections (new, with a test that every
   viewer's decoded snapshot equals the unshared one's).
2. **Measurement**: per-viewer build cost and per-zone step cost as EMAs in `stats`, with a
   `stats crowd` line (top zones by viewers, p50/p99 build). Needed before any ladder step.
3. **Level 1** (priority classes and periods; built, 18.9) with `snapshot_bench` showing the plaza row
   per class mix, and the robot reading that a class 0 body is never late.
4. **Level 2** step by step, each behind a setting (off in tests), each with its logged input
   and a replay test (a recording with a level change replays to equal state).
5. **Login queue**, then the dilation fallback last.
6. **Progressive load tests** (`tools/load_test.sh`, bots in one place): 200, 500, 1,000,
   2,000 players, recording tick p99 and which ladder step they reached; the target is
   claimed only for the row that passed.

#### 18.7b Level 0 rest built: events encoded once (2026-12-04)

Of the three shared things, two were already shared: the loot (`_ground_frozen`: one copy per zone per tick, the same object
while unchanged, so the diff is an identity test) and the effects on bodies (inside the shared body blocks). What was still
made once per viewer is the **event list** (sounds, hits, effects, texts): the same dictionaries sat in every viewer's inbox and
each viewer's packet encoded them again. `LocalLink.take_events_raw(cache)` now hands the server each event as `Wire.Raw`
bytes made once per tick (keyed by content; an event naming the viewer, with `target_id`, `source_id` or `mine_id`, has up to 8
readings, each made once). The packet is byte for byte the one it was (`Wire.Raw` writes the bytes `_write` would), so no
client change. Test `test_events_encoded_once`: every viewer's packet equals the unshared one's and decodes to its own events.

Bench (`BENCH_N=200 BENCH_SPREAD=30 BENCH_MOVE=1 BENCH_EVENTS=30 BENCH_MODES=v2+budget,v2+budget+raw`, ms for all 200 viewers,
walking plaza, 30 events a tick every viewer hears): encode 95 -> 18 ms, tick **273 -> 186 ms**, 5,449 bytes a snapshot both.
With no events the two are the same (175 against 177): nothing is lost when it is quiet.

#### 18.7c Load rows (2026-12-04, M2 Pro with 10 cores shared with other lines, GDScript producer, v2 + budget, native library on)

`LOAD_STAY=1 SECONDS_EACH=45 LOAD_BURST=0 tools/load_test.sh 200 500 1000` (bots in thornhold, 100 a process, 20 Hz sim, 10 Hz sends):

| players | tick p50 | tick p99 | max | snapshots a tick | row |
|---:|---:|---:|---:|---:|---|
| 200 | 152 ms | 214 ms | 231 ms | 126 ms (build 49, diff 60, state 9) | **FAIL** (p99 over one tick, 50 ms; 142 ticks dropped) |
| 500 | n/a | n/a | n/a | n/a | **FAIL**: setup did not finish (95 to 97 of each 100 bots in after 240 s: the server was already past its tick) |
| 1,000 | n/a | n/a | n/a | n/a | **FAIL**: setup did not finish (55 to 69 of each 100) |

Nothing is claimed: no row passes. The 200 row says the snapshot phase is the whole cost (126 of 152 ms; world step 4.7 ms) on the
GDScript producer, as the plaza bench said (186 ms for 200 walking); the native producer (E9) and the pool (S7) are what move it.
The machine was shared (load average 10 to 14), so the absolute numbers are pessimistic, but not by a factor of three.

#### 18.7d Before E9: the snapshot phase cut (2026-12-04, same bytes)

Snapshot bench, 200 walking plaza, v2 + budget, ms for all 200 viewers (`phase_check` 2,400 packets, 7,084,890 bytes, 0 differ,
0 leaks, before and after every step):

| step | build | section | whole tick |
|---|---:|---:|---:|
| before | 61 | 78 | 173 |
| `Wire2.section`: the relation change and the delta of an old/new pair made once per pair of shared objects; flags read only for changed bodies | 55 | 35 | 123 |
| build: one relation answer per body per viewer class (side, side-group, team, a character) per zone per tick | 46 | 35 | 117 |

**-32% in the bench.** The load row cannot show it cleanly: the machine was at load average 10 to 12 and the world step itself
doubled (4.7 -> 9.6 ms) between runs, so the 200 row (p50 131 ms, p99 301 ms, FAIL) is only a floor. What is left in the build, per tick:
the viewer's own private body (7 ms), the interest box scan (11 ms), a sparse dictionary made per body per tick (14 ms) and the per-viewer loop.
Native section builder (S5) against saved rows: `tools/section_check.gd` 16 steps all equal, no private field in any other body;
percept shadow 0 differ; body blocks 58 equal. It is not switched on: it waits for E9 (rows live in C++), the Godot class,
and the shared-block cache with a per-body version that the memos above stand in for in GDScript.

#### 18.7e S5 pieces that do not wait for E9 (2026-12-04)

- **Shared blocks with a per-body version** (`engine/snapshot.h` `SharedBlocks`): the fields of a body are made once a tick per zone, for
  every viewer, and carry `ver`, the tick they last changed (equal to last tick's, the version is kept). A section skips a body
  whose version is the one the viewer holds without comparing values; the relation flags are still checked. Before this each viewer made
  the fields of every body it was shown.
- **The Godot class** `ArgentaoSnapshot` (`native/src/argentao_snapshot.cpp`): `load(root, save_json)`, `section(viewer, base_tick, own_block)`,
  `forget_before`, `forget`, `tick`, `stats`. It keeps per viewer what it built per tick (the server's acked history) and the
  outer-box memory. Rows come from a save today; from E9 `load` becomes a bind to the live world.
- **`--native-snap`** (off by default): without the native library the server refuses to start and says why; with it the server holds
  the class (`NetServer.native_snap`) and logs that it sends with the GDScript builder until E9. **Switching on at E9 is then:** the
  world's rows live, `NetServer._send_snapshot` taking `native_snap.section(...)` in place of `Wire2.section` when the flag is set
  (with the send budget's held bodies handed in as the bodies not to refresh, which the per-body version makes a lookup).
- Proof (`tools/section_check.gd`, 16 saved steps): the class's bytes for the viewer equal the standalone builder's (which compares
  values; 328 versions kept, so the skip is exercised) and equal GDScript's decoded bodies; a second viewer on the same instance, sharing the
  zone's fields, gets the very bytes it gets alone; no private part in any other body. `phase_check` 7,084,890 bytes, 0 differ, 0 leaks.
  Tests: `test_native_snap_flag`.
- **The send budget's held bodies in the class** (2026-12-04): `section(viewer, base_tick, own_block, held)`: `held` is a list of ids; each
  is sent as the viewer already has it (fields and version from its base), so it makes no delta, and the history keeps what the client
  believes; flags stay current; an id not in the base goes full. Proof (`section_check` `_held_check`): a viewer told to hold every other body
  for 13 steps (70 held bodies) keeps each as it was, every other body equals an unheld viewer's, and at the last step it has caught up
  exactly. **What E9 still has to add for the budget:** the decision "only its motion changed" cannot be made from `ver` alone. It needs a
  second version per body, `mver`, the tick a non-motion field last changed (`Wire2.MOTION` is the list of motion fields), so the budget
  runs in C++ over the rows (near 6 / mid 12 / far rings and the send counter, as `SendBudget.apply`) and hands its held ids to this
  call; GDScript's `SendBudget` stays the reference and its byte-for-byte proof. Also E9's: the own block from the live row and the bind
  replacing `load`. Until then `NetServer._send_snapshot` keeps the GDScript builder (no flag flips it).
- **The per-body sparse dictionary in GDScript** (`LocalLink._sparse_other`): a body as nobody in particular sees it is made directly (no
  `Body` object, no walk over all its 90 fields, private ones left out), once per body per tick per zone. Same fields, same bytes
  (`test_sparse_body_direct`: the block of each equals the generic path's for creatures, townsfolk, adventurers, players, ghosts,
  hurt, mounted; `phase_check` 7,084,890 bytes, 0 differ). Per body, same machine and moment: about 20 to 25 us against 120 to 170 us (the
  machine was loaded; quiet it was 41 us for the old path), so roughly 5 times cheaper; it was 14 of the 46 ms of the build at 200.

### 18.12 Level 2 and dilation: the inputs, where they sit, how they are logged and replayed (design, nothing built; 2026-12-04)

Server line, for agreement with the Engine line (section 18.12.7 lists the questions to it). **No sim code until the owner and the
coordinator have read this.** It makes 18.4 and 18.5 concrete; where it differs from them it says so.

**18.12.1 Two ladders, not one.** 18.4 has one list of four steps. The measurements say the overload comes in two kinds that need
different steps: at 200 in a plaza the world step is 5 to 10 ms and the snapshots 100 to 126 ms (18.7c), while a world of many
zones with few players is the other way round. Shedding AI (18.4 steps 1 to 3) does almost nothing for the plaza; thinning
replication (step 4) does nothing for a world that is slow to step. So the controller (Server line, `server/ladder.gd`) reads the
two phases separately (`World.zone_us` total against the snapshot phase's time, both already measured) and climbs the ladder of
the phase that is over:

| ladder | steps | touches the sim? |
|---|---|---|
| **R** (replication; server only) | R1 class 3 bodies every 6th send; R2 sounds and effects beyond the interest box dropped; R3 a dilated zone is sent only on the ticks it stepped (18.12.5) | no: nothing to replay |
| **A** (ambient sim) | A1 ambient AI thinned; A2 far searches capped; A3 environment work on a longer period | yes: inputs below |
| **D** (dilation, the last resort) | one zone steps every 2nd, 3rd, 4th tick | yes: input below |

Hysteresis as 18.4: up above 85% of the tick for 2 s, down below 60% for 10 s, one step at a time, per ladder. D is entered only
when R and A are both at their top and the tick is still over; it is left first.

**18.12.2 The sim inputs.** The sim never measures time. Four small integers arrive per zone step, decided outside it:

| input | values | where it acts |
|---|---|---|
| `tier` (exists) | 0 near, 1 far, 2 outline | zone order, `zone_step` |
| `amb` (A1, A3) | 1 normal; 2 at A1; 4 at A3 | `decision_steps` of a zone **with no player** becomes `max(1, DECISION_TICKS * 2 * amb / zone_step)` (today `* 2 / zone_step`) |
| `scap` (A2) | 8 normal (`Steer.SEARCHES_PER_TICK`); 2 from A2 | `searches_left` at the top of `_step_zone`, zones with no player only |
| `envp` (A3) | 1 normal; 10 from A3 (seconds) | the once-a-second environment work, which is the **ground sweep only** (`_sweep_ground`; `_respawn_due` is driven by its due list every step, not per second, so it is not environment) runs when a boundary of `TPS * envp` ticks was crossed since the zone last ran it (a new zone field `env_last`, saved with `last`), as `seconds` is worked out now |
| `slow` (D) | 1; 2, 3 or 4 for one zone | the zone steps only on ticks where `(tick + i) % slow == 0`, `i` its place in `_far_order`; its `zone_step` becomes `max(tier step, slow)` |

A zone with a player is **never** touched by A1 to A3 (a player must always see the full AI near them), and D leaves the players'
own rules alone except the step rate. A zone in outline (tier 2) ignores all four (it runs by `due`). A level is a table
(`Data.LADDER`: level -> {amb, scap, envp}), so the C++ port holds the same table and checks it against the recording's constants
line (`zclock|k` grows `ladder_k`, as `far_every` and `decision_ticks` are checked today).

**18.12.3 Where they sit in the zone step.** GDScript, `World._step_zone` (`sim/world.gd`): `searches_left = scap` replaces the
constant on its first line; `_zone_decision_steps = decision_steps()` reads `amb`; `_zone_step` is worked out with `slow`; the
second-tick block uses `env_seconds` (boundaries of `TPS*envp`) for `_sweep_ground` while `seconds` keeps driving upkeep and effects.
`_zone_order_rules` skips a zone whose `slow` says it does not step this tick, exactly as it skips a far zone today. C++,
`engine::zoneclock`: `StepIn` gains `amb, scap, envp, slow, env_last`; `StepOut` gains `searches, env_n` and its existing
`decision_steps` and `zone_step` use them; `OrderIn` gains the `slow` list. Nothing else in the zone step reads them: a body
that decides, searches or sweeps asks the zone's own numbers, as it asks `ztick` today.

**18.12.4 How the recorder logs them.** The ladder level and the slows are **inputs**, written when they change (and once at the
start of a recording), not measurements:
`ladder|<tick>|<level>` and `dilate|<tick>|<zone>|<slow>`; the existing `zclock` line carries the four values in its inputs and
`searches`, `env_n` in its outputs, so the C++ replay checks the arithmetic every 16th tick like the rest. A recording with no such
lines is level 0 and slow 1 everywhere: **every existing recording, `same_world` baseline and test is unchanged by construction.**
The setter is one function, `World.set_ladder(level, slows)`, called by the server's controller at the top of a tick (never inside
a zone step); the recorder logs from it; a replay harness calls the same function from the lines.

**18.12.5 Dilation, in more detail.** Time inside a zone is "ready at tick N" for cooldowns and effects and per-boundary for the
second work, so a zone that steps every k-th tick loses nothing but resolution: a blow ready at tick 7 lands at the step at tick 8.
Things the design settles:
- *Players in a dilated zone.* Their intents must not run ahead of the world: a player acting every tick against a monster acting
  every 3rd is a free advantage. So a dilated zone's intents are applied **at its step** (`LocalLink.flush` for its players moves to
  the top of that zone's step; the delay is at most `slow - 1` ticks, 150 ms at 4). Same rule as the S9 per-zone message queue
  (SCALE 19), so it costs nothing later. Open question 3 below.
- *Sends.* A zone's state changes only at its steps, so **its viewers are sent only on the ticks it stepped** (R3): a zone at
  slow 2 halves its snapshot cost too, which is what a sim-bound crowd needs most. Their acks and history work per sent tick as today.
- *Messages to the player:* the console line "The area is crowded; things move slowly." when it begins, one when it ends.
- *No cap on its length* (as 18.5), never above 4, back down at 30% of the tick.

**18.12.6 The replay tests** (nothing in them runs a ladder unless the test scripts one):
1. `test_ladder_replay` (GDScript): world A runs 1,200 ticks of the bench scene with a scripted profile (levels 0, 1, 2, 3, 0 and one zone slowed 2 then 3 then 1) with the recorder on;
   world B, same seed, is driven only by the `ladder` and `dilate` lines A wrote; their body dumps are equal at every 20th tick.
2. `test_ladder_zero_is_unchanged`: the same 1,200 ticks at level 0 against a world that never calls `set_ladder`: dumps equal at every tick.
3. `test_ladder_save_load`: save at tick 600 mid-profile, load, feed the rest of the schedule: equal to the run that did not stop (`env_last` is in the save).
4. `test_dilation_players_wait`: a player's move queued in a slow-3 zone is applied at the zone's step, not before; the monster's blow lands on its step; nothing is lost or doubled across 300 ticks; cooldown counts as ticks.
5. `test_ladder_controller` (server): a synthetic load trace goes up after 2 s above 85%, down after 10 s below 60%, one step at a time, per ladder, and every change is logged; dilation is entered only with R and A at the top.
6. Engine side: `replay` over the zclock lines of a recording made with ladder levels 1 to 3 and a slowed zone: 0 differ (the arithmetic), and the C++ `zone_shadow` run with the same schedule against the GDScript world: 0 differ.
7. A bounded-effect check at each level over 2,000 ticks: no body lost or duplicated, every hit point within bounds, no player's state touched by A1 to A3.

**18.12.7 For the Engine line (answers wanted; where they disagree the doc changes).**
1. Is `slow` the same mechanism as the far `zone_step` in `zoneclock::order` (a place in `far_order`, `(tick + i) % k`), so the C++ change is one more input and a `max`? Or does `last`/`steps` need more?
2. `env_last` as a zone field in the save (and the C++ `Zone`), with the environment work in C++ keyed to boundaries of `TPS * envp`: which functions are the environment work in the port today (ground sweep, respawn sweep, anything else)?
3. Intents of a dilated zone applied at its step: does the C++ zone step have an inbox for the player's intents yet (E8), or is it still `flush` before the tick?
4. The ladder table in the constants line (`ladder_k`): format and where C++ keeps it.
5. Do `scap` and `amb` change any dice draw count (a skipped decision draws nothing)? I assume the replay is by schedule so it does not matter, but the shadow's dice comparison must run with the same schedule.
6. Does the shadow (`zone_shadow`) run a zone alone: if so the slow input is just a step it does not run.

**18.12.7b Agreed with the Engine line (2026-12-04, from their reading of the C++).**
1. `slow` is the same mechanism as the far skip in `zoneclock::order`: one more per-zone input in `OrderIn`, the skip becomes `% max(tier step, slow)` and `zone_step = max(...)`; `steps`/`last` need nothing more. The far skip applies to tier 1 only today, so **a skip test is added for tier 0** (a near zone never skips now). Tier 2 ignores it.
2. Environment work in C++ is `ground::sweep(z, tick)` on `clock.second_tick` (zone_step.cpp); `respawn_due` runs every step and stays as it is; upkeep and effects stay on `seconds`. `env_last` is a `Zone` field, saved, and in `StepIn`/`StepOut` so the replay checks it.
3. No intent inbox in C++ yet (players are still a stop by name; E8). Applying a dilated zone's intents at its step costs nothing there and is the shape E8 will have: intents queued per zone, drained at the top of that zone's step. Agreed.
4. The constants line is flat named ints: **`ladder_amb_1..3`, `ladder_scap_1..3`, `ladder_envp_1..3`** (level 1 to 3), added to `zoneclock::Consts` and checked by `check_consts` with the others.
5. `amb` and `scap` change no dice draw by themselves (a decision that does not run draws nothing; a refused search changes `path_fails`/`path_wait`, not dice). The zone's dice are its own stream, so a thinned schedule moves the stream: the schedule must be an input, as designed. In C++ `rt.searches_left = steer::SEARCHES_PER_TICK` becomes `scap`.
6. `zone_shadow` runs one zone alone with `run <ticks>`; a slow zone is a shorter run list. The Engine line drives it with `LADDER=level@tick,...` and `SLOW=zone@tick,...` once GDScript has `set_ladder`.
The integer-division order of `decision_steps` (`DECISION_TICKS * 2 * amb / zone_step`, one expression) is copied exactly in C++. No disagreement of substance.

**18.12.8 Where this differs from 18.4 and 18.5.** (a) Two ladders by phase instead of one list, with the reason in 18.12.1. (b) Step 4's replication parts are
server-only and need no replay input. (c) Dilation also thins the sends of that zone, and a dilated zone's intents wait for its step.
(d) Environment work is by boundary of `envp` seconds, not "every 10th tick", so it keeps the zone clock's rule of one catch-up per boundary.

### 18.8 Open for the owner

- The classes' distances and periods in 18.3 are my first values; they are
  tuning, to be set by looking at the plaza in the game, not decisions.
- Nothing else waits on the owner: caps, copies and zone refusals are gone.

### 18.9 Level 1 built: the send budget (2026-12-04)

`server/send_budget.gd`, **on by default** since the Client line judged far walkers (jitter 0.52 against 0.23 without
the budget and 1.63 before their held-walker fix); `--budget 0` restores the old behaviour. On the viewer's own state, before the diff, a body that is only **walking**
(fields `pos`, `prev_pos`, `heading`, `moved_tick`, `activity`, `cooldown`) and is far is replaced by
the version the client already holds (the acked history state), so the diff and the v2 section
skip it and the history stays what the client believes. Rules as in 18.3: within 6 tiles full
rate; 7 to 12 every 2nd send; beyond every 4th; always at full rate the viewer's target, anyone
targeting the viewer, enemies, party members, hostile ones within 12; a body that is new is sent
at once, a gone one is removed at once, and **any** change other than walking (hit points, death,
effects, equipment, side, group, relations) sends it at once. Only acts with more than 40 bodies in
view (`min_bodies`; below that everything is full rate). A held body is at most 4 sends late
(400 ms at 10 Hz). `stats prof` shows how many were held a tick. Test: `test_send_budget`
(`tests/test_net.gd`: the rule on 60 bodies, and through a real server: a walker 20 tiles away is seen
late by at most 5 tiles, nothing resyncs).

Bench (`BENCH_N=200 BENCH_SPREAD=30 BENCH_MOVE=1 BENCH_MODES=v2,v2+budget tools/snapshot_bench.gd`,
200 players in a 61x61 plaza, all walking, pure GDScript, send every tick, ms for all 200 viewers):

| mode | ms/tick | v2 section | bytes a snapshot | bodies held a send |
|---|---:|---:|---:|---:|
| v2 | 573 | 434 | 3,161 | 0 |
| v2 + budget | 454 | 239 | 1,973 | 30 of 64 |

So **-21% time and -38% bytes** on this crowd even in GDScript, with the budget's own pass included.
The section is still 2 ms a viewer here: what the native builder (S5, E9) removes. Not yet measured
with real clients: how the far walkers look at 10 Hz with a 4-send hold (the Client line's
interpolation covers 100 ms; 400 ms steps may need it to extend), which is why it stays off by default.

### 18.10 S7 design: the snapshot phase on the pool (for E10; not built)

Today one loop on the main thread does, per viewer: build the view, state, diff, section, send
(`NetServer._send_snapshot`). The shape that lets it use every core, **including all of them on one
crowded zone**:

**Three phases per tick, world not stepping during them** (so the world is a read-only view):
1. *Prepare* (main thread, once per zone that has viewers): the per-zone products every viewer
   shares: the changed-body list against last tick, each changed body's block and its
   tick-to-tick delta (SCALE 15), the cell index for `visible_to`, ground/sound/effect sections.
   These are immutable once made.
2. *Build* (the pool, **one task per chunk of 16 to 32 viewers**, any zone): each task takes viewers
   and, for each, reads only: the prepared products, the world rows, and **that viewer's own history**
   (owned by the viewer, so no locking): interest and relation flags, the budget of 18.9, the
   delta against the viewer's acked base (built from the previous-tick delta when the base is one tick
   old, else from the two blocks), the section, and the packet's bytes. A task writes only to its own output
   slots. One zone with 400 viewers is simply 13 to 25 tasks, so a crowd fills all cores; there is no
   "a zone is a thread".
3. *Send* (main thread, in connection order): hand the bytes to the sockets (WebSocketPeer is
   main-thread only), store each viewer's new history entry, run acks and events. The order and the
   bytes do not depend on which thread built what.

**Determinism:** a viewer's bytes are a pure function of (the world at the tick, the viewer's history),
so they are identical for 1 thread and N: this is the proof (`snapshot_check`-style: build the same tick
on 1 and on 8 workers and compare every packet). Nothing here touches the world's rules, dice or recorder.

**Why this needs the native side:** GDScript Dictionaries and objects are not safe to read while
another thread writes, and our build touches thousands of them; the pool work is the C++ builder of
SCALE 17 (Hot/Warm rows, `build_section`, `visible_to`) reading rows that the world is not writing.
Until E9 the GDScript path stays on the main thread, unchanged.

**What E10's pool needs to give** (to ask for when E10's rows are there): a task API taking a function and
a range (`parallel_for(chunk)`) with a join; the world rows frozen between "step end" and "next step
begin" (that is today's order already; pipelining the snapshot phase of tick N with the step of N+1 would
need two copies of the rows, and is only worth it if the build is more than about half a tick); a per-body
version counter (agreed with the Engine line) so phase 1 finds the changed bodies without comparing.

**Expected:** the build is the bulk of a tick in a crowd; with S5's 0.2 us a pair and 8 cores, a
1,000-viewer plaza is about 1,000 x 1,000 x 0.2 us = 200 ms of work, 25 ms on 8 cores [E], so inside the
tick; spread players are far cheaper. These are extrapolations until E10's rows say otherwise.

**Order of work:** (a) the shared per-zone products of phase 1 and a single-thread phase 2 in the same
shape (so the structure is proved first, in GDScript where the cache already exists); (b) the 1-versus-N
equality tool; (c) the pool when E10 has it.

**Status (2026-12-04): (a) and (b) done in GDScript.**
- *Ground and rain marks* are now frozen once per zone per tick (`LocalLink._ground_frozen`) and shared by every
  viewer (`Snapshot.frozen`, so `snapshot_to_state` no longer deep-copies them per viewer); when the box takes every
  pile all viewers get the same dictionary, and when it equals last tick's copy the same object tick after tick (the
  diff is one identity test). Bench, 200 in a plaza with 120 loot piles (`BENCH_LOOT=120`): 207 -> 195 ms/tick, the loot's
  cost per tick (16 ms over the no-loot 191) cut to about 4. Test: `test_frozen_ground_shared`. Loot is small beside the
  body section (about 85 ms) and the relation pass (about 88 ms of "snap"): those are what S5 removes, and the same
  freeze-once rule is how they will be shared between workers.
- *Sounds and effects* are events, not state: the world puts them in each player's own inbox when they happen, so
  the snapshot phase only reads that inbox (`take_events`) and there is nothing to share there; the cost is the world's.
- *The order check* `tools/phase_check.gd`: builds every viewer's wire-v2 packet twice per tick, once in the natural
  order with one shared cache and once shuffled and split in chunks with a cache each (what workers would have), with the
  budget on, and compares the bytes. **It found a real bug on its first run:** `Wire2.section` cached a new body's block
  by id only, so a viewer's own full block, with the private part (bag, gold, skills, hotbar), could be handed to
  every viewer built later in the same tick that saw them as a new body (everyone's first state, a resync, a zone change).
  Fixed: the viewer's own body never enters the cache (`section(..., me_id)`), tests `test_wire2_cache_keeps_private_parts_out`
  (fails without the fix) and `test_wire2_no_private_leak`. Not yet reachable in production: v2 is off in the game client.
  After the fix: 0 of 2,400 packets differ (60 viewers, 40 ticks, chunks of 7) and 0 of 4,800 (120 viewers, chunks of 16).
  This tool is the equality proof for the pool: when threads exist, "N workers" replaces "chunks in turn".

### 18.10b Relation flags once per zone, and the native privacy audit (2026-12-04)

*Relations:* what a body is to a viewer (friend, enemy, mate, ghost friend, ignores) used to be asked of the world
rules pair by pair, 60 bodies a viewer. It is now two halves: what the body brings (alive, side, side-group, team,
ghost, the level from which a creature ignores the viewer), made once per body per tick for the whole zone
(`block["rel"]`), and what the viewer brings, once per viewer; the flags are then a few comparisons
(`LocalLink._relate_fast`). Bench, 200 in a plaza, "snap" (the per-viewer build): **88 -> 64 ms, whole tick
200 -> 172 ms**. `test_relations_once_per_zone` holds it to the pair-by-pair rules over every pair of a zone with
every mix of sides, levels, ghosts, dead bodies, teams and creatures, and `test_wire_snapshot_shared_equals_plain`
still holds. The two halves are also the shape the native builder has (flags from row attributes).

*Native audit (engine/src/snapshot.cpp, body_block.cpp):* the flaw found in GDScript (a block cache keyed by body id
that could carry a viewer's private part) is **not in the native path**: `build_section` has no cache, it encodes
each viewer's own list of `Shown` bodies; `body_fields` writes only the public fields (the private ones are never
set, and a viewer's own body is not in `visible_to`: it is added from GDScript's block per viewer); and the native
section is proved equal to GDScript's public view for every body, so an extra private field would fail it. Held
to the rule explicitly now: `Wire2.PRIVATE` / `Wire2.leaks()` are asserted by `tools/phase_check.gd` (every viewer's
decoded view, GDScript path; it detects the old bug, tried by putting it back) and `tools/section_check.gd` (the
native section), both clean. **The risk to guard when the native producer gets a per-zone shared block cache (E9):**
key it by (body id, public view) and never put the viewer's own body in it, as `Wire2.section(..., me_id)` does.

### 18.10c The section loop skips what did not change (2026-12-04)

The v2 section visited every body of every viewer every send: 7 microseconds a body even when nothing had changed
(a flagged copy per viewer, `plain()` copies, a deep compare, a delta made again for each viewer). Instead of a list
of changed ids handed to the loop, the **identity of the objects now says it**: `LocalLink._sparse_prev` keeps, per
zone and body, last tick's sparse dictionary and its flagged copies, and a body whose dictionary equals last tick's
keeps the old object (one deep compare per body per tick for the whole zone, not per viewer); the flagged copies are one
per combination of flags and shared by every viewer; so for an unchanged body `Wire2.section` meets `is_same(old, new)`
on its first line and goes on. The delta cache now keeps up to 4 (from, to) pairs a body and matches by content, so
viewers whose last state is of different ages (the budget, slow acks) still share. The same information for the native
path is the per-body version the Engine line has agreed to (a row changed since the viewer's base tick), which gives the
same skip without any object identity.

Bench, 200 in the 61x61 plaza, ms a tick for all viewers, pure GDScript (before -> after, section alone in brackets):

| case | before | after |
|---|---:|---:|
| standing still (`v2`) | 189 (88) | **100 (27)** |
| everyone walking every tick (`v2`, BENCH_MOVE=1) | 502 (398) | **181 (106)** |
| walking, send budget on (`v2+budget`) | 384 (216) | **237 (86)** |

The packets are byte for byte the same as before (`phase_check`: 0 of 2,400 and 0 of 4,800 differ, same 2,339,228 bytes;
no private part seen by anyone else). Worth knowing: with the budget on the GDScript path is now about 56 ms a tick
(200 viewers) slower than without it, the cost of its own pass (`SendBudget.apply`, 5 microseconds a changed body); it saves
37% of the bytes (1,982 against 3,169 a snapshot) and the client's work, so it stays on; the native builder does the same pass
over rows at a fraction of that.

*The budget's pass made cheap (2026-12-04).* `SendBudget.apply` compared two dictionaries to see whether a far body only
walked. The kept bodies now carry `nm`, the tick of their last change beyond motion (set once per zone when the body is built, by
comparing with last tick's), and the pass holds a body when `nm` is not after the viewer's base tick, plus five flag checks
for the relation flags; and a body whose turn is now at both rings' periods is skipped before anything else. Walking 200 plaza
(ms a tick, all viewers): budget off 181, budget **on 161** (was 237), same 1,982 bytes a snapshot, packets identical
(`phase_check` 2,339,228 bytes, 0 differ); `test_send_budget_fast_path_equals_comparing` holds the fast path to the comparing one
over a walking crowd with fights and relation changes. The kept bodies are now per world (the id of the world is in the key).

### 18.11 Saves and the tick (2026-12-04, measured with `tools/save_bench.gd`)

Rule (DECISIONS 670c0bab): a save never slows the tick. Two periodic saves run on the tick's thread:

| save | what it does on the tick | 25 players | 200 players |
|---|---|---:|---:|
| character autosave, **before** (all at once every minute) | `player_save` (0.05 ms each) plus one JSON file each (0.6 ms each: stringify, write, flush, rename) | **16 to 20 ms** | **130 to 200 ms** (3 to 4 ticks lost) |
| character autosave, **now** (each character at its own tick of the minute) | the same work, a character or two a tick | worst tick 1.2 ms | worst tick 1.1 ms |
| world save state (`World.save_state`, every 5 minutes; the files are written by a thread) | every changed zone copied into a dictionary | 3 ms (11 changed zones); 21 to 35 ms when all 96 are (the first save, or after a failed write) | the same: the bench's world is the same size, players are not in it |

*Built:* `Play` now gives each logged-in character a slot (the tick of the interval they logged in at, moved on
while that slot holds its share, `online / interval + 1`) and `after_tick` saves only the characters of this
tick's slot: the same data lost at most an interval in a crash, the spike gone. The total work is the same
(about 0.6 ms a character a minute, so 1,000 players are 0.6 ms a tick on average, 6,000 would be the tick's
budget); beyond about 2,000 players the file writes themselves go to a worker with the copy still made on
the tick (the copy is only 0.05 ms a character) - not needed for the one-machine milestone. `save_all`
(shutdown, admin) still writes everyone at once, which is right there.

*Not built, the plan for the world state:* 3 ms typical is fine; the 21 to 35 ms worst case (all zones changed) is
inside the budget but not "never slows". Doing it a zone a tick does not work as it stands: bodies cross gates
between zones (adventurers, creatures that follow), so zones copied on different ticks can hold one body twice or
none. It becomes safe with S9's rules: a zone is saved at its own tick boundary and a body in transit is a queued
message that the save journals (SCALE 19.2, 19.3), and with the per-zone world store (19.5 item 6), which also makes
the files per zone. Until then the world save stays as it is; a server with many zones changed will show it in the
log line "world save: N zones made in X ms".

*Built for 1,000 (2026-12-04, Server line):* measured by work (`tools/save_bench.gd`, `BENCH_N=1000`; times on a loaded machine mean little):
the character autosave is at most **1 character a tick** (13.8 KB a file, 11.5 KB a tick on average, 13.8 MB a minute), worst tick 8.9 ms
on a machine at load 15 (0.65 ms when quiet); the world copy is 96 zones, 3,283 bodies, 2.4 MB of JSON, 23 ms made at once.
The world copy is now **in pieces** (`GameServer.save_world(true)`, the periodic one): when more than 12 zones changed they are copied
8 a tick (12 ticks, about 0.2 MB a tick), using the pieces the offline client already has (`World.save_zone_names / save_one_zone / save_head`).
The consistency rule above holds because the copy is **dropped and made again when a body moved between zones meanwhile**
(`World.zone_moves`; the zones copied so far are marked changed again, so nothing is lost); after 3 such tries it is made at once, as before.
Admin `save` and shutdown still copy at once (shutdown first gives up a copy under way). The files are byte for byte those of the copy
at once when the world stands still (`test_world_save_in_pieces`: also no tick over 8 zones, the drop, the cap of tries, and a given-up copy
leaves every zone changed). The earlier text that said a piecewise copy was unsafe is superseded by this rule.

### 18.13 The intent inbox: how a player's intents reach the zone step (agreed with the Engine line 2026-12-04; E8 and S9 share it)

**Shape.** The world owns the inbox, not the links. `World.queue_intent(pid, name, args)` stores `{seq, pid, name, args}` in `inbox[zone]`
(the player's zone at that moment); `seq` is one counter for the whole world. `World.drain_intents()` applies everything waiting,
**all zones merged by `seq`**, each with the zone in use set to the player's zone at the moment it is applied (an intent that
follows a gate crossing of the same player therefore runs in the new zone: the line says where it ran). The C++ side holds the same
inbox as `engine::Zone::inbox` (`vector<Intent>{seq, pid, name, args}`) and a tick driver that merges by `seq`.

**Order is today's order.** A link's `flush()` puts its queue into the world's inbox and drains at once, so `seq` follows the order
the server flushes its connections (connection order, then each connection's own order); `same_world` is therefore equal. The
drain is at the top of the tick, before `step_begin`. `drain(zone)` (one zone's inbox, at that zone's own step) is the shape S9 and
time dilation (18.12.5) will use; it changes order only between zones, so it needs its own replay check when it is switched on.
The inbox is never saved: it is empty between ticks.

**The line** (recorder family `intent`, written when `Recorder.on`, one per intent, **before** the other lines of the tick):

`intent|tick|seq|pid|zone|name|args-json|res`

- `tick`: the tick the intent applies at the start of (`world.tick + 1`); `seq` strictly increasing world-wide; `pid` the body id;
  `zone` where it was applied.
- `args-json`: a JSON array of the intent's arguments in `LocalLink`'s names and order: ints, strings, and `[x, y]` for a
  `Vector2i`. No floats, no objects.
- `res`: `ok` when the rule call returned true, else a refusal code from this table (the list is kept here for the C++ side to mirror):

| code | meaning |
|---|---|
| `ok` | the rule call accepted it (it returned true; calls that return nothing count as ok) |
| `no` | the rule call refused it (returned false); the player may also get an `info` line (`pickup`: "There is nothing here to pick up."; `talk`: "There is nobody to talk to here.") |
| `gone` | the player is no longer in the world (logged out between queue and drain); nothing was applied |
| `unknown` | the name is not an intent (the server's `Wire.valid_intent` stops these before the inbox; this is for recordings and tests) |

The rules do not say *why* they refused today; if the C++ side wants more codes, `try_*` would have to return them (a change to
the rules, in both languages, then). Until then `no` is the whole refusal vocabulary.

**Intents and arguments** (the names of `GameLink`): `move [dir]`, `attack []`, `shoot [at]`, `throw_item [item, at]`, `cast [spell, at]`,
`use_item [item]`, `gather []`, `pickup []`, `talk []`, `hide []`, `meditate []`, `ride []`, `buy/sell/craft/deposit/withdraw [item]`,
`deposit_gold/withdraw_gold [n]`, `equip/unequip [item]`, `set_hot [slot, kind, id]`, `clear_hot [slot]`, `answer [..]`,
`toggle_safe_mode []`, `accept_invite []`, `leave_team []`, `set_team_hold [..]`, `touch_priest [..]`, `say` (chat: handled by the
server, not the inbox).

**What C++ ports first** (Engine line): `move, attack, shoot, cast, use_item, pickup`; then `gather, hide, throw_item, meditate, ride`.
The rest stay GDScript behind the same call. In C++ an intent not on the ported list is a named stop ("intent X not ported"): a
recording that has one is refused loudly, not skipped.

**Built (GDScript):** `World.queue_intent / drain_intents / apply_intent` (the old `LocalLink._apply` moved there; a link's `flush()` queues and
drains), `Recorder.intent_line`. Proof of "today's order": `tools/same_world_intents.gd` (four players in two zones, seeded random
intents through `LocalLink`s, 1,200 ticks, every body every 100 ticks, 40,980 lines) is byte-identical before and after; `test_intent_inbox`
(merged by seq across zones, line format, `[x,y]`, result codes, `gone`).

**First E8 recording:** `tests/data/e8_intents.rec.gz` (`RECORD_SET=intents`; 24 KB, 1,173 lines): four players in one zone, 160 ticks, 399 intent lines
(move 123 ok/no/gone, attack 50, shoot 80, cast 84, use_item 40, pickup 21, one `unknown`), every ported kind accepted and refused at least once,
a player who leaves (`gone`), and the lines the rules record for those calls (melee, shot, cast, use, damage, targets) after each intent line.
Not in `native_test.sh` until the C++ replay accepts `intent` lines.

**Results to the player** (events, `info` lines) come out of the rule calls in the same order as today; nothing in the inbox changes them.

## 19. S9 design: more than one machine (2026-12-04, Server line; nothing to build yet)

The long-term target is **10,000 human players in one world** (DECISIONS 670c0bab). One
machine gets to 1,000 to 2,000 (18.2); S9 is the next milestone, built after it. This
note says how the server is cut so that it can be, and what in today's code has to change
first. Written from reading `sim/world.gd`, `server/` and SV3.

### 19.1 The unit: a zone, owned whole by one machine

The owner's decision (DECISIONS 28bdf998): areas stay 96x96 joined by gates on their
edges; **no fighting, seeing or targeting across a map edge**. So a zone is a closed unit
for blows, shots, casts, threat and line of sight, and **a machine owns whole zones**.
No cross-machine combat is ever needed. What crosses zones is only: travel through a gate,
chat, teams (groups), trade, friends, events and armies. All of it goes through queues.

```
 players ──► gateway(s) ──► zone servers (own whole zones, one authority each)
                 │                 ▲  │
                 │                 │  ▼  queues (zone ↔ zone, machine ↔ machine)
                 └──► directory (who owns which zone, who is where)
                      accounts / characters / world store (the one durable truth)
```

- **Zone server**: runs the unchanged `World` for the zones it owns (today's server is
  the case of one zone server owning all zones). A zone has one owner at a time.
- **Gateway**: holds the players' WebSockets, the login, the hash jobs and the queue
  (18.6). It speaks wire v1/v2 to the player exactly as today and forwards intents to the
  owning zone server and snapshots back. **A player is never disconnected** when their
  character changes zone or machine: the gateway keeps the socket, and re-routes.
- **Directory**: a small authoritative table zone → machine, player → zone, with the
  moves of 19.3. Static at first (a config file), later a service.
- **Durable state**: accounts, characters, bank, mail, friends lists stay in the one store
  (today: files; later a database). A zone server only reads/writes the characters in its
  zones.

### 19.2 Queues: the one language between zones

SV3 already has the shape: a running zone writes what it does *beyond itself* to its
`outbox` (`hear`, `travel`) and the world applies the outboxes in the order the zones ran
(`_apply_outboxes`). S9 is that, with the outbox crossing a wire. Messages, each with a
**sender zone, a tick, and a sequence number per (sender, receiver) pair**, delivered in
order, applied at a tick boundary:

| message | from → to | notes |
|---|---|---|
| `travel` | zone → zone | a body through a gate: carries the full body (the save record). Two-phase: see 19.3 |
| `hear` | zone → player's zone | chat in a channel the player listens to, a tell, a system line |
| `group` | any → group owner | invite, join, leave, kick, member state for the party panel |
| `trade` | zone ↔ zone | offer, accept, cancel; the swap itself happens at the one place that holds both items |
| `friend` | any → any | add, presence, "where is X" (answer is the zone's name only) |
| `event` | event owner → zones | the world event (the Border, the Relic, the Caravan) start/stop, the points |
| `army` | any → army owner | join, leave, rank from kills (the kill is local; the points travel) |
| `economy` | zone → market | buy and sell against the one price table |

Rules: a message is applied in the next tick of the receiver; a message to a zone that is
moving is held by the directory and delivered after the move; **at-least-once with an id**
(a message applied twice is ignored), so a lost machine does not duplicate a trade. A zone
**never reads another zone's state**; it reads its own and what arrived in its inbox.

### 19.3 Moving a player without a disconnect

A gate sends a `travel` message. Steps, with the gateway holding the socket throughout:

1. Source zone removes the body from play and writes it to the `travel` message (it is
   saved to the store as well: if the destination machine is lost, the character is
   restored at the gate).
2. The directory records player → destination zone; the gateway switches its route.
3. The destination zone applies the message at its next tick boundary and the body is
   *in* the new zone; the first snapshot goes out through the gateway. The player sees the
   same short "loading the new area" they see today.
4. If it takes over two seconds the gateway sends a "travelling" state, and after 15 s
   the character is put back at the source gate (never lost, never duplicated: the store's
   record carries a `moved_to` and a counter; the higher counter wins).

A zone **migrating between machines** (a rebalance, a machine going down for an update)
is the same move done for every body in the zone: freeze at a tick boundary, write the
zone's bodies and its dice/clock to the store, load on the new machine from that, and
resume; the gateway holds each player's last snapshot meanwhile ("a hitch of a second").

### 19.4 Determinism and replays

Rule 1 stands: each zone is deterministic given its inputs. A zone's inputs now include
its **inbox** (messages with their tick) beside the players' intents, so a zone is
replayable alone from its recording (intents + inbox + the schedule of 18.4/18.5). Because a
zone has its own dice (SV3) and its own clock, no zone's rolls depend on another's; the
world's `rng` and `world_dice` (see 19.5) are the exception to remove.

### 19.5 What blocks horizontal scaling today: the list to fix

From the code as it is (one `World`, one process). Order = what to fix first. Each item
is a change that is **also correct on one machine**, so they can all be done before any
second machine exists, each with the existing test suite as the proof.

1. **One `World` object holds everything.** `zones`, `entities`, `players`, `groups`,
   `where`, `events`, `roster`, `event` are all members of `World` (`sim/world.gd`, around
   lines 80 to 190). Zone-owned state (bodies, ground, occupancy, dice, clock) must be
   reachable only through its `Zone`; world-owned state (groups, the event, the roster, the
   hour) moves behind the queue messages above. First step: an audit that lists, for every
   member of `World`, its owner (a zone, a player, the directory, the economy).
2. **Global entity ids.** `_next_id` is one counter for all bodies, and the wire carries
   those ids. Ids must be unique across machines: make them `(zone server, counter)`, or
   have the gateway rewrite per-viewer. Today a body changing zone keeps its id: keep that
   through a move, or the clients' memory of it breaks.
3. **`world.rng` and `world_dice`.** A world-level dice used outside zones (the five
   places in `world.gd`) ties every zone's outcome to the order of all others. Every roll
   belongs to the zone it happens in (SV3 did this for the step; the rest remain).
4. **Cross-zone reads.** Anything that scans another zone's bodies without a queue:
   events and armies (`sim/events.gd`, `sim/armies.gd`) count points and members across
   zones, `social.state(account, online_zone)` asks the world where a friend is, chat's
   zone/world channels loop over `players`, the party panel reads member bodies in
   other zones, trade checks "close by" with a world lookup. Each becomes a message or a
   reply to one (19.2). **Today's single process can keep a shortcut**, but only behind the
   same function, so the queue replaces it with no caller changed.
5. **The tick is one loop.** `step_begin`, `step_some` and `_apply_outboxes` order zones
   "in the order they ran" and settle each player "in order of id" before the zone loop
   (respawn changing zone, pardon timers). Ordering must be per zone (and per player's
   current zone), with the cross-zone parts carried by the messages' tick numbers.
6. **The server's singletons.** `NetServer`, `Accounts`, `Social`, `Chat`, `Trade`,
   `Penalties`, `Reports`, `Bans`, `ServerLog` each live once in `GameServer` and write
   files in one data folder with no lock. Gateway-only: sign-in, limits, bans, hash jobs.
   Store-owned: accounts, characters, social files, penalties and reports (need a store that
   several processes can use, 19.1). Zone-server-only: the world store (`world_store.gd`:
   today one world file; it must be per zone, which also makes saves incremental).
7. **Snapshots are built in the server process that owns the socket.** Wire v2's
   shared blocks (SCALE 15) are per zone; with a gateway the zone server builds the zone's
   section once and the gateway composes each viewer's update (interest, relations). That
   needs the viewer's relation flags (friend, enemy, mate, ghost_friend, ignores_me) to be
   computed at the gateway from the viewer's lists, which are already separate from the body
   block in v2: this is the good news of the v2 layout.
8. **The economy and the world clock.** One price table, one `hour`, one weekend flag,
   a global event timer: owned by the directory/economy service and sent to zones as
   messages (`clock`), never read from a shared variable.
9. **Admin and `stats`.** Admin commands address the whole world (kick, announce, stop).
   They go through the gateway to the right machine; `stats` is gathered from each.
10. **Tests and recordings** assume one process and one `tick`. A recording per zone plus
    the message log replaces the world recording; the "shadow" proofs (E7) already run per
    zone, which is why they continue to hold.

### 19.6 Order of work (when the owner starts S9)

1. The audit of 19.5 item 1 and the id scheme (items 1, 2), on one machine.
2. Make `hear`, `travel`, groups, trade, friends, events and armies go through the message
   functions even in one process (items 3 to 5): the existing suite is the proof, and
   `tools/load_test.sh` shows no cost.
3. Split the store (6) and the clock/economy (8).
4. Gateway process (sign-in, sockets, queue) talking to **one** zone server over a local
   socket: the first real split, still one machine; the robot and load test run through it.
5. A second zone server on a second machine owning part of the zones; migration (19.3).
6. Load test with bots on both; then the progressive rows to 10,000 (18.7 item 6).

Each step is shippable and leaves the one-machine server working. Nothing in 18 depends
on S9, and nothing in 19 needs a decision from the owner except the order and when to start.
