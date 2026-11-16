# Testing

Current release targets are landscape screens only: desktop/laptop and horizontal mobile. Earlier portrait captures mentioned in historical test notes are archived evidence, not active release checks.

## Automated (headless)
```bash
tests/run_all.sh                      # flatpak Godot by default
tests/run_all.sh godot                # or pass your own Godot command
```
- `*_logic.gd` / `m1_smoke.gd` / `m4_state_machine.gd` / `m3_eos_config.gd`: unit tests of pure rules (run one with `godot --headless --script res://tests/<file>`).
- `m*_net.gd`: start a real ENet server and up to five client processes on port 7777 (no other Godot instance may use the port). Some drive server APIs directly where walking/clicking would be needed; the UI scenarios also inspect connected panels and press controls.
- `m10_win_net.gd`: two complete matches on natural timers (time_scale 10) ending in a Mafia win and a Town win; clients check role cards, voting panels, and end screens, and Town clients press ballot buttons to vote.
- `m10_leave_net.gd`: a player leaving mid-vote, a spectator joining mid-match, the only Mafia leaving, the host closing the game.
- `m13_net.gd`: lobby ready-up, kick/ban, reconnect rejection.
- `m14_net.gd`: Doctor protection against Mafia attacks and the Jester win condition.
- `m14_logic.gd` / `m15_logic.gd`: Doctor/Jester role and phase rules; chat filtering, key rebinding, touch joystick math, and post-game timeline.
- `m16_touch_runtime.gd`: injected screen-touch events for two-finger movement and interaction, releases on focus loss or scene exit, and logical viewport sizing for horizontal phones.
- `m16_button_fit.gd`: loads menu, both lobby tabs, and match UI at 1280×720, 960×540, and 800×600, including host and voting states; fails if measured button text and icons lack breathing room inside their control.
- `m16_host_lifecycle.gd`: hosts, removes the lobby scene, and verifies that the UPnP mapper survives for late joiners; also checks cleanup when the host closes or backs out during discovery. This does not prove that a router actually forwarded the port.
- `m16_ui_net.gd`: five connected Town scenes with Citizen, Mafia, Detective, Doctor, and Jester; checks role cards, every phase label, public chat, a clicked ballot card and acknowledgment, private panels, the casebook's fact/claim/note boundaries, the public recap's exclusion of private data, and the Jester end screen. `SHOW_UI=1 UI_CAPTURE_DIR=<directory> ONLY=m16_ui_net tests/run_all.sh` also saves rendered role screenshots. The host advances phases and injects the Jester result, so this is UI/network coverage rather than an organic match.
- `m18_multi_mafia_net.gd`: six connected players with two assigned Mafia. Checks both hideout teleports, private chat access, leaving and re-entering, return home after the Mafia phase, and the night views on all six peers.
- Night objective checks: `m7_net.gd` verifies Detective tool, exit, action, and reset steps; `m14_net.gd` verifies Doctor exit, protection, and reset steps; `m16_ui_net.gd` verifies the first active step for each role; `m18_multi_mafia_net.gd` verifies both Mafia receive the shared target and completed-attack steps.
- `m19_replay_net.gd`: host presses Play again after a completed match; three connected peers load a fresh Town, keep their roster, clear the old result, and receive roles in a second match.
- `m24_spectator_ui.gd`: checks that ghost camera targets require explicit server visibility and outdoor presence, following freezes local movement, cycling returns to free roam, indoor targets drop out, town chat input is disabled for ghosts, and controls hide at Game Over. The late-spectator branch of `m10_leave_net.gd` checks that the controls also appear on a connected joining peer.
- `m25_profile_ui.gd`: checks the profile preview, look selection and automatic fallback, section navigation, and reduced-motion toggle. `m2_net.gd` checks that the host shares chosen looks and both peers apply live changes to town characters.
- `m26_accessibility_ui.gd`: checks reversible theme and explicit font scaling, captions while audio is muted, caption disabling, and Extra large Settings bounds at 960×540. `m16_button_fit.gd` also accepts `TEST_TEXT_SCALE=1.2` for an all-scene enlarged-text audit.
- `TEST_JOIN_ADDRESS=<LAN IP> ONLY=m16_ui_net tests/run_all.sh` connects the clients to a local interface instead of loopback. This checks the LAN address path on one machine, not a remote internet connection.
Results are printed as `PASS`/`FAIL`; the runner exits non-zero on any failure.

