extends Node
## Autoload "Net": direct ENet and EOS P2P connection lifecycle.

signal connected
signal connection_failed
signal server_disconnected
signal roster_changed
signal voice_room_changed(lobby_id: String)
signal match_options_changed
signal ready_changed
## Match-only transport recovery. These are emitted by the host after the EOS
## transport identity has been verified; Town owns the gameplay-state migration.
signal match_peer_dropped(peer_id: int, product_user_id: String)
signal match_peer_reconnected(old_peer_id: int, new_peer_id: int)
signal match_peer_expired(peer_id: int)

const DEFAULT_PORT := 7777
const EOS_SOCKET := "mafiax"
const MAX_PLAYERS := 10
const MAIN_MENU := "res://scenes/menu/MainMenu.tscn"
const TOWN := "res://scenes/town/Town.tscn"
const RECONNECT_GRACE_SECONDS := 30.0

var in_game := false
## peer id -> nickname for everybody connected (server-authoritative, unique names).
var roster: Dictionary = {}
## peer id -> chosen look (0-9). The host validates and broadcasts this cosmetic data.
var appearances: Dictionary = {}
## peer id -> public title/accent ids; the host validates and broadcasts them.
var profiles: Dictionary = {}
## peer id -> {"puid": EOS product user id, "epic": Epic account id} (either may be "").
## This is the explicit mapping between EOS identity and gameplay peers.
var identities: Dictionary = {}
## EOS lobby id carrying the voice room, shared by the host ("" = none).
var voice_room_id := ""
## Chosen by the host in the lobby and shared with everybody: {"min_players": 3-6, "speed": 1-3}.
var match_options: Dictionary = {"min_players": 6, "speed": 1.0, "doctor": false, "jester": false}
## Set by the friends list: {"addr","port"} the lobby should connect to as soon as it opens.
var pending_join: Dictionary = {}
## Main menu Rooms opens the lobby on its online room list.
var open_online_tab := false
## Play -> Multiplayer requests room discovery instead of the manual browser.
var quick_match_requested := false
## Local singleplayer uses server-owned virtual participants, never network peers.
var singleplayer_active := false
var bot_ids: Array[int] = []
var training_role: Roles.Id = Roles.Id.UNKNOWN
## peer id -> true for clients that pressed "Ready" in the lobby (server-authoritative).
var ready_peers: Dictionary = {}
## Host only: banned remote addresses and EOS product user ids (kept until the host closes).
var banned_addresses: Array[String] = []
var banned_puids: Array[String] = []
## Shown on the main menu after an unexpected disconnect.
var disconnect_reason := ""
## Kept alive through the match so late joiners can still reach a forwarded host.
var port_mapper: PortMapper
## Host only: verified EOS Product User ID -> {peer, expires_msec}. The public
## roster is deliberately retained during this short window.
var reconnect_pending: Dictionary = {}
## New transport ids which already inherited a retained participant. Their hello
## may refresh cosmetics but must not create a second roster identity.
var _recovered_peers: Dictionary = {}
var _eos_host_puid := ""
var _recovering_connection := false
var reconnect_client_cache: Dictionary = {}


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	set_process(true)


func _process(_delta: float) -> void:
	if not multiplayer.is_server() or reconnect_pending.is_empty():
		return
	var now := Time.get_ticks_msec()
	for puid in reconnect_pending.keys():
		var held: Dictionary = reconnect_pending[puid]
		if now >= int(held.get("expires_msec", 0)):
			_finalize_reconnect_expiry(str(puid))


func host(port: int = DEFAULT_PORT) -> Error:
	disconnect_reason = ""
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err == OK:
		_set_host_peer(peer)
	return err


func host_eos() -> int:
	if not Services.node("AuthService").is_online():
		return ERR_UNAVAILABLE
	if not _configure_eos_relay():
		return ERR_CANT_CONNECT
	disconnect_reason = ""
	var peer := EOSGMultiplayerPeer.new()
	var err: int = int(peer.create_server(EOS_SOCKET))
	if err == OK:
		_set_host_peer(peer)
	return err


func _set_host_peer(peer: MultiplayerPeer) -> void:
	multiplayer.multiplayer_peer = peer
	roster = {1: _my_name()}
	appearances = {1: _my_look()}
	profiles = {1: _my_profile()}
	identities = {1: _my_identity()}
	roster_changed.emit()


func join(address: String, port: int = DEFAULT_PORT) -> Error:
	disconnect_reason = ""
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err == OK:
		multiplayer.multiplayer_peer = peer
	return err


