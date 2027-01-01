# REWIND

**rewind till you lose your mind.**

REWIND is a 3D detective thriller made with Godot 4.8 (GDScript only). You play detective Satoru Fujinuma in the coastal city of Veyra. Records analyst Kayo Hinazuki has been missing for three nights. You have 24 in-game hours (10 real minutes) to build a case that holds up, or the night folds back to 08:00 and you start again.

## Download

Releases: https://github.com/ayoistooslick/rewind/releases

**v1.1.0**

- Android (debug-signed APK): https://github.com/ayoistooslick/rewind/releases/download/v1.1.0/REWIND-Android.apk
- Windows x86_64: https://github.com/ayoistooslick/rewind/releases/download/v1.1.0/REWIND-Windows-x86_64.zip
- Web (Godot 4 Web export): https://github.com/ayoistooslick/rewind/releases/download/v1.1.0/REWIND-Web.zip
- Checksums: https://github.com/ayoistooslick/rewind/releases/download/v1.1.0/SHA256SUMS.txt

The Web build needs to be served over HTTP(S). Cross-origin isolation headers (`Cross-Origin-Opener-Policy: same-origin`, `Cross-Origin-Embedder-Policy: require-corp`) are recommended, because the Godot Web export uses threads.

## The game

**Story.** Kayo Hinazuki, 28, records analyst, vanished after pulling sealed case 19-041 (the Harborlight inquiry). Her subordinate Gaku Yashiro is the hidden perpetrator. The other cast (Kenya Kobayashi, Airi Katagiri, Dr. Hiromi Sugita, Sachiko Fujinuma, Jun Shiratori) each hold a piece of the truth.

**The 24 hours.** The clock starts at 08:00 and runs at 2.4 in-game minutes per second, so the full day is 600 real seconds. At 08:00 the next morning the deadline fires.

**True ending (A) — "She Comes Home".** You need all of these before you walk into Pump Station 9 and enter the pump room:

1. Name **Gaku Yashiro** as the suspect on the evidence board.
2. Establish at least **3 characterising links** against Gaku, backed by **3 different record sources** (Annex, Transit, Medical, Residential, Central, Pump).
3. Record at least **1 contradiction**.
4. Hold the physical evidence from the pump room.
5. Have the case **accepted** by the duty desk (Transmit) and **tactical backup ordered**.
6. Do not give the case to Gaku or let it be compromised.

Then enter Pump Station 9. With proof and backup, you get Ending A. Without proof, the deadline gives Ending B (frame-up). Trying to transmit an unsupported case against Gaku names him but not enough to hold him, and gives Ending C (partial truth).

**Time loop.** The pump room is a trap if you enter it during the danger window (19:30–22:30) without the valid case and backup. You die, the loop resets to 08:00 of Day 1, physical evidence and links from that loop are cleared, and your **notebook, timeline, personal notes and memories survive**. Notes also survive closing the game.

### Investigation loop

- Explore the city on foot or drive the police cruiser / civilian cars.
- Enter 8 interiors: Police HQ, Halcyon Café & Print, Kayo's apartment, Sachiko's house, Records Annex, Veyra Medical Centre, Central Station, Pump Station 9.
- Inspect props and photograph documents. Talk to the named cast through branching, condition-aware dialogue with camera-directed close-ups, letterboxing and character gestures/look-at.
- Use the **Evidence Board**: select two pieces of evidence and Compare. The board only links pairs that are supported by the story's link rules; unsupported comparisons say so and never make a conclusion for you. You still have to name the suspect, read the checklist and transmit.
- **Notebook** tabs: My Notes, People, Timeline, Questions, Pinned Notes. Notes are typed in by the player, stamped with the loop number, and survive loops and restarts (saved both in the active save and in an archive file; the archive is merged back on load).
- **Map** (M) shows districts, streets, places and your position.

### World