On Windows, install the x64 Visual C++ runtime described in `BUILDING.md`, then run the equivalent native runner in PowerShell:
```powershell
pwsh -File tests/run_windows.ps1
pwsh -File tests/run_windows.ps1 -Only m16_ui_net -NetOnly
```
Pass `-Godot <path-to-godot.exe>` if Godot is not at `C:\Program Files\Godot\Godot_v4.7.2-stable_win64.exe`. The runner uses the same unit and network scenarios as `run_all.sh`, writes process logs to `builds/test-logs/windows/`, and exits non-zero on failed assertions, script errors, or process failures.

On 2026-11-09 the full Windows runner passed all 15 unit/layout scripts and 17 network cases after the Town load-order fix. The Play again case passed separately and is now part of the 18-case network runner. On 2026-11-10 the focused five-role UI case passed with the casebook checks. Headless process exit still produces Godot resource cleanup diagnostics.

On 2026-11-10 the full Windows runner passed all 15 unit/layout scripts and 18 connected scenarios with zero assertion failures. The focused five-role case passed again after the final casebook layout change. `tools/shots/casebook_review.gd` produced reviewed 480×800 and 1280×720 captures; the desktop review found and fixed a delayed resize that initially pushed the input row below the window.

The M22 package passed a 120-iteration headless startup and a visible Windows Offline practice flow from auth screen to town, then back to menu and clean exit. This does not verify a full packaged multiplayer match, cross-region play, or physical touch input.

The public recap change passed focused M1 smoke, M16 button fit, and connected five-role M16 UI runs. `tools/shots/casebook_review.gd` produced reviewed recap and morning announcement captures at 480×800 and 1280×720; the compact recap tabs were adjusted so all four fit without overflow arrows.

The M23 Windows export completed with no warnings or errors in its final log. Its ZIP passed four-file CRC and SHA-256 comparison, and its packaged EXE completed a 120-iteration headless startup with exit code 0. M23 has not had a visible packaged multiplayer playthrough.

The ghost spectator controls passed focused M24 and connected M10 late-spectator checks, plus the five-role M16 UI case. Portrait and desktop captures from `tools/shots/spectator_review.gd` show the camera bar without overlap; the ghost's town chat field is visibly disabled.

The full M24 Windows runner passed all 16 unit/layout scripts and all 18 connected scenarios. The M24 Windows export completed with no warnings or errors in its final log. Its ZIP passed four-file CRC and SHA-256 comparison, and its packaged EXE completed a 120-iteration headless startup with exit code 0. M24 has not had a visible packaged multiplayer playthrough.

The full M25 Windows runner passed all 17 unit/layout scripts and all 18 connected scenarios. Focused settings and button-fit checks passed after the last preview/menu changes. Reviewed 1280×720 and 480×800 Settings captures show section navigation and player look preview within the viewport. All four regenerated music files have zero sample jump at the loop boundary. The M25 export completed with no warnings or errors in its final log; the four-file ZIP passed CRC and SHA-256 comparison, and the packaged EXE completed a 120-iteration headless startup with exit code 0. A visible packaged multiplayer playthrough remains unverified.

The M26 full Windows runner passed all 18 unit/layout scripts and 18 connected scenarios. A portrait Windows chat layout fix followed; focused M1, M16 five-role UI, M26, and button-fit audits at 100% and 120% passed afterward. Reviewed 480×800 captures show the compact chat, caption, and interaction prompt without overlap.

The M26 final Windows export completed with no warnings or errors. Its ZIP passed four-file CRC and SHA-256 comparison, and its packaged EXE completed a 120-iteration headless startup with exit code 0. A visible packaged multiplayer playthrough remains unverified.

The M28 Windows runner passed all 20 unit/layout scripts and 18 connected scenarios. The focused Singleplayer test passed 14 checks including the Play button, bot votes, Doctor protection, Mafia attack, and Detective inspection. A separate three-process EOS quick-match test passed in a fresh bucket: create, discover, join, auto-ready, Town entry, and closed-match filtering. The M28 export, icon extraction, ZIP integrity/hash comparison, and packaged headless startup also passed. Full human and physical-device play remain release checks.

