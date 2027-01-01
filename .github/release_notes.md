# REWIND v1.1.0 — rewind till you lose your mind

The Godot 4.8 build of REWIND is now the complete detective thriller, not a prototype.

## What is in this release

**A real 3D Veyra.** Five districts, eight landmark buildings (Police HQ, Halcyon Café & Print, Kayo's apartment block, Sachiko's house, Records Annex, Veyra Medical Centre, Central Station, Pump Station 9), surrounding architecture, roads, harbour, hills, trees, lamps, street furniture, a day/night cycle and procedural rain.

**Real characters.** Eight rigged Quaternius character GLBs, the full named cast plus 19 residents, with locomotion/animation states, head look-at, gestures and death poses. No capsules in the finished cast.

**Eight explorable interiors** you can walk around and inspect.

**The complete investigation loop.** Inspect and photograph evidence, interview witnesses through branching conditional dialogue, compare evidence on the board (only real contradictions and links are recognised), name a suspect, transmit the case, order backup, and take Pump Station 9.

**Notebook that matters.** My Notes, People, Timeline, Questions, Pinned Notes. Your personal notes and memories survive loops, saves and restarts while physical evidence resets.

**Time loop and three endings.**
- **A — She Comes Home:** valid case against Gaku Yashiro (3+ core links, 3 different record sources, a contradiction, the pump-room evidence), case accepted, backup ordered, then enter the pump room.
- **B — The Frame-Up:** the 08:00 deadline arrives, or you transmit an unsupported case against someone other than Gaku.
- **C — Partial Truth:** you name Gaku without enough proof to hold him.

**Persistence.** Quick save/continue, settings saved, notebook archived and merged on load. Offline play.

**Controls.** Keyboard + mouse, gamepad, and touch (joystick, drag look, sprint, interact, board, notes, map, pause). Android is landscape.

## Downloads

- `REWIND-Android.apk` — Android, debug-signed, landscape
- `REWIND-Windows-x86_64.zip` — Windows x86_64 (exe + pck)
- `REWIND-Web.zip` — Godot Web export; serve over HTTP(S), cross-origin isolation headers recommended
- `SHA256SUMS.txt` — checksums for the three packages

Assets (character models and fonts) are fetched from pinned public URLs during CI and verified to be inside the exported packages; the repo stores only source, data and docs.

## Verified for this release

- Godot 4.8 import and script load in CI.
- Logic tests: **69 assertions, 0 failures** (story data, dialogue graph, all evidence reachable, links/contradictions, valid case, all endings, save/load, archive merge, rewind persistence, deadline).
- End-to-end journey test on the real `game.tscn`: **0 failures** (new game, HQ entry, inspect evidence + calendar memory, full Gaku dialogue with cinematic camera, notebook tabs and note rows, board compare with false-link guard and a real contradiction, map, pause/save, exit to city, Annex entry and inspect, valid case, backup, Pump Station 9 Ending A, death and rewind with persistent notes, deadline Ending B, Ending C, continue from save).
- Windows, Web and Android packages built and validated by CI; PCK checks confirm story data, character models and fonts are packaged.
- Web build smoke-tested in Chromium: menu, new game, 3D world, player model, HUD, walking, door prompt and settings were observed working.

## Not verified / known limitations

- **Android was not run on a physical device or emulator.** The APK is built and package-validated, and touch controls are implemented, but real-device behaviour and performance are untested. No FPS numbers are claimed.
- No performance measurement on any target hardware.
- Automated mouse clicking and full UI click-through in the Web preview were not possible from the cloud test harness; those systems are covered by the engine-level journey test instead.
- Character models have no facial blendshape rig; expression is via head look-at, gestures, poses and camera framing. IK is procedural look-at/nod/reach, not a full solver.
- Geometry is procedurally generated and vertex-coloured rather than photo-textured; interiors are furnished primitives.
- Vehicles are arcade physics.

Full details: [README.md](https://github.com/ayoistooslick/rewind/blob/main/README.md) and [docs/QA.md](https://github.com/ayoistooslick/rewind/blob/main/docs/QA.md).

Checksums are in `SHA256SUMS.txt`. Verify with `sha256sum -c SHA256SUMS.txt`.
