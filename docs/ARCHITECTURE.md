# Architecture

Godot 4.7.2 (GL Compatibility), GDScript. Gameplay networking: ENet (see NETWORKING.md). Everything the Town needs is one scene, `Town.tscn`, made of reusable scenes and small server-authoritative nodes.

## Flow of scenes
`Bootstrap` -> `MainMenu` -> `Lobby` (direct connect + EOS lobby discovery) -> `Town` (the whole match, Lobby..Game Over; "Play again" reloads it).

## Scenes (`scenes/`)
- `bootstrap/Bootstrap`, `menu/MainMenu`, `lobby/Lobby`
- `town/Town` - ground, roads, 10 `House`, `Fountain`, `Gallows`, `Hideout`, `Players` container and all game nodes below.
- `player/Player` - CharacterBody2D, Sprite2D, CollisionShape2D, Camera2D, InteractionArea, NameLabel, AnimationPlayer (attack).
- `environment/House, Fountain, Gallows, Hideout` - placeholder art (gradient textures / polygons).
- `ui/` - PhaseHud, InteractionPrompt, MafiaChatPanel, DetectivePanel, DayChatPanel, VotingPanel, LastSentencePanel, MorningReportPanel, CasebookPanel (private notes plus a public-event recap tab), SpectatorPanel (local ghost camera over server-visible players), GameOverPanel.

## Autoloads (in load order)
- `GameSettings`, `Audio`, `SceneLoader`, `Notifier` (global toasts) - docs/ASSETS.md.
- `Net` (ENet + roster with EOS identities), `AuthService` (Epic/Guest/Offline), `AchievementService`, `EosService` (lobbies), `VoiceService` (EOS RTC voice), `FriendsService` - docs/ACCOUNTS.md, docs/VOICE.md.
- Game nodes added: `VoicePolicy` (server-side voice permissions), `AchievementHooks` (client-side counters).
- `Net` (`scripts/networking/net.gd`) - ENet host/join/close, match-start RPC, disconnect reason.
- `EosService` (`scripts/networking/eos_service.gd`) - EOS init, anonymous login, lobby create/search/join (untested live).
- EOSG autoloads (`HAuth`, `HLobbies`, ...) and `_mcp_game_helper` (editor tooling) come from the addons.

## Game nodes in Town (`scripts/game/`) - all rules run on the server
| Node | Responsibility |
|---|---|
| `MatchController` (+ `MatchStateMachine`, `Phase`, `MatchSettings`) | phase machine, timers, phase sync to clients, start validation |
| `RoleDirector` (+ `RoleAssigner`, `Roles`) | the only role table; private role delivery |
| `PresenceManager` (+ `PresenceRules`) | indoors/outdoors/hideout state, houses, curfew |
| `PositionRelay` (+ `VisibilityRules`) | server-relayed positions, speed validation, who may see whom |
| `LifeTracker` (+ `LifeState`) | Alive / Dying / Dead / Ghost, dying timers, spectators |
| `MafiaOps`, `MafiaChat` | shared target, attack, silhouette, witnesses; hideout chat |
| `DetectiveOps` (+ `DetectiveTool`) | tool choice, ID check, one-shot pistol |
| `DayOps` (+ `VoteTally`), `PublicChat` | visits, ballot, execution at the gallows, town chat |
| `LastWords`, `MorningReport` | one sealed sentence, morning announcement, ghostification |
| `WinJudge` (+ `WinRules`) | victory checks, game-over reveal, disconnect-triggered endings |
| `TownClock`, `Compass` | pure helpers |

Pure `RefCounted` classes (`*Rules`, `VoteTally`, `RoleAssigner`, `MatchStateMachine`, `TownClock`, `Compass`) hold the rule logic and are unit tested without nodes. Nodes wire them to the network. Nodes find each other through exported node references set in `Town.tscn` (no hard-coded paths in scripts).

## Conventions
- Server-only methods are named `server_*` or documented "Server only"; client requests go through `request_*` -> RPC -> `server_*`.
- Per-player private data is sent with `rpc_id(peer)`; public data with a loop of `rpc_id` over `get_player_ids()`.
- Collision layers: 1 world, 2 players, 3 interactables.
- Placeholder art is documented in MILESTONES.md; replacing it needs no code changes.
