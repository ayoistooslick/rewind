# REWIND

*Rewind till you lose your mind.*

REWIND is a 3D detective thriller built with Godot 4.8 and GDScript. You play Satoru Fujinuma, an adult detective in the coastal city of Veyra. A records analyst has disappeared. You have 24 in-game hours (10 real minutes) to collect evidence, question witnesses and prove who is responsible.

## Features
- Five districts of Veyra: police, records, residential, transit and industrial.
- Enterable interiors: the Records Annex and Kayo's apartment.
- Named characters with daily schedules and branching dialogue.
- Physical evidence pickups, an evidence board, and a five-part notebook.
- A world clock: 24 in-game hours equal 10 real minutes.
- Time loops: evidence and schedules reset, while notes and memories persist.
- Three endings: true resolution, frame-up, and partial truth.
- Third-person camera, touch controls for Android, keyboard and mouse on Windows.
- Drivable vehicles (sedan, taxi, hatchback).

## Download
**Latest release:** https://github.com/ayoistooslick/rewind/releases/latest

The release contains:
- `REWIND-Windows-x86_64.zip`
- `REWIND-Android.apk` (debug-signed)
- `REWIND-Web.zip` (Compatibility renderer)
- `SHA256SUMS.txt`

## Controls
### Windows
- `W A S D`: move
- Mouse: camera
- `Shift`: sprint
- `Space`: jump
- `E`: interact
- `Tab`: notebook
- `B`: evidence board
- `Esc`: pause

### Android
- Left side: virtual joystick
- Right side: camera drag
- Buttons: interact, notebook, evidence, pause

## Project layout
- `godot/`: the Godot 4.8 project (scenes, scripts, data, tests, export presets).
- `godot/data/`: story, evidence and dialogue data. `game_data.part00.dat` to `game_data.part08.dat` are gzip parts of one JSON file, read by `scripts/autoload/game_state.gd`.
- `godot/tests/`: headless test scene.
- `.github/workflows/`: CI and release pipelines.

## Build and test locally
```bash
# Import the project
godot --headless --path godot --import

# Run the automated tests
godot --headless --path godot res://tests/test_scene.tscn

# Export
godot --headless --path godot --export-release "Windows Desktop" build/REWIND-Windows-x86_64.exe
godot --headless --path godot --export-release "Web" build/REWIND-Web.html
godot --headless --path godot --export-debug "Android" build/REWIND-Android.apk
```

See `docs/ASSET_MANIFEST.md` for asset credits and licences.
