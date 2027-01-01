# Changelog

## 1.1.0
- Real 3D Veyra rebuilt for Godot 4.8: five districts, eight landmark buildings, filler architecture, roads, harbour, hills, trees, street furniture, day/night lighting and rain (instead of box-only primitives).
- Eight rigged Quaternius "Smooth" character models with palette remapping, 12-clip animation state machines, head look-at, nod/reach gestures and death; 6 named NPCs with schedules and 19 ambient residents; 6 drivable vehicles and 8 traffic cars.
- Eight explorable interiors: Police HQ, Halcyon Café & Print, Kayo's apartment, Sachiko's house, Records Annex, Veyra Medical Centre, Central Station, Pump Station 9.
- Complete investigation loop: inspectables, evidence, branching conditional dialogue, evidence comparison with 13 link rules, contradictions, suspect selection, case checklist, transmit and backup order.
- Notebook with My Notes, People, Timeline, Questions and Pinned Notes; notes persist across loops, saves and restarts via the save file and an archive file that is merged on load.
- Time loop: death at Pump Station 9 during the danger window, rewind screen, persistent memories/notes, reset physical evidence.
- Three endings (A true resolution, B frame-up, C partial truth) wired to the case state and the 08:00 deadline.
- Cinematic dialogue presentation: letterbox, reverse-shot camera, character facing, gestures and look-at, typewriter text with reveal/finish.
- Procedural audio for music, rain ambience and sound effects; persisted settings for volume, camera sensitivity, invert Y and touch controls.
- Responsive Canvas UI with keyboard/mouse, gamepad and touch (joystick, sprint, interact, board, notes, map, pause); landscape-locked Android.
- CI now fetches pinned character models and fonts, verifies imports, runs both the logic suite and the new end-to-end journey test, exports Windows/Web/Android and validates that models, fonts and story data are inside the PCK.
- New logic test suite (69 assertions) and end-to-end journey test (boots the game scene through doors, dialogue, notebook, board, map, save, ending A, death/rewind, deadline ending B, ending C and continue-from-save).

## 1.0.0
- Initial Godot 4.8 release of REWIND.
- Android, Windows and Web builds.
- Time-loop investigation, evidence board, notebook, vehicles and three endings.
