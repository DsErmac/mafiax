# Testing

## Automated (headless)
```bash
tests/run_all.sh                      # flatpak Godot by default
tests/run_all.sh godot                # or pass your own Godot command
```
- `*_logic.gd` / `m1_smoke.gd` / `m4_state_machine.gd` / `m3_eos_config.gd`: unit tests of pure rules (run one with `godot --headless --script res://tests/<file>`).
- `m*_net.gd`: start a real ENet server and 1-4 client processes on port 7777 (no other Godot instance may use the port). They drive the server APIs directly where walking/clicking would be needed, so they prove the rules, privacy and network behaviour, not the UI.
- `m10_win_net.gd`: two complete matches on natural timers (time_scale 10) ending in a Mafia win and a Town win.
- `m10_leave_net.gd`: a player leaving mid-vote, a spectator joining mid-match, the only Mafia leaving, the host closing the game.
Results are printed as `PASS`/`FAIL`; the runner exits non-zero on any failure.

## Manual checks still required (never done in this project)
These need people in the Godot window; no automated test covers them:
1. Menus: Host / Join / Start buttons, EOS buttons (needs credentials).
2. Movement feel, camera, collision with houses, interaction prompts.
3. Mafia: hideout panel, target picker, silhouette + attack animation, neighbour messages.
4. Detective: tool panel, door prompts, notes log.
5. Day: chat panel, ballot panel, gallows drop animation, morning report, last-sentence panel, ghost opacity.
6. Game over panel and "Play again".
7. A real 6-10 player session, ideally across machines over a VPN.
8. Playing with a poor connection.

## Looking at the UI (needs a display)
```bash
godot --path . --script tools/shot.gd -- res://scenes/menu/MainMenu.tscn /tmp/menu.png 1.5
godot --path . --script tools/shot.gd -- res://scenes/town/Town.tscn /tmp/night.png 4 res://tools/shots/night.gd
```
Renders a scene (optionally prepared by a setup script from `tools/shots/`) to a PNG. This is how the polish pass was reviewed.

## Live tests (need internet + config/eos_credentials.cfg; not part of run_all.sh)
```bash
godot --headless --path . --script res://tests/live/voice_live.gd -- host   # terminal 1
godot --headless --path . --script res://tests/live/voice_live.gd -- join   # terminal 2, a few seconds later
```
Two guest accounts join one game, share the EOS voice room, and the host checks mute/volume/policy application. Both sides print PASS lines. They do not test sound.
Manual checklist additions: Epic browser sign-in; friend request both ways; JOIN from the friends list; talking over voice in all phases (day, hideout, ghost); trophy toasts.