- Veyra has five districts (Central, Residential, Records, Medical, Transit) plus the harbour, with landmark buildings (Police HQ, Halcyon Café, Kayo's apartment block, Sachiko's house, Records Annex, Medical Centre, Central Station, Pump Station 9), filler architecture, roads with sidewalks/lane marks, trees, parks, benches, lamps, pier, boats and hills.
- Day/night cycle from 08:00 to 08:00 with moving sun, sky/fog colours, emissive windows and lamps, and procedural rain that fades in and out.
- Six drivable vehicles (arcade physics) and eight traffic cars.
- Six named NPCs with schedules and 19 ambient residents and workers walking routes.
- Eight rigged character GLBs (Quaternius "Smooth" cast) with animation state machines (idle, walk, run, sit, gestures, death), head look-at and nod/reach poses. The location artists are in the Credits and Asset Manifest.

## Controls

| Action | Keyboard / Mouse | Gamepad | Touch (landscape) |
| --- | --- | --- | --- |
| Move | W A S D | Left stick | Left joystick |
| Sprint | Shift | L3 (click left stick) | SPRINT button |
| Look / camera | Mouse (click the window to capture, Esc releases) | Right stick | Drag on right side |
| Interact / confirm | E | A | USE button |
| Evidence board | B or Tab | Y | BOARD button |
| Notebook | N | X | NOTES button |
| Map | M | Back/Select | MAP button |
| Pause / back | Esc | Start | PAUSE button |
| Enter / exit vehicle | F | RB | DRIVE / EXIT button |
| Dialogue advance | E / Space / Click | A | Tap dialogue panel |
| Inspect card primary action | E | A | button in the card |

Note: mouse capture is released when a menu is open. On Android the game is landscape-only.

## Build from source

Requirements: Godot 4.8 stable with export templates for Windows, Web and Android. JDK 17 and an Android SDK are needed for the APK.

```bash
# 1. Fetch the pinned third-party models and fonts (public URLs, checksummed by size)
bash .github/scripts/fetch_assets.sh

# 2. Import
Godot_v4.8-stable_linux.x86_64 --headless --path godot --import

# 3. Logic tests (69 assertions over story data, links, endings, saves, loops)
Godot_v4.8-stable_linux.x86_64 --headless --path godot res://tests/test_scene.tscn

# 4. End-to-end journey test (boots the real game scene and drives it)
Godot_v4.8-stable_linux.x86_64 --headless --path godot res://tests/journey_scene.tscn

# 5. Run
Godot_v4.8-stable_linux.x86_64 --path godot
```

`.github/workflows/ci.yml` runs steps 1–4 on every push, then exports Windows, Web and a debug-signed Android APK and validates the packages. `.github/workflows/release.yml` does the same on a `v*` tag and publishes the GitHub release with `SHA256SUMS.txt`.

### Assets and the build

The repo does not store binary assets. `.github/scripts/fetch_assets.sh` downloads them from public pinned URLs before import:

- **Character models (8 GLBs, CC0, Quaternius "Smooth" animated characters):** `https://huggingface.co/datasets/codepawl/quaternius-glb/resolve/main/engine/animatedmen__Smooth_Male_Suit/animatedmen__Smooth_Male_Suit.glb` (same pattern for `Smooth_Male_Shirt`, `Smooth_Male_Casual`, `Smooth_Male_LongSleeve`, `Smooth_Female_Dress`, `Smooth_Female_Casual`, `Smooth_Female_TankTop`, `Smooth_Female_Alternative`; women are under `animatedwomen__…`).
- **Fonts (9 woff2 files, SIL Open Font License, via Fontsource 5.0.0 on jsDelivr):** Barlow Condensed 500/600/700, Inter 400/500/600, Special Elite 400, Caveat 500/700 (`https://cdn.jsdelivr.net/npm/@fontsource/<family>@5.0.0/files/<file>.woff2`).
- **City, interiors, props, vehicles, rain and sky:** generated procedurally in GDScript (`godot/scripts/systems/city_builder.gd`, `interiors_builder.gd`, `world_builder.gd`, `world_kit.gd`). No external textures.
- **Audio:** generated procedurally at runtime by `audio_manager.gd` (music pads, rain ambience, footsteps, UI and alert tones).

