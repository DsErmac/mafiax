# Art, sound and UI assets

See [`ART_DIRECTION.md`](ART_DIRECTION.md) for the noir refresh direction, asset rules, and regeneration order.

Active art is a mix of generated paintings installed by project scripts, Google Flow and Google Vids cutscene footage, and code-generated UI/audio. The UI font is the only externally licensed third-party asset. The obsolete bright-cartoon and rejected vector generators and their unreferenced runtime outputs have been removed after explicit cleanup approval. The `art/noir_sources/` masters remain for restoration. To restore the current character and town assets:

```powershell
godot --headless --path . --script tools/install_thriller_characters.gd
python tools/grade_thriller_town.py
python tools/gen_theme.py all
python tools/gen_audio.py
python tools/make_windows_icon.py
```
The menu and office masters are `art/noir_sources/menu_pdf_thriller.png` and `office_pdf_thriller.png`; install them to `assets/ui/bg_noir_town.png` and `bg_noir_office.png` if restoring from sources. The five character masters are `thriller_character_0..4.png` in the same folder. The town installer uses Python 3 + Pillow. After regenerating, run `godot --headless --import --path .` to refresh imports.

## Folders
- `assets/sprites/` - world art: active `char_0..4.png` (six 64×64 cells: two idle, four walk), houses, props, tiles. Obsolete looks 5–9 are excluded from Windows export.
- `assets/ui/` - icons, portraits, avatars, logo, current painted backdrops, and the multi-size `app_icon.ico` for Windows.
- `assets/ui/cutscenes/` - painted fallback frames for cinematic moments. `assets/videos/cutscenes/` holds reviewed Godot `.ogv` edits when available; see `CUTSCENES.md`.
- `assets/vfx/` - active light and marker textures.
- `assets/audio/` - `music_*.wav` (loops: menu, day, night, vote) and `sfx_*.wav`.
- `assets/fonts/LiberationSans-Bold.ttf` - the only third-party file (SIL OFL, licence next to it).
- `resources/ui/mafiax_theme.tres` - global UI theme (set in Project Settings > GUI > Theme).

## Replacing assets
Keep file names and sizes when replacing art: scenes reference them by path. Houses are 128×128 with the door centred at the bottom; current characters are six 64×64 cells in a 384×64 transparent sheet. Keep the five adult looks visually consistent with the PDF-aligned thriller brief in `ART_DIRECTION.md`.

## UI building blocks
- Theme variations: `PrimaryButton`, `SecondaryButton`, `SuccessButton`, `DangerButton`, `GhostButton`, `IconButton`, `CardButton`; panels `GoldPanel`, `DarkPanel`, `CardPanel`, `PillPanel`, `ToastPanel`, `HeaderPanel`; labels `HeaderLabel`, `TitleLabel`, `BigLabel`, `MutedLabel`, `SmallLabel`, `GoldLabel`.
- `Modal` (scripts/ui/modal.gd): pop-up base class (Esc / click outside closes).
- Autoloads: `Audio` (music crossfade, SFX pool, automatic hover/click sounds for every button), `SceneLoader` (loading screen with progress bar and tips), `GameSettings` (nickname, volumes, fullscreen; saved to `user://settings.cfg`).
- `Services` / `PlayerNames` are plain classes that look the autoloads up by path (so scripts also compile in headless test runs).

## Sound notes
The synthesised sounds remain project-generated. M25 retuned all four phase loops toward a warmer noir sound and replaced the menu click, hover, back, and confirmation cues with softer tones. Volumes: Settings -> Music / Effects (separate audio buses `Music` and `SFX`).

## Branding
- `assets/ui/boot_splash.png` (1280x720) is the Godot boot splash (Project Settings > Application > Boot Splash).
- `assets/ui/app_icon.png` (256×256) is the source icon. `tools/make_windows_icon.py` converts it to `assets/ui/app_icon.ico` with 16, 32, 48, 64, 128, and 256 pixel sizes. The Windows export preset embeds the ICO in the executable; `project.godot` uses it as the native Windows window/taskbar icon. `assets/ui/logo.png` is the wide menu logo.

## Interface styles
`python tools/gen_theme.py all` writes six muted noir UI themes. Players choose one in Settings → Interface style; all retain the adult crime-thriller look and keep the painted backdrops legible. Add a style through `STYLES` in the generator and `GameSettings.STYLES` / `TINTS`.
