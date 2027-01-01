# Asset Manifest — REWIND v1.1.0

The repository stores source, data and docs only. Binary assets are downloaded at build time by `.github/scripts/fetch_assets.sh` from pinned public URLs and are verified to exist inside the exported packages.

## Character models (8 GLBs)

Source: Quaternius "Smooth" animated characters (engine-ready GLB set), mirrored in the public Hugging Face dataset `codepawl/quaternius-glb`. License: **CC0** (Quaternius, https://quaternius.com).

URL pattern: `https://huggingface.co/datasets/codepawl/quaternius-glb/resolve/main/engine/<kit>__<Name>/<kit>__<Name>.glb`

| Local file | Kit | Used by |
| --- | --- | --- |
| `Smooth_Male_LongSleeve.glb` | animatedmen | Satoru Fujinuma (player), Dr. Hiromi Sugita, ambient men |
| `Smooth_Male_Shirt.glb` | animatedmen | Gaku Yashiro, ambient men |
| `Smooth_Male_Casual.glb` | animatedmen | Kenya Kobayashi, ambient men |
| `Smooth_Male_Suit.glb` | animatedmen | Jun Shiratori, ambient men |
| `Smooth_Female_Casual.glb` | animatedwomen | Kayo Hinazuki, ambient women |
| `Smooth_Female_Alternative.glb` | animatedwomen | Airi Katagiri, ambient women |
| `Smooth_Female_Dress.glb` | animatedwomen | Sachiko Fujinuma, ambient women |
| `Smooth_Female_TankTop.glb` | animatedwomen | ambient women |

Each model provides a `Skeleton3D` (31 bones), an `AnimationPlayer` with 12 clips (`Idle`, `Standing`, `Walk`, `Run`, `Sitting`, `Clapping`, `Jump`, `RunningJump`, `Roll`, `Punch`, `SwordSlash`, `Death`, named `Man_*` or `Female_*`) and 5 material surfaces that the game recolours to each character's palette. Scale 0.37; root-motion position track for `HumanArmature/Skeleton3D:Body` is disabled at runtime.

## Fonts (9 woff2 files)

Source: Fontsource 5.0.0 on jsDelivr, `https://cdn.jsdelivr.net/npm/@fontsource/<family>@5.0.0/files/<file>.woff2`. License: **SIL Open Font License 1.1**.

| Local file | Family | Used for |
| --- | --- | --- |
| `BarlowCondensed-500/600/700-normal.woff2` | Barlow Condensed | display, headings, subtitles |
| `Inter-400/500/600-normal.woff2` | Inter | body text, UI |
| `SpecialElite-400-normal.woff2` | Special Elite | typewriter tagline/dialogue accents |
| `Caveat-500/700-normal.woff2` | Caveat | handwritten notes |

## Procedural content (no external files)

- **City and interiors** (`godot/scripts/systems/city_builder.gd`, `interiors_builder.gd`, `world_kit.gd`): roads, buildings, windows, lamps, harbour, boats, trees, props, furniture, rain, all generated as vertex-coloured `ArrayMesh` batches at load.
- **Vehicles** (`world_builder.gd` `make_car_visual`, `vehicle.gd`, `traffic_car.gd`): built from boxes/cylinders with wheels.
- **Audio** (`godot/scripts/autoload/audio_manager.gd`): music pads, rain/interior/harbour ambience, footsteps, UI, evidence, alert and rewind tones are synthesised into `AudioStreamWAV` at runtime.
- **Story data** (`godot/data/dialogue.json`, `game_data.part00..08.dat`): original text written for REWIND.

## Screenshots

`docs/screenshots/godot_menu.png`, `godot_city_hq.png`, `godot_door_prompt.png` are captures of the Godot 4.8 Web export taken in Chromium at the cloud preview viewport (portrait crop). Older prototype screenshots were removed in v1.1.0.
