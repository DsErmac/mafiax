extends Node
## Autoload "EosService": EOS lobbies (discovery + voice room). Sign-in lives in AuthService.
## The lobby advertises where the ENet host is and carries the RTC voice room; it is NOT a
## gameplay transport.

signal status_changed(text: String)
signal lobby_changed

const BUCKET := "mafiax-m0"
const ATTR_ADDR := "HOST_ADDR"  # EOS upper-cases attribute keys
const ATTR_PORT := "HOST_PORT"

var lobby: HLobby

## EOS services usable (signed in as Epic or guest).
var ready_for_lobbies: bool:
	get:
		var a := Services.node("AuthService")
		return a != null and a.is_online()


## Compatibility helper (tests, tools): make sure we are signed in, as a guest if needed.
func setup_and_login_async(display_name: String) -> bool:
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
func create_lobby_async(address: String, port: int, max_members: int, voice: bool = true) -> bool:
	if not ready_for_lobbies:
		return false
	var opts := EOS.Lobby.CreateLobbyOptions.new()
	opts.bucket_id = BUCKET
	opts.max_lobby_members = max_members
	opts.presence_enabled = Services.node("AuthService").can_use_friends()
	opts.enable_rtc_room = voice
	var created: HLobby = await HLobbies.create_lobby_async(opts)
	if created == null:
		status_changed.emit("Lobby creation failed")
		return false
	created.add_attribute(ATTR_ADDR, address)
	created.add_attribute(ATTR_PORT, port)
	if not await created.update_async():
		status_changed.emit("Lobby attribute update failed")
	lobby = created
	_watch(lobby)
	return true


func search_async() -> Array:
	if not ready_for_lobbies:
		return []
	var found = await HLobbies.search_by_bucket_id_async(BUCKET)
	return found if found != null else []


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
	return info


func _host_info(l: HLobby) -> Dictionary:
	var addr: Dictionary = l.get_attribute(ATTR_ADDR)
	var port: Dictionary = l.get_attribute(ATTR_PORT)
	if addr.is_empty() or port.is_empty():
		return {}
	return {"addr": str(addr.value), "port": int(port.value)}


func leave_async() -> void:
	if lobby == null:
		return
	var l := lobby
	lobby = null
	if l.is_valid():
		if l.is_owner():
			await l.destroy_async()
		else:
			await l.leave_async()
	lobby_changed.emit()


func _watch(l: HLobby) -> void:
	l.lobby_updated.connect(func() -> void: lobby_changed.emit())
	lobby_changed.emit()