## Screenshots

Captured from the Godot 4.8 Web export (`godot/build`, the same code that CI exports) in the cloud browser at the preview's narrow viewport, so they show a portrait crop. Desktop and Android landscape show the same scene with more width and the full touch/keyboard layout.

![Main menu](docs/screenshots/godot_menu.png)
![Police HQ plaza and third-person camera](docs/screenshots/godot_city_hq.png)
![Door prompt at Police HQ](docs/screenshots/godot_door_prompt.png)

Older images in `docs/screenshots/` from the previous browser prototype were removed in v1.1.0 because they do not show the Godot build.

## Testing — what is verified and what is not

See [docs/QA.md](docs/QA.md) for the full verification report.

| Layer | Status |
| --- | --- |
| Source validation | `godot --import` loads every script; CI is green on the release commit. |
| Automated logic tests | `res://tests/test_scene.tscn`: data integrity, dialogue graph/effect references, all 18 evidence items obtainable, compare/contradictions, 3+ links and 3 sources, valid case, transmit accepted/C/B, compromised case, backup, rewind persistence, save/load round trip, notebook archive merge, deadline, all three endings. |
| End-to-end journey test | `res://tests/journey_scene.tscn`: boots `game.tscn`, checks real models on player and NPCs, walks/teleports through doors and interiors, inspects evidence and calendars, drives a full Gaku conversation with the cinematic camera, opens notebook/board/map, saves, completes the Pump Station 9 ending A, dies and rewinds, hits the deadline ending B, triggers ending C, and continues from save. |
| Platform exports | Windows, Web and Android APK built and package-validated by CI (PCK contains data, models and fonts; APK manifests/dex and package id checked). |
| Gameplay testing | Headless engine journey test (above) plus a manual keyboard smoke test of the uploaded Web build in a real Chromium browser: new game, walking to the HQ door, prompt, 3D scene, rigged player, HUD and menu/settings were visually confirmed. Automated mouse clicking on the Web canvas did not work in the cloud preview, so dialogue/board/notebook were exercised only by the engine-level journey test, not clicked through in a browser. |
| Physical-device performance | **Not tested.** No Android device or emulator was available. No FPS figures are claimed. |

## Known limitations

- Android APK is **debug-signed** and was not installed on a physical device or emulator; touch layout and multi-touch were not device-tested.
- Rendering uses procedural vertex-coloured geometry, not detailed photo textures. Interiors are furnished rooms built from primitives.
- The character GLBs have 12 body animation clips and no facial blendshape rig. Expression is carried by head look-at, nods, reach gestures and poses, plus camera framing.
- IK is limited to procedural head look-at, nod and reach poses; there is no full foot/hand IK solver.
- Vehicles use an arcade `VehicleBody3D` setup with simple box colliders; no vehicle damage or traffic AI beyond simple path following.
- Performance was not measured on any target. The headless tests run the full game logic, not the renderer.
- Web build: on-screen mouse/touch interaction depends on the browser delivering pointer events to the canvas; in the cloud preview only keyboard input could be driven by the test harness.

## Repository layout

```
godot/                 Godot 4.8 project
  scenes/              game, main_menu, player
  scripts/             game.gd, world_builder.gd, player.gd, npc.gd, ...
    autoload/          game_state, dialogue_manager, audio_manager, save_manager, scene_manager
    systems/           world_kit, city_builder, interiors_builder, character_rig
    ui/                ui_kit, game_ui, notebook_ui, board_ui, map_ui
  data/                dialogue.json, game_data.part00..08.dat (gzip JSON content)
  tests/               test_scene (logic), journey_scene (end-to-end)
  export_presets.cfg   Windows Desktop, Android, Web
.github/workflows/     ci.yml, release.yml
.github/scripts/       fetch_assets.sh
docs/                  QA.md, ASSET_MANIFEST.md, screenshots/
```

## License

Game code and story: MIT (see `LICENSE`). Third-party assets: see `docs/ASSET_MANIFEST.md`.
