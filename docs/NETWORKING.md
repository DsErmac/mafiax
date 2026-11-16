# Networking

## Play matchmaking (M28)
- Play → Multiplayer opens the quick-match room card. It signs in as a guest if the player has not signed in online, searches the EOS lobby bucket, shuffles open P2P rooms with free slots, and tries to connect to one. Failed joins are skipped; if none works, the player hosts a new public EOS P2P room. The Retry action repeats this flow after a failure.
- Quick-match clients ready automatically after roster sync. A quick-match host starts the game automatically once at least three players are present and all clients are ready. The host publishes `MATCH_OPEN=0` before Town loads, so in-progress games are excluded from quick match and the manual browser. Manual **Rooms** remains available for named rooms, Direct / LAN, and host options.
- Singleplayer uses an `OfflineMultiplayerPeer` plus local virtual bot IDs. Server-owned game actions handle bot votes, chat, Doctor, Detective, and Mafia actions. RPCs are never targeted at those virtual IDs.
- The EOS guest/relay behavior still depends on a valid `config/eos_credentials.cfg` and internet. A real cross-region human playtest remains required.
- The M28 live Windows check uses a fresh test-only EOS bucket and three separate guest identities. It passed room creation, discovery, two P2P joins, automatic ready-up, Town entry, and hiding the started room from searches. EOS can take several searches to index a new lobby, so the quick path retries before opening a new one.

## Current connection choices (M17)
- **Online lobbies:** Guest/Epic sign-in creates a named public EOS lobby. Gameplay uses the `EOSGMultiplayerPeer` already present in the bundled EOSG 2.3.1 binary, with `AllowRelays` enabled. Joiners read the EOS lobby owner's Product User ID and connect on the `mafiax` P2P socket. Godot's `rpc_id` still targets individual peers, so role and position privacy rules stay in place. No host IP, VPN, or router forwarding is required for this mode.
- **Direct / LAN:** ENet on UDP 7777 remains available for local games, VPNs, and manually forwarded ports. These rooms are not listed under Online lobbies because a private LAN address cannot serve remote players.
- `ROOM_NAME` and `TRANSPORT` lobby attributes identify named P2P rooms. Old address-only rooms are hidden from the online list; both players need a build with this transport. The host name is shown in the room list and room header.
- `tests/live/run_lobby_join.sh` used two EOS guest processes to press Host Online, find the named room, press Join, ready up, enter Town, spawn both players, and leave. `TEST_FORCE_EOS_RELAY=1` also passed and EOS reported a relayed connection. Both processes were on one machine, so a real cross-region playtest is still needed.
- On Windows, `tests/live/run_lobby_join.ps1` passed the same two-process named-room flow on 2026-11-09. Its `-ForceRelay` run also reported an Epic relayed connection. This verifies the Windows editor build against EOS on one machine; a cross-region human match is still outstanding.
- EOSG P2P lacks `unreliable_ordered`. Movement now uses `unreliable` with sequence numbers to discard old packets; the server still validates speed and visibility.

## EOSG audit
- Version 2.3.1, Linux x86_64 binaries present. Declares Godot 4.2+; loads on 4.7.2 without errors (headless).
- High-level classes in `heos/`: `HAuth` (devtool, account portal, launcher, persistent auth, anonymous/device login), `HLobbies`/`HLobby`/`HLobbyMember` (create, join, search), `HFriends`, `HP2P`, `HSessions`, `HStats`, ...
- `HP2P` only exposes NAT type, relay control, port range and packet queue settings.
- The first GDScript audit missed `EOSGMultiplayerPeer`: it is implemented in the bundled native extension. M17 uses it for online gameplay.

## Historical M3 finding (superseded by M17)
The installed EOSG GDScript API does not expose P2P packet send/receive directly. The earlier audit incorrectly concluded that EOS gameplay transport was unavailable; the native `EOSGMultiplayerPeer` implements it.

