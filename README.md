# MafiaX (Godot 4.7)

2D online social-deduction game: a small town, Mafia vs Town vs one Detective. See `docs/` for details.

- `docs/GAMEPLAY.md` - the implemented rules, phase by phase
- `docs/ARCHITECTURE.md` - scenes, autoloads, who is responsible for what
- `docs/NETWORKING.md` - ENet transport, EOS lobby, authority and privacy model, limitations
- `docs/MILESTONES.md` - status of each milestone, what was and was not verified
- `docs/ACCOUNTS.md` - sign-in (Epic / Guest / Offline), friends, Epic Developer Portal checklist
- `docs/VOICE.md` - voice chat design, rules, limits
- `docs/ACHIEVEMENTS.md` - the achievement list and how to sync it to Epic
- `docs/BUILDING.md` - export presets, what ships, the credentials caveat
- `docs/ASSETS.md` - generated art/sound, theme, how to replace or regenerate them
- `docs/TESTING.md` - how to run the automated tests and do the manual checks

## Run
Open the project in Godot 4.7 and press Play (main scene `Bootstrap`). Host: Lobby -> Host -> Start. Join: Lobby -> enter the host's address -> Join. 6-10 players are needed for a real match (`MatchSettings.min_players`).

Controls: WASD/arrows move, **Tab** player list (mute someone's voice, add friends), **M** mute mic, **V** push-to-talk, **E** interact (doors, fountain, leave/enter your house), click the chat box or **Enter** to talk, **Esc** pause menu. Set your nickname on the main menu.

## Accounts, friends, voice
On start you choose Epic account / Guest / Offline. Guests and Epic players get voice chat and online lobbies; Epic players also get friends and synced trophies. Details and the Epic Developer Portal checklist: docs/ACCOUNTS.md.

## EOS (optional)
Copy `config/eos_credentials.example.cfg` to `config/eos_credentials.cfg` (git-ignored) and fill it from the Epic Dev Portal. EOS is only used to find lobbies; gameplay runs over ENet, so players on different networks need a VPN or a forwarded port (docs/NETWORKING.md).
