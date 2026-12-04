# Polish: what the game needs to feel finished

Written 2026-12-03 on `server-round`, from a sweep of every plan for
unfinished, rough or deferred items, then settled with the owner one
question at a time. Things already planned as numbered steps elsewhere are
not repeated; section 7 points at them.

**When (owner, 2026-12-03): after the C++ port** (ENGINE E9 and the
measurement E11). Rules then live only in C++, so anything below that
touches a rule is written in C++. The one exception is section 6 (bugs,
flakes, stale docs): those are fixes, not features, and a line with nothing
else to do may take them at any time.

**Every step:** one commit; `tools/test_all.sh` at 0 failures; the robot
when the screen changes; downloads named (file, source, size, licence)
and approved by the owner before fetching; art one item per run with the
`gear-art` skill where it is gear.

## 1. Sound (owner: effects and music)

The game has no sound today.

- **PO1. The sound layer.** A small audio system in the view: buses for
  music, effects, ambience and interface; a volume and mute per bus in
  settings (PO5); sounds triggered from the events the link already sends
  (hit, miss, block, cast, death, level up, loot, gold, door, gate), never
  from the rules. Positional in the zone (quieter and panned with distance
  from the player). A limit on how many of one sound play at once.
  **Built (2026-12-04, Client line).** `view/sound.gd`: four buses (Music,
  Effects, Ambience, Interface) under Master, made at start; the PO5 sliders set
  their volumes (0 mutes the bus). Effects are 12 pooled `AudioStreamPlayer2D`
  voices placed at the event's offset from the player (the listener, at the
  origin): quieter and panned with distance, not heard past 14 tiles. At most 3
  copies of one sound at once and no restart within 40 ms. Sounds come only from
  link events (hit, hurt, miss, block, spell, shot, heal, level, death, gather,
  travel, pickup, coin, gate); a file in `assets/sfx/` wins, otherwise a short
  tone made in code. Gaps for PO2: interface clicks, door sounds, footsteps,
  weapon families; ambience bus is empty until PO3. Test: `test_sound_layer`.

  **PO2, made in code (2026-12-04).** Every button clicks (interface bus),
  a refused action sounds an error, footsteps follow the ground under the
  player (grass, dirt, sand, snow, stone, water), arrows and physical spell
  shots have their own tones, and the ambience bus plays a loop made in code by
  place: wind outdoors, sea within 5 tiles of water, cave drip on dungeon
  floors (cross-faded). Recorded so far: Kenney Interface Sounds (CC0, owner
  approved 2026-12-04): `click` and `error`, listed in `assets/audio/CREDITS.md`.
  Still to come: the Kenney RPG Audio and Impact Sounds packs (each needs the
  owner's yes), creature voices, doors (there are no door objects: gates
  already sound). Crowd ambience made in code 2026-12-04 (owner heard the
  samples and said yes; merged 4e300bf9): a town's murmur
  (noise and three low voices rising and falling, 8 s loop, level between
  wind and sea) plays in towns and districts (`SoundLayer.ambience_for(...,
  in_town)`); dungeons still drip. Not heard by the owner yet.

- **PO2. Effects.** Hits by weapon family, blocks (shield), arrows and
  throws, each spell school, creature voices by family, footsteps by ground,
  interface clicks, coins. Source: free-licensed packs (CC0 first), each
  download named with its licence and approved; credits in
  `assets/audio/CREDITS.md`.