### Original options
Remote play needs a transport. Options:
1. ENet with host IP/port published in EOS lobby attributes - works for LAN/port-forwarded/public-IP hosts only; no NAT traversal.
2. Write an `EOSMultiplayerPeer` (`MultiplayerPeerExtension`) over raw EOS P2P packets (`EOS.P2P` GDExtension API, relay-capable). Real online play, more work and requires EOS credentials to test.
3. Third-party EOS P2P MultiplayerPeer addon (would need vetting).

Recommendation: ENet for M2 (local two-instance testing), then option 2 in M3.

## Credentials
Not in repo. EOS product/sandbox/deployment ids and client secret must come from a git-ignored file (to be defined in M3). A sibling project `../mafia-x` has a `credentials.gd`; it was not read or copied.

## M2 implementation (ENet, direct connect)
- Autoload `Net` (`scripts/networking/net.gd`): `host()`, `join()`, `close()`, `start_match()`; port 7777, max 10 players.
- Lobby has Host / Join (address) / Start (host only) / offline entry. A client joining mid-match is sent to the town via `_request_state`.
- Spawning: no MultiplayerSpawner. `Town` (server) sends `_spawn_player` / `_despawn_player` RPCs after each client reports `_client_ready` (avoids spawning before the client has loaded the town). Player node name = peer id; `Player._enter_tree` sets multiplayer authority from it.
- Movement: see "Server-relayed positions (M6)" below (M2 originally used MultiplayerSynchronizer; replaced).
- Disconnect: server despawns the player on all peers. If the host drops, clients return to the main menu.
- Identity mapping (EOS id <-> peer id <-> in-game id) is not implemented yet (M3).
- Host is trusted; a player-hosted game is not cheat-proof against the host.

## M3 implementation (historical ENet lobby discovery)
- Credentials: copy `config/eos_credentials.example.cfg` to `config/eos_credentials.cfg` (git-ignored). Needs product_id, sandbox_id, deployment_id, client_id, client_secret from the Epic Dev Portal (an anonymous/device-id login is used, so enable "Connect" device-id access for the client policy). Loaded by `EosConfig`.
- `EosService` autoload: platform setup, anonymous login, create/search/join/leave lobby (bucket `mafiax-m0`). The host's ENet address/port are published as lobby attributes `host_addr` / `host_port`; joiners read them and call `Net.join`.
- Lobby UI has EOS connect / host / refresh / join and a member list (host marked).
- **Gameplay still runs over plain ENet.** Remote play works only if the host's address is reachable (LAN, VPN such as Tailscale/ZeroTier, or a forwarded port / public IP). No NAT traversal, no relay.
- **Untested:** all live EOS calls (no credentials in this environment). Only parsing, scene load and the missing-credentials path are verified.
- Identity mapping EOS product user id <-> peer id is not implemented (needs a handshake RPC after connect).

## Historical remote transport options
1. Keep ENet + EOS lobby discovery; recommend VPN/port-forward for remote play (works today, honest limitation).
2. `MultiplayerPeerExtension` over the lobby RTC data channel (`HLobby.rtc_send_data_raw`, EOS-relayed, 1170-byte packets). Works through NAT but it is a **broadcast to all lobby members** - hidden-role packets would reach every client unless encrypted per recipient. Needs the dev-portal RTC feature, credentials to test, and a crypto layer.
3. Different GDExtension that exposes EOS P2P sockets (replace/extend EOSG).

## Direct ENet remote play (historical fallback)
Direct ENet hosts must still be reachable by one of:
1. **VPN overlay** (Tailscale / ZeroTier / Radmin): everyone joins the same virtual network; friends type the host's VPN IP into Direct / LAN's Join address field.
2. **Port forwarding**: forward UDP 7777 on the host's router to the host machine and advertise the public IP.
3. Same LAN: advertise the LAN IP (auto-detected).
There is no NAT traversal or relay. The host's firewall must allow inbound UDP 7777.

## Match phase sync (M4)
`MatchController` (server) owns the `MatchStateMachine`; it sends `_apply_phase(phase, time_left, day)` to all peers on every transition and to late joiners via `sync_to`. Clients have no state machine and cannot advance phases (verified in `tests/m4_net.gd`).

