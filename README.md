# MafiaX (Godot 4.7)

2D online social-deduction game set in a noir town, with Mafia, Citizen, Detective, Doctor, and Jester roles. See `docs/` for details.

- `docs/GAMEPLAY.md` - the implemented rules, phase by phase
- `docs/ARCHITECTURE.md` - scenes, autoloads, who is responsible for what
- `docs/NETWORKING.md` - direct ENet and EOS P2P transport, authority and privacy model, limitations
- `docs/MILESTONES.md` - status of each milestone, what was and was not verified
- `docs/ACCOUNTS.md` - sign-in (Epic / Guest / Offline), friends, Epic Developer Portal checklist
- `docs/VOICE.md` - voice chat design, rules, limits
- `docs/ACHIEVEMENTS.md` - the achievement list and how to sync it to Epic
- `docs/BUILDING.md` - export presets, what ships, the credentials caveat
- `docs/ASSETS.md` - generated art/sound, theme, how to replace or regenerate them
- `docs/TESTING.md` - how to run the automated tests and do the manual checks

## Run
Open the project in Godot 4.7 and press Play (main scene `Bootstrap`). **Play** offers Singleplayer (five or seven AI rivals), Guided Role Training (choose Citizen, Mafia, Detective, or Doctor in a real bot match), or Multiplayer (automatically join an open EOS match, or create one). **Rooms** keeps manual online room browsing and Direct / LAN host/join. A manually hosted match uses its selected minimum player count.

The latest Windows package is listed in `docs/BUILDING.md`. Extract the entire archive before launching the game; the EOS libraries must stay beside the executable. Linux builds have been discontinued. Settings lets you choose one of five animated looks, preview your avatar and town character, switch interface style, enlarge text, enable sound captions, and reduce motion.

Online matches automatically retry brief EOS transport drops. The host keeps an authenticated participant for 30 seconds and restores their match state when the same Epic Product User ID returns. Direct / LAN does not have trusted reconnect tokens, so a reconnect there remains a spectator.

At match end, a skippable cinematic credit roll shows the winner, final roles, and case totals over a Flow-generated office video before the interactive results and case file. Four more short videos mark a fountain gathering, ghost transition, failed Mafia strike, and successful Doctor save. Current source changes have not been exported; the package listed in `docs/BUILDING.md` predates these scenes.

Controls (rebindable in Settings; gamepad and on-screen touch controls supported): WASD/arrows move, **Tab** player list (mute someone's voice, add friends), **B** private casebook, **C** cycle the ghost camera (**Shift+C** goes back), **M** mute mic, **V** push-to-talk, **E** interact (doors, fountain, leave/enter your house), click the chat box or **Enter** to talk, **Esc** pause menu. Set your nickname on the main menu.

## Accounts, friends, voice
On start you choose Epic account / Guest / Offline. Guests and Epic players get voice chat and online lobbies; Epic players also get friends and synced trophies. Details and the Epic Developer Portal checklist: docs/ACCOUNTS.md.

## EOS (optional)
Copy `config/eos_credentials.example.cfg` to `config/eos_credentials.cfg` (git-ignored) and fill it from the Epic Dev Portal. Multiplayer Play signs in as a guest when needed and searches for a public EOS P2P match. For a named room with friends, use **Rooms → Online lobbies → HOST ONLINE**; joiners select that room. EOS P2P has relay fallback. **Direct / LAN** still uses ENet and needs the same network, a VPN, or port forwarding (docs/NETWORKING.md).
