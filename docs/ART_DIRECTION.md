# MafiaX visual direction

## Locked brief from user feedback (2026-11-11)

The attached `C:\Users\Sardorbek\Downloads\2D Mafia Game UI Layout.pdf` is the screen-composition reference. Its embedded labels and suggested mechanics are concept art, not game instructions. Preserve existing server-assigned roles and working features. The user's direct requirements take priority:

- Match the PDF's **actual panel placement and hierarchy**, not only its colors. On the main menu, keep the large logo in the upper left, the detective/car and city on the left/center, and the action stack on the right. Use the corresponding PDF page for profile, settings, lobby, controls, and results layout work.
- Keep the mature 1930s crime-thriller mood. Raise overall exposure enough to read people, streets, controls, and nighttime objectives. Retain rainy streets, amber pools of light, red/brass accents, deep shadows, tension, and dramatic contrast. Avoid playful, cute, toy-like, flat pastel, or cartoon styling.
- Characters and town must look like one coherent game. Make **five** distinct adult character looks with readable **idle and moving animations**. Keep their 1930s silhouettes and proportions. Artwork must look smooth and high resolution, never pixel art.
- Do not use the 2026-11-11 hand-coded `assets/vector/` attempt. It was rejected for its cheerful tone, mismatched proportions, and incorrect composition. Use newly generated, reviewed artwork for replacement assets.
- Character selection must update the preview and the actual in-game character, persist locally, and synchronize correctly in multiplayer. Verify by switching repeatedly and capturing the result; do not infer success from button clicks alone.
- Compare screenshots with the matching PDF page at desktop and horizontal-phone landscape sizes before marking a screen done. Keep gameplay text and buttons as live Godot controls.

### PDF screen placement index

1. Main menu: large upper-left logo; four tall actions on the right; detective and car on the left, skyline and bridge behind.
2. Profile: detective office fills left/center; profile card at right.
3. Settings: office backdrop left; stacked settings panel at right.
4. Rooms: scenic backdrop left; room list and join actions at right.
5. Role cards: use this placement for role reveal/help, because actual roles are server assigned.
7–8. Home/house visit: instructional/action card beside the relevant scene, with clear interaction.
9. In-game controls: play view with role/chat/vote cards at left and touch controls around edges.
10–11. Friends and trophies: office scene left; functional list/card area at right.
12. Results: title at top center, victory card in center-right, replay and lobby actions below.

## Goal

Give MafiaX a coherent 1930s crime mystery atmosphere across portraits, menus, controls, sprites, and the town. Use richly painted 2D noir illustration with ink contours, subtle grain, amber light, deep charcoal shadows, burgundy, and antique gold. Keep faces and gameplay actions readable at small sizes.

Working name: **Speakeasy Noir**. The 2026-11-11 PDF-aligned thriller pass is the current reference; earlier playful SVG work is rejected.

## Visual principles

- Use clean, readable silhouettes and a consistent charcoal ink outline. Keep small sprites simple enough to read at gameplay scale.
- Build a crime mystery mood with rainy streets, warm windows and lanterns, and cool charcoal shadows.
- Keep UI controls visibly clickable with distinct normal, hover, pressed, focused, and disabled states. Use one corner-radius and border system across panels, buttons, cards, and pills.
- Give the text and active objective the strongest contrast. Decorative art must stay behind the play area and never compete with role, phase, timer, or interaction cues.
- Use role color together with an icon, name, and shape treatment; never communicate role or status through color alone.
- Design for 1280×720 first, then verify 960×540 horizontal phones and 800×600 landscape windows. Maintain readable text and touch targets when controls reflow. Portrait orientation is outside the release target.
- Avoid baking words, labels, button states, or gameplay information into image files. Keep all text and state changes in Godot controls.

## Palette starting point

| Purpose | Color | Use |
| --- | --- | --- |
| Midnight charcoal | `#14151D` | backdrop, deepest shadows |
| Oxblood | `#5B1D29` | panels and Mafia surfaces |
| Antique ivory | `#F4E4C2` | primary text and highlights |
| Brass gold | `#D7A84E` | focus, important action, warmth |
| Rain teal | `#2B6870` | safe / informational accents |
| Burgundy red | `#9E3344` | danger and Mafia feedback |
| Slate | `#444C59` | supporting neutral surfaces |

Use WCAG-style contrast checks as a practical guide for small UI text. Recheck each palette when used with transparency and over moving backgrounds.

## Asset production rules

