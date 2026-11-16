# Cutscene plan and implementation

MafiaX cutscenes use the PDF-aligned 1930s thriller art direction in [ART_DIRECTION.md](ART_DIRECTION.md): painted, smooth 2D imagery, readable midtones, amber windows and rain, restrained movement, no playful or pixelated look. Do not bake UI labels or role information into video frames. Godot draws all titles, details, and the Skip button.

## Trigger map

| Moment | Trigger | Audience | Current presentation |
| --- | --- | --- | --- |
| Night falls | Day changes to the night role sequence | Everyone | City cutscene |
| Dawn | Morning phase begins | Everyone | Dawn cutscene |
| Mafia strike | A successful attack is acknowledged | Attacker and victim separately | Anonymous attack cutscene; victim never sees attacker identity |
| Detective inspection | Investigation result arrives | Detective only | Case-file cutscene with the result in live text |
| Detective shot | Shot is fired | Detective only | Pistol/case-file cutscene |
| Doctor protection | Patient is chosen or saved | Doctor only | Night-room cutscene |
| Voting opens | Voting phase begins | Everyone | Ballot cutscene |
| Execution verdict | Tally executes a player | Everyone | Gallows-square cutscene |
| Match ends | Win result arrives | Everyone | Flow ending video under a live winner, match summary, and scrolling role credits; Skip opens the results panel |
| Town gathering | A player uses the fountain | Everyone | Fountain and bell video with the caller named in live text |
| Ghost transition | The local player becomes a ghost | That player only | Misty town alley video with spectator instructions |
| Failed Mafia strike | The private attack result reports failure | Mafia recipient only | Closed-door video; the real failure reason remains live text |
| Doctor save | Protection is confirmed successful | Doctor only | Doctor-room dawn video with a private save message |

Future candidates: first role reveal, civilian door closing, last words, and faction-specific victory. Each must respect what the local player is allowed to know at that point. In particular, do not reveal a protected patient, investigation result, hidden attacker, or teammate through public cutscene art or network data.

## M37 ending credits and extra scenes

Google Flow generated a reusable 8-second ending background: an empty detective office changing from rainy blue dawn to warm first light. The source is `art/noir_sources/flow/credits.mp4`; the silent Godot edit is `assets/videos/cutscenes/credits.ogv` at 960×540 and 24 fps. The clip has no baked names, winner, or roles. `CutsceneDirector.show_credits()` draws the winner, real final roles, day count, execution count, and night-death count over it, scrolls the roster, loops the video while the roll finishes, and emits `credits_finished`. Skip opens the existing interactive result and case-file panel immediately. The result panel waits for this signal. Late gameplay cutscenes cannot cover the credits. Reduced motion uses the office still and holds the result briefly without scrolling.

Four further 8-second Flow sources are `gathering.mp4`, `ghost.mp4`, `failed_strike.mp4`, and `doctor_save.mp4` in the same source folder. Their reviewed silent four-second edits are the matching `.ogv` files in `assets/videos/cutscenes/`. The gathering clip shows the empty fountain and brass bell; the ghost clip rises through an empty misty street; the failed strike retreats from a closed townhouse door; the Doctor save moves toward a warm lamp and medical case. All are landscape and omit faces, names, role clues, readable writing, and violence. The failed-strike scene plays only for a resolved failed attack, not for invalid inputs such as being too far from the door. The four new events use local signals or the existing public fountain announcement; they add no cutscene RPC.

## M31 event extension

Google Vids generated three additional landscape scenes: an anonymous Mafia strike at a townhouse door, a public morning notice at the fountain, and balanced blank voting tokens for a tie. The source export is `art/noir_sources/vids/mafia_report_tie.mp4`. Reviewed silent 960×540, 24 fps Theora edits are `attack.ogv` (34.2–38.2 seconds, replacing the earlier approach-only clip), `morning_report.ogv` (40.4–44.4 seconds), and `tie.ogv` (50.3–54.3 seconds). The morning edit ends before fake printed text becomes readable in the generated source. Morning report plays only when the public report contains victims; tie plays when the published tally has no execution. A separate Google Flow clip gives Mafia members a private hideout arrival. The role reveal already has its dedicated animated Godot card. Any future last-words, Jester, or faction-specific scene must use only facts already published to that audience.

## Runtime

`scripts/ui/cutscene_director.gd` owns a local CanvasLayer. `scripts/core/town.gd` connects existing match and role signals; no cutscene RPCs are added. A clip at `assets/videos/cutscenes/<event>.ogv` plays when present, and a painted PNG plays when absent or when reduced motion is enabled. The hideout fallback uses `assets/ui/bg_mafia_hideout.png`, matching the persistent Mafia interior view. Clips are skippable. The server match clock keeps running, so gameplay transitions stay short. The credits run after the winner is decided and lead to the result panel. The five adult player characters have no separate ground-shadow Sprite2D in `scenes/player/Player.tscn`.

## Video production