func join_eos(host_puid: String) -> int:
	if not Services.node("AuthService").is_online() or host_puid == "":
		return ERR_INVALID_PARAMETER
	if not _configure_eos_relay():
		return ERR_CANT_CONNECT
	disconnect_reason = ""
	var peer := EOSGMultiplayerPeer.new()
	var err: int = int(peer.create_client(EOS_SOCKET, host_puid))
	if err == OK:
		_eos_host_puid = host_puid
		multiplayer.multiplayer_peer = peer
	return err


func _configure_eos_relay() -> bool:
	var mode := EOS.P2P.RelayControl.ForceRelays if OS.get_environment("TEST_FORCE_EOS_RELAY") == "1" else EOS.P2P.RelayControl.AllowRelays
	return EOS.is_success(HP2P.set_relay_control(mode))


func close() -> void:
	if port_mapper:
		port_mapper.unmap()
		port_mapper.queue_free()
		port_mapper = null
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	in_game = false
	roster.clear()
	appearances.clear()
	profiles.clear()
	identities.clear()
	ready_peers.clear()
	banned_addresses.clear()
	banned_puids.clear()
	roster_changed.emit()
	ready_changed.emit()
	if voice_room_id != "":
		voice_room_id = ""
		voice_room_changed.emit("")
	match_options = {"min_players": 6, "speed": 1.0, "doctor": false, "jester": false}
	quick_match_requested = false
	singleplayer_active = false
	bot_ids.clear()
	training_role = Roles.Id.UNKNOWN
	reconnect_pending.clear()
	_recovered_peers.clear()
	_eos_host_puid = ""
	_recovering_connection = false
	reconnect_client_cache.clear()


func begin_singleplayer(bot_count: int = 5) -> void:
	close()
	singleplayer_active = true
	var count := clampi(bot_count, 5, 7)
	for i in count:
		bot_ids.append(100 + i)
	var names := ["Marlowe", "Vera", "Holloway", "Iris", "Gideon", "Ada", "Silas"]
	roster = {1: _my_name()}
	appearances = {1: _my_look()}
	profiles = {1: _my_profile()}
	identities = {1: _my_identity()}
	for i in count:
		var id := bot_ids[i]
		roster[id] = names[i]
		appearances[id] = i % 5
		profiles[id] = ProfileCosmetics.sanitized(i % ProfileCosmetics.TITLES.size(), i % ProfileCosmetics.ACCENT_NAMES.size())
		identities[id] = {"puid": "", "epic": ""}
	match_options = {"min_players": count + 1, "speed": 2.0, "doctor": true, "jester": false}
	roster_changed.emit()
	match_options_changed.emit()


func begin_training(role: Roles.Id) -> void:
	## A local six-player practice case with a chosen role and first-night guide.
	begin_singleplayer(5)
	training_role = role if role in [Roles.Id.CITIZEN, Roles.Id.MAFIA, Roles.Id.DETECTIVE, Roles.Id.DOCTOR] else Roles.Id.CITIZEN


func is_bot(peer_id: int) -> bool:
	return singleplayer_active and bot_ids.has(peer_id)


func is_online() -> bool:
	return not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


## Server only. Loads the town on every peer.
func start_match() -> void:
	if not multiplayer.is_server():
		return
	var eos := Services.node("EosService")
	if is_online() and eos.in_lobby() and eos.lobby.is_owner():
		await eos.set_match_open_async(false)
	if ready_peers.size() > 0:
		ready_peers.clear()
		_broadcast_ready()
	if is_online():
		# Town's clients announce readiness from _ready(). Load the host first so
		# those RPCs cannot arrive before the host has a Town node.
		Services.go(TOWN)
		await get_tree().scene_changed
		if not multiplayer.is_server() or current_scene_path() != TOWN:
			return
		in_game = true
		_load_town.rpc()
	else:
		in_game = true
		Services.go(TOWN)


func current_scene_path() -> String:
	var scene := get_tree().current_scene
	return scene.scene_file_path if scene else ""


@rpc("authority", "call_remote", "reliable")
func _load_town() -> void:
	in_game = true
	Services.go(TOWN)


## A client that connects mid-match is sent straight to the town.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server() and in_game:
		_load_town.rpc_id(multiplayer.get_remote_sender_id())


func _on_connected() -> void:
	_recovering_connection = false
	connected.emit()
	_hello.rpc_id(1, _my_name(), _my_identity(), _my_look(), _my_profile())
	_request_state.rpc_id(1)


