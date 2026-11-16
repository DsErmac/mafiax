extends Node
## Autoload "EosService": EOS lobbies (discovery + voice room). Sign-in lives in AuthService.
## The lobby advertises where the ENet host is and carries the RTC voice room; it is NOT a
## gameplay transport.

signal status_changed(text: String)
signal lobby_changed

const BUCKET := "mafiax-m0"
const ATTR_ADDR := "HOST_ADDR"  # EOS upper-cases attribute keys
const ATTR_PORT := "HOST_PORT"
const ATTR_NAME := "ROOM_NAME"
const ATTR_TRANSPORT := "TRANSPORT"
const ATTR_OPEN := "MATCH_OPEN"
const TRANSPORT_P2P := "eos_p2p"


func _bucket_id() -> String:
	var test_bucket := OS.get_environment("TEST_EOS_BUCKET")
	return test_bucket if test_bucket != "" else BUCKET

var lobby: HLobby
var _lobby_generation := 0

## EOS services usable (signed in as Epic or guest).
var ready_for_lobbies: bool:
	get:
		var a := Services.node("AuthService")
		return a != null and a.is_online()


## Compatibility helper (tests, tools): make sure we are signed in, as a guest if needed.
func setup_and_login_async(_display_name: String) -> bool:
	var a := Services.node("AuthService")
	if not await a.ensure_platform_async():
		status_changed.emit(a.last_error)
		return false
	if a.is_online():
		return true
	var ok: bool = await a.login_guest_async()
	if not ok:
		status_changed.emit(a.last_error)
	return ok


func lobby_id() -> String:
	return lobby.lobby_id if lobby else ""


func in_lobby() -> bool:
	return lobby != null and lobby.is_valid()


## Creates the public lobby for this game (with a voice room). Friends signed in with Epic
## also see it through their presence and can join from the friends list.
func create_lobby_async(address: String, port: int, max_members: int, voice: bool = true, room_name: String = "", transport: String = "enet") -> bool:
	if not ready_for_lobbies:
		return false
	_lobby_generation += 1
	var generation := _lobby_generation
	var opts := EOS.Lobby.CreateLobbyOptions.new()
	opts.bucket_id = _bucket_id()
	opts.max_lobby_members = max_members
	opts.presence_enabled = Services.node("AuthService").can_use_friends()
	opts.enable_rtc_room = voice
	var created: HLobby = await HLobbies.create_lobby_async(opts)
	if generation != _lobby_generation:
		if created != null and created.is_valid():
			await created.destroy_async()
		return false
	if created == null:
		status_changed.emit("Lobby creation failed")
		return false
	created.add_attribute(ATTR_NAME, clean_room_name(room_name))
	created.add_attribute(ATTR_TRANSPORT, transport)
	created.add_attribute(ATTR_OPEN, "1")
	if transport != TRANSPORT_P2P:
		created.add_attribute(ATTR_ADDR, address)
		created.add_attribute(ATTR_PORT, port)
	var updated: bool = await created.update_async()
	if generation != _lobby_generation or not updated:
		if created.is_valid():
			await created.destroy_async()
		if generation != _lobby_generation:
			return false
		status_changed.emit("Lobby attribute update failed")
		return false
	lobby = created
	_watch(lobby)
	return true


func search_async() -> Array:
	if not ready_for_lobbies:
		return []
	var found = await HLobbies.search_by_bucket_id_async(_bucket_id())
	return found if found != null else []


func is_match_open(room: HLobby) -> bool:
	var attr: Dictionary = room.get_attribute(ATTR_OPEN)
	return str(attr.get("value", "0")) == "1"


func set_match_open_async(open: bool) -> bool:
	if not in_lobby() or not lobby.is_owner():
		return false
	lobby.add_attribute(ATTR_OPEN, "1" if open else "0")
	return await lobby.update_async()


## Returns {"addr": String, "port": int} of the ENet host, or {} on failure.
func join_async(target: HLobby) -> Dictionary:
	var joined = await HLobbies.join_async(target)
	if joined == null:
		status_changed.emit("Joining lobby failed")
		return {}
	return _after_join(joined)


## Join a lobby whose id was shared by the host (e.g. over the game connection).
func join_by_id_async(id: String) -> Dictionary:
	if in_lobby() and lobby.lobby_id == id:
		return _host_info(lobby)
	var joined = await HLobbies.join_by_id_async(id)
	if joined == null:
		status_changed.emit("Joining lobby failed")
		return {}
	return _after_join(joined)


func _after_join(joined: HLobby) -> Dictionary:
	lobby = joined
	_watch(lobby)
	var info := _host_info(lobby)
	if info.is_empty():
		status_changed.emit("Lobby has no host address")
		leave_async()
	return info


func _host_info(l: HLobby) -> Dictionary:
	if transport_of(l) == TRANSPORT_P2P:
		if l.owner_product_user_id == "":
			return {}
		return {"transport": TRANSPORT_P2P, "host_puid": l.owner_product_user_id}
	var addr: Dictionary = l.get_attribute(ATTR_ADDR)
	var port: Dictionary = l.get_attribute(ATTR_PORT)
	if addr.is_empty() or port.is_empty():
		return {}
	return {"addr": str(addr.value), "port": int(port.value)}


static func clean_room_name(value: String) -> String:
	var out := ""
	for ch in value.strip_edges():
		if ch.unicode_at(0) >= 32 and ch != "[" and ch != "]":
			out += ch
	out = out.substr(0, 28).strip_edges()
	return out if out != "" else "Noir Room"


static func room_name_of(l: HLobby) -> String:
	var attr: Dictionary = l.get_attribute(ATTR_NAME)
	return clean_room_name(str(attr.get("value", "")))


static func transport_of(l: HLobby) -> String:
	var attr: Dictionary = l.get_attribute(ATTR_TRANSPORT)
	return str(attr.get("value", "enet"))


func leave_async() -> void:
	_lobby_generation += 1
	if lobby == null:
		return
	var l := lobby
	lobby = null
	if l.is_valid():
		if l.is_owner():
			if not await l.destroy_async() and l.is_valid():
				await l.leave_async()
		else:
			await l.leave_async()
	lobby_changed.emit()


func _watch(l: HLobby) -> void:
	l.lobby_updated.connect(func() -> void: lobby_changed.emit())
	lobby_changed.emit()