## Role privacy and presence (M5)
- `RoleDirector` keeps the only role table on the server. Roles go out with `rpc_id(peer)` carrying just that peer's role (+ Mafia partners). `tests/m5_net.gd` checks clients hold no role table.
- `PresenceManager` (server) owns indoors/outdoors state and the curfew; every transition is announced with `_apply_presence`. Because movement is client-authoritative, the server re-sends the state every 0.25s if a player's position contradicts it, so a modified client is snapped back, not trusted.
- Positions are private: the server forwards a player's position only to observers `VisibilityRules` allows. A newcomer's spawn list and every visibility change also carry a position only when the observer may see it (otherwise `Vector2.ZERO`), so a modified client learns nothing about hidden players. Roles are not leaked either.
- Town loading is ordered: the host creates its Town scene before asking clients to load theirs. A client repeats its ready request until its player exists. The current Windows network suite has no missing-Town or invalid-RPC entries.

## Server-relayed positions (M6)
`PositionRelay` replaced the per-player `MultiplayerSynchronizer`. A client sends its position only to the server (unreliable packets with sequence checks, ~20 Hz). The server rejects it (and sends a correction) if the player is indoors, locked, or moved faster than 1.5x speed + slack, then forwards it only to observers allowed by `VisibilityRules` (re-evaluated 10x/s; changes are pushed as `_set_visible`). Consequences:
- A client never receives positions of players it may not see (hidden night movement, indoor players) - verified in `tests/m6_net.gd` (victim never sees the attacker; detective only during the witness window).
- Teleport/speed hacks are rejected. Wall collision is still client-side, so a modified client could walk through walls at normal speed.
- Fixed in M6: house ordering used `StringName <` (pointer order, differs per process); it now sorts by string, so every peer maps peers to the same house.
- Private night messages (`noise`, `sighting`, own life state) are sent with `rpc_id` to the recipient only.
- The M21 night HUD receives only role-authorized confirmations: Mafia target and team-attack completion go to Mafia peers, the protected patient goes to the Doctor, and the Detective's tool/action state goes to the Detective. It derives the next step locally from those confirmations and the player's presence; no extra hidden-role table is broadcast.

## Detective privacy (M7)
`DetectiveOps` sends investigation results, shot confirmations and tool state with `rpc_id` to the Detective only; `tests/m7_net.gd` checks the Mafia and Citizen clients receive no detective-related message at all. The role is read from the server's role table at the moment of the check.

## Day messages (M8)
The ballot candidates, each voter's own vote (`_vote_acked_rpc`), the final tally and the execution reveal are sent with explicit `rpc_id` per peer; only the server holds the `VoteTally`. A visit's ID card goes only to the visitor. Public chat is relayed by the server (sender must be alive, daytime phases only).

## M9 notes
- Ghost visibility is enforced by the relay (`VisibilityRules.can_see` has observer/subject ghost flags): living clients never receive a ghost's position.
- Last words, the morning report and life states are all delivered with explicit `rpc_id`; `MorningReport` sends the same public report to every peer.
- **Bug fixed:** a client that reached the town before the host finished loading it had its `_client_ready` RPC dropped and was never spawned. The client now repeats the request every 0.5s until its player exists.
- **Ordering fix:** `MatchController` now sends the new phase to clients *before* emitting `phase_changed` on the server, so messages triggered by a phase change (ballot, report) cannot overtake the phase update.

## M10: privacy audit and limits
What a client can learn (server-enforced, verified in the net tests):
- Own role (+ Mafia partners). Nobody else's role until Game Over, except an executed player's role at the gallows. `RoleDirector` keeps the only table on the server; `tests/m10_win_net.gd` checks clients never hold a table nor the reveal before Game Over.
- Positions only of players the server decides it may see (`PositionRelay`); ghosts, hidden night movement and indoor players are never sent.
- Private events (witness noise, detective results, own life state, own last words) only to the person concerned.
Known limits:
- Host trust: the host process holds everything. A modified host sees all roles; clients cannot detect that.
- Wall collision is client-side: a modified client can walk through walls at normal speed (speed is validated).
- A modified client still sees *public* state (names, houses, phase, chat).
- Timing/traffic side channels were not analysed (e.g. packet existence could hint at hidden activity).
- Direct ENet has no transport encryption. Online EOS P2P is a separate transport; a real cross-network session remains unverified.
- EOS match reconnect is implemented with a short authenticated grace window (M42). Direct ENet still has no trusted reconnect identity, and host migration is not implemented.

