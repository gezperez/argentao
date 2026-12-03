# The client: install and updates

Written 2026-12-03 on `server-round`, settled with the owner one question at
a time. Goal: the owner installs the game on their Mac like a real player
would, and from then on gets every new build through the game itself, so
installing and updating are tested from today on.

## Decisions (owner, 2026-12-03)

- **Testers:** only the owner for now.
- **Platforms:** macOS on Apple Silicon only. Windows and Linux come when
  there are other testers.
- **Updates:** our own updater, inside the game, not a store or the itch app.
- **Online needs the latest version:** an out-of-date client updates before
  it logs in. Offline play still works on the installed version.
- **Who builds:** a third session, the **Client line** (owner, 2026-12-03:
  a third session if it can run safely without upsetting the plan). It starts
  now, in its own worktree from `server-round`. (Before: the Engine line after
  TWEAKS R7.)
- **The Client line's files:** `export_presets.cfg`, `tools/build_client.sh`,
  `tools/make_icon.py`, `tools/publish_update.sh`, `tools/update_key.sh`,
  `assets/icon/`, a new boot scene (`view/boot.*`), the update screen,
  `project.godot`'s icon and main-scene lines, and the README's Install
  section.
- **Changes to other lines' files go through the coordinator first:**
  `sim/link/` and `server/` (CL2), and `view/online.gd` (the crest and the
  update step in the start menu) belong to the Server line. The Client line
  never edits `sim/` rules or `engine/`/`native/` sources; it only calls
  `tools/build_native.sh`.

## Where it stands

- The only export preset is the Linux server, and it has never been built.
  The Godot 4.7.2 export templates are not installed.
- The wire format has a version byte (`sim/link/wire.gd` `VERSION` 1), and a
  client of another version is dropped without a word.
- The C++ library (`native/`) is built by `tools/build_native.sh` for this
  Mac only.
- The repository is public, so no secret (signing key, admin token) goes
  into it.

## Steps

**CL0. The icon** (owner, 2026-12-03). It comes before CL1, so the first
build you install already wears it.
- **What it shows:** an iridium crystal on a shield.
  - A heater shield in dark steel with a bright rim.
  - On it, one large crystal: silver-white facets shading to violet and
    blue, with a soft violet glow behind it.
  - The background is plain: the shield is the shape.
  - It must still read at 16 px: shield outline, crystal, and nothing
    smaller than that.
- **Style:** smooth and painted-looking, not pixel art. It is the one piece
  of the game drawn this way.
- **How:** `tools/make_icon.py` writes the art as an SVG from code:
  - shapes with gradients, facet highlights, the glow, a light rim and a
    soft shadow;
  - rendered to PNG at every size.
  It is ours, can be edited, and builds the same every time. The renderer
  is a tool already on this Mac, or one named and approved as a download.
- **Samples first:**
  1. Three versions on one sheet, each at 1024, 128, 32 and 16 px, on light
     and dark backgrounds. For example: a crystal standing upright or
     leaning; a cool steel shield or a warm one; a strong glow or a faint
     one.
  2. The owner picks one and asks for changes.
  3. Only then is it wired in.