## Manual release checks still required
The editor and automated tests have covered individual controls and match states. These still need a complete human session or physical device before release validation can be called complete:
1. Menus: Host / Join / Start buttons, EOS buttons (needs credentials).
2. Movement feel, camera, collision with houses, interaction prompts.
3. Mafia: hideout panel, target picker, silhouette + attack animation, neighbour messages.
4. Detective: tool panel, door prompts, notes log.
5. Day: chat panel, ballot panel, gallows drop animation, morning report, last-sentence panel, ghost opacity.
6. Game over panel and "Play again".
7. A real 6-10 player session, ideally across machines over a VPN.
8. Playing with a poor connection.
9. Doctor and Jester interactions in the Godot window, including role reveal and execution feedback.
10. Lobby ready-up, host kick/ban controls, and moderation messages in the Godot window.
11. Physical touch controls and gamepad focus at multiple resolutions and aspect ratios. Injected touch events are covered automatically; device feel and on-screen keyboard are not.
12. Chat filter behavior in real chat panels; automated checks cover rule cases, not player experience.

## Looking at the UI (needs a display)
```bash
godot --path . --script tools/shot.gd -- res://scenes/menu/MainMenu.tscn /tmp/menu.png 1.5
godot --path . --script tools/shot.gd -- res://scenes/town/Town.tscn /tmp/night.png 4 res://tools/shots/night.gd
```
Renders a scene (optionally prepared by a setup script from `tools/shots/`) to a PNG. This is how the polish pass was reviewed.

## Live tests (need internet + config/eos_credentials.cfg; not part of run_all.sh)
```bash
bash tests/live/run_lobby_join.sh       # two guest processes: named room -> EOS P2P -> Town
TEST_FORCE_EOS_RELAY=1 bash tests/live/run_lobby_join.sh  # asserts Epic relayed connection
godot --headless --path . --script res://tests/live/voice_live.gd -- host   # terminal 1
godot --headless --path . --script res://tests/live/voice_live.gd -- join   # terminal 2, a few seconds later
```
The lobby-join test checks the Host Online and Join buttons, custom room name, EOS P2P roster, Ready and Enter Town buttons, two Town players, and disconnect cleanup. Forced relay mode confirms EOS reports a relayed connection. Both processes still run on one machine; a cross-region human session remains required. The voice test checks mute/volume/policy application; it does not test sound.

Cutscenes: `tests/run_windows.ps1 -Only '^(m29_cutscenes|m31_feedback)$'` checks all 12 imported Flow/Vids streams, character shadow removal, nightfall open/skip, reduced-motion still art, a private Detective result, game-over preemption, and M31's role/vote/door UI behavior. `tools/shots/cutscene_review.gd` can prepare any supported moment for `tools/shot.gd` at landscape desktop or horizontal phone sizes. Review the video frames as well as a rendered Godot capture; generated footage may contain misleading objects even when a prompt is specific.

M37: `tests/m29_cutscenes.gd` now checks the live ending-credit video and Skip to results. `tests/m37_ending_cinematics.gd` checks all five new video imports, the fountain, ghost, failed-strike, and Doctor-save triggers, invalid Mafia actions, reduced-motion credits, and that late events cannot interrupt credits. The focused Windows runner passed M29/M31/M37 with 13/13/16 assertions; connected M31 fountain passed 5 server and 3 client assertions. `tools/shots/credits_review.gd` prepares a sample five-player ending at 1280×720, 960×540, or 800×600. The browser downloads were reviewed at opening and closing frames before Theora conversion. No M37 export was requested or run.

M38: `tests/m38_case_replay.gd` checks stable final-ballot snapshots and day-by-day formatting for votes, Doctor saves, Detective inspections, and the public morning; 7/7 passed. `m15_logic.gd` still passes 17/17. `m10_win_net.gd` verifies the final record reaches host and clients at Game Over and remains empty on clients before the reveal; both connected Town and Mafia scenarios passed. `m36_training.gd` checks each role's action completion gate and its persistence into the next day (23/23). The expanded case file was reviewed at 800×600 through `tools/shots/case_file_review.gd`. No export was requested or run.

M39: `tests/m39_quick_chat.gd` sends a selected statement through actual PublicChat and checks its daytime visibility, player substitution, focus release, and night closure (7/7). `m16_button_fit.gd` passes after adding the trigger. `tools/shots/quick_chat_review.gd` was captured at 800×600 and 640×360; a two-column compact layout fixes a cropped Close button. Reconnect was audited in `docs/NETWORKING.md` but has no implementation or pass claim yet.

