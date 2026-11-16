# Building and shipping

MafiaX ships **Windows x86_64 only**. `export_presets.cfg` contains the Windows preset. Linux exports were discontinued on 2026-11-10 at the project's request. Godot 4.7.2 export templates are required.

```powershell
& 'C:\Program Files\Godot\Godot_v4.7.2-stable_win64.exe' --headless --path . --export-release Windows builds/windows/MafiaX.exe
```

The preset embeds the game pack in the executable. Keep `EOSSDK-Win64-Shipping.dll` and the matching `libeosg` DLL next to `MafiaX.exe`; extract the entire ZIP into one folder. Remove any stale `MafiaX.pck` sidecar before packaging because it can contain outdated game data.

On Windows, the EOSG native DLL requires the x64 Microsoft Visual C++ v14 Redistributable. Install the [official x64 package](https://aka.ms/vc14/vc_redist.x64.exe) on development and player machines. Without it, Godot reports `Can't open GDExtension dynamic library` followed by unresolved EOS script errors.

## Release-source copy

Use `python tools/make_release_source.py --temp <new-directory-name>` to create a clean copy in the system temp folder without adding another build-source folder under `builds/`. It omits tests, tools, source art, screenshot captures, the unused Git plugin, and the `godot_ai` editor helper. Omit `--temp` only if you deliberately want a copy under `builds/`. Import the new copy before exporting:

```powershell
& 'C:\Program Files\Godot\Godot_v4.7.2-stable_win64.exe' --headless --path "$env:TEMP/<new-directory-name>" --import
& 'C:\Program Files\Godot\Godot_v4.7.2-stable_win64.exe' --headless --path "$env:TEMP/<new-directory-name>" --export-release Windows '<absolute-project-path>/builds/windows/MafiaX.exe'
```

Inspect both import and export logs even if Godot returns exit code 0. An export before imports finish can log missing generated fonts or textures.

The Windows EXE icon is embedded only when `application/modify_resources=true` in `export_presets.cfg`. The preset points at `assets/ui/app_icon.ico`, generated from the active PNG by `python tools/make_windows_icon.py`. Keep all six ICO sizes. `project.godot` also sets `application/config/windows_native_icon` for the window/taskbar. The first import/export of a fresh source copy can log transient Godot dialog or pre-import resource errors; repeat the import/export until the final logs are clean, then verify the EXE's extracted icon and metadata. Windows Explorer may cache an older icon for the same filename.

## EOS credentials

`config/eos_credentials.cfg` is included in exports so the shipped game can sign in. Use a dedicated EOS client with a restrictive Client Policy, never put server or admin credentials in the file, and publish only builds with credentials you are willing to rotate. Without the file, offline mode still works.

## Current package

- **Latest Windows M42 (2026-11-16):** [GitHub release v1.2.0-m42](https://github.com/DsErmac/mafiax/releases/tag/v1.2.0-m42), asset `MafiaX-Windows-M42-20261116.zip`, SHA-256 `fc048829aa217fd618d93d559b1f62a21c361dcaa861763677875415f56ea205`. Built from commit `bc89e10` with Godot 4.7.2. The clean-source final import/export logs contain no errors, the four-file archive passed CRC and byte-for-byte SHA-256 checks, and the packaged executable completed a 120-frame headless startup. The EXE metadata remains 1.2.0.0. A full visible packaged multiplayer match and real EOS reconnect interruption remain unverified.
- **Previous Windows M36 (2026-11-13):** `builds/MafiaX-Windows-M36-20261113.zip`, SHA-256 `f76f8517d93a960b1c09fd5b6652e29fccfcc659f53801afe634699ae84a630b`. Version 1.2.0.0 adds playable guided training for four roles, a day-by-day case-file recap, and PDF-aligned landscape UI polish. The final clean-source import and export exited 0 with no logged errors. The four-file archive passed CRC and byte-for-byte SHA-256 comparison with `builds/windows/`; the new training scene and scripts are embedded. The EXE's extracted 32×32 icon matches the MafiaX ICO pixel-for-pixel, and product/file metadata show MafiaX 1.2.0.0. The packaged EXE completed a 120-frame headless startup without script/resource errors. Focused training, bot, layout, timeline, and dossier checks passed. A visible packaged full match, cross-region human play, physical touch feel, and final PDF art review remain unverified.
- Previous M33 added public titles, nameplate accents, and profile statistics; its ZIP was removed after M36 passed packaging checks. The M22 Windows GUI opened visibly, entered Offline practice, showed the town and HUD, returned to the menu, and closed cleanly. Later screens were reviewed in development captures.

`builds/` retains the M42 and M36 ZIPs, their unpacked Windows runtimes, export-template cache, and verification logs. Temporary DLL copy files are excluded from the release. No Linux preset or new Linux release will be produced.