## EOS live test (done)
With real credentials in `config/eos_credentials.cfg` (git-ignored) two separate headless processes were run against Epic's services: both initialised EOS and logged in anonymously (device id); one created a public lobby, the other found it by bucket search, joined it and read the host address/port attributes. A bug was found and fixed: EOS upper-cases attribute keys, so they are now `HOST_ADDR` / `HOST_PORT`.

The current `tests/live/run_lobby_join.sh` checks a named EOS P2P room and actual Town entry. See the M17 section above. Failed joins leave EOS membership instead of retaining a stale room.

## Identity mapping and voice (accounts update)
The roster carries an explicit mapping **peer id <-> EOS product user id <-> Epic account id** (`Net.identities`, `puid_of`, `peer_of_puid`, `epic_of`). In Online lobbies, the host gets the Product User ID from the authenticated EOS P2P peer and ignores a client's claim for that field. Direct ENet still accepts the client's identity claim. The host also shares the EOS lobby id of the voice room (`Net.voice_room_id`). See docs/VOICE.md and docs/ACCOUNTS.md.

The roster also carries a cosmetic look index (`Net.appearances`, 0-9). A client may choose or change its own look, and the host clamps and broadcasts the choice. It affects only the public avatar and town sprite; it does not reveal role, position, or other private match state. An automatic choice uses the existing roster-position fallback.

## Lobby moderation, ready-up and port opening
- Clients press **READY!** in the lobby; the host sees who is not ready and the start button stays disabled until everyone is (`Net.ready_peers`, `not_ready_names()`).
- Host **Kick** / **Ban** buttons on every roster row. A ban blocks the player's address and Epic product user id until the host closes the room; banned players are dropped on connect (`tests/m13_net.gd`).
- When hosting a **Direct / LAN** game, `PortMapper` asks the router for a UPnP mapping of UDP 7777. Routers without UPnP still need a VPN or manual forwarding for Direct mode. **Online lobbies use EOS P2P relay fallback** and do not use this mapping.
- The mapping is owned by `Net`, so it remains open after the lobby scene closes for a match and is removed on `Net.close()`. Leaving during discovery waits for the worker before cleanup. Abandoned EOS lobby creation is cancelled, and a room is not published if its host address/port attributes fail to update (`m16_host_lifecycle.gd`).
- EOS reconnect is implemented in M42. Direct/LAN reconnect still becomes a spectator, and host migration is not built (the host *is* the server; a leaving host still ends the game).

## Authenticated reconnect recovery (M42)
An EOS gameplay drop starts a 30-second host-side grace window keyed by the Product User ID returned by `EOSGMultiplayerPeer.get_peer_user_id()`, never the client's hello payload. The disconnected avatar is removed from view but remains a match participant, so its vote, votes against it, Mafia target, and victory contribution stay valid. A second live session with the same identity is rejected. A verified returning peer receives a new transport id; the host atomically remaps roles, team membership, home/presence, life and dying time, ballot, Mafia/Doctor/Detective state, last words, position visibility, reports, public roster, and final replay before restoring the player. Private Detective results are replayed only to that Detective. The client also carries its local casebook across the recovery scene reload.

If the grace window expires, the old disconnect cleanup removes the participant, votes and target and evaluates victory exactly once. Clients make five automatic EOS retries inside the window, then return to the menu. A different identity joining mid-match remains a spectator. Direct ENet cannot use a self-claimed identity as proof and remains spectator-only until it has a server-issued reconnect token. The host leaving still ends the match; host migration is separate. Focused state migration and legacy Direct/LAN disconnect tests pass, but a real EOS network interruption during day, night, and Game Over has not yet been run.