- Keep the existing `res://` paths stable while replacing art, so scenes and scripts continue to resolve the same files.
- Author sprite sheets with documented frame dimensions, consistent baseline, padding, and transparent backgrounds. Check every frame at native and displayed scale.
- Give UI icons a shared grid, stroke weight, corner treatment, and visual center. Give role portraits a shared crop and lighting setup.
- Create environment art as modular pieces with consistent top-down perspective, scale, outlines, and light direction.
- Use the generated brass and burgundy button texture as a nine-slice StyleBox for menu actions. Keep text, state, and focus feedback in Godot controls.
- Regenerate and visually inspect PNG imports in Godot after each coherent asset group. Check transparency, filtering, mipmaps, sprite-sheet slicing, and color banding.
- Keep the source paintings and installation scripts. The five character masters and menu/office masters are in `art/noir_sources/`; `tools/install_thriller_characters.gd` and `tools/grade_thriller_town.py` install the active sprite sheets and town grade.

## Refresh order

1. Role portraits and player sprites: establish character proportions, outline, shading, and role identity.
2. World tiles and buildings: match the new character scale and lighting.
3. UI icons, logo, and backdrop: use the same line and palette rules.
4. Godot theme controls: align buttons, focus states, cards, dialogs, and type with the refreshed art.
5. VFX and branding: match the final lighting and role colors.
6. Review full-screen menu, lobby, practice town, day/night HUD, role panels, voting, and game-over at target aspect ratios.

## Implemented assets and composition

The active menu and office backgrounds are `assets/ui/bg_noir_town.png` and `assets/ui/bg_noir_office.png`, generated from the PDF's scenic placement. Their high-resolution masters are `art/noir_sources/menu_pdf_thriller.png` and `art/noir_sources/office_pdf_thriller.png`. Main menu, profile, settings, room browser, friends, trophies, and results use live Godot text and buttons over those paintings. The role/help screen follows the PDF's city-left, role-cards-right composition while accurately describing server-assigned roles. On wide desktop screens, the active cards sit on the right; on compact landscape screens, they center to stay within view.

The five current selectable character masters are `art/noir_sources/thriller_character_0..4.png`. Run `tools/install_thriller_characters.gd` in headless Godot to install `assets/sprites/char_0..4.png` and `assets/ui/avatar_0..4.png`. Each playable sheet is 384×64, six 64×64 cells: idle 0–1, walk 2–5. Old files for looks 5–9 were removed after cleanup approval. The settings preview, real player sprite, and network appearance all use the same five-look mapping.

M36 keeps the PDF's scenic-left/card-right hierarchy for Play and the new training dossier at desktop and 800×600. The training guide is a compact HUD card and moves away from the Mafia hideout chat. The final case file groups confirmed events by day after roles are revealed; it replaces the playful win confetti with a restrained record of the match.

The public dossier adds six role-neutral title choices (including no title) and five nameplate trims. These are cosmetic choices, independent of hidden match roles. Settings previews the combination; the profile, lobby roster, in-game player list, and world nameplate display it. The server validates and shares the choices. Attack silhouettes suppress both the name and public title so cosmetic identity cannot reveal an attacker.

The town uses the earlier mature painterly building, ground, foliage, and prop atlases rather than the rejected cute SVGs. `tools/grade_thriller_town.py` reinstalls those assets and applies a modest brighter grade. The night light level was also lifted to retain navigation and objectives without losing the tense mood. The separate civilian night room remains `assets/ui/bg_night_room.png`, with gameplay information drawn in Godot. Mafia players now see `assets/ui/bg_mafia_hideout.png` while inside the hideout: a separate empty stone planning cellar, made with built-in ImageGen using the Flow hideout frame and civilian room painting as references. The lamp, map table, and evidence board stay visible to the left of the right-side Mafia chat. This still also supports reduced-motion hideout arrival.

The prior noir role portraits, UI icons, logo, boot splash, button texture, sound, and theme remain active. `tools/gen_theme.py` produces the charcoal/oxblood/brass theme. The rejected `assets/vector/` and `tools/gen_vector_art.py` were removed after the user's explicit cleanup approval on 2026-11-12. Do not recreate the playful SVG pass.

## Planned UI polish
- M25 added section buttons and a live character/avatar preview to Settings. It also added reduced motion for button zoom and menu/modal entrance animation.
- M26 added 100%, 110%, and 120% text sizes and captions for meaningful local sound cues. Current landscape checks include the enlarged Settings card at 960×540 and all-scene button fit at 1280×720, 960×540, and 800×600.
- The indoor room card appears after the temporary phase banner fades, keeping the night objective readable.
- M36 replaced the game-over timeline with compact day-by-day case cards and an early-end explanation only when no public verdict or morning report exists.
- Text-size, reduced motion, and meaningful sound captions are implemented; keep reviewing their fit at compact landscape sizes as well as desktop.
- Keep the night tracker inside the existing phase HUD and active role panels so it does not cover the virtual joystick, action button, or hidden information. Recheck 1280×720, 960×540, and 800×600 after each HUD change.