func _my_identity() -> Dictionary:
	var a := Services.node("AuthService")
	if a and a.is_online():
		return {"puid": a.product_user_id, "epic": a.epic_account_id}
	return {"puid": "", "epic": ""}


## EOS product user id of a peer ("" if unknown / offline player).
func puid_of(peer: int) -> String:
	return str(identities.get(peer, {}).get("puid", ""))


func epic_of(peer: int) -> String:
	return str(identities.get(peer, {}).get("epic", ""))


func peer_of_puid(puid: String) -> int:
	if puid == "":
		return 0
	for id in identities:
		if identities[id].get("puid", "") == puid:
			return id
	return 0


func _my_name() -> String:
	var gs := Services.settings()
	return gs.nickname if gs else "Player"


func _my_look() -> int:
	var gs := Services.settings()
	return clampi(gs.look_index, -1, 9) if gs else -1


func _my_profile() -> Dictionary:
	var gs := Services.settings()
	return ProfileCosmetics.sanitized(gs.title_index, gs.accent_index) if gs else ProfileCosmetics.sanitized(0, 0)


## Cosmetic choice can change in the lobby or during a match; only the host relays it.
func set_look(look: int) -> void:
	var selected := clampi(look, -1, 9)
	if multiplayer.is_server():
		appearances[multiplayer.get_unique_id()] = selected
		if is_online():
			_broadcast_roster()
		else:
			roster_changed.emit()
	elif is_online():
		appearances[multiplayer.get_unique_id()] = selected
		roster_changed.emit()
		_set_look.rpc_id(1, selected)


func set_profile(title: int, accent: int) -> void:
	var selected := ProfileCosmetics.sanitized(title, accent)
	var me := multiplayer.get_unique_id()
	profiles[me] = selected
	roster_changed.emit()
	if multiplayer.is_server():
		if is_online():
			_broadcast_roster()
	elif is_online():
		_set_profile.rpc_id(1, selected.title, selected.accent)


@rpc("any_peer", "call_remote", "reliable")
func _set_profile(title: int, accent: int) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if not roster.has(sender):
		return
	profiles[sender] = ProfileCosmetics.sanitized(title, accent)
	_broadcast_roster()


@rpc("any_peer", "call_remote", "reliable")
func _set_look(look: int) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if not roster.has(sender):
		return
	appearances[sender] = clampi(look, -1, 9)
	_broadcast_roster()


#region Roster (nicknames)

func _on_peer_connected(id: int) -> void:
	var eos_peer := multiplayer.multiplayer_peer as EOSGMultiplayerPeer
	if multiplayer.is_server() and eos_peer:
		var verified_puid: String = eos_peer.get_peer_user_id(id)
		var existing := peer_of_puid(verified_puid)
		if verified_puid != "" and existing != 0 and existing != id and not reconnect_pending.has(verified_puid):
			_kicked.rpc_id(id, "This Epic session is already connected.")
			_drop_peer.call_deferred(id)
			return
		if verified_puid != "" and reconnect_pending.has(verified_puid):
			_recover_peer(verified_puid, id)
	if multiplayer.is_server() and eos_peer and banned_puids.has(eos_peer.get_peer_user_id(id)):
		_kicked.rpc_id(id, "You were banned from this game.")
		_drop_peer.call_deferred(id)
		return
	if multiplayer.is_server() and id != 1 and banned_addresses.has(_address_of(id)):
		_kicked.rpc_id(id, "You were banned from this game.")
		_drop_peer.call_deferred(id)
		return
	if multiplayer.is_server() and not roster.is_empty():
		_roster_sync.rpc_id(id, roster, identities, appearances)
		if voice_room_id != "":
			_voice_room.rpc_id(id, voice_room_id)
		_match_options_rpc.rpc_id(id, match_options)


## Host: change the match rules everybody will play with (clamped).
func set_match_options(min_players: int, speed: float, doctor: bool = false, jester: bool = false) -> void:
	if not multiplayer.is_server():
		return
	match_options = {"min_players": clampi(min_players, 3, 6), "speed": clampf(speed, 1.0, 3.0), "doctor": doctor, "jester": jester}
	match_options_changed.emit()
	if is_online():
		_match_options_rpc.rpc(match_options)


@rpc("authority", "call_remote", "reliable")
func _match_options_rpc(o: Dictionary) -> void:
	match_options = {"min_players": clampi(int(o.get("min_players", 6)), 3, 6), "speed": clampf(float(o.get("speed", 1.0)), 1.0, 3.0),
		"doctor": bool(o.get("doctor", false)), "jester": bool(o.get("jester", false))}
	match_options_changed.emit()


