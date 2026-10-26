# Networking

## EOSG audit
- Version 2.3.1, Linux x86_64 binaries present. Declares Godot 4.2+; loads on 4.7.2 without errors (headless).
- High-level classes in `heos/`: `HAuth` (devtool, account portal, launcher, persistent auth, anonymous/device login), `HLobbies`/`HLobby`/`HLobbyMember` (create, join, search), `HFriends`, `HP2P`, `HSessions`, `HStats`, ...
- `HP2P` only exposes NAT type, relay control, port range and packet queue settings.
- **No `MultiplayerPeer` implementation was found in the addon.** An EOS lobby is only a directory/membership service, not a gameplay transport.

## Blocker (confirmed in M3)
**The installed EOSG does not expose P2P packet send/receive** (`IEOS` has only NAT/relay/port/queue calls for P2P; no send_packet, accept_connection or receive). The planned `EOS P2P MultiplayerPeer` therefore cannot be built on EOSG as installed.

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

## M3 implementation (EOS lobby discovery; remote transport NOT solved)
- Credentials: copy `config/eos_credentials.example.cfg` to `config/eos_credentials.cfg` (git-ignored). Needs product_id, sandbox_id, deployment_id, client_id, client_secret from the Epic Dev Portal (an anonymous/device-id login is used, so enable "Connect" device-id access for the client policy). Loaded by `EosConfig`.
- `EosService` autoload: platform setup, anonymous login, create/search/join/leave lobby (bucket `mafiax-m0`). The host's ENet address/port are published as lobby attributes `host_addr` / `host_port`; joiners read them and call `Net.join`.
- Lobby UI has EOS connect / host / refresh / join and a member list (host marked).
- **Gameplay still runs over plain ENet.** Remote play works only if the host's address is reachable (LAN, VPN such as Tailscale/ZeroTier, or a forwarded port / public IP). No NAT traversal, no relay.
- **Untested:** all live EOS calls (no credentials in this environment). Only parsing, scene load and the missing-credentials path are verified.
- Identity mapping EOS product user id <-> peer id is not implemented (needs a handshake RPC after connect).

## Remote transport options now
1. Keep ENet + EOS lobby discovery; recommend VPN/port-forward for remote play (works today, honest limitation).
2. `MultiplayerPeerExtension` over the lobby RTC data channel (`HLobby.rtc_send_data_raw`, EOS-relayed, 1170-byte packets). Works through NAT but it is a **broadcast to all lobby members** - hidden-role packets would reach every client unless encrypted per recipient. Needs the dev-portal RTC feature, credentials to test, and a crypto layer.
3. Different GDExtension that exposes EOS P2P sockets (replace/extend EOSG).

## Remote play (decision: ENet + EOS lobby discovery)
The EOS lobby only advertises `host_addr:host_port`. For players on different networks the host must be reachable by one of:
1. **VPN overlay** (Tailscale / ZeroTier / Radmin): everyone joins the same virtual network; the host types its VPN IP into "Address players should connect to" before hosting the EOS lobby. Easiest.
2. **Port forwarding**: forward UDP 7777 on the host's router to the host machine and advertise the public IP.
3. Same LAN: advertise the LAN IP (auto-detected).
There is no NAT traversal or relay. The host's firewall must allow inbound UDP 7777.

## Match phase sync (M4)
`MatchController` (server) owns the `MatchStateMachine`; it sends `_apply_phase(phase, time_left, day)` to all peers on every transition and to late joiners via `sync_to`. Clients have no state machine and cannot advance phases (verified in `tests/m4_net.gd`).

## Role privacy and presence (M5)
- `RoleDirector` keeps the only role table on the server. Roles go out with `rpc_id(peer)` carrying just that peer's role (+ Mafia partners). `tests/m5_net.gd` checks clients hold no role table.
- `PresenceManager` (server) owns indoors/outdoors state and the curfew; every transition is announced with `_apply_presence`. Because movement is client-authoritative, the server re-sends the state every 0.25s if a player's position contradicts it, so a modified client is snapped back, not trusted.
- Known caveat: a modified client can still *see* other players' synchronized positions, including those who are indoors (positions are public). Roles are not leaked by this.
- Known harmless warning: clients log `Node not found: Town/Players/1/MultiplayerSynchronizer` when the host's position packets arrive before the client has loaded the town.

## Server-relayed positions (M6)
`PositionRelay` replaced the per-player `MultiplayerSynchronizer`. A client sends its position only to the server (`unreliable_ordered`, ~20 Hz). The server rejects it (and sends a correction) if the player is indoors, locked, or moved faster than 1.5x speed + slack, then forwards it only to observers allowed by `VisibilityRules` (re-evaluated 10x/s; changes are pushed as `_set_visible`). Consequences:
- A client never receives positions of players it may not see (hidden night movement, indoor players) - verified in `tests/m6_net.gd` (victim never sees the attacker; detective only during the witness window).
- Teleport/speed hacks are rejected. Wall collision is still client-side, so a modified client could walk through walls at normal speed.
- Fixed in M6: house ordering used `StringName <` (pointer order, differs per process); it now sorts by string, so every peer maps peers to the same house.
- Private night messages (`noise`, `sighting`, own life state) are sent with `rpc_id` to the recipient only.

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
- No encryption beyond what ENet provides (none by default).
- No reconnect, no host migration, no EOS<->peer identity mapping, no remote transport beyond ENet reachability (VPN / forwarded port).

## EOS live test (done)
With real credentials in `config/eos_credentials.cfg` (git-ignored) two separate headless processes were run against Epic's services: both initialised EOS and logged in anonymously (device id); one created a public lobby, the other found it by bucket search, joined it and read the host address/port attributes. A bug was found and fixed: EOS upper-cases attribute keys, so they are now `HOST_ADDR` / `HOST_PORT`. Still untested: the lobby UI buttons, the actual ENet connection to the address read from a lobby, and play between two different machines.

## Identity mapping and voice (accounts update)
The roster now carries an explicit mapping **peer id <-> EOS product user id <-> Epic account id** (`Net.identities`, `puid_of`, `peer_of_puid`, `epic_of`), sent by each client when it joins. The host cannot verify these claims; a player could claim someone else's id, which can only misroute that player's own voice settings. The host also shares the EOS lobby id of the voice room (`Net.voice_room_id`). See docs/VOICE.md and docs/ACCOUNTS.md.
