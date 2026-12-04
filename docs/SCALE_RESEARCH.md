# Scaling research: what other online games do (read 2026-12-04)

Written by the coordinator from a web read of public sources (no downloads),
for the owner's target of **1,000 players at once** (DECISIONS 2026-12-04).
The measured study is `docs/SCALE.md` (Server line); this file is the
outside evidence it is checked against. Figures marked *(excerpt)* came
from search excerpts only; *(unverified)* found no source; "our inference"
is not a published number.

## Where we stand (Server line, first measurement, 2026-12-04)

- About 20 to 25 players per core before a tick passes 50 ms; at 55
  players the median tick is 221 ms and the server uses 953 MB.
- About 22 KB/s sent per player.
- The whole world ticks in GDScript; each player's update is built and
  diffed per player, per tick, in GDScript; one process, one core.

## What successful games do

1. **Split the world by zone; one thread per zone; several zones per
   process.**
   - Albion Online: about 600 clusters of about 1 km², each single-threaded
     with up to 300 players and 500 mobs; network, database and pathfinding
     on worker threads; players change server when they travel. About
     15,000 players on 8 machines of 10 cores (about 190 players a core, in
     C#). [Talk slides, 2016](https://www.slideshare.net/slideshow/albion-online-software-architecture-of-an-mmo-talk-at-quo-vadis-2016-berlin/62724504)
   - Old School RuneScape: one world, tens of thousands of NPCs and up to
     2,000 players on a 600 ms tick; gains came from a faster script
     runtime and a cache-friendly rewrite. [OSRS](https://oldschool.runescape.wiki/w/Update:More_Worlds,_More_Power:_The_Road_To_Greater_Capacity)
   - New World: about 2,500 players per world over 7 machines, each owning
     part of the grid *(excerpt)*. [AWS](https://aws.amazon.com/blogs/gametech/the-unique-architecture-behind-amazon-games-seamless-mmo-new-world)
   - Dynamic server meshing (SpatialOS): no official postmortem; critiques
     only. Not for us.
   - **For us:** our zones already own their state and dice (SV3), the same
     unit Albion and New World use. Our inference: native code reaches
     roughly 100 to 300 players a core for a 2D tile game, so 1,000 needs
     about 4 to 10 cores, or 2 to 4 processes split by zone.

2. **Interest management: shared per-cell lists, not per-player scans.**
   Unreal's Replication Graph exists because checking every actor against
   every connection was Fortnite's server bottleneck; each grid cell keeps
   its list and players copy the lists of nearby cells.
   [Epic](https://dev.epicgames.com/documentation/en-us/unreal-engine/replication-graph-in-unreal-engine)
   Albion uses a hash grid with an inner and outer radius so objects do not
   flicker in and out. **For us:** build one encoded block per cell per
   tick, once; a player's packet is the blocks around them plus their own
   private data. Cost goes from players × entities to cells + players.

3. **Small updates: deltas and compact fields.** Quake 3 diffs against the
   last snapshot the client acknowledged, a bit per changed field
   ([Sanglard](https://fabiensanglard.net/quake3/network.php)); Gaffer on
   Games shows quantising plus deltas cutting a stream about a thousandfold
   ([snapshot compression](https://gafferongames.com/post/snapshot_compression/)).
   WoW averaged about 2.6 KB/s per player *(excerpt)*. **For us:** 22 KB/s
   is about 8 times WoW; target 3 to 8 KB/s (tile positions fit in 1 to 2
   bytes; over TCP a plain diff against the previous tick needs no acks).

4. **Send less often than you simulate.** Source simulates at 66 Hz but
   sends 20 snapshots a second *(excerpt)*. **For us:** keep the 20 Hz
   rules, send near things at 10 Hz and far things less; the client
   interpolates tile steps.

5. **AI level of detail, with caps.** Unreal's Mass gives each entity a
   detail level by distance, a cap per level and its own update rate
   ([Epic](https://dev.epicgames.com/documentation/en-us/unreal-engine/overview-of-mass-gameplay-in-unreal-engine)).
   **For us:** our outline mode is one such level; make it three or four:
   full reasoner near players, a slower reasoner in neighbouring zones,
   scheduled outcomes far away.

6. **Stagger the thinking.** RimWorld runs rare work every 250 ticks and
   long work every 2,000 ([wiki](https://rimworldwiki.com/wiki/Tick)).
   **For us:** the utility reasoner every N ticks, phase `id % N` (stays
   deterministic), with reflexes and movement every tick.

7. **Wake, don't poll.** Albion ticks mobs on timers only when needed.
   **For us:** creatures with nobody near sleep (E5e already) and are woken
   by grid-cell events, the same grid the network uses.

8. **Data-oriented layout in native code.** Flat arrays per zone with
   integer ids, not objects or dictionaries (Mike Acton,
   [CppCon 2014](https://isocpp.org/blog/2015/01/cppcon-2014-data-oriented-design-and-c-mike-acton)).
   Godot Dictionaries keep empty slots by design
   ([Godot docs](https://docs.godotengine.org/en/stable/tutorials/best_practices/data_preferences.html)).
   **For us:** the C++ engine's hot/warm/cold layout (E2) is this; it also
   addresses our memory (about 17 MB a player today).

9. **Shared paths.** Flow fields to common goals and cached routes between
   zone exits ([Red Blob](https://redblobgames.com/blog/2024-04-27-flow-field-pathfinding)).
   **For us:** E3 already has flow fields for townsfolk; extend to exits
   and hubs, cache by (start cell, goal).

10. **Crowd safety valves.** EVE's time dilation slows one system's clock
    under load ([EVE](https://www.eveonline.com/news/view/introducing-time-dilation-tidi));
    Guild Wars 2 opens map copies as needed
    ([wiki](https://wiki.guildwars2.com/wiki/Megaserver)). **For us:**
    per-zone time dilation is cheap with a fixed, per-zone tick; a zone
    player cap and copies only if events overload one map.

**Networking:** WebSocket over TCP is acceptable for a 20 Hz tile RPG (WoW
and Tibia-style servers use TCP); expect brief stalls under packet loss.
Every production engine above builds snapshots in native code; doing it in
a script language per player per tick is the outlier.

## What this means for our plan (coordinator)

Ordered by expected gain:

1. **Shared per-cell interest grid and update blocks** (large, biggest gain).
2. **Snapshot building and encoding in C++** in `native/` (large).
3. **Zones on a thread pool** (ENGINE E10, large; SV3 makes it possible).
4. **AI level-of-detail tiers with caps** (medium).
5. **Staggered reasoner** (cheap).
6. **Sleeping creatures woken by grid events** (cheap to medium).
7. **Send rate apart from tick rate, and a bandwidth budget** (cheap).
8. **The C++ world itself** (ENGINE E7 to E9, already under way).
9. **Shared paths and cached routes** (medium).
10. **Crowd safety valves**, then several processes by zone only if one
    machine is not enough (large).

Items 5 and 7 are cheap and can come early in GDScript. Items 1, 2 and 7
are the server's own cost and do not wait for the engine port.
`docs/SCALE.md` will put measured numbers against each.

## Crowds with no cap on a place (read 2026-12-04, coordinator)

The owner rejected per-zone player caps (SCALE 18's proposal). What other
games do when many players stand in one spot:

- **Most big games do cap or split.** WoW splits a crowded realm's world into
  parallel copies ("layering"); players complain a busy city feels empty
  because friends land in another layer
  ([Warcraft Wiki](https://warcraft.wiki.gg/wiki/Layering),
  [forum](https://eu.forums.blizzard.com/en/wow/t/%F0%9F%8C%8F-wow-forever-rp-ruleset-layeringsharding/637074)).
  ESO caps its war zone per faction and queues the rest
  ([forum](https://forums.elderscrollsonline.com/en/discussion/662640/how-many-players-can-get-in-cyro-now)).
  Copies split the crowd the owner wants together, so they do not fit.
- **EVE Online takes everyone and slows the place down.** Time dilation
  slows one overloaded system's clock, down to 10%, so all actions stay in
  order and nobody is refused; its makers call it a stopgap
  ([EVE Uni](https://wiki.eveuniversity.org/Time_dilation),
  [Engadget](https://www.engadget.com/2011-04-22-eves-anti-lag-time-dilation-concept-explained.html),
  [PC Gamer](https://www.pcgamer.com/eve-onlines-mad-time-dilation-tech-beats-lag/)).
- **Guild Wars 2 tried hiding far players server-side (culling) and players
  hated losing sight of enemies;** it moved to client render settings
  ([Engadget](https://www.engadget.com/2013-03-14-its-the-end-of-culling-as-we-know-it-in-guild-wars-2-wvw.html)).
  Lesson: never hide threats; reduce detail, not information.
- **Priority by distance.** Nearer things update often, farther ones less,
  unchanged ones not at all ([patent](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/8527657),
  [GameDev.net](https://www.gamedev.net/forums/topic/504525-mmo-sending-to-client-with-max-bandwidth/4290685/),
  [wirepair](https://wirepair.org/2025/12/20/netcode-optimizations-for-mmorpgs/));
  save bandwidth on detail, never on warnings or fast threats
  ([multiplayguide](https://multiplayguide.com/blog/multiplayer-interest-management-player-trust/)).
- **Split a hot zone across machines or cores** by space (kd-tree, quad-tree,
  Voronoi), keeping neighbours together
  ([kd-tree paper](https://www.researchgate.net/publication/260731905_A_Fine_Granularity_Load_Balancing_Technique_for_MMOG_Servers_Using_a_KD-Tree_to_Partition_the_Space),
  [locality paper](https://www.eecg.utoronto.ca/~amza/papers/f87-chen.pdf),
  [Photon](https://blog.photonengine.com/building-a-seamless-mmo-backend-across-machines/)).
  Large, and hard with a deterministic world; last.

### Recommendation (no caps, no copies)

1. **Make a crowd cheap** (biggest lever): the native snapshot builder (S5,
   live at E9, about 400 in one spot per core), then threads.
2. **A per-player budget with priority by distance**, applied by the server:
   every player in view is always sent, but nearer ones every update and far
   ones every 2nd to 4th update, with enemies, attackers and your target always
   at full rate. Bytes per player stay flat however big the crowd.
3. **Client detail settings**: past N characters on screen, far ones are drawn
   simpler (no gear layers, no names unless hovered); never hidden.
4. **Time dilation as the last valve** for one zone (EVE's way): creatures,
   townsfolk and timers of that zone slow up to 4x, recorded as an input so the
   world stays reproducible, with a console line saying the area is crowded.
5. **Only a whole-server limit**: the most connections one machine holds,
   with a short login queue if it is ever reached; no place in the world ever
   refuses a player.
