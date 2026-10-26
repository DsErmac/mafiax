extends Node
## Autoload "Net": ENet connection lifecycle and match-start sync.
## Gameplay transport only. EOS identity/lobby comes in M3.

signal connected
signal connection_failed
signal server_disconnected
signal roster_changed
signal voice_room_changed(lobby_id: String)
signal match_options_changed

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 10
const MAIN_MENU := "res://scenes/menu/MainMenu.tscn"
const TOWN := "res://scenes/town/Town.tscn"

var in_game := false
## peer id -> nickname for everybody connected (server-authoritative, unique names).
var roster: Dictionary = {}
## peer id -> {"puid": EOS product user id, "epic": Epic account id} (either may be "").
## This is the explicit mapping between EOS identity and gameplay peers.
var identities: Dictionary = {}
## EOS lobby id carrying the voice room, shared by the host ("" = none).
var voice_room_id := ""
## Chosen by the host in the lobby and shared with everybody: {"min_players": 3-6, "speed": 1-3}.
var match_options: Dictionary = {"min_players": 6, "speed": 1.0}
## Set by the friends list: {"addr","port"} the lobby should connect to as soon as it opens.
var pending_join: Dictionary = {}
## Shown on the main menu after an unexpected disconnect.
var disconnect_reason := ""


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func host(port: int = DEFAULT_PORT) -> Error:
	disconnect_reason = ""
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err == OK:
		multiplayer.multiplayer_peer = peer
		roster = {1: _my_name()}
		identities = {1: _my_identity()}
		roster_changed.emit()
	return err


func join(address: String, port: int = DEFAULT_PORT) -> Error:
	disconnect_reason = ""
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err == OK:
		multiplayer.multiplayer_peer = peer
	return err


func close() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	in_game = false
	roster.clear()
	identities.clear()
	roster_changed.emit()
	if voice_room_id != "":
		voice_room_id = ""
		voice_room_changed.emit("")
	match_options = {"min_players": 6, "speed": 1.0}


func is_online() -> bool:
	return not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


## Server only. Loads the town on every peer.
func start_match() -> void:
	if not multiplayer.is_server():
		return
	in_game = true
	if is_online():
		_load_town.rpc()
	else:
		Services.go(TOWN)


@rpc("authority", "call_local", "reliable")
func _load_town() -> void:
	in_game = true
	Services.go(TOWN)


## A client that connects mid-match is sent straight to the town.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server() and in_game:
		_load_town.rpc_id(multiplayer.get_remote_sender_id())


func _on_connected() -> void:
	connected.emit()
	_hello.rpc_id(1, _my_name(), _my_identity())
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


#region Roster (nicknames)

func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server() and not roster.is_empty():
		_roster_sync.rpc_id(id, roster, identities)
		if voice_room_id != "":
			_voice_room.rpc_id(id, voice_room_id)
		_match_options_rpc.rpc_id(id, match_options)


## Host: change the match rules everybody will play with (clamped).
func set_match_options(min_players: int, speed: float) -> void:
	if not multiplayer.is_server():
		return
	match_options = {"min_players": clampi(min_players, 3, 6), "speed": clampf(speed, 1.0, 3.0)}
	match_options_changed.emit()
	if is_online():
		_match_options_rpc.rpc(match_options)


@rpc("authority", "call_remote", "reliable")
func _match_options_rpc(o: Dictionary) -> void:
	match_options = {"min_players": clampi(int(o.get("min_players", 6)), 3, 6), "speed": clampf(float(o.get("speed", 1.0)), 1.0, 3.0)}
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
	if multiplayer.is_server() and roster.erase(id):
		identities.erase(id)
		_broadcast_roster()


## Client -> server: my nickname. The server makes it unique and tells everyone.
@rpc("any_peer", "call_remote", "reliable")
func _hello(nick: String, identity: Dictionary = {}) -> void:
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
	roster[sender] = final
	identities[sender] = {"puid": str(identity.get("puid", "")).substr(0, 64), "epic": str(identity.get("epic", "")).substr(0, 64)}
	_broadcast_roster()


func _broadcast_roster() -> void:
	_roster_sync.rpc(roster, identities)
	roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _roster_sync(table: Dictionary, ids: Dictionary = {}) -> void:
	roster = table
	identities = ids
	roster_changed.emit()


static func _clean(s: String) -> String:
	var out := ""
	for ch in s.strip_edges():
		if ch.unicode_at(0) >= 32 and ch != "[" and ch != "]":
			out += ch
	return out.substr(0, 14).strip_edges()

#endregion


func _on_failed() -> void:
	close()
	disconnect_reason = "Could not connect to the host."
	connection_failed.emit()


func _on_server_disconnected() -> void:
	close()
	disconnect_reason = "The host closed the game."
	server_disconnected.emit()
	Services.go(MAIN_MENU)