## Host: tell everybody which EOS lobby holds the voice room.
func publish_voice_room(lobby_id: String) -> void:
	if not multiplayer.is_server():
		return
	voice_room_id = lobby_id
	voice_room_changed.emit(lobby_id)
	if is_online():
		_voice_room.rpc(lobby_id)


@rpc("authority", "call_remote", "reliable")
func _voice_room(lobby_id: String) -> void:
	voice_room_id = lobby_id
	voice_room_changed.emit(lobby_id)


func _on_peer_disconnected(id: int) -> void:
	if multiplayer.is_server():
		if ready_peers.erase(id):
			_broadcast_ready()
		_recovered_peers.erase(id)
		var puid := puid_of(id)
		var eos_verified := multiplayer.multiplayer_peer is EOSGMultiplayerPeer and puid != ""
		if in_game and eos_verified and roster.has(id):
			reconnect_pending[puid] = {
				"peer": id,
				"expires_msec": Time.get_ticks_msec() + int(RECONNECT_GRACE_SECONDS * 1000.0),
			}
			match_peer_dropped.emit(id, puid)
			return
		_remove_roster_peer(id)
		if in_game:
			match_peer_expired.emit(id)


func _recover_peer(puid: String, new_peer: int) -> void:
	var held: Dictionary = reconnect_pending.get(puid, {})
	var old_peer := int(held.get("peer", 0))
	if old_peer == 0 or old_peer == new_peer:
		return
	reconnect_pending.erase(puid)
	_remap_public_peer(old_peer, new_peer)
	_recovered_peers[new_peer] = true
	match_peer_reconnected.emit(old_peer, new_peer)
	_broadcast_roster()


func _finalize_reconnect_expiry(puid: String) -> void:
	var held: Dictionary = reconnect_pending.get(puid, {})
	var peer := int(held.get("peer", 0))
	reconnect_pending.erase(puid)
	if peer == 0:
		return
	_remove_roster_peer(peer)
	match_peer_expired.emit(peer)


func _remove_roster_peer(peer: int) -> void:
	var changed := roster.erase(peer)
	identities.erase(peer)
	appearances.erase(peer)
	profiles.erase(peer)
	if changed:
		_broadcast_roster()


func _remap_public_peer(old_peer: int, new_peer: int) -> void:
	if roster.has(old_peer):
		roster[new_peer] = roster[old_peer]
		roster.erase(old_peer)
	if identities.has(old_peer):
		identities[new_peer] = identities[old_peer]
		identities.erase(old_peer)
	if appearances.has(old_peer):
		appearances[new_peer] = appearances[old_peer]
		appearances.erase(old_peer)
	if profiles.has(old_peer):
		profiles[new_peer] = profiles[old_peer]
		profiles.erase(old_peer)


## Client -> server: my nickname. The server makes it unique and tells everyone.
@rpc("any_peer", "call_remote", "reliable")
func _hello(nick: String, identity: Dictionary = {}, look: int = -1, profile: Dictionary = {}) -> void:
	if not multiplayer.is_server():
		return
	var base := _clean(nick)
	if base == "":
		base = "Player"
	var taken := roster.values()
	var final := base
	var k := 2
	while taken.has(final):
		final = "%s %d" % [base, k]
		k += 1
	var sender := multiplayer.get_remote_sender_id()
	if _recovered_peers.has(sender) and roster.has(sender):
		# The verified EOS identity already inherited its match participant. Keep
		# the original unique name; cosmetic changes are safe to refresh.
		appearances[sender] = clampi(look, -1, 9)
		profiles[sender] = ProfileCosmetics.from_dictionary(profile)
		_broadcast_roster()
		_ready_sync.rpc_id(sender, ready_peers)
		return
	roster[sender] = final
	appearances[sender] = clampi(look, -1, 9)
	profiles[sender] = ProfileCosmetics.from_dictionary(profile)
	var eos_peer := multiplayer.multiplayer_peer as EOSGMultiplayerPeer
	var puid: String = eos_peer.get_peer_user_id(sender) if eos_peer else str(identity.get("puid", "")).substr(0, 64)
	identities[sender] = {"puid": puid, "epic": str(identity.get("epic", "")).substr(0, 64)}
	if identities[sender].puid != "" and banned_puids.has(identities[sender].puid):
		roster.erase(sender)
		appearances.erase(sender)
		profiles.erase(sender)
		identities.erase(sender)
		_kicked.rpc_id(sender, "You were banned from this game.")
		_drop_peer.call_deferred(sender)
		return
	_broadcast_roster()
	_ready_sync.rpc_id(sender, ready_peers)


