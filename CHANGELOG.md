# Changelog

## v1.0.0

- Fixed CI data loading: story and evidence data now ship as gzip parts (`godot/data/game_data.part00.dat` to `part08.dat`) that `game_state.gd` decodes and parses. The earlier corrupted JSON upload is removed.
- Fixed GitHub Actions exports: output paths are now relative to the project folder, and exported templates are installed flat into the Godot templates folder.
- Added artifact validation to CI and the release workflow: file checks, zip content checks, APK structure and package name checks, and a data-in-pck check.
- Release workflow publishes `REWIND-Android.apk`, `REWIND-Windows-x86_64.zip`, `REWIND-Web.zip` and `SHA256SUMS.txt` to GitHub Releases.
- Added release notes, updated README with release link, project layout, controls and local build steps.
- Removed leftover test files from the repository.

## Earlier

- Initial Godot 4.8 project: procedural Veyra with five districts, evidence pickups, dialogue trees, notebook, evidence board, world clock, loop reset, three endings and headless tests.
