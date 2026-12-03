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
- **Who builds:** the Engine line, after TWEAKS R7, while SERVER SV3 runs.
  The round stays at two sessions.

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

Each step: one commit; `tools/test_all.sh` at 0 failures; the robot when the
screen changes; every download named (file, source, size, licence) and
approved by the owner **in the session that downloads it**.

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

## Later

- Windows and Linux builds, and their updater helpers, when other testers
  come.
- Developer ID signing and notarisation (POLISH PO7, the owner's Apple
  account), so a downloaded zip opens without right-click.
- Smaller downloads (only the changed files) if packs grow large.
- A download page for testers.