func _broadcast_roster() -> void:
	_roster_sync.rpc(roster, identities, appearances, profiles)
	roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _roster_sync(table: Dictionary, ids: Dictionary = {}, looks: Dictionary = {}, cosmetics: Dictionary = {}) -> void:
	roster = table
	identities = ids
	appearances = looks
	profiles = cosmetics
	roster_changed.emit()


#region Kick / ban / ready-up

func _address_of(peer: int) -> String:
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var conn := p.get_peer(peer) if p else null
	return conn.get_remote_address() if conn else ""


## Gives the "you were removed" message time to leave the send queue before cutting the link.
func _drop_peer(peer: int) -> void:
	await get_tree().create_timer(0.4).timeout
	if multiplayer.multiplayer_peer and multiplayer.get_peers().has(peer):
		multiplayer.multiplayer_peer.disconnect_peer(peer)


## Host: remove a player from the lobby; `ban` also blocks their address and Epic id.
func kick(peer: int, ban: bool = false) -> void:
	if not multiplayer.is_server() or peer == 1 or not multiplayer.get_peers().has(peer):
		return
	if ban:
		var a := _address_of(peer)
		if a != "" and not banned_addresses.has(a):
			banned_addresses.append(a)
		var pu := puid_of(peer)
		if pu != "" and not banned_puids.has(pu):
			banned_puids.append(pu)
	_kicked.rpc_id(peer, "You were banned by the host." if ban else "You were removed by the host.")
	_drop_peer.call_deferred(peer)


@rpc("authority", "call_remote", "reliable")
func _kicked(reason: String) -> void:
	close()
	disconnect_reason = reason
	server_disconnected.emit()
	Services.go(MAIN_MENU)


## Client: toggle "I am ready" (the host sees it and can start).
func set_ready(on: bool) -> void:
	if multiplayer.is_server():
		return
	_rpc_set_ready.rpc_id(1, on)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_set_ready(on: bool) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if not roster.has(id) or in_game:
		return
	if on:
		ready_peers[id] = true
	else:
		ready_peers.erase(id)
	_broadcast_ready()


func _broadcast_ready() -> void:
	_ready_sync.rpc(ready_peers)
	ready_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _ready_sync(table: Dictionary) -> void:
	ready_peers = table
	ready_changed.emit()


func is_ready(peer: int) -> bool:
	return peer == 1 or ready_peers.has(peer)


## Names of connected players who have not pressed Ready (the host never needs to).
func not_ready_names() -> Array:
	var out := []
	for id in roster:
		if not is_ready(id):
			out.append(roster[id])
	return out

#endregion


static func _clean(s: String) -> String:
	var out := ""
	for ch in s.strip_edges():
		if ch.unicode_at(0) >= 32 and ch != "[" and ch != "]":
			out += ch
	return out.substr(0, 14).strip_edges()

#endregion


func _on_failed() -> void:
	if _recovering_connection:
		return
	close()
	disconnect_reason = "Could not connect to the host."
	connection_failed.emit()


func _on_server_disconnected() -> void:
	if _recovering_connection:
		return
	if in_game and _eos_host_puid != "" and not _recovering_connection:
		_cache_local_match_state()
		_recovering_connection = true
		_attempt_eos_reconnect.call_deferred()
		return
	close()
	disconnect_reason = "The host closed the game."
	server_disconnected.emit()
	Services.go(MAIN_MENU)


func _cache_local_match_state() -> void:
	var scene := get_tree().current_scene
	var panel := scene.get_node_or_null("CasebookPanel") if scene else null
	if panel and panel.has_method("reconnect_snapshot"):
		reconnect_client_cache = panel.reconnect_snapshot()


func take_reconnect_client_cache() -> Dictionary:
	var out := reconnect_client_cache.duplicate(true)
	reconnect_client_cache.clear()
	return out


func _attempt_eos_reconnect() -> void:
	var host_puid := _eos_host_puid
	# Replacing the failed peer inside its disconnect callback is unsafe, hence the
	# deferred coroutine and one-frame handoff.
	await get_tree().process_frame
	for attempt in 5:
		if not _recovering_connection:
			return
		var err := join_eos(host_puid)
		if err == OK:
			await get_tree().create_timer(4.0).timeout
			if not _recovering_connection:
				return
		else:
			await get_tree().create_timer(1.0 + attempt * 0.5).timeout
	_recovering_connection = false
	close()
	disconnect_reason = "Could not reconnect to the match."
	server_disconnected.emit()
	Services.go(MAIN_MENU)
