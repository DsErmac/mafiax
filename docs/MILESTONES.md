# Milestones
## M0 - Audit and Foundation: DONE (with caveats)
- Project imports and runs headless on Godot 4.7.2 with no errors; each of the 4 scenes loads individually.
- Not verified: scene transitions visually in the editor window (headless only); Godot AI MCP editor session was not connected, so scenes were authored as .tscn text.
- Open: gameplay transport decision (see NETWORKING.md).
- `git init` was run (repo had none); nothing committed.
## M1 - Player and Town: DONE (headless-verified)
- `Player.tscn` (CharacterBody2D, Sprite2D, CollisionShape2D, Camera2D, InteractionArea, NameLabel), WASD/arrows + `E` interact.
- `House.tscn`, `Fountain.tscn`, `InteractionPrompt.tscn`; `Town.tscn` instances 6 houses, fountain, roads, bounds.
- Test: `tests/m1_smoke.gd` (movement, fountain collision, door prompt) - 3/3 pass.
- Placeholder art: GradientTexture2D / Polygon2D colour blocks, no real sprites. Roads are Polygon2D, not TileMapLayer (to be replaced with tiles once art exists).
- Not verified visually in the editor/game window.
## M2 - Basic Multiplayer (ENet): DONE (headless two-instance verified)
- Test: `tests/m2_net.gd` run as `-- server` and `-- client` simultaneously: 10/10 checks pass (connect, spawn on both, authority/ownership, movement replication, disconnect cleanup). `tests/m1_smoke.gd` still passes.
- Not verified: GUI lobby clicks, host-drop returning clients to the menu, a third peer, late join, real remote (non-localhost) network.
- Movement is client-authoritative (see NETWORKING.md).
## M3 - EOSG Lobby: PARTIAL
- Done: credentials format + loader, EosService (init/login/lobby), lobby UI wiring. `tests/m3_eos_config.gd` verifies the missing-credentials path; M1/M2 tests still pass.
- NOT done / unverified: any live EOS call, remote joining, EOS-id to peer-id mapping.
- Blocker: EOSG lacks P2P packets, so the EOS P2P MultiplayerPeer is not buildable (see NETWORKING.md).
## M4 - Match State Machine: DONE (headless-verified)
- `Phase`, `MatchSettings`, `MatchStateMachine` (pure logic), `MatchController` (server authority + sync), `PhaseHud` (label, host Start button).
- Tests: `tests/m4_state_machine.gd` 13/13 (transitions, full cycle order, win hook, terminal game over, abort); `tests/m4_net.gd` 6/6 (phase mirrored to client, client cannot advance). M1/M2 tests still pass.
- Not verified: HUD appearance in a real window, late-join sync (code path exists, untested).
## M5 - Roles and Houses: DONE (headless-verified; hideout/chat UI not seen in a window)
- Added: `Roles`, `RoleAssigner`, `PresenceRules`, `TownClock` (pure); `RoleDirector`, `PresenceManager`, `MafiaChat` (server authority); `Hideout.tscn`, 4 more houses (10 total), `MafiaChatPanel.tscn`, HUD role/clock/error labels.
- Tests: `tests/m5_logic.gd` 24/24; `tests/m5_net.gd` (server + 2 clients) 21 server checks + 2 per client: start validation, starting indoors, curfew, mafia-only exit at night, hideout distance check, chat gating, role privacy. M1, M2, M4 tests still pass.
- Test hook: the net test overwrites the server's role table to make roles deterministic.
- Design simplification: houses are solid blocks, "indoors" = hidden + frozen (no interior maps yet).
- Not verified: GUI behaviour (prompts, chat panel, fading), more than 3 players, late join mid-night, EOS-hosted matches.
## M6 - Mafia: DONE (headless-verified; not seen in a GUI)
- Added: `LifeState`, `LifeTracker`, `VisibilityRules`, `Compass`, `PositionRelay`, `MafiaOps`; attack animation in `Player.tscn`; target picker in the hideout panel; HUD messages. `PresenceManager` now respects life state and emits `curfew_forced`.
- Tests: `tests/m6_logic.gd` 21 (compass, visibility, life); `tests/m6_net.gd` server + 2 clients: 20 server checks + client checks for the Detective (witness: noise, heading east, saw attacker only during the window) and the Citizen victim (no noise, Dying -> Dead, never saw attacker). Everything runs via `tests/run_all.sh` (all green).
- Bug fixed along the way: house order differed between peers (StringName comparison).
- Test shortcuts: role table overwritten on the server; attacker position set directly on the server's own node; short durations (dying 2s, attack 1s, sighting 3s).
- Not verified: the visual result (silhouette, animation, panels), more than 3 players, two Mafia racing to attack, witnesses when both neighbours exist, wall-collision cheating.
- Interpretation to confirm: "return deadline" = Mafia phase end with forced return + a record; no penalty invented.
## M7 - Detective: DONE (headless-verified; not seen in a GUI)
- Added: `DetectiveTool`, `DetectiveOps`, `DetectivePanel.tscn`; the presence gate (no leaving without a tool); `House.set_custom_prompt`; `PresenceManager.owner_of`.
- Tests: `tests/m7_net.gd` (server = Detective, clients = Mafia + Citizen, four nights): phase windows, tool lock, leave gate, accurate role result (twice), one action/night, pistol one-shot + Dying victim, dead door, dying detective, privacy to other clients - 27 server checks + 2 per client. The suite runner `tests/run_all.sh` now waits on processes instead of fixed sleeps; whole suite green.
- Test hygiene: net tests need ports free (no stray Godot instances); they wait up to 45s for clients.
- Not verified: the panel and prompts in a real window; an actual Mafia and Detective killing each other the same night; more than 3 players.
- Interpretation to confirm: one action per night; pistol consumed on any valid shot; no witnesses for the pistol.
## M8 - Daytime Social Deduction: DONE (headless-verified; not seen in a GUI)
- Added: `VoteTally` (pure), `DayOps` (voting, execution, visits), `PublicChat`, `Gallows.tscn` (drop animation), `VotingPanel`, `DayChatPanel`; `LifeTracker.force_dead`, `PresenceManager.teleport_outside/send_home`.
- Tests: `tests/m8_logic.gd` 15 (tally rules); `tests/m8_net.gd` server + 2 auto-voting clients over two days: chat rules + rate limit, ID card without role, morning ID lock, ballot, vote validation/changes, majority execution at the gallows (frozen at the spot, dies on reveal, sent home), tie, dead cannot vote/chat/appear on the ballot, both clients see the reveal and tallies. Full suite green (`tests/run_all.sh`).
- Not verified: the visuals (gallows drop animation, panels, prompts), UI interaction, more than 3 players, 2-vs-2 ties with more voters, voting while indoors.
- Not yet: morning announcement of night deaths (M9), win checks (M10).
## M9 - Dying, Last Sentence, Ghosts: DONE (headless-verified; not seen in a GUI)
- Added: `LastWords`, `MorningReport`, ghost state in `LifeTracker`, ghost rules in `VisibilityRules`/`PresenceManager`, `Player.set_ghost`, `LastSentencePanel`, `MorningReportPanel`.
- Tests: `tests/m9_logic.gd` 12 (last-word rules, state transitions); `tests/m9_net.gd` server + survivor + victim: simultaneous victims, sentence locking (two attempts, one accepted), no early announcement, joint resolution, report without roles, ghost restrictions (houses, chat, ballot, powers, visits), visibility both ways, ghost movement validation. Full suite green; M7/M8 tests adjusted for ghosts.
- Not verified: the visuals (panels, ghost opacity), ghosts walking through walls on a real client, a ghost's view of hidden night movement, more than 3 players.
- Cosmetic gap: other ghosts see a ghost at full opacity (only the owner's own client fades).
- Design choices to confirm: night victims' roles stay hidden; ghosts have no chat; ghosts see all outdoor activity.
## M10 - Full Match and Validation: DONE for rules and network behaviour (headless); NOT done for GUI or real-world play
- Added: `WinRules` (pure), `WinJudge` (checks at Execution / Death Resolution end and on disconnect; game-over role reveal), `GameOverPanel` + Play again, spectators for mid-match joiners, disconnect handling (votes, target, victory re-check), host-closed message on the main menu, final README/TESTING/ARCHITECTURE docs.
- Tests (`tests/run_all.sh`, last full run: every check passes; the one failing line in that run was a script-compile error for the game-over panel in `m1_smoke.gd`, fixed afterwards and re-run green):
  - `m10_logic.gd` 13: win matrix, vote removal.
  - `m10_win_net.gd`: two complete matches on natural timers (time_scale 10): Mafia wins by parity after a night kill (3 players); Town wins after executing the Mafia (4 players). Winner, full role reveal, no early reveal, no role table on clients, all actions refused after game over.
  - `m10_leave_net.gd`: a voter leaves mid-vote (vote + votes against dropped); a late joiner becomes an invisible, powerless spectator who does not affect victory; the only Mafia leaving ends the match for the Town; host leaving sends clients to the menu with a message.
- **Whole project status:** M0-M10 implemented and passing their automated tests. The game has never been played by a person in the Godot window in this project; visuals, UI interaction, feel and balance are unverified (docs/TESTING.md lists the manual checks).
- **Open problems / limits**
  1. Remote play: ENet only (LAN / VPN / forwarded port). No relay or NAT traversal. EOSG lacks P2P packets.
  2. EOS lobby code (login, create/search/join) has never run against live EOS (no credentials).
  3. No true reconnect or host migration; EOS id <-> peer id mapping not built.
  4. Tested with at most 5 processes; the real target of 6-10 players is untested. Auto role split for 6 players (2 Mafia) etc. is only unit tested.
  5. Placeholder art; the town is hand-placed polygons/sprites, not a TileMapLayer.
  6. Wall collision is client-side; the host is trusted.
  7. Interpretations awaiting confirmation: see the "to confirm" lists in GAMEPLAY.md (anonymous votes, no self-vote, global day chat, one Detective action per night, pistol makes no noise, ghosts see all outdoor activity, no ghost chat, shared single Mafia target).
  8. Nothing is committed to git.

## Visual & audio overhaul ("make it fancy"): DONE - verified by screenshots + automated tests
- **Assets** (all generated by `tools/`, see docs/ASSETS.md): 10 animated characters, 3 role portraits, 10 houses, tiles, props, icons, logo, night-city backdrop, 4 music loops, 26 sound effects.
- **Theme**: global chunky "cartoon game" UI theme (`resources/ui/mafiax_theme.tres`) with button / panel / label variations; Liberation Sans Bold with dark outlines.
- **Loading screen** between every scene (fade, running character on a progress bar, rotating tips). Headless runs skip it.
- **Menus**: animated main menu with parallax city, nickname card, How-to-play and Settings pop-ups (nickname, music/effects volume, fullscreen; saved to `user://settings.cfg`).
- **Lobby**: room roster with avatars + host crown + you-tag, host/join tabs with copyable address, status pill, EOS tab.
- **Nicknames**: players choose a name; the server keeps a unique-name roster (`Net.roster`) used everywhere instead of `P1234567`.
- **Town**: decorated map (forest ring, gardens, paths, lamps, benches, fountain spray, gallows, hideout), Y-sorting, day/night tint with street lamps, glowing windows and the player's torch, walking animation, dust and footsteps, key-cap hints above interactables, minimap.
- **HUD**: phase pill with icon + countdown + timer bar, town clock, role card, toast notifications, big phase banners, role-reveal splash, interaction pill, vote cards, chat panels, morning news, last-words panel with red heartbeat vignette, VICTORY / DEFEAT screen with confetti and role list, Esc pause menu.
- **Audio**: music follows the phase (menu/day, vote, night), automatic hover/click sounds, sound for steps, doors, knocks, attacks, shots, votes, gavel, bells, reveal, ghosts, win/lose.
- **Fixed on the way**: nested CanvasLayer ordering quirk; game scripts no longer depend on autoload identifiers at compile time.
- **Tests**: the whole automated suite still passes (see below). `tools/shot.gd` renders any scene to a PNG for review.
- **Not verified**: how it sounds (the sounds are synthesised and I cannot listen), gamepad/touch, other resolutions/aspect ratios than 16:9, long play sessions, and a real multi-player GUI session.

## EOS live check: PASS (login, create, search, join, read attributes)
Run on 2026-10-25 with the user's own product/sandbox/deployment/client credentials. Credentials were found in `config/eos_credentials.example.cfg` (a committable file) and moved to the ignored `config/eos_credentials.cfg`; the example was blanked again.

## Accounts, friends, achievements, voice (this session)
- **Done and verified automatically:** sign-in screen with Guest / Offline / Epic and remembered choice; guest sign-in/out against real EOS; roster with EOS identity mapping; voice rules (33 unit checks incl. achievements), per-player voice policy over the network (`tests/m11_net.gd`, 11 server + 4+4 client checks); **live** two-process voice test against Epic's servers (room join, id sharing, mapping, receive/send settings) - all pass; achievements (19, saved per profile, toasts, Trophies window).
- **Written but NOT verified end to end:** Epic browser sign-in (first attempt returned `AuthScopeNotFound`: portal permissions missing, fallbacks added), friends list / requests / presence / join (need a completed Epic sign-in with the Friends permission), syncing achievements and stats to Epic (needs them defined in the portal), actual audio.
- **Known limits:** voice enforcement is client-side (host trusted); friend "invite to lobby" uses presence/JOIN rather than EOS lobby invites; no friend removal (EOS Friends API has none).

## Polish round (after the first commit)
- **Checked:** the real UI flow auth -> menu (trophies, friends, settings pop-ups) -> lobby -> practice town runs without errors in a window.
- **Added:** host match options in the lobby (minimum players 3-6, game speed x1-x3, shared with everybody and applied on a private copy of the settings); Tab players panel (who is talking, silence a player's voice for yourself, add friend); clean shutdown (closing the window or Quit leaves the EOS lobby/voice room first, so dead games do not stay in the list); online lobby list hides full/own games and refreshes itself; export presets + docs/BUILDING.md (Linux export verified).
- **Tests:** `tests/m12_logic.gd` (10 checks). Full suite results are in the final report of this round.
