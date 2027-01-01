# QA report — REWIND v1.1.0

Date: 2027-01-01. Engine: Godot 4.8.stable, GDScript.

This report separates five different kinds of evidence so none is mistaken for another.

## 1. Source-code validation

- `Godot_v4.8-stable_linux.x86_64 --headless --path godot --import` succeeds in CI after `.github/scripts/fetch_assets.sh` downloads the 8 character GLBs and 9 woff2 fonts.
- CI step "Verify imported assets" confirms 8 model files, 9 font files and their `.godot/imported` artifacts exist.
- All GDScript parses with warnings-as-errors settings relaxed only for Variant-inference warnings in `project.godot` (`[debug]` section).

## 2. Automated logic tests

Command: `Godot_v4.8-stable_linux.x86_64 --headless --path godot res://tests/test_scene.tscn`
Result in CI (run 53134554913 and release run): `TESTS_DONE failures=0`.

Covered:

- Story data loads: 18 evidence items, 8 characters, 3 endings, 6 dialogue trees, 8 places, 5 districts, 13 link rules.
- Deadline arithmetic: (1920 − 480) / 2.4 = 600 real seconds.
- Every dialogue `next`/choice target exists; every effect evidence/memory id exists; every link rule references real evidence; all 18 evidence items are obtainable from dialogue or inspect points.
- Fresh game state; adding notes/people notes/questions/pinned notes; memory discovery.
- Compare: contradiction found once, not reported new twice, unrelated pair reports no link and never adds a link; unsupported comparisons do not change suspect or case.
- Loop rewind: loop increments, time resets to 08:00, notes/questions/pinned notes/timeline/memories persist, evidence and links reset, loop-aware Gaku dialogue starts at `loop_intro_1`.
- Valid case construction requires suspect Gaku, 3 core links, 3 distinct sources, 1 contradiction, pump evidence, not compromised; transmit accepted only then; backup only once after accepted transmit; Ending A ready.
- Save/load round trip restores links, valid case, flags, suspect, loop, time; notebook archive is merged back after clearing in-memory notebook.
- Compromised case blocks valid/transmit; unsupported transmit yields C for Gaku and B for others; deadline yields B.
- Dialogue condition expressions evaluate (`flags`, `has_ev`, `has_mem`, `trust_val`).

## 3. End-to-end journey test (engine-level gameplay)

Command: `Godot_v4.8-stable_linux.x86_64 --headless --path godot res://tests/journey_scene.tscn`
Result in CI: `JOURNEY_DONE failures=0` (75 checks).

The test instantiates the real `res://scenes/game.tscn` (world, player, UI) and drives actual game methods and state transitions:

1. Boot: world interactables ≥ 40, 6 named NPCs, 19 ambient NPCs, ≥ 4 vehicles, city visible, player and NPC rigs load real GLB models, HUD clock near 08:00, music state.
2. Walk to Police HQ door → prompt identifies `door_hq` → interact → fade → HQ interior visible, city hidden, interior lights present.
3. Inspect Kayo's case file: inspect layer opens, primary action logs evidence, button becomes disabled, close.
4. Inspect wall calendar → archive memory recorded.
5. Gaku dialogue: NPC visible in HQ, prompt, dialogue opens with letterbox and cinematic camera, typewriter reveal and choice navigation reach dialogue end, `met_gaku` flag and `gaku_statement` evidence set, camera returns to player; second visit ends cleanly.
6. Notebook opens, a note is added and renders as a row, all five tab titles are present, close.
7. Board opens: unsupported pair shows "No clear connection" and adds no link/suspect; after discovering the Annex register, comparing Gaku's statement with the register records contradiction `l_alibi_annex`, result relation `contradicts`, link list non-empty.
8. Map open/close; pause open/close; save written to disk.
9. Exit HQ to city; player lands outside the door.
10. Enter Records Annex, inspect the archive request and register prompt; exit to city.
11. Build the valid case through real state operations, transmit, order backup, enter Pump Station 9 → Ending A panel shows the title and all paragraphs from data.
12. New game: add note, enter pump during the danger window → death rewind screen, death memory recorded, skip rewind → loop 2, 08:00, evidence cleared, note kept, back in city, rewind panel hidden.
13. New game with time near deadline → Ending B panel and title.
14. Ending C trigger shows its title.
15. Continue from save: evidence, suspect and note restored into a fresh game scene.

## 4. Platform exports (CI)

CI run 53134554913 (commit 2863c10) and the v1.1.0 release workflow both pass:

- Windows Desktop: `REWIND-Windows-x86_64.exe` + `.pck`, zipped.
- Web: `REWIND-Web.html/.js/.wasm/.pck`, zipped.
- Android: debug-signed `REWIND-Android.apk` (keytool debug keystore, `--export-debug`), checked for `AndroidManifest.xml`, `classes.dex` and package id `com.ayoistooslick.rewind` via `aapt`.
- PCK checks: `game_data.part00.dat`, `Smooth_Male_LongSleeve`, `BarlowCondensed-700` are present in the Windows and Web PCKs.
- Local pre-check (same export presets): Windows and Web exports built locally and the PCK strings were confirmed before CI.

## 5. Gameplay testing and device performance

**Web build smoke test (real browser, Chromium, cloud preview).**

The locally exported Web build was served over HTTP with COOP/COEP headers and opened in the cloud browser at the preview's narrow viewport. Observed:

- Main menu renders (rainy dusk skyline diorama, title, tagline, buttons, save-state line). Settings panel opens via keyboard and renders sliders/checkboxes.
- Enter/NEW GAME (after fixing default focus and adding Escape handling for panels) starts the game: third-person camera behind the rigged Satoru model, Police HQ facade with columns, glass panels, door frame, step, lettering, street lamps and crosswalk, HUD (clock, loop, evidence, links, district/location, objective, deadline), toasts, top-right buttons.
- Holding W walks the player forward; the door prompt (`E — ENTER · Police HQ`) appears at the entrance. A streetlamp that stood on the spawn→door line was moved aside after this test.
- Moving the mouse to drag-look and clicking the Web canvas did not register in the cloud preview harness; the automated journey test covers those systems in-engine.
- Console showed only expected notices (404 for favicon, AudioContext autoplay warning before gesture, GPU ReadPixels stall warnings from screenshots). No script errors were logged.

**Android hardware / emulator:** none available in this environment. The APK was built and package-validated but **not installed or run**. Touch controls (joystick, drag-look, sprint, USE/DRIVE/NOTES/BOARD/MAP/PAUSE buttons) are implemented in code and not device-verified. Landscape lock is set in `project.godot` (`handheld/orientation=1`).

**Performance:** not measured on any target. No FPS figures are claimed. Headless test runs execute all logic without rendering.

## Known defects / limitations

- No physical-device testing on Android.
- Web canvas mouse-click and drag interaction could not be automated in the cloud preview; only keyboard input was visually confirmed there.
- Character faces have no blendshapes; animation is skeletal clips plus procedural look-at/nod/reach; no general IK solver.
- Geometry is procedural vertex-coloured primitives, not textured photogrammetry.
- Some ambient NPC schedule routes and traffic paths are simple and may overlap props; they do not block progression.
- In Web, audio starts only after a user gesture (browser autoplay policy).
