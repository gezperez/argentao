# The next round: speed and the server

Written 2026-12-03, at commit `4a8fc754`. Owner's order for the next round:
**performance (compiled code) and server mode first, then the rest.**
Answers behind this plan: `docs/DECISIONS.md` ("Answered by the owner",
2026-12-03): S8 now, S9 yes, a cloud server with accounts and login, the
world runs whether anyone is connected or not, and **several people online
at the same time, each in their own zone**.

**Re-planned 2026-12-03: `docs/ENGINE.md`.** The owner asked to plan as if
the whole simulation is rewritten in C++. That plan replaces S8 (dropped),
S9 (now ENGINE E3) and the S10 decision (now yes: ENGINE E0 to E11), and
re-orders this one: SV1 to SV3 stay in GDScript and come first, because
they change the shape the port copies; SV4 to SV8 go ahead on the GDScript
engine through GameLink and do not notice the swap; the rule changes of
section 5 wait for ENGINE E9 and are written in C++ only. Where this file
and ENGINE.md differ, ENGINE.md is newer.

Read with `docs/PLAN.md` 7.8 (server mode: the stages this plan turns into
steps), `docs/SPEED.md` (S8 to S10, section 3), `docs/SPLIT.md` (the file
split, first) and `docs/PARALLEL.md` (who owns which files).

## 0. Where the code is today

Facts found by reading `sim/` on 2026-12-03; check them again before a step.

- **One player.** `World.player` is a single entity; 239 uses in
  `sim/world.gd`, 61 more in `view/main.gd`. Zone order, tiers (near, far,
  outline), events, asks (`harbour_ask`, `ask`), invites, `visited`,
  `explored`, pardons and respawns all hang off it.
- **One zone "in use".** `_use_zone` points `map`, `entities`, `occupancy`
  and `ground` at one zone at a time; a tick walks the zones in turn. That
  is fine for sequential ticks, and it is what S10 point 3 (shared state in
  a zone's tick) must undo before zones can run side by side.
- **The view reads the world directly.** 318 `world.` reads in
  `view/main.gd`. There is no seam between the screen and the rules.
- **The sim is deterministic and has no rendering, input or clock of its
  own.** That is the hard part of a server, and it is done.
- **Sessions already model people logging in and out** (`sim/sessions.gd`:
  a roster of 3,000 characters, 600 online at the peak). The world
  therefore already has the right shape for "many characters online".
- **Speed:** the tick is 1.5 to 2.7 ms with one player in the evening
  world. S0 to S7c are in; S8 to S10 are not. `scons` is not installed;
  `clang` and `g++` are.

## 1. What changes with "several people at once"

Server mode with one person at a time would have needed S9 at most. With
several people at once, each in their own zone, three things become
requirements:

1. **Full detail around every connected player**, not just one. The
   near/far/outline tiers (S5, S7) are worked out from the set of all
   players' zones. Nobody connected: the whole world runs in outline.
2. **Zones that can run side by side** (S10 point 3, and compiled code
   after it) if the number of people online times their zones outgrows one
   core. This is the point that decides whether S10 is built.
3. **Every rule that said "the player" must say "a player"**: points,
   asks, invites, respawns, safe mode, factions (FACTIONS 12), teams, the
   Isle's quests. Real people are also the targets of other people's
   attacks on unsecure maps.

Also true, and not a decision: the server is the only authority. A client
sends intents ("move", "attack", "cast", "use", "buy") and receives what
it may see. Nothing the client says is believed.

## 2. The order, and why

```
SPLIT W1-W7 ──┐                       ┌─ SV6 headless server, Linux
              ├─ SV1 seam ─ SV2 many  ┤                  ── SV7 login and client
SPLIT M1-M5 ──┘   players ─ SV3 per   ├─ SV5 network ───────── SV8 hardening
                  (GDScript)  zone    │
S8 small things ──────────────state ────┤
S9a-d compiled loops ────────────────────┘          S10 only if SV3 + S9 are not enough
```

Everything left of SV5 is single-player-compatible: the offline game works
after every step, and every step ends with `tools/test_all.sh` at 0
failures and the robot passing. **No rule changes during this round**
(except bug fixes the steps need), because the "same world" proofs of S8
and S9 compare against the commit before and a changed rule breaks them.
The rule steps of the owner's answers (FACTIONS 12, CLASSES C0d and the
four new classes, chests) come after SV4, in the order of section 5.

### Phase A: make room (days)

- **SPLIT W1 to W7 and M1 to M5** (`docs/SPLIT.md`): two sessions side by
  side, one commit per step. The world's split matters here: the seam and
  the many-players step both rewrite parts of `sim/world.gd`, and a file of
  5,500 lines edited by three lines at once is how collisions happen.
  M3 moves the ground code as it is (owner, 2026-12-03).
- **S8** (`docs/SPEED.md`): scratch arrays, the percept as fields,
  `_take_token`, `_free_near`, `town_spots()`, `Data.NPCS` lookups. Small,
  same world; run in parallel with the split only where it touches
  different functions (the Speed line decides the order with the split's
  session).

### Phase B: the seam and many players (GDScript, no network yet)

- **SV1. The seam** (PLAN 7.8 stage 1). A small interface, `GameLink`,
  between the view and the world:
  - up: intents (`move`, `attack`, `cast`, `use`, `buy`, `sell`, `say`,
    `answer_ask`, ...), one function each, validated by the world;
  - down: a snapshot of what this player may see (their zone's map,
    bodies, ground, own stats, bag) and the events since last time.
  - First implementation: in process, wrapping `World` exactly as today.
  - The view stops reading `world.*`; every one of its 318 reads becomes
    a read of the snapshot or an intent. Do it screen by screen (the map,
    the bag, the shops, the character sheet, the creation screen...), one
    commit each; the robot must pass after each. This is the largest piece
    of work in the phase, and it is mostly mechanical.
  - Tests: a test plays the opening through the interface only.
