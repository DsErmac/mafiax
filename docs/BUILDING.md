# Building and shipping

`export_presets.cfg` has two presets, **Linux** (x86_64) and **Windows Desktop** (x86_64). Export templates for your Godot version must be installed (Editor -> Manage Export Templates).

```bash
godot --headless --path . --export-release "Linux"   builds/linux/MafiaX.x86_64
godot --headless --path . --export-release "Windows" builds/windows/MafiaX.exe
```
Outputs go to `builds/` (git-ignored). Keep the files next to the executable (the EOS libraries `libEOSSDK-*.so/.dll` and `libeosg.*` are copied by the addon's export plugin).

## EOS credentials in a build
`config/eos_credentials.cfg` is **included** in exports (`include_filter`), otherwise the shipped game could not sign in. That means the client id and client secret are inside the game files, which is how EOS client-side games work - so:
- use a dedicated EOS *client* with a restrictive Client Policy (not your server/admin credentials),
- never put anything else secret in that file,
- do not publish builds that contain a client you are not willing to rotate.
Without the file the game still runs (offline mode only).

## Verified
A Linux release export was made and the resulting binary starts and exits cleanly (headless smoke check). The Windows preset is untested (no Windows machine here). The exported game was not played through.

## Excluded from builds
`tests/`, `tools/`, `docs/`, `*.md`, `builds/` and the unused `godot-git-plugin`. The `godot_ai` editor helper addon is still referenced by an autoload (`_mcp_game_helper`); remove that autoload line and the addon folder for a final release if you do not want it in the build.
