# REWIND

*Rewind till you lose your mind.*

A 3D detective thriller built with Godot 4.8. Investigate the disappearance of a records analyst in the coastal city of Veyra. You have 24 in-game hours, equal to 10 real minutes, to build a case that holds up.

## Downloads

| File | Platform | Notes |
| --- | --- | --- |
| `REWIND-Windows-x86_64.zip` | Windows 10/11 x86_64 | Unzip, then run `REWIND-Windows-x86_64.exe`. The `.pck` file must stay next to the `.exe`. |
| `REWIND-Android.apk` | Android 7.0+ (arm64-v8a, x86_64) | Debug-signed build. Enable installation from unknown sources. |
| `REWIND-Web.zip` | Modern browsers (WebGL 2) | Compatibility renderer. Serve the folder over HTTP (for example `python3 -m http.server`). |
| `SHA256SUMS.txt` | All | Verify with `sha256sum -c SHA256SUMS.txt`. |

## Controls

### Windows
- `W A S D`: move
- Mouse: camera
- `Shift`: sprint
- `Space`: jump
- `E`: interact
- `Tab`: notebook
- `B`: evidence board
- `Esc`: pause and save/load

### Android
- Left side of screen: virtual joystick
- Right side of screen: camera drag
- On-screen buttons: interact, notebook, evidence board, pause

## Install notes
- The game runs fully offline. No account and no server are needed.
- Saves and notebook notes are stored in the Godot user data folder.
- The Android build uses the standard Android debug keystore. It is not a production-signed release.

## Known limits
- The Windows and Android builds are exported but not benchmarked on target hardware in CI.
- The web export uses threads; host it with COOP/COEP headers if the browser blocks shared memory.