- **SV2. Many players in the world** (GDScript). `World.player` becomes
  `players` (id to entity) with `World.player` kept as "the first" for the
  offline game until the view stops using it:
  - tiers and `_zone_order` are worked out from all the players' zones;
    none connected means outline everywhere (S7's tables);
  - events become one queue per player (`far_events` already shows the way:
    events of zones nobody watches are not built);
  - asks, invites, pardon waits, respawns, `visited`, `explored` and the
    harbour question move onto the player's own entity;
  - a player's turn is applied inside their zone's turn (intents are
    queued by the link and applied at the start of the zone's step), so
    the order is the same every run;
  - teams, safe mode and the faction rules already work on entities, not
    on `World.player`: check each with a test of two players;
  - tests: two players in two zones and in one; one logs out and the
    world carries on; nobody connected for 2,400 ticks.
- **SV3. Zones that stand alone** (SPEED S10 point 3, in GDScript first,
  zones still run one after another). Each zone gets its own dice stream
  (seeded from the world's seed and the zone's name), its own event list
  and a queue of "things for the world" (a body leaving for another zone, a
  team change, a war point), applied in a fixed zone order when all zones
  have run. This changes the dice once (a new reference world is
  recorded). It is the hard part of parallelism and is testable on its own.

### Phase C: compiled code

- **S9a to S9d** (`docs/SPEED.md` S9, behind the same function names, the
  GDScript version kept as the reference, a fall-back when the library is
  missing):
  - S9a: the toolchain: `scons` and the `godot-cpp` sources (downloads:
    the file, its source and its size are named before each one, the owner
    says yes each time), a build per platform, a test that loads the
    library.
  - S9b: `find_path`. S9c: `has_los` and the grid (`near`, `anyone_near`).
    S9d: the town flow fields.
  - Each step: the rule test on 1,000 random cases against the GDScript
    version, "same world" on 2,400 ticks, the bench twice and the commit
    before it twice.
  - Builds: macOS Apple Silicon (the owner's Mac), and **Linux x86_64 and
    arm64** for the server. Windows only if a client for it is wanted.
- **The decision on S10** (compiled simulation, zones on several cores).
  After SV3 and S9d, measure: N players (say 50 in 50 zones, plus the
  600 adventurers) on one core. If it fits in the tick, S10 is not built.
  If not, S10 goes ahead with the owner's yes on the language (C++ by
  default: the extension of S9 is already there; C# only if the owner wants
  it, and it is several times slower) and is its own plan.

### Phase D: accounts, saves, the network, the server

- **SV4. Accounts and saves.**
  - An account has a name and a password; the password is stored only as a
    slow salted hash (bcrypt or argon2; Godot has no password hash, so the
    hashing goes in the compiled extension, or is done by a small service
    in front: decide at the step), never the password itself.
  - An account has up to **10** characters and an **email address**. A character is one file of JSON as today
    (`Entity.to_dict`), saved on logout, on a timer, and on a clean
    shutdown; the world is saved separately (`World.save_state`,
    changed zones only: S7c).
  - Storage: files on the server's disk, one per character, written to a
    temporary name and moved into place so a crash never leaves half a
    file; a nightly copy elsewhere. A database is not needed at this size;
    revisit past a few thousand accounts.
  - A save version number and a migration step (saves now live for
    months). The old single-player save becomes a character on first
    login.
  - Tests: log in, play, log out, log in again: same character; a killed
    server loses at most one autosave interval.
- **SV5. The network.** (ENGINE question 4: plain `WebSocketPeer`s and
  binary packets encoded by the engine in C++, not the high-level
  multiplayer's RPCs.) **WebSocket secured by TLS** (works through firewalls and in a browser later; ENet is
  quicker but needs UDP open). Intents up, snapshots and events down.
  - Interest management: a player is sent only their zone and the zones
    beside it at the rate their view needs, not the world.
  - The tick is 20 a second; snapshots go out at the same rate in the
    player's zone, and only what changed. A client moves the picture
    smoothly between snapshots; it never decides a result.
  - A second implementation of `GameLink`: the network one. The in-process
    one stays for the offline game and for the tests and the robot.
  - Tests: two clients against one server process on `localhost`: they see
    each other, one's blow changes the other's health, a dropped link logs
    the character out after a grace period (the character is safe in a
    town, a body stays in the field a few seconds, as sessions do today).
- **SV6. The headless server.** `godot --headless` running the world in a
  loop with real time and catch-up after a pause, autosaves, a clean
  shutdown on a signal, a log file, and a small admin command (list who is
  online, save, stop, message everyone, kick). A Linux export and a
  container image.
- **SV7. The client.** Login and account creation screens, the character
  list and creation, reconnect after a dropped link, "playing offline"
  kept as a choice at the start. The first step that the owner can see
  from outside the code.
- **SV8. Hardening, before anyone but the owner connects.**
  - Rate limits on intents, on logins (against password guessing) and on
    account creation; a name and chat filter; a cap on bodies per zone
    already exists in `sim/sessions.gd`.
  - Every intent re-checked on the server: distance, cooldown, cost,
    line of sight, whose bag.
  - The admin port's shared-secret token (done: 13.4).
  - TLS certificates (a reverse proxy such as Caddy renews them), backups
    tested by a restore, logs kept, an alert when a tick runs long.
  - A password reset path (done: 13.8; which mail service sends it is open).
- **Hosting.** A small cloud machine (1 to 2 vCPU, 2 GB) is enough for a
  few dozen players; the price is roughly 4 to 12 US dollars a month and
  should be checked when the time comes. Linux. The owner's accounts with
  the provider, the domain and the card are the owner's; this plan builds
  the server and the deploy script, not the account. Updating the server
  while people are online: announce, save, restart; a few seconds' pause
  (nothing fancier until it matters).

## 3. What each step proves (every step, in addition to the usual)

- `tools/test_all.sh` at 0 failures, the robot passing on the offline game.
- Steps marked "same world" keep `tools/same_world.sh` clean.
- A step that changes the dice (SV3) records the new reference world in
  its own commit, and says so.
- The offline single-player game plays exactly as before until SV7.

## 4. Who works on it (sessions, `docs/PARALLEL.md`)

New lines, each in its own worktree, one commit per step, merged by
fast-forward when green:

| Line | Owns | Steps |
|---|---|---|
| **Split** (two sessions: world, view) | the files it moves | W1 to W7, M1 to M5 |
| **Speed** | `sim/` hot paths, `tools/same_world.*`, the extension's folder `native/` (new) | S8, S9a to S9d, the S10 decision |
| **Server** | the link (`sim/link/`, new), accounts, saves, network, `server/` (new), `tools/server_*` | SV1 to SV8 |

`sim/world.gd` is shared by Speed and Server: SV2 and SV3 rewrite parts of
it, S8 and S9 touch other functions. They do not run at the same time on
the same function; the Speed line and the Server line agree each morning
which functions each holds (rule 1 of `docs/PARALLEL.md`, still). The view
is Server's from SV1 on (it replaces line A for this round; line A's mounts
and glows wait).

## 5. After this round (the rest, in the owner's answers)

Chat, friends, reports and bans and trading are now planned in
`docs/POLISH.md` (PO8 to PO11), after the C++ port.


In this order, each in its own plan: FACTIONS 12 (kills, ranks, no fighting
in cities: for real people it needs SV2 first); CLASSES C0d (the wanderer
goes: do it right after SV4, while saves get their migration) and the
mercenary, monk, necromancer, bard; chests; the Gladiator's disarm and
weapon drop; the mainland journey and BALANCE P1 and P2; art (the accepted
samples, ground edges, paving, walls, the first buildings, mounts in the
view); the Border event for real players; chat, trading and duels (the
owner said later). Real people also need things no plan has: a chat, a
friends list, reporting, a way for the owner to ban someone. Each is small;
none is planned yet.

## 6. The owner's answers (2026-12-03)

1. **Language:** C++ through Godot's extension. No C#.
2. **Size:** *(changed 2026-12-04: now **1,000 players at once**, DECISIONS)* built for about **50 people online at once**; the hardware is
   a small machine. S10 is built only if SV3's measurement says 50 does not
   fit one core.
3. **Characters per account: 10.** **An email address on the account**
   (password reset, and news of downtime): SV4 stores it, SV8 sends the
   reset mail through a small sending service (decide which at SV8).
4. **Clients:** macOS Apple Silicon for certain. **A browser client as a
   thin client, tried first with a spike after SV5** (a day: export the
   view to the web and measure frame time, load time and every key); the
   offline game with the full world stays desktop-only. Windows and Linux
   desktop clients are not planned.
5. **Downloads:** yes for S9 (`scons`, the `godot-cpp` sources). The session
   names each file, its source and its size before downloading, and
   installs nothing outside the project unasked.
6. **Hosting provider and domain:** not decided. A price comparison of
   providers, domains and mail senders is in 6.6 below (read 2026-12-03).
7. **Real people against real people:** the level floor only. A kill of
   someone 10 or more levels below you does not count (FACTIONS 12.3), and
   **a character under level 10 cannot be attacked by other people** on
   any map. Revisit after real play.

## 6.6 Hosting, domain and mail: a comparison (read 2026-12-03, Server line)

Prices change: every figure below was read on **2026-12-03** from the page
linked, and none of those pages prints its own date. Nothing was signed up
for or downloaded. Where a page could not be read, the line says so. The
owner chooses; this is what the pages say.

### What we need on the machine

- Linux (Ubuntu or Debian), root access, a fixed IPv4 address.
- 2 vCPU and 2 GB RAM or more: the tick is one core at 20 a second, and
  password hashing is 2 threads of 64 MiB each (SERVER §15), so 2 GB leaves
  room. **Steady CPU matters** for the tick: on a shared core a noisy
  neighbour can stretch a tick. 50 players is small, so the plan below starts
  shared and measures (the SV3 tick-time measurement is the test); dedicated
  cores are listed as the step up.
- Plain binary or the `Dockerfile`: both work, `docs/DEPLOY.md` uses a plain
  systemd unit. Caddy as the TLS proxy (needs ports 80 and 443 open, and a
  domain pointing at the machine). Backups: `deploy/backup.sh` writes
  archives; they need to be copied off the machine, so a provider snapshot
  or a cheap object store is wanted too.
- **Traffic (our estimate, to be measured at SV3):** a walking player is a
  delta of about 500 bytes at 20 a second, about 10 KB/s; a calm one about
  1 KB/s (§ wire notes). 50 players all walking all month would be about
  1.3 TB; a realistic month (people play some hours a day) is well under
  0.5 TB. So **1 TB a month is tight at the worst case, 2 TB and up is
  comfortable.**
- **Latency to Argentina (our estimate, not from the pages):** São Paulo
  about 30 to 50 ms, Santiago about 40 to 60 ms, Ashburn / Virginia about
  130 to 160 ms, Europe about 220 to 260 ms. The game is a real-time action
  game at 20 ticks a second: 50 ms is good, 150 ms is playable with
  prediction, 250 ms is not nice.

### Providers (2 GB class, monthly, before tax)

| Provider and plan | Specs | Price | Traffic included / extra | Region for us | Page |
|---|---|---|---|---|---|
| **AWS Lightsail**, 2 GB general purpose | 2 vCPU, 2 GB, 60 GB SSD | **$12** (IPv6-only $10) | 3 TB; **São Paulo gets half, 1.5 TB** (the page says half; 1.5 TB is our arithmetic); extra $0.09 per GB (page's worked example, US East; São Paulo not stated) | **South America (São Paulo)** is listed | [pricing](https://aws.amazon.com/lightsail/pricing/) |
| **Vultr**, regular cloud compute 2 GB | shared, 1 vCPU 2 GB about $10 and 2 vCPU 2 GB about $15 in Santiago; São Paulo listed higher (about $22.5) | see left | 2 to 3 TB | **São Paulo and Santiago** | **Vultr's own pages answered 403**, the numbers are from third-party listings and unconfirmed: [pricing](https://www.vultr.com/pricing/) |
| Vultr optimized (dedicated cores) 2 GB | dedicated, 1 vCPU 2 GB 25 GB | about $28 Santiago, $42 São Paulo (third-party listing, unconfirmed) | | same | same |
| **Akamai Cloud (Linode)**, 2 GB shared | 1 CPU, 2 GB, 50 GB | **$12** | 2 TB; extra $0.005 per GB (about $5 a TB) | **São Paulo and Santiago are not on the pages read** (a region selector shows South America; the city list was not readable) | [CPU plans](https://www.akamai.com/cloud/pricing/cpu) |
| Akamai dedicated G6, 4 GB | 2 dedicated CPU, 4 GB, 80 GB | $36 | 4 TB | as above | same |
| **DigitalOcean** Basic 2 GiB | 1 vCPU, 2 GiB, 50 GiB | $12 ($18 for 2 vCPU, 3,000 GiB) | 2,000 GiB; extra price not on the page | **No South American city on the page** (nearest listed: New York, Atlanta) | [droplets](https://www.digitalocean.com/pricing/droplets) |
| **Hetzner** CPX12 (EU) | 2 vCPU, 2 GB, 40 GB, shared | **€11.99** (Helsinki €9.99) | 20 TB | Europe only, about 250 ms | [regular performance](https://www.hetzner.com/cloud/regular-performance) |
| Hetzner CX23 (EU) | 2 vCPU, **4 GB**, 40 GB, shared, "low to medium CPU usage" | **€5.99** | 20 TB | Europe | [cost-optimized](https://www.hetzner.com/cloud/cost-optimized) |
| Hetzner CPX11 (US) | 2 vCPU, 2 GB, 40 GB, shared | €17.99 (Ashburn or Hillsboro) | **only 1 TB** | Ashburn about 140 ms | same as CPX12 |
| Hetzner dedicated "General Purpose" | dedicated vCPUs | from €36.99 | | EU/US | [cloud](https://www.hetzner.com/cloud/) |

Notes from the pages: Hetzner prices are in euros before VAT, and on the
day read every Hetzner "Create" button said the product was temporarily
unavailable (check when ordering). Backups: Lightsail snapshots $0.05 per GB
a month, DigitalOcean backups 20% of the droplet price weekly, Akamai
backups $2.50 a month for the 2 GB plan, Hetzner backups from €1.10 and
snapshots €0.0143 per GB. Oracle's free tier and Brazilian providers were
not read.

**Which is simplest for what we need.** All of them give Ubuntu, root, and
a Docker or plain-binary run the same way, so none is harder. The pull is
the region: only **Lightsail (São Paulo)** and **Vultr (São Paulo,
Santiago)** are shown near Argentina. Lightsail's page is readable, its
$12 for 2 vCPU and 2 GB is clear, it has a firewall in the console, one-click
snapshots, and a static IP. Its limits: 1.5 TB of traffic in São Paulo, and
the CPU is not stated as dedicated. Hetzner is the cheapest per power and
has the largest traffic, but at Europe's distance it suits a test server
better than a game people play.

### Domain (yearly, before tax)

| Registrar | .com | Page |
|---|---|---|
| Porkbun | **$11.81** to register and to renew (the page says it includes ICANN fees) | [domains](https://porkbun.com/products/domains) |
| Cloudflare Registrar | at cost, "no markup"; the page prints no figure; third-party listings say about $10.4 to $11.2 | [registrar](https://www.cloudflare.com/products/registrar/) |
| NIC Argentina (.ar, .com.ar) | **.com.ar $8,500 a year** (not free), **.ar $25,500 a year**; the page prints "$" without a currency name, presumably Argentine pesos (about US$7 and US$20 at today's rate, our guess, check the rate) | [aranceles](https://nic.ar/es/dominios/aranceles) |

For .ar the owner needs a CUIT/CUIL or Clave Fiscal level 2 (the page's
terms for residents); a non-resident has to certify and apostille documents
by post and email ([no residentes](https://nic.ar/es/no_residentes)). A
**.com is simplest**: pay with a card, done in minutes, and one name works
worldwide. A .com.ar can come later and redirect.

### Mail for password reset (transactional)

The reset mail is one message per request: a few a day at 50 players.

| Sender | Free tier | Cheapest paid | Page |
|---|---|---|---|
| **Brevo** | **300 a day, no time limit**, "Sent with Brevo" footer on the free plan (help centre and search results; the pricing page itself would not load) | | [free SMTP](https://www.brevo.com/free-smtp-server) |
| **Resend** | 3,000 a month, **100 a day** | $20 a month for 50,000 | [pricing](https://resend.com/pricing) |
| **Mailgun** | 100 a day | $15 for 10,000 a month | [pricing](https://www.mailgun.com/pricing/) |
| **Postmark** | 100 a month, no overage | $15 for 10,000 | [pricing](https://postmarkapp.com/pricing) |
| **Amazon SES** | no standing free quota (new AWS accounts get up to $200 credits) | **$0.10 per 1,000** emails, no fixed fee | [pricing](https://aws.amazon.com/ses/pricing/) |

Whichever it is, the domain needs the sender's SPF and DKIM records or the
mail lands in spam; each sender explains this in its dashboard. Resend's 100
a day and Brevo's 300 a day are both far above what resets need, and Godot
has no SMTP client, so the real `Mailer` subclass would call the sender's HTTPS
API (Brevo and Resend both have one: one POST with a key) from a worker thread,
as the password hashing does; the key goes in the server's config, not the
repository.

### Recommendation (the owner chooses)

1. **Server:** Lightsail São Paulo 2 GB at **$12 a month** (1.5 TB), with
   snapshots on (about $3 for a 60 GB disk). Best nearness for the price;
   measure the tick and the traffic at SV3, and move up to a dedicated
   plan (Vultr optimized in Santiago, about $28, or Akamai G6 4 GB, $36)
   only if a tick takes too long. If the traffic passes 1.5 TB, the extra is
   $0.09 a GB, so 0.5 TB over costs about $45: watch it the first month.
2. **Domain:** a .com at Porkbun or Cloudflare, about **$11 to $12 a year**
   (under $1 a month). A .com.ar later, if the owner wants it.
3. **Mail:** Brevo free (or Resend free): **$0**.

**Total about $15 a month** ($12 server, about $3 snapshots, domain about
$1 a month averaged, mail free), or about $13 without snapshots (the
`deploy/backup.sh` archives can be copied to the owner's own machine
instead).

**What to do first (the owner, in this order):** (a) buy the domain;
(b) open the Lightsail account and make the 2 GB São Paulo instance with
Ubuntu, a static IP and ports 22, 80, 443 open (DEPLOY step 1 to 4 do the
rest); (c) point the domain's A record at the IP; (d) open a Brevo account,
verify the domain, send us the SMTP login to put in the server's config (not
in the repository). These need the owner's card and identity, so the session
cannot do them. SV6 is not blocked until then: everything runs on the
owner's Mac or a throwaway test server.

## 7. Sizes, honestly

| Step | Size | Risk |
|---|---|---|
| W1 to W7, M1 to M5 | days | low (moves only) |
| S8 | a day | low |
| SV1 the seam | the largest single piece: weeks | medium: 318 reads to move |
| SV2 many players | a week or two | medium: 300 uses of `player` |
| SV3 per-zone state | a week | high: it changes every dice roll once |
| S9a to S9d | a week or two | medium: a build per platform |
| S10 | months | only if measured to be needed |
| SV4 to SV8 | weeks | security is the risk: do not hurry SV8 |

## 8. SV1 design: `GameLink` (written 2026-12-03, Server line)

Built from what `view/*.gd` really reads: `grep world\.` finds 321 reads
(`main.gd` 266, `map_screen.gd` 28, `actors.gd` 17, `ground.gd` 9,
`creation.gd` 1, `overlay.gd` 1) of 88 distinct names, plus about 65 fields
of `Entity` read through `var p = world.player` and the bodies in
`world.entities`. The seam must cut both: `world.x` and `entity.x`.

### 8.1 Rules of the seam

1. **The view holds a `GameLink` and nothing else of the game.** No
   `World`, no `Entity`, no `GameMap`. (Static helpers on `Data`,
   `Combat.buy_price`, `World.TICKS_PER_SECOND` and friends are constants
   and pure functions of plain data: they stay allowed; the ones that take
   an `Entity` get a plain-data twin, 8.5.)
2. **Up: intents.** One function each, `void`, queued. Validation and the
   result are the world's. The answer to an intent is never a return value
   but an event (`info`, `hit`, `deny`...) or a change in the next
   snapshot. (Today's `bool` returns used by the view are listed in 8.3:
   most only decide whether to print a message the world already knows.)
3. **Down: a snapshot** per player, plain data only: ints, floats, bools,
   strings, `Vector2i`, `PackedInt32Array`, `Array`/`Dictionary` of these.
   No object references: a body is an `id`, never `e == world.player` (use
   `id == snap.me.id`). The C++ engine writes the same shape (ENGINE 7.2
   point 6), so every field here is a promise.
4. **Intents are applied at the start of the player's zone step (ENGINE
   T1).** In process, `LocalLink.advance()` owns the clock (T4, for now):
   it applies the queued intents, then `step_begin` and the slices. Today
   the held keys are applied just before `step_begin`; the queue applies at
   the same point, so the world does not change. Intents that arrive
   between ticks keep their order; each is applied once. `_turns_open` and
   `_due` stay until SV2 (removing them changes timers).
5. **Static knowledge is not in the snapshot.** Map tiles, props, exits
   and the world index are sent once per zone (`zone_info`) and as
   changes after that; the view caches them by zone name.

### 8.2 Intents (one function each)

| Intent | Today | Notes |
|---|---|---|
| `move(dir)` | `try_move(p, dir)` | held keys, once a tick |
| `attack()` | `try_attack(p)` | melee, facing |
| `shoot(at)` | `try_shoot(p, at)` | bow |
| `throw_item(id, at)` | `try_throw(p, id, at)` | |
| `cast(spell, at)` | `try_cast(p, spell, at)` | incl. `mend` on F/H |
| `use_item(id)` | `activate_item(p, id)` | potions, scrolls, food |
| `gather()` | `try_gather(p)` | F |
| `pickup()` | `try_pickup(p)` | |
| `talk()` | `talk(p)` | opens a question or a shop |
| `hide()` / `meditate()` / `ride()` | `try_hide`, `try_meditate`, `try_ride` | |
| `buy(id)` / `sell(id)` | `try_buy`, `try_sell` | |
| `craft(id)` | `craft(p, id)` | |
| `deposit(id)` / `withdraw(id)` / `deposit_gold(n)` / `withdraw_gold(n)` | same | bank |
| `equip(id)` / `unequip(slot)` | same | |
| `set_hot(i, kind, id)` / `clear_hot(i)` | same | quick slots |
| `answer(option)` | `answer(option)` | the open question |
| `toggle_safe_mode()` | same | |
| `accept_invite()` / `leave_team()` / `set_team_hold(on)` | same | |
| `touch_priest(at)` | `touch_priest(p, at)` | ghost, right click |
| `say(text)` | none today | chat, for SV5; no-op offline |
| `travel(zone, at)` | `travel(...)` | creation only (the starting city), not an intent in a running game |

Session intents, outside the tick (the link's own lifecycle, not queued):
`new_game(draft)`, `load(save)`, `save() -> Dictionary`, `quit()`. Offline
only for now; SV4 turns them into login and logout.

### 8.3 What replaces each read of `world.`

(Counts are from the grep of 2026-12-03.)

| Read | n | Replaced by |
|---|---|---|
| `world.player` and its fields | 41+ | `snap.me` (own body, 8.4) |
| `world.tick` | 32 | `snap.tick` (animation clocks, cooldown maths) |
| `world.zones[...]`, `.zones.has` | 29 | `link.zone_info(name)` (map, kind, title, exits, landmass), `link.has_zone(name)` for the world map; a client only knows what it was told |
| `world.map` (name, kind, floor, dungeon, biome, landmass, exits, props, `props_in`, `get_tile`, `in_bounds`) | 52 | `snap.zone` (static info of the zone in view) and `zone_info`; `get_tile`/`props_in`/`in_bounds` become methods of the `ZoneInfo` plain-data class the link hands out |
| `world.entities`, `.entities.get/has`, `entity_at(at)` | 24 | `snap.bodies` (id to body), `snap.body_at(at)` |
| `world.distance(a, b)` | 14 | pure function: `Geo.distance` (static, no state) |
| `world.effect_left(e, name)`, `cooldown_left(e, which)` | 14 | on the body: `body.effects` (name to ticks left, already made relative to the snapshot) and `body.cooldown.{move,attack,cast,item}` |
| `world.event`, `world.events`, `events.clear()`, `far_events`, `events_on`, `events_on(...)` | 20 | `snap.events` (this player's, since the last snapshot, the link clears them); `snap.world_event` (the standing event: relic, caravan, border; 8.4) |
| `world.visited`, `explored`, `is_explored(at)` | 13 | `snap.me.visited`, `snap.explored` (per zone, a bit grid sent as changes) |
| `world.try_*`, `buy`, `sell`, `craft`, bank, `equip`, `unequip`, `set_hot`... | 40 | intents (8.2) |
| `world.question()`, `answer()` | 9 | `snap.question` (dict or empty) and `answer` |
| `world.tracked_quest(p)`, `quest_progress`, `quest_goal`, `has_quest_for` | 9 | `snap.quests` (the player's list with progress and goal already worked out) |
| `world.friend(a, b)`, `ignores`, `enemy_town`, `is_townsfolk`, `groups.get`, `team_rows`, `invite` | 16 | flags on bodies (`body.friend`, `body.enemy`, `body.townsfolk`) and `snap.team` / `snap.invite` |
| `world.shop_list(p)`, `crafter_trade(p)`, `facing_vendor/crafter/banker(p)`, `spells_of(p)` | 12 | `snap.facing` = {"vendor": bool, "crafter": trade or "", "banker": bool} and `snap.shop` (the stock with prices), `snap.spells` |
| `world.has_los`, `way_toward` | 3 | computed in the view's own clear/clutter code is not allowed: becomes `snap.me.target_info` or stays a pure function over `ZoneInfo` (`Geo.has_los(zone_info, a, b)`) |
| `world.ground`, `marked_ground()` | 4 | `snap.ground` (pos to list of item ids, only the tiles in view) |
| `world.start_zone`, `hour`, `weekend`, `json`, `no_adventurers`, `sessions`, `spot_queue`, `mid_tick`, `step_*`, `save_state`, `load_state`, `mark_all_changed`, `populate`, `spawn_player`, `start_sessions`, `add_zone`, `travel`, `touch_priest` | 22 | the link's own lifecycle and clock (8.2 last paragraph); `hour` and `weekend` are set by the link from the system clock |

### 8.4 The snapshot

`Snapshot` (a plain-data `RefCounted`; sent as one packed buffer later):

- `tick: int`, `zone: ZoneInfo` (name, title, kind, width, height, biome,
  landmass, floor, dungeon, exits, safe rect, in town; tiles and props
  fetched through the `ZoneInfo` methods, cached by the link per zone and
  changed in place by the link when tiles change).
- `bodies: Dictionary` id to `Body` for everything in the player's zone the
  player may see (not hidden others, not outside sight-in-view range):
  `id kind(player/npc) template class_id race_id display_name gender head
  side group army rank pos prev_pos heading hp max_hp alive ghost hidden
  hostile sailing mounted meditating tint size carrying activity
  moved_tick move_delay cooldown{} effects{} equipment{} (names only)
  level target_id threat friend enemy townsfolk` and, for **other
  players**, nothing of their bag. Fields the view does not read are not
  sent.
- `ground: Dictionary` pos to Array of item ids (only tiles that were
  seen).
- `me: Body` plus the private part: `mana max_mana sta max_sta xp gold
  attrs skills inventory bank bank_gold hotbar bestiary points reputation
  quests visited home_zone origin pardon_left former_side gate_at
  safe_mode errand claimed_by newcomer spell_ready`.
- `question`, `facing`, `shop`, `spells`, `quests`, `team`, `invite`,
  `world_event`, `explored`, `events`.
- **Changes only** is a later optimisation of the same type: a snapshot
  carries `full: bool`; the local link always sends full ones.

### 8.7 The `weapon` field of hit, miss and block events (2026-12-04)

Events `hit`, `miss` and `block` carry `weapon`: what the **attacker** struck
with, so the client can pick a sound. The values:

| value | when |
|---|---|
| `blade` | a character or adventurer wielding a sword, dagger, knife or axe |
| `blunt` | a mace |
| `bow` | a bow (a shot) |
| `staff` | a staff |
| `fists` | knuckles, or nothing in hand |
| `thrown` | a thrown item |
| a creature family | a creature's own blow: `beast`, `undead`, `serpent`, `arachnid`, `drake`, `crustacean`, `golem`, `spirit`, `vermin`, `feline`, `pirate`, `plant`, `insect`, `slime`, `wisp`, `giant`, `demon`, `sea folk`, `amphibian`, `troll`, `reptile`, `humanoid` (the bestiary's `family`), or `creature` when it has none |
| `""` | damage that is no weapon: a spell bolt, poison and other effects (they have their own `spell` / `shot` events) |

`weapon_kind(e)` in `sim/world.gd` makes it. It is read by nothing in the
rules, and events are not in the `same_world` dump (checked: the proof is
unchanged). The C++ engine does not emit these events, so its E9 reactions
do not need the field; it only needs the `weapon` key kept if it ever builds
the events itself.

### 8.5 What stays hard (decided in the open, not hidden)

- **Pure helpers that read an `Entity`**: `Combat.is_ranged(p)`,
  `Combat.buy_price(p, id)`, `World.is_character(e)`,
  `Combat.attack_of(e)` and a few more. The view may only call them on a
  `Body`; each gets a twin that reads plain fields (same maths, one
  source: the Entity version calls the plain one with its fields).
- **`e == p` comparisons** become `e.id == snap.me.id`.
- **Where a read cannot be answered from plain data** (for example the
  pathing hint `way_toward`), it becomes a snapshot field computed by the
  link, not a call into the world.

### 8.6 Order of the screens (one commit each, robot after each)

1. The link itself, `LocalLink`, intents queued, tests through it.
2. Input: every key and click becomes an intent.
3. Events and the clock (`_process`, `_drain_events`).
4. The map and bodies (`actors.gd`, `ground.gd`, camera, minimap).
5. The bag, equipment and quick slots.
6. Shops, bank, crafting, the open question.
7. The character sheet, bestiary, team and quest panels.
8. The map screen (`map_screen.gd`) and the world map.
9. The creation screen and start/load/save.
10. Check: `grep -n "world\." view/` is empty.

An honest note on cost: steps 4, 5 and 7 touch about 65 `Entity` fields in
every draw function. The cheap path is the `Body` class with **the same
field names as `Entity`**, so draw code reads `e.hp` as before and only
the `e == p` and method calls change.

### Where it stands (SV1, 2026-12-03, Server line)

Commits (ids read from git):

- `65c6c57d` design: section 8 (intents, snapshot, the table of reads).
- `0b0787da` `sim/link/`: `GameLink` (intents queued), `LocalLink`
  (wraps `World`; `flush`, `step`, `advance`, `snapshot`), `Snapshot`,
  `Body`; `tests/test_link.gd` (4 tests: queueing, same world as direct
  calls over 300 ticks, a snapshot with no objects and no one else's bag,
  the opening through the link only).
- `9a527255` **the up half is done**: every key, click and panel button in
  `view/` is an intent (`link.move`, `cast`, `buy`...); the clock loop moved
  from `_process` into `link.advance` (held keys are sampled in
  `link.before_tick`, then the queue is applied, then `step_begin`: the same
  moment as before, so the world is unchanged). "Nothing to talk to" and
  "nothing to pick up" and the quick-slot message now come back as `info`
  events from the link. The robot now waits for a click's intent to apply.
- `07d5f310` events: `link.take_events()` replaces reading and clearing
  `world.events`.

Tests: `tools/test_all.sh` 0 failures after each. Robot: 4 windows, 0
failures at the last commit. (A fresh worktree needs `godot --headless
--import` once, or the art checks of windows 3 and 4 fail on missing
textures: that was the "flake" seen here.)

**The down half, done (2026-12-03, later the same day):**

- `d7dcabd3` the snapshot grows to what the view reads: `Body` (Entity's
  field names, plain data, plus `friend`, `enemy`, `mate`, `ghost_friend`,
  `ignores_me`, `townsfolk` relative to the player), `ZoneInfo`
  (`sim/link/zone_info.gd`: names, levels, tiles, props, `has_los`...),
  `Snapshot` (bodies, ground, question, facing, spells, shop, quest
  progress and tracked quest, guide tile, invite, team, standing event,
  rain marks, visited, explored). `link.snapshot()` is built once and kept
  until the world runs or an intent is applied; about 1 ms for a zone of
  41 bodies. The `Combat` helpers are not twinned: they read fields by
  name, so they run on a `Body` unchanged, and `tests/test_link.gd` proves
  the same answer on a Body and on its Entity for every class (attack,
  defence, prices, spell gates and costs, attributes, skill caps).
- `0d8f8cfe` the view reads only the snapshot and the link. One commit and
  not one per screen: a body is one type, so `_target`, `_friend` and every
  draw function had to change together. `grep -n "world\." view/` finds
  only the two `preload("res://sim/world.gd")` lines and the path of
  `maps/world.json`. Lifecycle (`create`, `set_origin`, `start_sessions`,
  `set_clock`, `save_state`, `load_state`, `mark_all_changed`) and
  `preview_body` (the creation screen's scratch character) are link
  methods. Picks are found again by id every frame (`_refresh_picks`). The
  F3 debug lines come as `Body.debug_line` when `link.debug` is on.
  Tests 0 failures; robot 4 windows, 74 + 22 + 106 + 172 checks, 0 failed,
  no script errors.

Left, small, and none of it needs a rule change:

- The view still preloads `World` for constants and pure functions of plain
  values (`TICKS_PER_SECOND`, `ATTACK_DELAY`, `distance`, `side_group`,
  `is_character`, `army_title`, `Events.BORDER_HOLD`). They should move to
  a small `sim/link/rules.gd` of constants before the C++ port, so the
  view needs nothing of `World` at all.
- `main.world` is kept as a getter for `tools/playtest.gd` only (the robot
  reaches into the game to set up and check). Nothing in `view/` uses it.
- `Snapshot.ground`, `visited`, `explored` and `ZoneInfo.cells`/`props` are
  the world's own containers in process; a network link will send changes.
- Intents apply at the tick start, so a key press acts up to 50 ms later
  than before; `_turns_open` and `_due` are kept.

### Where it stands (SV2, 2026-12-03, Server line)

Many players in one world. With one player the world is the same:
`tools/same_world.sh` identical (33,204 body-checkpoints over 2,400 ticks)
after every commit; no new reference was recorded. test_all 0 failures,
robot 4 windows (74 + 22 + 106 + 172), 0 failed.

- `708c5731` `World.players` (id → body), `add_player`, `remove_player`
  (leaves the team, hands back the character as saved data, the world goes
  on); `player` stays "the first". `travel`, `reveal` and `is_explored`
  take any player. `visited`, `explored`, `ask`, `harbour_ask` and `invite`
  live on the body; the world fields of those names are the first player's,
  so tests and the offline game read as before.
- `9d8411dd` questions, the harbour master, invites, team orders, the quest
  guide and `nearest_priest` take the player they are for (optional last
  argument, default the first).
- `5c358ee4` pardon wait, respawn and Homeward Gate run per player in
  `step_begin`; one `inbox` per player (`Entity.inbox`, not saved), an
  event goes to the players in its zone or to `to_player`; events carry
  `target_id`/`source_id`/`mine_id` and the link rewrites `on_player`,
  `by_player` and `mine` for its own player. `LocalLink.new(world, id)` is
  bound to one player; only one link runs the clock (`step`, `advance`), the
  others `flush()` their intents. Every read and flush puts the zone in use
  where the player is and puts it back.
- `1ddf75b3` tiers and zone order from every player's zone (a zone is near
  when any player is within NEAR_EXITS); nobody connected means outline
  everywhere. Teams, greetings, sleep checks and `decision_steps` look at
  every player.
- `c43dfde2` tests (`tests/test_players.gd`, 11 tests, 57 checks): two
  players in two zones and in one, a logout and the world carrying on, two
  links, per-player events, tiers, nobody connected for 2,400 ticks, safe
  mode and sides with two players.

Deviations and what is left, for SV3 and the Engine line:

- Pardon, respawn and Gate are settled at the tick's start, not in the
  player's zone step: a zone step cannot move a body to a zone the tick's
  order was worked out without. They move into the zone step with SV3's
  "things for the world" queue.
- `save_state`/`load_state` still save and load the first player only; a
  save of several players is a server job (SV4+).
- Relic homes and `Events` pick the side by the first player
  (`events.gd`); a world event for several sides needs a rule decision.
- The view's `World.*` static helpers (about 58 calls: `distance`,
  `side_group`, `is_character`, constants) are pure functions of plain
  values. Note for the port: the client keeps them as a small shared pure
  module (`sim/link/rules.gd`), not through a link.

### 9. SV4 design: accounts and saves (written 2026-12-03, Server line)

Code in `server/` (`password.gd`, `store.gd`, `accounts.gd`, `play.gd`); the
only change in `sim/world.gd` is two save hooks, `player_save` and
`player_restore`. The offline game's own save (`user://save.json`) is
unchanged.

**Hashing: the choice.** Godot has no password hash. Chosen now, with no
download: **PBKDF2 with HMAC-SHA-256** (RFC 8018), a random 16-byte salt, 200,000 rounds,
built from Godot's own `Crypto.hmac_digest`. It matches the published test
vector and takes about 0.4 s a hash in GDScript on this Mac. The scheme and
rounds are written in the stored text
(`pbkdf2-sha256$<rounds>$<salt>$<hash>`), so another scheme can be added
and old hashes still verify, and are made again at the next login
(`needs_rehash`). Two things to know:

- A hash takes about 0.4 s of one core, so the server must not do it on the
  tick's thread (SV6: a worker thread, or the login in a small separate
  process). Tests and the offline game do not care.
- PBKDF2 is the weaker of the usual choices against graphics cards. The plan
  for the port is **argon2id in `native/`** (the Engine line owns it).
  That needs the reference argon2 sources, a download: not added; the
  owner's yes is asked first (through the coordinator). Until then PBKDF2
  holds, and nothing else has to change when argon2 arrives.
  **Owner, 2026-12-03: yes, later, in `native/`** (the reference argon2
  sources from the official repository, about 100 KB; the Engine line adds
  it when it next works in `native/`, before SV8; old hashes upgrade at the
  next login).

**Files.** `<root>/accounts/<name, lower case>.json` (name, email, hash, the
ids of its characters, a flag that the old save was brought in) and
`<root>/characters/<id>.json` (version, id, account, saved time, and
`World.player_save`: the body as `Entity.to_dict` writes it, the tiles seen,
the zones visited). Names are letters, digits and underscore, 3 to 20, so a
name is always a safe file name; ids are random hex and never paths. Writes
go to `<file>.tmp`, are flushed, then moved over the old file: a crash leaves
the old file or the new one, and a leftover `.tmp` is ignored. A new
character's file is written before the account lists it. Up to 10
characters an account; another account's id is refused for reading, writing
and deleting.

**Play.** `Play.login(account, id)` puts the character in the world
(`World.player_restore`: back where they stood, or at the zone's spawn when
that tile is blocked now, or in the start zone when the zone is gone; a team
they were in is gone; timers are ticks left, so the file reads the same on a
world with another clock). `logout` writes the file first and only then takes
the body out, so a failed write keeps them in the world. `after_tick` saves
every character each `AUTOSAVE_TICKS` (1,200: a minute); `shutdown` logs
everyone out. A server killed at any moment loses at most one interval.

**Versions.** `CHARACTER_VERSION` is 1. `Accounts.migrate` brings an older
file up one step at a time (a file with no version is 0) and refuses a newer
one. The old single-player save becomes a character once, on the account's
first login, when it has none (`import_legacy_file`).

**Not here (later steps).** Rate limits on logins and account creation, the
name filter and the password reset (SV8); the nightly copy elsewhere and the
admin commands (SV6); a character in a fight, or in the field, when the
link drops (SV5's grace period); the world's own save when several players
are in it (`save_state` still keeps the first player's body).

### 10. SV5 design: the network (written 2026-12-03, Server line)

Files: `sim/link/wire.gd` (the format), `sim/link/net_link.gd` (the client's
`GameLink`), `server/net_server.gd` (the server). `LocalLink` is untouched
and stays for the offline game, the tests and the robot. `native/` is not
touched: the encoder is one class of static functions, `Wire`, so the C++
engine can replace it behind the same calls.

**Transport.** Plain `WebSocketPeer`s: the server has a `TCPServer` and
hands each connection to `WebSocketPeer.accept_stream`; no high-level
multiplayer, no RPCs. One WebSocket binary message is one packet. TCP is
reliable and ordered, so nothing is lost or reordered inside a connection;
the acknowledgements below are what lets the stream become unreliable later
(a UDP transport) without changing the format. **TLS is not in the process**:
the server listens on `127.0.0.1` and a reverse proxy (Caddy; SV8) terminates
`wss://`, renews certificates and owns the public address. Tests use plain
`ws://127.0.0.1:<port>`.

**Packet.** `[version u8][type u8][one value]`. Version 1. A client with
another version is dropped on its first packet. Limits: up 64 KiB, down
8 MiB.

**Values** (`Wire.encode` / `decode`), one tag byte each: 0 null, 1 false,
2 true, 3 int (zigzag, 7 bits a byte), 4 float (8 bytes), 5 string (length,
UTF-8), 6 array, 7 dictionary (keys are ints, strings or `Vector2i`), 8
`Vector2i`, 9 bytes, 10 `Rect2i`, 11 packed int array. Nothing decodes to an
object; nesting is limited to 24 and element counts to the bytes left, so
random bytes give an error, not a crash or a big allocation.

**Up (client to server).** 1 `HELLO {v}`, 2 `REGISTER {name, password,
email}`, 3 `LOGIN {name, password}`, 4 `LIST`, 5 `CREATE {name, class_id,
race_id, gender, head, side, city}`, 6 `ENTER {id}`, 7 `DELETE {id}`, 8
`INTENTS {list: [[name, args], ...]}`, 9 `ACK {tick}` (-1: send a whole
state), 10 `ZONE_REQ {name}`, 11 `LOGOUT`. A game packet before login is a
kick. Every intent of `GameLink` is on the wire (`Wire.INTENTS_ARGS`: its name,
the kind and range of each argument); one that is not in the table, or has
the wrong kinds or sizes, is dropped; more than 32 in a packet ends the
connection; a queue of 64 waiting intents drops the rest. `say` is not queued:
the server emits a `chat` event to everyone in the speaker's zone.

**Down (server to client).** 32 `HELLO_OK`, 33 `RESULT {op, ok, error, ...}`
(answers to register, login, list, create, delete, enter, logout, with the
character list where it applies), 36 `ZONE {name, ...}` (a zone's static part:
sent before the first snapshot and whenever the player's zone changes, and
on `ZONE_REQ`), 37 `SNAPSHOT {t, base, d, e}`, 38 `KICK {reason}`.

**Snapshots and deltas.** After every tick, each playing client is sent its
own snapshot of its own zone (the bodies in it, its ground, its private part,
team, question, ...) as a *state*: a dictionary of plain values, bodies as
sparse dictionaries of the fields that differ from a new `Body`. `SNAPSHOT.d`
is the difference between that state and the state of tick `base`, the last
tick the client acknowledged (`base` is -1, a whole state, when there is none
or it is too old; the server keeps the last 64 states per client). A
difference has four maps: `s` set, `p` patches of dictionaries (recursive), `b`
changed bytes of byte arrays (the seen-tiles flags) and `r` removed keys. The
client applies it to a copy of its state of tick `base`, acknowledges the new
tick, and if it no longer has `base` or the difference does not fit it sends
`ACK -1` and gets a whole state. Events (`e`) are sent once, with the snapshot
of their tick. Measured here: a whole state of the shipped world's first zone is
about 18 KB, a delta while walking about 500 bytes, a calm tick 40 bytes.
Interest management is the zone: a player is sent nothing of other zones
(the zones beside it come with SV7's map view if wanted).

**Login.** A password is checked off the tick's thread: the server reads the
stored hash on the tick's thread, a `Thread` runs `Accounts.check_password`
(and `hash_new` for a registration), at most 2 at once (`NetServer.MAX_JOBS`,
section 16 says why), and the tick stores the result. The test runs 300 ticks
while one 200,000-round check goes on.
`ENTER` puts the character in with `Play.login`; the same character cannot be
in twice.

**A dropped link** (the socket closes, or 30 s of silence): the body stays in
the world for `GRACE_TICKS` (100: five seconds), still a body in the field
(it can be hit; in a town it is safe); the same account entering the same
character in that time gets the same body back; after it the character is
saved and taken out (`Play.logout`). `LOGOUT` is immediate.

**Not here** (later): chat filter and rate limits (SV8), the client's login
and character screens and reconnect (SV7), the view over `NetLink` (SV7:
`NetLink` has the `GameLink` surface, not the creation-screen extras of
`LocalLink`), a headless server loop with a real clock, signals and logs
(SV6: `NetServer.advance` is the loop), a thread for the world itself.

### 11. SV6 design: the headless server (written 2026-12-03, Server line)

Files: `server/main.gd` (entry), `server/game_server.gd` (the clock, saves,
admin commands), `server/admin.gd`, `server/server_log.gd`,
`server/world_store.gd`, `tools/server_run.sh`, `tools/server_admin.sh`,
`Dockerfile`, `export_presets.cfg`. The rules in `sim/world.gd` are untouched;
what changed there is persistence only (below).

**Run it.** `tools/server_run.sh [--data <folder>] [--port 7777] [--address
127.0.0.1] [--admin-port 7778] [--autosave <ticks>]`, which runs
`godot --headless --path . --script res://server/main.gd`. Everything lives
in the data folder: `accounts_data/` (SV4), `world/` (zone files and
`meta.json`), `logs/server.log`.

**The clock.** `GameServer.process(delta)` runs the ticks that `delta` seconds
make, 20 a second, at most `MAX_CATCHUP` (5) in one call. When more are owed
(a pause, a stalled machine) the rest is dropped and logged (`behind by 2.95 s:
ran 5 ticks and dropped 55`), never run in a burst. Each tick is timed; a line
with the average and maximum comes every 400 ticks (20 s), and a tick over
40 ms (budget 50) gets its own warning line. The world's hour and weekday
follow the machine's clock every minute. The clock is in the server, not the
world: tests drive `process(0.05)` by hand.

**Saves.** Characters: `Play.after_tick` every `autosave_ticks` (1,200, a
minute), on logout, and at shutdown (SV4). The world: every 6,000 ticks
(5 min), a folder with one file per zone (only zones changed since the last
save, `World.save_state(true)`) and `meta.json` (clock, dice, teams, roster,
events) written last, each file by temporary name and move (`WorldStore`).
The state is made on the tick's thread (tens of milliseconds, logged); the
files are written by another thread. A failed write marks every zone changed.
Players are not in the world files, and a team that had players in it keeps
only what is left (two or more members, else it is dissolved) when the world
is loaded (`World.load_world_state`; `save_state` and the load paths became
safe with no first player, the only change in `sim/world.gd`).

**Stopping.** GDScript cannot trap a signal (measured: SIGTERM kills the
process outright). So `tools/server_run.sh` runs godot as a child, traps
SIGTERM and SIGINT, and makes the file `<data>/STOP`; the server looks for it
four times a second, then logs everyone out (saving each), waits for a world
write in progress, writes the world and exits 0; the script exits with its
status. The same file can be made by hand, or the admin command `stop` does it.
The container's entry point is the script, so `docker stop` is a clean stop.
A kill -9 loses at most one autosave interval of characters and one world
interval of the world.

**The admin channel.** Lines of text over TCP on `127.0.0.1` only (the choice:
no new protocol, no extra dependency, nothing to expose by accident; remote
admin is an SSH session or `docker exec` to the machine). One command a line,
the answer, then a line `ok`. `tools/server_admin.sh "<command>"` sends one.
Commands: `who` (name, account, level, zone, link up or lingering), `status`,
`save` (characters now, world write started), `say <text>` (an `info` line to
everyone playing), `kick <name>` (by character or account: saved, out of the
world at once, link closed), `stop`, `help`. Up to 4 connections, lines up to
512 bytes. `--admin-port 0` turns it off.

**The log.** `logs/server.log`, one line each with the time, a level and the
text, also printed so a container's log sees it; at 1 MiB it becomes
`server.log.1`, the older ones shift up, and the sixth is deleted.

**Container and export.** `Dockerfile`: a Debian slim image with the Godot
Linux binary (the build downloads it and stops unless a `GODOT_SHA512` build
argument matches), the project's `sim/`, `server/`, `content/`, `maps/`,
running as a normal user, data in the volume `/data`, entry point the launcher.
`export_presets.cfg`: a "Linux Server" preset (dedicated server, the same
four folders). **Neither has been built or run here**: building needs the
download and the export templates, which are for the owner to say yes to.

**Tests** (`tests/test_server.gd`): log rotation; the world's files and a
reload that goes on identically; the clock (one tick for a tick's time, four
for 0.2 s, at most five after a 3 s pause, no burst after); the admin
commands over a real socket; a restart of the server object on the same folder
(the character where it was, the world at its tick); and a **real server
process** started through `tools/server_run.sh`, played on over a socket,
stopped with SIGTERM, started again, and the character found where it was
(`test_signal_stop_and_restart`, about 6 s, in the slow group).

**Left.** TLS and rate limits (SV8); the first ticks of a freshly started
full world can take over 100 ms (a warning line each) while the zones wake:
worth a look in SV8's long-tick alert; the world's own file layout keeps
the first-player fields empty for the offline game's reader (`player: {}`).


### 12. SV7 design: the client (written 2026-12-03, Server line)

**The screens** (`view/online.gd`, static functions on the main scene, state in
`main._online`; the game's own panel style and fonts):

1. *Start menu*: "Play online" or "Play offline". Offline is the game as it was
   through `LocalLink` (the saved character or the creation screen), untouched.
   `main.show_start` (default true) lets the robot and the tools skip the menu.
2. *Login / create account* (two tabs): server (default `localhost:7777`,
   remembered with the account name in `settings.cfg`, never the password),
   account, password; creation also email and the password again, with the
   SV4 rules in words. Mistakes the client can see (different passwords,
   a bad name or email, a short password) are said without a trip to the
   server; the rest come from the server in its own plain words (wrong name or
   password, name taken). A server that is full or of another version closes
   the connection with a `KICK` reason, shown as a sentence.
3. *Character list*: up to 10 (`n of 10 places used`), each with Enter and
   Delete (Delete asks again, naming the character). New character reuses
   today's creation screen: its Create sends `CREATE` instead of starting a
   world, its Back returns to the list.
4. *In the game*: `main.link` is the `NetLink`, so every panel, key and click
   works as offline. F9 and the menu's button (now "Log out  F9") log out to
   the list. Autosave and F5 do nothing online (the server saves).
5. *A dropped link*: the picture stays, with "Reconnecting... (try n of 5)";
   each try is a fresh connection, login and enter of the same character
   (the server's 5-second grace period gives back the same body); after five
   tries the login form comes back with "Lost the connection to the server."

`_process` pumps the `NetLink` while the screens wait (`Online.process`); in
the game the link's own `advance` does it. Small hooks in `main.gd`:
`show_start`, `_start_offline`, `_reset_view` (what `_start_world` did after
making a link), `_creation_back`, and the guards above.

**Tests.** `tools/online_robot.gd` (in `tools/robot_all.sh`, after the four
offline windows): a real server in the same process, the real window, only
the screens' own buttons: start menu, account creation with its refusals,
character creation with Back, entering, a walk, F9, wrong and right password,
enter again at the same tile, link dropped and recovered, server stopped and
the fall back to the login form (35 checks). The offline robot is unchanged
(74 + 22 + 106 + 172).

**Not here** (later): TLS (`wss://` is accepted in the address field; the
reverse proxy is SV8), a password-reset screen (SV8), remembering the
password (never), the chat box talking to other players beyond what the game
already shows (SV3's events).

### 13. SV8 design: hardening (written 2026-12-03, Server line)

The server does not trust the client. What it has is `sim/link/wire.gd`
(shape of every intent) and the rules (whether the move is allowed); a client
that is not the game can send anything the first accepts. Each piece below has
its tests in `tests/test_hardening.gd` and `tests/test_forged.gd`.

**13.1 Rate limits** (`server/limits.gd`; time is the server's own, from its
tick count, so tests drive it by hand):

| What | Limit | Then |
|---|---|---|
| intents, per connection | token bucket: 40 a second, burst 80 (the game sends at most one per held key per tick) | the excess is dropped; more than 300 dropped in a row without a clean packet ends the link ("too fast") |
| chat (`say`), per connection | burst 5, then one every 2 s | dropped |
| login, per account (any case) | 3 failures are free; then a lockout of 5 s that doubles with each further failure, up to 15 min; a good login clears it | "Too many tries. Wait n seconds" (the right password too, while it lasts) |
| login, per address | 12 failures free, then the same doubling, for every account from that address | same |
| account creation, per address | 5 an hour | "Too many accounts have been made from your address" |

Behind the reverse proxy (13.5) every connection arrives from 127.0.0.1, so the
per-address limits become one shared count until the proxy's real address of
the client is read (an `X-Forwarded-For` header is not exposed by Godot's
`WebSocketPeer`; the alternative is the proxy limiting by address itself, in
the Caddyfile). Left open, written in 13.9.

**13.2 Names and chat** (`server/name_filter.gd`, list in
`server/blocked_names.txt`, a file of the same name in the data folder adds to
it): `=word` reserves a name (refused when the name is exactly that), plain
`word` is refused anywhere inside a name and masked in chat. Compared after
folding (lower case, 0 1 3 4 5 7 @ $ read as letters, spaces and punctuation
dropped). Applied to account names, character names and chat. The starting
list is short and the owner's to extend; the server reads it at start.

**13.3 Every intent, and what refuses it.** The wire checks shape and range
for all (`INTENTS_ARGS`); `move` is one step along one axis. The rules below
are the same ones an adventurer or a creature obeys, so a forged intent meets
the check the game itself meets. Each is tried forged in `test_forged.gd`.

| Intent | Checked on the server |
|---|---|
| `move` | alive, `move_at` cooldown (six in one tick make one step), blocked tile, occupied tile, water without a boat, Relic bearers in towns |
| `attack` | alive, `attack_at` cooldown, stamina, only the faced tile, not with a bow, `_can_harm` (safe mode, side, towns) |
| `shoot` | ranged weapon, ammo in the bag, distance (`Combat.reach`), line of sight, `_can_harm`, not in town, stamina, cooldown |
| `throw_item` | the item is thrown kind, in the bag, level, target alive and harmable, range, line of sight, stamina, cooldown |
| `cast` | spell exists in the class's book, known, gate (skill/level), held rule, own or shared cooldown, mana or stamina, then the kind's own range and target checks |
| `use_item`, `equip`, `unequip` | item exists, is in the bag (or the slot worn), class/army/level allow it, item cooldown, bag space |
| `gather`, `craft` | alive, cooldown, the faced tile or artisan, recipe exists for that trade, skill, materials |
| `buy`, `sell` | not a ghost, not in an enemy town, facing a vendor, item in the shop list or in the bag, gold, bag space, `no_sell` |
| `deposit`, `withdraw`, `deposit_gold`, `withdraw_gold` | facing a banker, the item or amount is in the bag or vault (amounts are not negative: the wire), vault and bag space |
| `pickup` | alive, a pile on the tile, not another's kill while it is theirs (`loot_owned_by_other`), bag space |
| `talk`, `answer`, `accept_invite`, `leave_team`, `set_team_hold` | a person within reach, an offered option, an open invite, a team |
| `touch_priest` | ghost, a healer on the tile, adjacent |
| `hide`, `meditate`, `ride`, `toggle_safe_mode` | own state only: alive, not mid-fight or in town where the rule says so |
| `set_hot`, `clear_hot` | slot in range (wire: 0 to 20, then the hotbar's own size), item or known spell |
| `say` | length (wire: 200), control characters stripped, the chat rate and the name filter |

What was added by SV8: the diagonal move (the wire accepted a step of (1, 1)),
the per-connection rates, and the filter. The rules needed nothing: every
forged intent in the tests (too far, no line of sight, on cooldown, no mana,
an item or gold that is not the sender's, another's loot, a spell the class
does not know, an item that does not exist, a vendor or banker that is not
there, a dead sender) leaves the sender and everyone else unchanged.

**13.4 The admin token.** The admin port (127.0.0.1 only) wants `auth <token>`
as the first line of a connection. The token is a random secret in
`<data>/admin_token`, made on the first start, mode 0600 (a file found with
wider rights is set back to 0600, and without that the admin channel does not
start). A wrong token or a command first gets `denied` and the connection is
closed; the attempt is logged. `tools/server_admin.sh` reads the file
(`ARGENTAO_DATA`, default `./server_data`, `/data` in the container) or takes
`ARGENTAO_ADMIN_TOKEN`. Comparison does not stop at the first different byte.
A process running as the same user can read the file: the token keeps out
other users and other containers, not the server's own account.

**13.5 TLS by a reverse proxy.** `deploy/Caddyfile.example` (Caddy gets and
renews the certificate; the game server stays on 127.0.0.1), and the whole
setup, firewall and systemd unit in `docs/DEPLOY.md`. Nothing is installed by
the repository. The client takes `wss://` addresses, and a bare domain name
with no port as `wss://` on 443 (`view/online.gd`, tested).

**13.6 Backups.** `deploy/backup.sh <data> <dest> [keep]` writes a dated
`argentao-YYYYmmdd-HHMMSS.tar.gz` of `accounts_data/` (accounts, characters
and friends/mutes in `social/`), `world/`, `bans.json`, `reports.json`,
`penalties.json`, `moderation.log` (and its rotated `moderation.log.1`), `trades.log` (and `trades.log.1`), `trade_pending.json` (only exists during a trade's two saves), `blocked_names.txt` and `min_version.json`
(each when it exists; not the admin token, `STOP` or the logs; the report and
penalty files hold other players' words, so keep the backups private), asking
the running server to `save` first when the
admin channel answers, and keeps the newest `keep` (14). Every file the server
writes is whole (written aside and moved), so a copy taken while it runs holds
whole files; the world's zones may be a few minutes apart, which the server
loads fine. `deploy/restore.sh <file> <data>` refuses while the server runs,
unpacks beside the folder, looks (accounts_data; the world's `meta.json`), then
moves the folder's own files aside (`*.before-restore-<date>`, nothing deleted)
and the backup's in. Test (`test_backup_and_restore`): a server with an account
and a character, backed up, restored into an empty folder, a new server on it
with the world at its tick, the same password, the same character entering;
pruning; a restore over files; a bad file refused. Taking the copy off the
machine is the operator's (`docs/DEPLOY.md`).

**13.7 Alerts.** A tick over 40 ms (`warn_tick_ms`; the budget is 50) is a
`WARN` line in the log as before and is now counted; so is a stall that made
the clock drop ticks (SV6). The admin `status` carries the count
(`n long ticks (over 40 ms)`) and, for a minute after any such event, starts
with `ALERT: a tick took 63.2 ms and the clock fell behind and dropped ticks in
the last minute.` An operator's own monitor (a cron that greps `status` for
`ALERT`, or the log) can mail or message from there; the server sends nothing
itself. Test: `test_long_tick_alert` (a limit of 0 ms; a 3-second stall).

**13.8 Password reset.** Built behind a mail interface; **the owner chose
Resend** (DECISIONS 106ad7c6): `server/http_mailer.gd` already speaks its API
(`provider: "resend"` in `<data>/mail.json`: one POST to `/emails` per mail with
the key as a bearer token, on a worker thread, three tries on a network error,
5xx or 429, the key and the whole address never logged, tested against a local
fake endpoint in `tests/test_server.gd`). No separate Resend class was needed:
the one HTTP mailer carries both Brevo's and Resend's request shapes. What the
owner sets up is in docs/DEPLOY.md ("Mail for the reset code").

- *Asking.* The login form's "Forgot your password?" opens one screen with two
  steps. "Send me a code" sends `RESET_REQ {name}`. The answer is always the
  same ("If that account has an email address, a code was sent to it..."),
  whether the account exists, has an address, or the mail could be sent: nothing
  to learn about who has an account. Limits (every ask counts, existing name or
  not): 3 an hour per address, one per 5 minutes per account name.
- *The code.* 12 characters from a 32-letter alphabet without 0 O 1 I (60
  bits), shown `ABCD-EFGH-JKLM`, read however it is typed. Only a salted SHA-256
  of it, its expiry (30 minutes) and the tries left are stored, in the account
  file (`reset`); the public view of an account and the character list never
  carry it. A fast hash is right here: the code is random, short-lived and
  limited to 5 tries, unlike a password. A new request replaces the old code.
- *Using it.* `RESET_DO {name, code, password}`: the password length is checked,
  the same lockouts as a login apply (a wrong code counts as a failed login for
  the account and the address), the code is checked in constant time, and a
  wrong one spends a try (5 kill it). A good one hashes the new password on a
  thread like a login, then `finish_reset` writes it and deletes the code in one
  write, so the code works once even when two requests race. The lockout of that
  account is cleared. Old sessions are not cut (a player already in the world
  stays; the next login uses the new password).
- *The mail interface.* `server/mailer.gd`: `send(to, subject, body) -> bool`
  and `describe()`. The base class is "no mail service": it sends nothing, and
  the log says "could not be mailed". `server/fake_mailer.gd` keeps what it was
  given (`sent`, `last_code()`), used by the tests and the online robot;
  `GameServer.start` takes `mailer` in its config. A real one is a subclass
  (an SMTP relay or an HTTP mail API) written when the owner picks the service.
- *Tests.* `test_password_reset_accounts` (code format, only a hash stored,
  typing, expiry, tries, single use, the old password gone) and
  `test_password_reset_over_the_wire` (the same answer for a ghost, mail
  content and address, the limit, wrong code, short password, once only, a
  failed mail, a late code); the online robot walks the screens (35 checks).

**13.10 Deleting a character or an account (2026-12-04).** A player deletes
a character from the lobby (`Wire.DELETE`); `NetServer.delete_character`
refuses while it is in the world ("log it out first", so a trade or a save
cannot meet a vanished body), then removes the file and takes the **name**
out of every account's friend list and request list (`Social.forget_character`;
friend entries are by name and account, so a dead name would otherwise be
inherited by whoever picks it next). If the account has another character of
the same name (names are not unique) the entries stay. A pending trade
journal marks a deleted character's side done (`Accounts.has_character`).
The owner deletes a whole account from the admin channel:
`delete account <name> yes`. It removes the account's players from the
world, the account file (hash, email, reset code), its characters, its
friends file, its entries in everyone's friends, requests and mutes, and
closes the open reports about it (kept 90 days like any closed one). **Bans
stay** (deleting an account does not lift one), as do the moderation and
trade logs, which are records. There is no client button for deleting an
account yet; it is the owner's command.

**13.11 Character names are unique (owner decision 2026-12-04).** Compared
without case and with the edges trimmed ("aria", " ARIA " and "Aria" are one
name). `Accounts.create_character` refuses a taken name with
`{"ok": false, "error": "That name is taken. Choose another.", "code":
"name_taken"}`; the wire's create result carries the same `error` text and
`code` (new key; old clients show the text). A name index
(`Accounts._names`, lower-case name to character id) is built from the files
at the first need and kept by create, delete character and delete account:
**a deleted character frees its name** at once. Files from before the
rule are fixed once at server start (`fix_duplicate_names`): the oldest
account keeps the name, a later twin gets the first free number added ("Zed",
"Zed2"), its friend entries are dropped (they pointed at the old name) and a
WARN line says so in the log. An old one-player save brought in under a taken
name is numbered the same way. So `find_playing(name)` and friends by name
mean one character. Nothing renames a character later (no rename feature).

**13.12 Email confirmation (owner decision, DECISIONS 37a96589).** A new
account must confirm its address before it can log in. Same machinery as the
reset code (13.8): a 12-letter code from the 32-letter alphabet, shown
`ABCD-EFGH-JKLM`, only its salted SHA-256 hash is stored in the account file,
it works once, for 30 minutes, with 5 tries; asking again is limited like
resets (`limits.reset_allowed`), failed tries count like login failures.
Flow and wire (`Wire.CONFIRM` 17, `Wire.RESEND` 18; client `confirm_account`,
`resend_code`):
- `REGISTER` stores the account unconfirmed and mails the code; the RESULT is
  op `register`, ok, with `confirm: true` and a `message`. No session.
- `LOGIN` of an unconfirmed account (right password) answers op `login`,
  failure, `code: "unconfirmed"`, no session. A wrong password answers as before.
- `CONFIRM {name, code}`: right code confirms and logs in; the RESULT is op
  `confirm` with the character list, like a login (the connection is in the
  lobby). A wrong, spent or expired code: "That code is wrong or has run out."
- `RESEND {name}`: mails a new code (the old one stops working); the answer is
  op `resend` with the same `message` whether or not the account exists or waits.
- Unconfirmed accounts are deleted after 7 days (`UNCONFIRMED_DAYS`, checked
  hourly); name and email are free again. Each deletion is in the server log
  and counted in moderation (`net.penalties`) and the ops log.
- Existing accounts load as confirmed. `--no-confirm` turns the requirement
  off (local and test servers with no mail service; the real server defaults to
  confirming and warns in its log when no mail is set up). Tests and robots use
  `FakeMailer` and `last_code()`; `tests/test_hardening.gd` and the online
  robot run the whole flow.

**13.13 The load line (2026-12-04).** Admin `status` now ends with a second line, and the same line goes to the log at the
end of every window (400 ticks, 20 s): `load: tick avg 4.2 p99 9.1 max 12.0 ms, over 50 ms: 0, dropped: 0, long: 0;
cpu process 180%, cores 61 40 12 8 ...%; net out 85 KB/s in 6 KB/s; mem 412 MB (peak 430); ai 1.8 ms (world step 3.1 ms);
zones: thornhold 2.1 ms/step 40p, ...; latency avg 38 p95 70 max 120 ms (40 players)`. What each is and costs:
- **tick time, missed ticks**: the window's own tick durations (avg, p99, max), ticks over 50 ms, ticks the clock dropped
  (catch-up cap) and ticks over `warn_tick_ms`; all already counted.
- **cpu**: per core and the process (100 = one core; the world, hashing jobs and the save thread add), read from `/proc` once
  a window; Linux only, "n/a" elsewhere.
- **net**: bytes sent and received per second (`NetServer.sent_bytes` / `recv_bytes`), counted per packet.
- **mem**: static memory now and its peak.
- **ai**: creatures + adventurers + townsfolk time per tick from the world's profile, which is now **on by default** in
  `server/main.gd` (`--profile 0` turns it off; measured: 1.06 against 1.11 ms a step in the shipped world).
- **zones**: the three heaviest by a running average of one step (`World.zone_us`, two clock reads a zone step), with the
  players in them; a far zone steps every few ticks, so this is per step, not per tick.
- **latency**: from a snapshot's send to its acknowledgement, per connection (a running average of the last acks), shown as
  average, p95 and max over the players. It includes the client's frame time, which is what the player feels.
Code: `server/metrics.gd`; test `test_load_line`.

**13.9 Open, and left.**

- **The Resend account, key and sending domain** (the owner's: no sign-up, key
  or real send was made; the code is written and tested against a fake endpoint,
  so the first live send is the real test: `mailtest <address>`). Steps in
  docs/DEPLOY.md.
- **The client's real address behind the proxy.** Per-address limits (13.1)
  see 127.0.0.1 for everyone while Caddy is in front. Either Caddy limits by
  address itself (its rate-limit module) or the server reads `X-Forwarded-For`
  once Godot exposes the upgrade request's headers (it does not today); until
  then the per-address numbers act as one shared count: raise them or keep them
  and rely on the per-account ones.
- Argon2id for passwords is the Engine line's, in `native/`, later (the
  hash is self-describing and upgrades on login).
- Reset by email address rather than account name (it needs a lookup by email,
  an index the account store does not have yet).


### 14. SV3: zones that stand alone (written 2026-12-03, Server line)

Two commits, each green (test_all at 0, the offline and online robots passing).

**Part 1, `c4ae965c`: each zone its own dice.** `_use_zone` makes the zone's dice
the world's `rng` (`Outline.zone_rng`, which the outline catch-up already used:
seeded from the world's seed and the zone's name, kept on the zone record,
saved in the zone's part). The first zone keeps the plain seed, so a one-zone
world (most tests) rolls as before. `world_dice` (seeded from the seed, saved
as `rng`) is for what is not in a zone: the finish phase (sessions, events).
The order the zones run in no longer changes what happens in them
(`test_zone_order_does_not_matter`: the same world run with the zones in the
reverse order ends the same; it fails with one shared dice). **This changes the
dice, by design: `tools/same_world.sh` differs from the commit before `c4ae965c`;
the new reference world is `c4ae965c` itself** (every later commit is compared
against its own parent as always).

**Part 2, `9a5154f8`: the queue of things for the world.** From `step_begin` to
the end of the last zone's step `_ticking` is true. In that time:

- `_emit` appends to the zone in use's own `events` list, not the world's;
  an event for a player of another zone (a `global` one, or `to_player`)
  goes to the zone's `outbox` as `{"k": "hear"}`;
- `travel` (a body crossing an exit, a boat, anything that sets a body in
  another zone) leaves `{"k": "travel", body, zone, at}` in the outbox of the
  zone the body is in, and returns true; the body stays where it is;
- when the last zone has run, `_apply_outboxes` goes through the zones **in
  the order they ran**: their events join `World.events`, the heard-elsewhere
  events reach their players, the bodies arrive (`_travel_now`). Then the
  finish phase (outline catch-up, sessions, events, teams) as before.

So a body acts once a tick by construction (ENGINE 7.4 T2): `_extra_turn` is
gone. A zone writes only to its own records and its own outbox, which is what
running zones on several cores needs. Outside a tick (intents applied before
`step_begin`, a login, tests) everything is immediate as before.

**What the spec asked for and is not here.**

- *No "zone in use"* (ENGINE 7.1 point 2): `_use_zone` is still how the rules
  reach `map`, `entities`, `occupancy`, `ground` and now `rng`. Taking it out
  means giving every function in `world.gd` (about 4,500 lines, 54 call sites
  of `_use_zone`/`_settle_zone` and the helpers in `sim/`) the zone it works on:
  a rewrite of every rule at once, in the file the Engine line is editing for
  TWEAKS R3 to R7. It is a translation the C++ port does naturally (E4), where
  a zone is an object. The zone's state is now all reached through the zone
  record, so the port starts from a clean shape. Left for E4 unless asked.
- *Each zone its own range of new ids*: `_next_id` is still one counter. Only
  `populate`, adventurer arrivals and events make bodies, and those run in
  `add_zone` and the finish phase, not in zone steps, so nothing in a step
  races for it; with zones on several cores (S10) it becomes a range per zone.
- *Team change, war points, bank and market*: war points and teams change
  state on bodies and `groups`, in the finish phase or by a body's own
  intents, not from inside another zone's step; nothing in a step touches
  another zone's records except the two cases above. No further entries
  were needed; the queue takes a new kind when one appears.

### 15. CL2: "update needed" (written 2026-12-03, Server line)

The first packet says which game the client is; a server that needs a newer
one answers instead of closing in silence. The Client line builds its update
screen (CL6) against this.

**Versions.** `res://version.json` (the Client line's CL1) holds
`{"app": N, "pack": N, "wire": N}`; `sim/link/versions.gd` `read()` returns
it, with 0 for what is missing. A server may add `min_app` and `min_pack`
(the oldest it accepts). The wire number is always the code's own
(`Wire.VERSION`, now 1), never read from the file.

**Up: HELLO (type 1)** payload `{"v": wire, "app": int, "pack": int}`. The
`NetLink` fills `app` and `pack` from `version.json` at `connect_to`; tests
replace `link.app_version` / `link.pack_version` before connecting.

**Down: UPDATE_NEEDED (type 39)** payload
`{"reason": "app" | "pack" | "wire", "app": S, "pack": S, "min_app": M, "min_pack": M, "wire": W}`:
the server's own app and pack, the oldest it accepts, and its wire version.
It is sent as the answer to HELLO, then the connection closes (after a short
delay so the packet flushes). Nothing is logged by the client as an error.

| Client says | Server answers |
|---|---|
| `v` is not the server's wire version | UPDATE_NEEDED reason `wire` (also when the first packet's version byte differs) |
| `app` below `min_app` (or not a number) | UPDATE_NEEDED reason `app` |
| `pack` below `min_pack` | UPDATE_NEEDED reason `pack` |
| otherwise | HELLO_OK, as before |

**Which minimum.** The server's own numbers come from its `version.json`
(`min_app` / `min_pack` there are the default floor). A file
`<data>/min_version.json` `{"app": N, "pack": N}` overrides the floor, and
config keys `app`, `pack`, `min_app`, `min_pack` override both (tests).
With nothing set, the floor is 0 and everybody is accepted. The server
logs one `versions:` line at start.

**Across wire versions.** Only the 2-byte header (`[version][type]`) and the
tagged value are assumed stable. `Wire.peek(bytes)` decodes a packet of any
version byte. A client that gets a packet of another version reads KICK and
UPDATE_NEEDED through it; a server that is older than the client answers with
its own version byte, so the client sees `update.reason == "wire"` and
`update.wire == the server's version`. Any other packet of another version
also ends the link the same way. A newer server's
refusal of an older client therefore reads as "a new version is needed".

**The client.** `NetLink.update` is the answer ({} when there was none);
`kicked == "update"`, `phase == "closed"`. `view/online.gd` says "A new
version is needed" (or, when the server's wire number is lower than the
client's, that the server is older than the game and to try later), then
calls `main._on_update_needed(info)` once with that dictionary, unless the
server is the older one. `view/main.gd` has the empty hook; the Client line's
update screen fills it in.

Tests: `tests/test_update.gd` (group `update`).

**The client ships no `server/`** (2026-12-03). What the screen checks before
it sends (a name of 3 to 20 letters, digits or underscores; an address; a
password of at least 8; at most 10 characters an account) is
`sim/link/account_rules.gd`, shared and pure. `server/accounts.gd` takes its
constants and checks from there, so there is one body of each.
`view/online.gd` loads nothing from `server/`; `test_no_server_files_in_the_client`
(group `client`) fails if any file of `view/`, `sim/` or `scenes/` does. The
macOS client preset can therefore add `server/*` to its `exclude_filter`.

### 16. Argon2id passwords (written 2026-12-03, Server line)

`server/password.gd` keeps two schemes, each written in the stored text:

- `argon2id$v=19$m=<KiB>,t=<passes>,p=<lanes>$<salt>$<hash>` (salt and hash in
  base64 without padding, as the reference writes it), made by the Argon2
  reference code in `native/third_party/argon2/` (CC0, licence in
  `engine/THIRD_PARTY.md`) through the class `ArgentaoPassword`
  (`native/src/argentao_password.*`: the raw tag only; the text is built and
  read in GDScript).
- `pbkdf2-sha256$<rounds>$<salt>$<hash>`, from Godot's `Crypto`, as before.

**The numbers: m = 65,536 KiB (64 MiB), t = 4 passes, p = 1 lane, a 16-byte
salt, a 32-byte hash.** Measured on the dev Mac (2026-12-03, load average
about 16): 174 ms a hash (3 runs: m=64 MiB t=3 119 ms, t=4 174 ms, t=5
215 ms; m=128 MiB t=3 290 ms). OWASP's minimum (19 MiB, t=2) took only 17 ms
with the reference code, so it would be far too cheap for the 100 to 250 ms
aimed at. Each hash holds 64 MiB while it runs, so the server hashes on
worker threads (never in the 20 Hz tick, for both schemes: PBKDF2 and Argon2id
go through the same `NetServer._start_job`), **at most 2 at once** (128 MiB at
the peak). Up to **8** more wait, one per connection, first come first served;
a ninth is refused at once with "The server is busy. Try again in a moment."
(the client shows it as the answer to that login, register or reset; it
counts as no failed try). With a hash taking about 110 to 175 ms, the 10
the server holds clear in about 1 s, and the login lockouts (section 13)
still apply before any of this. Measured by `tests/test_net.gd`: 5 logins
at once at the real cost leave the longest tick at under 1 ms (the bound is
175 ms) with 2 hashing at most, and 13 at once make 10 log in and 3 refused. The reference implementation was checked against its own vectors
(`tests/test_native.gd`, `tests/test_password.gd`).

**Behaviour.**
- `hash_password(password, rounds)`: with `rounds` the real cost (`ROUNDS`,
  the server's default) and the library loaded, Argon2id; otherwise PBKDF2
  at `rounds` (the tests ask for a few rounds to stay fast).
- `verify` reads the scheme from the text. Both compare in constant time
  (every byte is looked at). An Argon2id hash that asks for more than
  1 GiB, 20 passes or 16 lanes, or is malformed, is refused, not run. With no
  library, an Argon2id hash never verifies (the server says so in its log).
- At a login, `check_password` already makes a new hash when `needs_rehash`:
  a PBKDF2 hash, or an Argon2id one with lighter parameters, becomes Argon2id
  with today's parameters, saved at once. An Argon2id hash is never replaced by
  a PBKDF2 one.
- **No library** (a checkout or the Docker image without `tools/build_native.sh`):
  new hashes stay PBKDF2 at 200,000 rounds, and the server logs one line at
  start: `passwords: PBKDF2 only (the native library is not loaded ...)`;
  with the library: `passwords: Argon2id (m=65536 KiB, t=4, p=1) ...`. Do not
  start such a server on a data folder that already holds Argon2id hashes:
  those accounts could not log in (the Docker image needs `build_native.sh`
  run for the Linux build first).
- Password reset (section 13) and account creation use `hash_password`, so
  they make Argon2id when the library is there.

Tests: group `password` (`tests/test_password.gd`): the reference hash, hash
and verify, PBKDF2 to Argon2id at a login with a wrong password refused, the
timing range, the fallback with the library switched off (`Password.native_off`),
damaged hashes. They skip with a note, and pass, where the library is not
built; `test_without_the_library` runs everywhere.

## 17. Bans (owner, 2026-12-03)

The owner bans **by account, by internet address, or both**, through the admin
channel (`tools/server_admin.sh`, section 11). Code: `server/bans.gd` (the
list), `NetServer.enforce_bans` and `GameServer._ban_command`.

**Commands** (one line each, answers in plain words):
- `ban account <name> [reason]`, `ban address <ip> [reason]`: a ban takes effect
  at once; everyone it covers (a link from that address, any link logged into
  that account, a body still lingering after a dropped link) is told, saved,
  taken out of the world and disconnected. The answer says how many links were
  closed, and for an online account, which address it came from, so the owner
  can add `ban address` too. An address must be an IP (v4 or v6); an account
  need not exist yet. Banning again keeps the first date and takes the new reason.
- `unban account <name>`, `unban address <ip>`: removes it (says so if it was
  not banned). `bans`: the list, with reason and day.

**Refusals, in words the player sees.** A banned **address** is sent a
`KICK` with reason `banned` as soon as it connects (the client shows "You are
banned from this server."), so it cannot even try a login or make an account.
A banned **account** that logs in from another address gets the answer "This
account has been banned from the server." to its login, with no password
check (no hashing is spent) and no failed try counted. An online player is
sent the same `banned` kick. Account names compare without case; the account
and its characters stay in the saves, so an unban gives it all back.

**Where it lives.** `<data>/bans.json`, written whole through `Store`
(a temporary file, then moved over the old one, like the accounts) at every
change and read at start (the log says `bans: N on the list`). Not in
the world saves, so it holds through a world reset. A damaged file reads as an
empty list (as the other stores do): keep it in the backups (`docs/DEPLOY.md`).

Tests (group `server`): `test_bans_file` (add, case, reload, remove, no
file), `test_ban_account` (kick, out of the world, login refused, no failed
try, unban), `test_ban_address` (kick, new link refused, bad address, unban),
`test_bans_survive_restart`.


## 18. Chat, friends and reports (Client line, POLISH PO8 to PO10)

**18.1 Packets.** Client to server: `CHAT` 14 `{channel, to, text}`, `SOCIAL`
15 (PO9, PO10). Server to client: `CHAT_IN` 40 `{channel, from, text, to}`,
`SOCIAL_STATE` 41 (PO9). `Wire.VERSION` stays 1: the packets are additions.
`HELLO_OK` carries `"social": true`; a client sends CHAT only to a server that
said so (else `NetLink.chat` falls back to the old zone-wide `say` intent), so
a new client on an older server is not kicked for an "unknown packet". An older
client never sends them and ignores a packet type it does not know.
A new client's HELLO carries `"social": true` too (`Conn.social`); to a
connection without it the server sends a line as an `info` console line
("Name: text", "[Team] ..."), because an old client ignores `CHAT_IN` and would
be deaf (tested). The old world "chat" event over the snapshot is gone. **A
`min_pack` bump goes with the release that brings the chat**: raise `min_pack`
in the server's version.json and a client below it gets UPDATE_NEEDED (tested in
`test_chat_old_server_and_client`). The handler for `SOCIAL` and the sender
that uses it come in the same merge; `HELLO_OK.social` means chat and the
friends packets are both handled.

**18.2 Channels** (`server/chat.gd`): `say` reaches players of the speaker's
zone within `SAY_RADIUS` (12) tiles; `zone` everyone in the zone; `team` the
speaker's team wherever its members are (a message in words if there is
none); `whisper` one online character by name (any case) and the sender. The
old `say` intent now means `zone`. Every line: control characters and
invisible or reordering characters out (C0 and C1 controls, soft hyphen,
zero-width and bidi marks and overrides such as U+202E, line and paragraph
separators, BOM, tag characters), cut to 200, `names.mask` (SV8 13.2), then the one chat bucket per connection
(burst 5, one every 2 s); a line over the limit is dropped, and the speaker is told "You are talking too fast." at most once every 5 seconds. The chat holds the server only through a weak reference (no cycle). Whispers: at most 3 different people in 10 seconds.
A line goes to a recipient's connection only; nothing is stored but the report
ring below.

**18.3 What the server keeps.** The last 2000 lines in memory (`Chat.ring`:
time, channel, zone, speaker and account, target, text, accounts that heard it),
for reports (PO10): enough for a busy zone to still hold the lines of a report
filed a few minutes later. **Whispers are kept too** (their text, target and
who heard them), so a report can show them. They hold other players' words:
they stay in the server's memory (lost on a restart, so a report copies its
lines when it is filed) and are never sent to any client.

**18.4 Client.** `view/chat.gd`: Enter (a binding, `chat`) opens the line,
Enter sends, Esc closes; plain text is `say`; `/s /z /t /w Name text`
(`/w "Two Words" text`), `/r` replies to the last whisper. Lines show in the
console under the Talk filter, coloured by channel. Offline there is nobody to
hear: "Nobody hears you".

**18.5 Friends and mutes (PO9).** `SOCIAL` 15 `{op, name}` with op one of
`friend_add`, `friend_accept`, `friend_decline`, `friend_remove`, `mute`,
`unmute`, `list`; the answer is a line in the player's console and a fresh
`SOCIAL_STATE` 41 `{friends: [{name, online, zone}], incoming: [names],
muted: [names]}` (the names are for display). The server also re-sends the state about once a second (each connection on its own tick of the 20, with one name map per pass) when
it changed (a friend arriving or leaving, or moving zone).
- Friends are **characters by name**, kept per account. A request goes only to
  a character that is online now (the server knows its account from the
  connection) and must be accepted; each side is then in the other's list;
  removing takes both. A request to someone who has muted the asker is
  accepted quietly and goes nowhere.
- Limits: 100 friends, 100 muted, 30 waiting requests per account, 10 requests
  an hour per account, and `Limits.take_social` (burst 8, then one every 2 s)
  per connection.
- Mutes are kept **by account** (`{name, account}`; the account is read off the
  connection of the named character, or off the chat ring if it spoke
  lately): a muted player does not get through by using another of his
  characters, and a name deleted and made again by someone else does not
  inherit a mute. A muted account's chat (any channel) is not delivered to the
  muter.
- Stored: `<data>/accounts_data/social/<account>.json` (friends, incoming,
  muted), written whole through `Store`; a damaged file reads as empty. It
  holds other players' character names; it is part of `accounts_data/`, so the
  backups (13.6) already take it.

**18.6 Reports and moderation (PO10).** The owner's tools; everything here is
the server's own and **never sent to any client** (it holds other players'
words): `<data>/reports.json`, `<data>/penalties.json`, `<data>/moderation.log`.
- *Reporting.* `SOCIAL` op `report {name, reason}` (the friends window's Report
  button, or `/report Name why` in the chat line). The target is a character
  online now, or one who spoke lately (the ring, 18.3). The report keeps the
  reporter and target (character and account), the reason (cut to 200) and up
  to 20 of the last chat lines the reporter could see (heard or spoke). Limits:
  3 reports an hour per account, 1 per target per hour; not yourself. The
  reporter is thanked in words; the target is told nothing.
- *Warnings and mutes* (`server/penalties.gd`, per account). A warning is
  shown to the player as "[Warning from the server] ..." within a second if
  playing, else at the next time. A mute is for 1 to 43200 minutes; while it
  lasts `Chat.send` drops the account's lines in every channel and tells the
  player how long is left. Mutes and warnings survive a restart.
- *Admin commands* (`tools/server_admin.sh`; a character name or an account):
  `warn <name> <text>`, `mute <name> <minutes> [reason]`, `unmute <name>`,
  `reports [n]` (open ones, newest first), `report show <id>` (with the lines),
  `report close <id>`. Bans stay as in section 17.
- *The moderation log* (`<data>/moderation.log`, appended, one line each):
  every report and every admin action: warn, mute, unmute, kick, ban, unban,
  report closed. The server's own log also gets reports. Keep these files out
  of any public place. The backups (13.6) take them (Server line, deploy/backup.sh).
- *How long it is kept.* They hold players' words, so nothing is kept for
  ever: **a closed report is dropped 90 days after it was closed**
  (`Reports.KEEP_DAYS`); an **open report is never dropped**: past 1000 open
  ones (`Reports.MAX_OPEN`) a new report is refused in words until the owner
  closes some. **`moderation.log` is moved to `moderation.log.1` past 1 MB**
  (`Penalties.LOG_MAX`; one older file kept, the one before is deleted), so
  at most about 2 MB of it exist. Warnings and mutes stay on the account
  (penalties.json) until the owner removes them. Friend requests waiting in a
  list do not expire; a decline clears them (30 per account at most).

## 19. Trading (Client line, POLISH PO11)

**19.1 Packets.** Client to server `TRADE` 16 `{op, ...}`; server to client
`TRADE_STATE` 42. `Wire.VERSION` stays 1. `HELLO_OK` carries `"trade": true`;
a client sends TRADE only to a server that said so (`NetLink.trade`), so a new
client on an older server is not kicked, and an older client never sends or
sees them. Every field is type-checked before use. Every packet goes through
`Limits.take_trade` (ten at once, then one every half second).

| op | fields | meaning |
|---|---|---|
| `ask` | `name` | invite a character (any case) |
| `accept` / `decline` | | answer an invitation / end it |
| `offer` | `items {id: n}`, `gold` | replace this side's whole offer |
| `confirm` | `rev` | agree to the offers as of `rev` |
| `cancel` | | end an open trade |

`TRADE_STATE`: `{state: "asking" | "open", partner, incoming, mine: {items,
gold}, theirs, my_ok, their_ok, rev, settle}` (`settle`: ticks until a confirm
is taken; the server sends the state again when it reaches 0, so a window
enables Confirm only then), or `{state: "closed", reason, done?}` (`done` when it went through).
It is sent when something changed, to the side concerned. Words (refusals,
"Trade complete.") come as `info` console lines.

**19.2 Rules** (`server/trade.gd`, one trade per player at a time):
- *Asking:* within 3 tiles in one zone, both alive and not ghosts, neither in a
  fight (`Data.CALM_TICKS`), not enemy sides (`World.enemies`), not yourself
  nor your own other character (same account), the other not already trading.
  Five asks a minute per account. A character who muted the asker (by account,
  18.5) is told "Asked X to trade." and nothing starts. An invitation runs out
  after 30 s.
- *States:* `asking` then `open`. In `open` each side `offer`s: the offer
  replaces that side's whole offer, **clears both confirmations and moves `rev`
  on**. A `confirm` must name the current `rev` (a stale one only re-sends the
  state) and is taken only 2 s (`SETTLE_TICKS`) after the last change, so an
  offer changed an instant before a confirm cannot be clicked through. Nothing
  can be confirmed with both offers empty.
- *Offers:* at most 10 stacks, counts 1 to 100000, gold 0 to 10^9, all
  integers; an item must exist and be tradable: **not** `no_sell`, `permanent`
  (mounts, boats, ships) or `army` (rank gear). Equipped gear is not in the bag
  and cannot be offered (take it off first); the carried Relic is not a bag item.
  There are no quest-bound items in the content (quest rewards are ordinary
  items). The player must hold what is offered when it is offered; that is
  checked again at the swap.
- *Keeping:* each step the trade ends if either side is gone (dropped,
  logged out, kicked, lingering), changed zone, died or became a ghost, is
  farther than 4 tiles, or a fight started.

**19.3 The swap.** In the server's step, before the intents are applied, when
both confirmed the same `rev`: everything is read again from the bodies. Both
still here (see above); each side still holds every offered item in that count
and the gold; each bag has room after giving and getting (`Data.MAX_STACKS`,
new stacks counted); no purse past 10^9. Any failure: **nothing moves**, both
confirmations are cleared, `rev` moves on, both are told why, the trade stays
open, and a line `trade #N FAILED at the swap` goes in the log. Success: both
bodies change together in that one step (no escrow: nothing was held back
meanwhile), then:

**19.4 Crash safety (journal, rolling forward).** At the swap the server first
writes `<data>/trade_pending.json` = `{id, at, a: {account, char_id, content,
done}, b: {...}}` with the two complete characters (`World.player_save`) and
the time `at`. If that write fails, the bodies go back as they were, both
confirmations are cleared, the trade stays open and both players are told "The
trade did not go through" (logged, not counted). Then each character file is
saved and the journal deleted. A side is written only if its file's `saved_at`
is older than `at` (an autosave or logout after the swap is newer and must not
be overwritten); written sides are marked `done`. A failed file write keeps the
journal, the swap stands, no other swap runs, and it is retried every 20 steps
(the first failure and then once a minute are logged). At start, before the net
listens, `Trade.recover` validates the journal (a damaged one is logged and
removed), writes the sides the same way and deletes it; the log says so. A
healthy backup has no `trade_pending.json`; the backup names are unchanged
(`trades.log`, `trades.log.1`).

**19.5 Log.** `<data>/trades.log`, appended, one line per swap (time, trade
id, each side's character and account, items and gold given) and per failed
swap; moved to `trades.log.1` past 1 MB (the same rule as `moderation.log`,
`Penalties.append_line`). Server-only, never sent to a client; it holds
players' names, so it stays out of public places and goes in the backups with
`moderation.log`. Admin command `trades [name] [n]` shows the last lines (of
one player). Nothing is purged by date: the size rule keeps at most about 2 MB.

**19.6 Tests** (`tests/test_trade.gd`, group `trade`): the offer rules;
the whole trade over real sockets; the refusals (range, zone, ghost, fight,
enemy sides, muted, same account, ask limit, junk); the exploits: changing an
offer after the other side confirmed (stale rev ignored, no swap on an offer
the other did not see, offer and confirm in one burst), two trades at once
(busy, already trading, a second connection), the bag changing between confirm
and swap (items, gold, full bag, gold cap, zone), disconnects before and after
a confirm; the journal (failed second write, recovery with one, both or no old
file); and a fuzz of 1200 random operations by four players (ask, accept,
offer, confirm with right and wrong revs, cancel, drop a connection, move items
out of and back into bags behind the trade's back) that checks after every
operation that no item and no coin was made or lost and no bag broke its limit.