M40: `tests/m31_feedback.gd` now adds 40 facts and checks that both the Casebook card and the pinned note row end inside the logical viewport at 1917×1078, 800×600, and 640×360 with 120% text (14/14 passed). `m16_button_fit.gd` passes. `tools/shots/casebook_review.gd` accepts `REVIEW_STRESS=1`; captures at the user's 1917×1078 size and 640×360 show the input, selector, and Add button within the card. No export was made.

M41: `tests/m41_living_town.gd` checks that the world rain layer loads, day progression and night intensity remain capped, and Reduced Motion removes moving rain (5/5). The M1 smoke check passed. No export was made.

M42: `tests/m42_reconnect.gd` checks atomic transport-id migration for a live ballot, role/team, dying timer, day execution, Mafia target, Doctor state, Detective private history, last words, position visibility/witnesses, final replay, local casebook, and the verified public identity (12/12). M2 and all three M10 Direct/LAN leave cases pass after the signal-path change. This is focused source coverage; still force a real EOS transport interruption during day, each private night phase, and Game Over, verify the same participant returns, and try a duplicate Product User ID before marking reconnect live-verified.

M31: the full Windows runner passed 22 local scripts and 19 connected scenarios with zero failures. The four new video moments, hideout touch layout, and reduced-motion fallback were checked in focused tests and 960×540 captures. The final M31 ZIP passed four-file integrity and packaged headless startup checks. A visible packaged full match, cross-region human play, physical touch review, and final PDF art review remain open.

M32: `tests/run_windows.ps1 -Only '^(m16_button_fit|m26_accessibility_ui|m29_cutscenes|m31_feedback|m16_ui_net|m18_multi_mafia_net)$'` covers the UI, video, accessibility, and connected Mafia behavior. After adding the persistent hideout interior, update any older assertion that expected the hideout to show the world map. The M31 focus script now asserts the target-door prompt survives a presence update, the hideout image appears only inside, and the casebook note row fits at 800×600 and 640×360 with 120% text. Visual captures also covered 960×540. The M32 ZIP passed four-file integrity and packaged headless startup checks; visible packaged play remains open.

M33: `tests/m33_dossier_ui.gd` checks that public title and accent choices persist, update the world player, profile card, and lobby roster, stay hidden during attack silhouette presentation, and keep Profile inside 960×540 and 640×360. `tests/m2_net.gd` checks initial host/client dossier sync and live changes during a connected match. Settings/Profile captures were reviewed at 1280×720, 960×540, 800×600, and 640×360. The dossier is reachable through the Settings navigation even when the scroll area is short. The full Windows runner passed 23 local scripts and 19 connected scenarios before the final profile layout/stat refinement; focused M16/M33 checks passed afterward. The M33 package passed ZIP integrity and headless startup checks.

M36: `tests/m36_training.gd` checks each of the four selectable training roles in a real five-bot match and confirms the guide binds to the actual role state. `m16_button_fit.gd` now includes Play and Training screens at 1280×720, 960×540, and 800×600, and checks the grouped case-file record width. `m15_logic.gd` still verifies chronological event order. Visual captures reviewed those menu sizes, the real in-game guide after role reveal, and the 800×600 and 960×540 case-file recap. A full visible packaged training match is still a manual release check.

M30: the full Windows runner passed all 21 unit/layout scripts and 17 connected scenarios. The M6 connected case missed its peer wait while an export ran concurrently; its isolated `-Only '^m6_net$' -NetOnly` rerun passed all server and client checks. The 960×540 Settings capture and desktop Doctor/verdict/match-end video captures were reviewed. The final M30 ZIP passed integrity and packaged headless startup checks; visible packaged video playback and physical horizontal-phone testing remain open.

On Windows, the same named-room test can be run from PowerShell with the installed Godot editor and `config/eos_credentials.cfg`:
```powershell
pwsh -File tests/live/run_lobby_join.ps1
pwsh -File tests/live/run_lobby_join.ps1 -ForceRelay
pwsh -File tests/live/run_quick_match.ps1
```
Pass `-Godot <path-to-godot.exe>` if needed. The quick-match runner starts three guest processes and checks automatic create, join, ready, and Town entry. The runners write process logs under `builds/test-logs/windows/` and exit non-zero on failure.
Manual checklist additions: Epic browser sign-in; friend request both ways; JOIN from the friends list; talking over voice in all phases (day, hideout, ghost); trophy toasts.