- **PO3. Music and ambience.** A few tracks: town, wilds, dungeon, boss
  fight, the Isle; ambience per area kind (wind, sea, cave drip, crowd).
  Cross-fade on zone change; the boss track while a boss is fighting you.

  **Direction (owner, 2026-12-04).** "Something similar in mood to The Lord of
  the Rings": orchestral fantasy, strings and horns, choirs, Celtic and folk
  instruments (tin whistle, harp, fiddle); calm and pastoral for towns, solemn
  and epic for bosses, haunting for dungeons. That score is copyrighted: nothing
  may copy its melodies or themes, so we look only for original CC0 tracks (CC-BY
  only if the owner accepts credits in `assets/audio/CREDITS.md`) that share the
  mood. One track per need, with the licence per file, each download approved by
  the owner in the Client line's session. Candidates read on their pages
  2026-12-04 (the owner hears them on those pages before saying yes):
  - Town: *Celtic Loop* (CC0, celtic.mp3, 1 MB, https://opengameart.org/content/celtic-loop);
    *JRPG Pack 2 Towns* (Juhani Junkala, CC0, 14.3 MB zip of many town loops,
    https://opengameart.org/content/jrpg-pack-2-towns).
  - Wilds: *Treasure Hunter* (CC0, simple orchestral loop, mp3 2.1 MB,
    https://opengameart.org/content/treasure-hunter); *Snow Globe* (CC0,
    adventurous overworld, ogg 2.7-3.2 MB, https://opengameart.org/content/snow-globe).
  - Dungeon: *Dungeon Ambience* (CC0, ogg 1.2 MB, https://opengameart.org/content/dungeon-ambience);
    *Dark Cavern Ambient* (CC0, two oggs 1.7 MB each, https://opengameart.org/content/dark-cavern-ambient).
    Orchestral dungeon tracks found are CC-BY only (*RPG - The Cavern of
    Wonders*, ogg 2.6 MB).
  - Boss: *The Fire Dragon* (Umplix, CC0, epic orchestral, loop wav 29.5 MB: it
    would be converted to ogg before it enters the repo,
    https://opengameart.org/content/the-fire-dragon). *Colossal Boss Battle
    Theme* has strings and choir but is CC-BY 3.0 (49.8 MB zip).
  - The Isle: *Mysterious Winds* (CC0, mp3 2.1 MB, https://opengameart.org/content/mysterious-winds).
    A harp loop (*Soft Mysterious Harp Loop*) is CC-BY 3.0.

  **Built (2026-12-04, Client line).** `Sound.music(kind)` cross-fades (1.5 s)
  between two players on the Music bus; the place picks the need every second:
  the boss track while a boss fights you, then dungeon floors, towns, the Isle
  outside towns, and the wilds; a need with no file plays the game's own tune.
  Downloaded and approved one by one (all CC0, in `assets/audio/music/`, credits
  in `assets/audio/CREDITS.md`): town *Celtic Loop*, wilds *Treasure Hunter* (later replaced),
  dungeon *Dungeon Ambience* (later replaced, see below), boss *The Fire Dragon* (29.5 MB wav, accepted by
  the owner), the Isle *Mysterious Winds*. The mood was chosen by the owner on
  the pages; the tracks are pastoral or ambient rather than a full orchestral
  fantasy score, so a richer set (CC-BY, with credits) can replace any of them.

  **Decision (owner, 2026-12-04): music by place.** Dungeons more mysterious,
  cities (safe zones) their own calm music, unsafe zones (the wilds, where fights
  happen) a different, tenser track; all in the same mood, picked by the zone's
  safe flag and its kind, cross-fading on zone change; boss fights and the Isle as
  planned. Done: dungeons *Dark Cavern Ambient* (replaced *Dungeon Ambience*),
  unsafe outdoor zones *Evil Awaits* (used under CC0), cities keep *Celtic Loop*.
  *Treasure Hunter* was removed again (unused, so it does not ride in update packs).

## 2. Shipping (owner: all four)

- **PO4. Title screen.** The game's name and art, joined with SV7's
  "Play online / Play offline" menu, plus Settings and Quit.
- **PO5. Settings.** Volume per bus (PO1), window or fullscreen,
  interface scale, saved in `settings.cfg`.
  **Built (view/settings_screen.gd):** window or fullscreen, interface
  scale (75 to 200%), the M sound switch, and five volume sliders (master,
  music, effects, ambience, interface), all saved in `settings.cfg`
  (`[display]`, `[audio]`). Only master does anything today; the other four
  are stored and marked "(not yet)" until PO1 makes their buses. From the
  title screen's Settings button, or Esc in the game.
- **PO6. Key rebinding.** Every action's key changeable in settings,
  conflicts refused; the README key table is generated from the bindings
  so it never drifts again (DECISIONS 36).
  **Built (view/bindings.gd):** one table of actions with up to two keys
  each, saved under `[keys]` in `settings.cfg` (only changes); a Keys screen
  in the settings (click a slot, press the key; a key another action has is
  refused by name; Esc and Enter are kept; reset to defaults). Fixed on
  purpose: Esc, Enter, the arrows and WASD in menus and the map, the number
  keys that answer a question or fill a quick slot from the bag menu, Shift
  on the target key (friend). The README table between the keys markers is
  written by `tools/readme_keys.gd`; a test fails when it drifts.
- **PO7. A signed macOS app.** Export templates (a download), an exported
  `.app`, signed and notarised. Needs the owner's Apple developer account;
  the owner runs the signing step. The unsigned build, installer and updater come first, in
  `docs/CLIENT.md` (CL1 to CL7).

## 3. Playing with others (owner: all four)

All four need the server (SERVER SV5 to SV8) and the C++ engine.

- **PO8. Chat.** Say (nearby), zone, team and whisper; SV8's name and
  word filter; mute a player; rate-limited like intents.
  **Built (docs/SERVER.md 18):** four channels (say within 12 tiles, zone,
  team, whisper), `server/chat.gd`, packets CHAT 14 and CHAT_IN 40, the chat
  line in the game (`view/chat.gd`, key Enter, /z /t /w /r). The word filter
  and the chat rate limit are SV8's; mute and report come with PO9, PO10.
- **PO9. Friends.** Add and remove; see who is online and in which zone.
  **Built (docs/SERVER.md 18.5):** friends by character name, a request to
  someone online that must be accepted, mutes, SOCIAL 15 and SOCIAL_STATE 41,
  `server/social.gd`, the friends window (V, `view/friends.gd`).
- **PO10. Reports and bans.** A player reports another (with the last
  chat lines attached); the owner's admin commands: warn, mute for a time,
  kick, ban an account (and its new accounts from the same address for a
  time). Logged.
  **Built (docs/SERVER.md 18.6):** reports with the last chat lines
  attached, warnings and mutes for a time, a moderation log, and the admin
  commands `warn`, `mute`, `unmute`, `reports`, `report show|close`. Bans
  are the Server line's (SERVER.md 17), reused.
  **Known gap (small, not fixed):** a friend entry keeps the name of a
  character that was deleted or renamed, so it shows offline for ever (the
  friend can be removed by hand). (Fixed 2026-12-04: a warning now stays on the
  pending list until the client acknowledges a snapshot sent after it was told
  (`peek_pending`/`drop_pending`, `Conn.warn_held`), so a dying connection
  does not lose it; at worst it is shown twice.)
- **PO11. Trading.** A two-sided trade window between players: both put
  items and gold in, both confirm, any change clears both confirmations,
  the server checks bags at the moment of the swap. Duels stay later.
  **Built (docs/SERVER.md 19):** TRADE 16 and TRADE_STATE 42, `server/trade.gd`
  (an offer carries a `rev`, a confirm must name it and is taken 2 s after the
  last change, the swap re-reads both real bodies and is all or nothing, a
  roll-forward journal, `trades.log`, admin `trades`), the window
  (`view/trade.gd`: key X, `/trade Name`, a Trade button in the friends
  window), and tests with the exploit cases and a conservation fuzz.

## 4. The look (owner: night and clothes)

- **PO12. Night (ART R4).** **Moody but readable:** about 40% darker with
  a blue tint at full night, everything still visible; torches, fires,
  lamps and spells give light around them. Dawn and dusk fade. A view-only
  change: the rules' day and night stay as they are.
  *Built (Client line, 2026-12-04):* `view/daylight.gd` gives the tint by
  the computer's hour (the hour `set_clock` already sends): dusk fades
  18-21, full night 21-05, dawn fades 05-08; a `CanvasModulate` on the
  world (the HUD is on its own layer, so it stays clear), and the glow
  layer undoes the tint so torches, fires, lamps and spells keep their
  strength. Dungeon floors have no sky and stay lit. Robots switch it off
  (`main.night_enabled = false`) so pixel checks do not depend on the hour.
- **PO13. Plain clothes.** About six items: shirt and trousers, dress,
  tunic, hood, apron, plus the Cloth robe from TWEAKS R5. The cheapest shop
  items and what townsfolk wear by role (smith's apron, merchant's tunic).
  Drawn with the `gear-art` skill, one per run.
- **PO14. Land the accepted art that waits on branches** (all said yes in
  DECISIONS): mounts in the view (frames, bag icons; branch
  `gear-art-samples`), the shoal props, bridges and fords (branch
  `world-river`), dressing the 17 older dungeons (`DRESS_ALL`), paving and
  plank tiles, town walls with gates and towers, soft edges between kinds
  of ground, the first town buildings redrawn.
- **PO15. Interface trim (ART R6):** brass frames, gold headings, names
  coloured by side, from a sample sheet the owner approves first; icons for
  Release and Break Free.
  *Owner, 2026-12-04: variant B (richer) of the sample sheet `docs/shots/po15_sample.png` (tool `tools/po15_sample.py`): bevelled brass frames with engraved corner brackets and rivets along the edges, wood planks behind the panels, inset slots, gold gradient headings with a jewelled rule, brass slot rims with a glow on the selected slot, softened side colours with a dark outline, 64 px Release (open padlock) and Break Free (snapped chain) icons. The first sheet was turned down as too plain.* *Built in the interface (070fcda6), merged 27d60652; NPC chat lines stay plain until chat events carry a side.*

## 5. After all of it

- **PO16. Measure the view** *(Done 2026-12-04, Client line: `docs/VIEW.md` 1.3)* (VIEW V0 then V1 to V3 only if over 3 ms a
  frame) once the new art, night and sound are in. Result: the view's script
  is 4.6 to 4.7 ms in busy zones (over the 3 ms rule), but the frame is 7 ms
  (126 a second), so V1 waits for mounts or a slow machine.
  *The rare long frames (Client line, 2026-12-04):* `PROBE_SLOW=<ms>` in
  `tools/frame_probe.gd` logs every frame over that long with the timers, the
  render times, memory and object counts. Findings: (1) most of the 100 to
  770 ms frames are the machine, not the game: they came when other sessions
  were running the robots and tests (load average 5 to 23 on 10 cores), the
  script and render timers in those frames summed to under 20 ms, and a
  bare empty window did not have them in 60 s on a quiet machine; (2) the
  game's own hitches, seen on a quieter machine (worst 38 ms in 60 s): the
  autosave's copy of the world on the main thread, 18 ms or more every 30 s
  (`save_state`, 21 ms when every zone is dirty; the writing is on a
  thread); and the simulation now and then spending 20 ms in one frame
  (about twice a minute). Neither passes 50 ms when the machine is quiet.
  Not fixed: the save copy cannot be spread over frames without mixing ticks
  between zone files; if it matters, copy only the player's zone each time
  and the rest every few minutes.

## 6. Fixes any idle line may take now

Not features; small; each with a test:

- **PO17. Bugs.** *(Server line, 2026-12-03: done except the cleric's
  0-step route, not seen again; the other three are fixed with tests, and
  `place()` in `tests/base.gd` now fails a test that drops a body onto an
  occupied tile.)*
  - PLAN problem 27, the Border event when only renegades hold the
    crossing: "counts for nobody" (DECISIONS 48), with its test.
  - The cleric who stays on the wreck beach with a 0-step route (PLAN 28):
    find the cause.
  - `PLAYTEST_ONLY=hunting` fails alone.
  - Test helpers that drop a character into a live zone should check that
    the tile is free.
- **PO18. Flakes.** *(Done 2026-12-03: `robot_all.sh` imports a fresh
  worktree; the online robot's reconnect check waits in seconds; "walked up
  to the teammate" did not fail in four runs.)*
  - The robot's window 3: "walked up to the teammate" fails about half the
    time.
  - `test_net_acks_and_resync` under the full parallel suite: the Server
    line is fixing it, 2026-12-03.
  - `test_social_push_at_fifty_players` (tests/test_social.gd) failed once
    under 8 processes on its 20 ms wall-clock bound. *Fixed 2026-12-04
    (Client line):* it now checks the work per tick (no tick pushes more
    than 10 of the 50 connections; the keys hash to fixed ticks, so it is
    exact) and keeps time only as a loose 200 ms guard.
  - A fresh worktree needs `godot --headless --import` once: make
    `tools/robot_all.sh` do it.
  - **Known flakes of the hunter window (2026-12-04, Client line; fixed in
    d726ddf1, five runs 860/0 after):** the robot read the game "two frames"
    after a click, but a click lands on the game's next tick, so a check could
    see the old state. Log lines seen: `FAIL  buying took gold and gave a
    potion  [gold 30]` (the note just after says `gold 30 -> 10 ... You buy a
    Red potion`), `FAIL  the ring is back in the bag and its strength gone`,
    `FAIL  the gold is carried again`, and in the hunt `note  the wolf lived:
    hp 11/56 ... distance 1 ... arrows 63` (100 tries were too few; now 300).
    `click_button` waits for two world ticks (`world_ticks`). "walked beside
    Thornhold's healer" failed twice in full runs and in none of 11 hunter runs
    afterwards: a ghost takes no tile and a passing body pushes it a step
    (`world.gd _push_ghost`); the check now needs the stance to hold a frame
    later, tries three rounds, prints positions for each failed round
    (`note  beside healer N, round R of 3 failed: ...`) and still fails if
    all three fail. Other checks that read state right after a plain key or
    click (not through `click_button`) may still race; add `world_ticks(2)`
    there when one flakes.
  - **Cleric/gladiator window (2026-12-04, Client line):** two different
    failures, each once, neither repeating: `FAIL  the spell on quick slot 6
    casts at the nearest creature  [mana 58->89, prey alive false, target none,
    a creature near was hit true]` (the creature died between the click and the
    check) in a full run, and `FAIL  its blows paralysed a creature in the real
    game` in one of five side-by-side copies (the other four passed 106/0).
    Both depend on dice and timing in a fight; watch for a third before
    changing the checks.
- **PO19. Stale docs.** *(Done 2026-12-03 except SPLIT D1, the full
  rewrite of PLAN.md: PLAN section 8 and 7.1, SPELLS, PEOPLE, WORLD, FIXES,
  ART, MOUNTS and CLASSES no longer hold questions or numbers that
  DECISIONS has overtaken.)*
  - SPLIT D1 (PLAN.md up to date).
  - Remove the text that DECISIONS has overtaken:
    - PLAN's open questions and section 8, and 7.1's "combos open";
    - SPELLS' Firebolt and wanderer questions;
    - the roster of 1,000 in PEOPLE and WORLD;
    - FIXES problem 27's question;
    - ART questions 1 to 9;
    - the MOUNTS and GEAR_ART sample questions;
    - CLASSES' "nine classes".
- **PO20. Code tidying.** The view's about 58 `World.*` helper calls move to
  a pure `sim/link/rules.gd` (needed before the port's flip anyway); the
  about 80 one-line forwards left by the split are removed.
  *Done in part (Server line, 2026-12-03):* `sim/link/rules.gd` holds
  `distance`, `side_group`, `group_of`, `enemies`, `is_character`,
  `entry_level`, `play_time`, `drop_label` and `TICKS_PER_SECOND` /
  `ENTRY_GAP`; the view calls it (and `Quests.marks_for`,
  `Armies.army_title`, `Armies.points_for_rank`, `Group.mates`) and no
  longer calls a `World` helper. `World` keeps one-line forwards for the
  eight rules only because about 250 simulation calls use them
  (`w.distance`, `w.enemies`...); the three that nothing in the simulation
  used (`marks_for`, `army_title`, `points_for_rank`, `drop_label`) are
  gone. The view still reads constants from `World` (`ATTACK_DELAY`, `DIRS`,
  `Events.BORDER_HOLD`). The rest of the forwards are for the Engine line's
  next pass over `world.gd`.

- **PO21. Towns: lights, dressing and paths** (owner, 2026-12-04: "we need
  to add more torches and stuff to cities, maybe some paths too in the
  maps"; the Coordinator called it PO19, which was already taken). One town
  per commit, built from `tools/build_maps.gd` (a final pass of its own,
  seeded by the area id, so nothing else in the world changes), full suite
  per commit; before and after screenshots, day and night, for the owner.
  1. **Lights** in every city and town: torches and braziers at the
     square, the gates, the main road and beside doors. All are props
     whose light the night keeps at full strength (PO12). `torch_wall` is
     anchored on a wall tile, so on building faces the stands are used.
  2. **Dressing** from props already drawn (barrels, crates, stalls,
     benches, fountain, weapon racks, notice boards, lamp posts). Nothing
     new to download; a prop a town clearly needs and lacks is listed here
     and asked of the owner.
  3. **Paths**: worn dirt or stone paths joining the gates, the square, the
     shops, the bank and the trainer, the exits into the wilds, and trails
     between zone exits on wild maps. Floor tiles only: nothing blocks
     movement.
  Rules: no prop blocks a door, a road, an NPC's spot or a spawn. Props
  that block walking move creatures, so `same_world` recordings differ on
  the dressed maps; each commit says which and why.
  *Done so far (Client line, 2026-12-04):* Valemoor; Thornhold's High
  Square (door torches, braziers, paths to every door). The other small
  towns are all the same walled 22 x 14 square without buildings (the
  same pass fits them); the other three Thornhold districts and the
  wild-map trails are next. No bench is drawn: asked of the owner when
  wanted.
  *All towns, the four camps and the Thornhold districts are done* (one
  commit each); *wild-map trails done:* from the middle of the longest run
  of exits on each edge, and from every entrance, a wandering trail of
  dirt over grass only to a crossing near the middle of the map (about 17
  wild maps; the rest are snow, sand or ash, which stay as they are).
  Picture: `docs/towns/trails_before_after.png` (trails in yellow).
- **PO22. Better torch and brazier fire** *(Done 2026-12-04, merged; owner said yes)* (owner, 2026-12-04: "I dont like
  the fire effect from the torchs, we need to improve that later"). Planned,
  not started; after PO21. The flame of `torch_wall`, `torch_stand` and
  `brazier` (tools/world_props.py frames, and the view's light glow) is
  redrawn: a flame with a hot core and soft edge, several frames that
  flicker unevenly (not a loop the eye catches), a few rising sparks or
  embers, and a warm glow on the ground that breathes with the flame. Night
  and day pictures of one dressed town side by side, before and after, for
  the owner's yes before every town picks it up. Made in code or drawn; any
  download needs the owner's approval in the session that downloads.
  - *First version (Client line, 2026-12-04), for the owner's yes:* the
    flames are no longer in the prop pictures (torch_wall, torch_stand and
    brazier are one flame-less picture each; the index says where the fire
    stands: `"fire": [{"x","y","s"}]`). `view/fire.gd` draws them in code, in
    one-unit cells: a white-yellow heart, orange body, red ragged edge that
    drops cells now and then, swaying with three waves that do not repeat
    together, a gust now and then that ducks the flame, and three sparks per
    flame rising and fading. The ground glow breathes with the same level
    (`Fire.glow`), and the flame keeps its colour at night (the tint is
    undone for it). Pictures: `docs/fire/fire_day_before_after.png` and
    `fire_night_before_after.png` (Valemoor; four pictures 0.15 s apart);
    made by `PLAYTEST_ONLY=fire_shots` and `tools/fire_sheet.py`. Every town
    already uses it (one change to the three kinds); the owner's yes decides
    whether it stays or the flame is tuned (size, colour, sparks).

- **PO22b. A more natural glow** *(Done 2026-12-04; owner: glow yes; dungeon dim kept "for now" (said no, then "dim for now"); `FLOOR_AMBIENT` white takes it away)* (owner, 2026-12-04, after the new fire:
  "not only the fire itself was not the best, but the glow, check how to make
  it more natural or real"). Today's glow is one
  flat picture added over the *ground* only (`_glow_layer` sits behind the
  props and the bodies), centred on the flame, with a nearly flat core and a
  sharp-ish rim: characters, walls and props beside a fire stay dark, and the
  pool is a disc. Plan: (1) a short note on how 2D games light fire (below);
  (2) build the best fit, frame time measured with 20 lights in view;
  (3) before and after pictures, still and a frame strip, at night in a town
  square and in a dungeon corridor, for the owner's yes before merging.
  - *How 2D games light fire (read, nothing downloaded):*
    - Light with a soft falloff like the real one, bright at the source and
      fading by about the inverse square, reaching zero at the radius (not a
      flat disc with a rim). In Godot this is a `PointLight2D` whose texture
      is a radial gradient.
    - It lands on what is near it: ground, walls, props and characters get
      brighter and warmer, not only a halo drawn over the floor. With Godot's
      lights this is automatic (they lift `CanvasModulate`'s dark); it costs a
      re-draw of every item in reach for each light, which is heavy for one
      big painter node like ours, so the same look can be made by an additive
      pass drawn *after* the bodies.
    - Colour shifts with distance: near white-yellow, the wide edge deep
      orange-red; a second, very faint wide light for the spill on far walls.
    - It flickers with the flame: radius and strength follow the same noise as
      the flame's sway, with a small fast jitter on top; the wide spill moves
      less than the core.
    - The pool is on the floor round the stand's foot; a smaller hot halo sits
      at the flame itself.
    - Occlusion by walls (shadow casting) is the expensive part; skip it
      unless cheap. Additive blending for every layer of it.
  - *Built (first version, for the owner's yes):* `view/glow.gd`. One soft
    picture (inverse-square-like falloff to zero at the edge, made in code),
    three layers per light: a wide deep-orange spill, a body, a pale core.
    Two additive passes: the pool on the floor round the stand's foot (under
    the world, as before) and a halo at the flame **over the props and
    bodies**, so the wall, the crate and the character beside a torch are
    lit warm too. Size and strength breathe with the flame's own level
    (`Fire.level`) and a small fast jitter; the pool is squashed a little
    (the view looks down at an angle). Not done: wall occlusion (no shadow
    casting; Godot's `PointLight2D` would re-draw our one big painter node
    once per light). **Dungeon floors now get a mild dim ambient**
    (`FLOOR_AMBIENT`, only while night is enabled) so their torches have
    something to light; without it the glow washes out a fully lit floor. The
    owner decides whether dungeons stay dimmed. Cost (frame probe,
    `PROBE_LIGHTS=20`: twenty braziers in view at night, Valemoor): median
    frame 6.84 ms against 6.63 ms with none, glow passes about 0.37 ms a
    frame. Pictures: `docs/glow/glow_{square,corridor}_{still,strip}.png`;
    made by `PLAYTEST_ONLY=glow_shots` (`TOWN_TAG`, `GLOW_ZONES`) and
    `tools/glow_sheet.py`.

- **PO23. Far walkers under the send budget** (Coordinator, 2026-12-04; Client
  line, done). With `--budget 1` and 40+ bodies in view, far walkers arrive
  every 2nd or 4th send. The view blended each body over the *snapshot* gap
  and trusted `prev_pos` and `moved_tick`, which are stale in a held body: it
  jumped a tile and stood. Now `_start_blends` blends a held or late body
  (changed after more than two snapshot gaps, or whose step began two ticks
  ago or more) over its own gap (`HELD_GAP_MAX` 10 ticks), by a clock that is
  not reset per snapshot (`_view_clock`). Measured with `ONLINE_CROWD=1
  ONLINE_BUDGET=0|1 tools/online_robot.gd` (60 adventurers round the
  character; the spread of the per-frame step of the far walkers, 0 a glide):
  budget off 0.23; budget on before 1.63 with 5.2% of frames a jump, after
  0.52 with 0.7% (10 Hz: 0.50, 2.0%). Chart: `docs/budget/walker_smoothness.png`
  (`CROWD_TRACE=1`, `tools/crowd_chart.py`). A walker is up to 0.4 s behind
  where it is, only while held; the budget can go on from the view's side.

## 7. Already planned elsewhere (not repeated here)

TWEAKS R1 to R5; ENGINE E4 to E11; SERVER SV3, SV8, the browser spike and
hosting; FACTIONS 12; CLASSES C0d and C3 to C6; SPELLS S6, S7; ITEMS I9 and
the placeholder drops; MOUNTS M4 to M10; MAPS steps 4, 5, 7 and Cinderfall's
districts; BALANCE P1, P2, P4, P5; AI A8, A9; GEAR_ART G8 and SPLIT D2;
chests; the Gladiator's disarm and drop; argon2id.