The first six video edits came from Google Flow; Google Vids supplied the last three core moments. All clips are 16:9 landscape. Review each result for visual consistency and absence of unwanted text or identifiable attackers. Keep downloaded source videos under the corresponding `art/noir_sources/` subfolder; convert the selected segments to Theora `.ogv` under `assets/videos/cutscenes/` for Godot's built-in video player. Favor a roughly 3–4 second gameplay edit. Do not ship unreviewed clips.

The reviewed Flow downloads are `nightfall.mp4`, `dawn.mp4`, `attack.mp4`, `detective.mp4`, `ballot_verdict.mp4`, and `hideout.mp4` in `art/noir_sources/flow/`. The first three produce `nightfall.ogv`, `dawn.ogv`, and the original attack edit; the Detective source produces separate `investigation.ogv` and `shot.ogv`; the ballot half produces `ballot.ogv`. The later Vids attack edit supersedes Flow's approach-only edit. The new hideout source produces `hideout.ogv` (0.2–4.2 seconds), a camera push toward an empty map table in the blue-stone cellar. All game clips are silent so existing music and effects stay under game control. The generated gallows half resembles a swing, so it is not used.

Flow sources were 720p, 16:9, eight seconds. The Godot edits are 960×540, 24 fps, Theora video without embedded audio. The conversion tool is the FFmpeg binary from Python's `imageio-ffmpeg` package. The source files are excluded from release exports; only `assets/videos/cutscenes/*.ogv` ships.

## Google Vids clips

The three final core clips were generated in Google Vids on 2026-11-12 and exported together as `art/noir_sources/vids/doctor_verdict_game_over.mp4` (1080p, 30.16 seconds). Its three ten-second scenes were reviewed in contact frames. The selected silent four-second edits are `doctor.ogv` (0.2–4.2 seconds), `verdict.ogv` (10.5–14.5 seconds), and `game_over.ogv` (20.6–24.6 seconds), each 960×540 at 24 fps. The Doctor edit ends before a later generated doorway silhouette. The source export contains a small AI sparkle mark; it remains in the edits. No UI labels or role details are baked into the footage.

**Doctor protection — private to Doctor:** “A short cinematic illustration in a mature 1930s noir mystery game. Inside a modest town doctor's room at night: a gloved hand closes a worn leather medical case beside a folded blanket and a warm bedside lamp. Rain moves softly across the window; the camera makes a slow, steady push toward the lit doorway. Suggest quiet urgency and protection without showing a patient, a face, a name, blood, or the outcome of treatment. Smooth painted 2D/vector-like shapes, deep blue and slate with restrained brass highlights, clear midtones, serious thriller tone. No text, logo, UI, dialogue, or music.”

**Execution verdict — public:** “A short cinematic illustration in the same mature 1930s noir mystery game. The town square after a vote: close view of a sealed ballot box on wet stone, then a slow camera move toward an empty civic platform with an austere gallows silhouette in the distant rain. The structure must unmistakably read as a historical gallows, not a playground swing. No person, rope close-up, execution, violence, readable ballot, name, role clue, or celebratory mood. Smooth painted 2D/vector-like shapes, slate blue rain, restrained amber windows, readable midtones, serious tense atmosphere. No text, logo, UI, dialogue, or music.”

**Match end — public:** “A short cinematic illustration in the same mature 1930s noir mystery game. An empty detective office at first light: a closed case file and an unlit desk lamp in the foreground while rain eases on the window; the camera slowly pulls back as the town skyline comes into view. The ending should feel solemn and unresolved enough to suit either Town, Mafia, or Jester victory. Show no people, team emblem, readable paper, winner clue, violence, or confetti. Smooth painted 2D/vector-like shapes, slate blue and warm amber with brighter readable midtones, thrilling but restrained. No text, logo, UI, dialogue, or music.”

The editable Google Vids project is titled “MafiaX cutscenes - Doctor, verdict, match end.” The runtime already names the three `.ogv` paths and uses painted fallbacks when reduced motion is enabled or a clip is absent.

The first Flow prompt is a slow push through a rain-wet European-inspired city at blue hour as amber townhouse windows turn on, with smooth painted vector-like 2D detail, mature noir tension, readable midtones, and no characters, text, logos, UI, or violence. Follow-up prompts should preserve the stone architecture, bridge skyline, color palette, and illustration treatment. Use an anonymous overcoat silhouette only where needed for attack; never show who the Mafia player is.

## Verification

`tests/m29_cutscenes.gd` checks the original streams, removed ground-shadow node, opening/skip behavior, reduced-motion fallback, a private Detective result, credits preemption, live winner/role text, and Skip to results. `tests/m37_ending_cinematics.gd` checks all five new streams and the four new event triggers, plus protection against late events covering credits. `tools/shots/credits_review.gd` prepares a representative roster for landscape visual review. Re-run these after changing video paths; confirm reduced motion uses the still frame. The source clips and an 800×600 in-game credit capture were reviewed. A visible packaged Windows playthrough still needs to confirm video performance in an export.