- **Where it is used:**
  - **The Mac app:** an `.icns` with 16, 32, 128, 256 and 512 px, each also
    at @2x, set in the CL1 preset (`application/icon`). This is what
    Finder, the Dock and Cmd-Tab show.
  - **The window and Dock while running from Godot:** `config/icon` in
    `project.godot`.
  - **The start menu** (SV7's screen; POLISH PO4 builds the title screen):
    the crest above "IridiumAO", 128 px.
  - **The update screen** (CL6): the crest beside the progress bar.
  - **The README:** a 128-px image at the top.
  - **Later:** the favicon of a download page and the store art.
  The 16 and 32 px versions are tuned by hand: a thicker outline, and the
  glow and fine facets left out.
- **Files:** `assets/icon/icon.svg` (the master), the PNGs it makes, and
  `IridiumAO.icns`, all made by the tool and committed. A test checks
  that the sizes exist and match the master's date.

Each step: one commit; `tools/test_all.sh` at 0 failures; the robot when the
screen changes; every download named (file, source, size, licence) and
approved by the owner **in the session that downloads it**.

- **Owner's pick (2026-12-03): sample A, richer facets.** Upright crystal,
  cool steel rim, strong glow; the crystal has ten facets in violet-to-silver
  steps, a hot white-violet core low in it and sharp highlights on the crown.
  At 16 and 32 px the simple two-face crystal is used (the facets turn to
  mush there). `tools/make_icon.py samples DIR a` makes the sheet.

**CL1. A Mac build you can install.**
- Download the Godot 4.7.2 export templates (the `.tpz` from the Godot
  releases on GitHub; name its size before asking).
- Add a "macOS Client" preset to `export_presets.cfg`:
  - arm64;
  - ad-hoc signed, which Apple Silicon requires and which needs no Apple
    account;
  - the game in a separate `.pck` beside the app, not embedded, so CL4 can
    replace it;
  - the `native/` library for arm64 packed in.
- `tools/build_client.sh`: builds the library, exports `IridiumAO.app`, and
  zips it into `export/`.
- Every build gets a version, in a `version.json` packed with the game:
  - `app`: the app's number; it changes when the engine or the library
    change;
  - `pack`: the content and scripts' number;
  - `wire`: the network version.
- A short "Install" section in the README: unzip, drag to Applications. For
  a zip from a browser, open it the first time with right-click → Open,
  because the app is not notarised (that is POLISH PO7, later).
- **Proof:** the owner installs it, opens it, and plays offline and online
  against `tools/server_run.sh`.

**CL2. The server says "update needed".**
- Agree it with the Server line first: `sim/link/` and `server/` are its
  files.
- The first packet carries the client's `app` and `pack` numbers. A server
  that needs a newer one answers with "update needed" and its versions,
  instead of closing silently.
- The login screen then shows "A new version is needed" and starts the
  update (CL6).
- **Tests:** an old client gets the answer, a current one logs in, and a
  newer client facing an older server gets a clear message.
- **Done (Server line, 2026-12-03):** the server side and the message.
  The packet layout is in `docs/SERVER.md` section 15: HELLO carries
  `{v, app, pack}`; UPDATE_NEEDED (39) carries
  `{reason, app, pack, min_app, min_pack, wire}`; `NetLink.update` holds it;
  `view/online.gd` shows "A new version is needed" and calls
  `main._on_update_needed(info)` (empty now). What is left for CL1 is
  `version.json` (`app`, `pack`, `wire`) and for CL6 the screen behind the hook.

**CL3. The update list and where it lives.**
- `manifest.json` lists the latest `app` and `pack`. For each file it gives
  the address, size and SHA-256, and the oldest app version a pack still
  works with.
- **Signed.** The manifest is signed with an RSA key through Godot's
  `Crypto`. The game holds only the public key. The private key lives
  outside the repository (`~/.argentao/update_key.pem`), and the owner makes
  it with a script the step writes. A manifest or file that fails its
  signature or hash is refused and never loaded.
- `tools/publish_update.sh` builds the pack (and the app zip when `app`
  changed), writes and signs the manifest, and puts everything in a folder.
- **Where it is served:**
  - for now, from that folder on this Mac (`localhost`, the address set in
    the client's settings), so all of it can be tested today;
  - later, from the game's host under `/updates/` through the SV8
    Caddyfile, once the owner picks the host.

**CL4. Content updates without reinstalling.**
- A tiny boot scene runs before anything else. It reads the manifest; if
  the pack is newer and fits this app, it downloads the pack into
  `user://updates/` and checks its hash. It then loads it with
  `ProjectSettings.load_resource_pack` before the main scene loads, so new
  scripts and content take effect at once.
- It keeps the last pack that worked. If loading fails, it falls back to
  the pack shipped with the app.
- With no network, or a server that doesn't answer, it starts with what is
  installed.

**CL5. Whole-app updates.**
- When `app` changes (new engine or library), the game downloads the new
  zip and checks it. It unzips it to a temporary folder and starts a small
  helper (a shell script run with `OS.create_process`), then quits.
- The helper waits for the game to close, moves the old `IridiumAO.app`
  aside as a backup, puts the new one in its place (with `ditto`) and
  starts it.
- If the new app fails to start twice, the next start puts the backup back.

**CL6. The update screen.**
- At start: "Checking for updates", then "Downloading 3.2 of 8.0 MB" with
  a bar, then "Restarting" for an app update.
- "Play online" waits for the update. "Play offline" is always there.
- The settings show the installed versions and the update address.

**CL7. Tests and the robot.**
- A test with a local update folder:
  - version 1 installed, version 2 published;
  - the client updates its pack and shows the new number;
  - a changed byte in the pack is refused;
  - a bad signature is refused;
  - no server at all still starts the game;
  - an app update swaps and starts again;
  - a broken new app is rolled back.
- The online robot runs against a server that requires the new version.

## Notes from the build

- **The app ships `server/`** (the export excludes it only if nothing loads
  it): `view/online.gd` preloads `server/accounts.gd` for the name, email and
  password rules on the register screen, and that file preloads
  `server/password.gd` and `server/store.gd`. To drop `server/` from the
  client, those rules move to a shared file (Server line, after CL2).
- **CL6's hook:** `main._on_update_needed(info)` in `view/main.gd` is still a
  stub; the plan is one line there that returns to `scenes/boot.tscn`, which
  then checks and applies the update.

## Later

- Windows and Linux builds, and their updater helpers, when other testers
  come.
- Developer ID signing and notarisation (POLISH PO7, the owner's Apple
  account), so a downloaded zip opens without right-click.
- Smaller downloads (only the changed files) if packs grow large.
- A download page for testers.
