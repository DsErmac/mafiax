class_name PresenceManager
extends Node
## Server-authoritative indoors/outdoors state: homes, the Mafia hideout and the
## night curfew. Clients only apply what the server announces.
## Movement itself is still client-authoritative, so the server periodically snaps
## back anyone whose position contradicts their state.

signal presence_changed(peer_id: int, state: PresenceRules.State)
## A peer was sent home because the phase no longer lets them be outside.
signal curfew_forced(peer_id: int)

@export var match_controller: MatchController
@export var role_director: RoleDirector
@export var players: Node2D
@export var hideout: Hideout
@export var life: LifeTracker
@export var detective_ops: DetectiveOps
@export var door_range: float = 90.0

var _homes: Dictionary = {}  # peer_id -> House (all peers)
var _state: Dictionary = {}  # peer_id -> PresenceRules.State (server only)
var _check_timer := 0.0


func _ready() -> void:
	if multiplayer.is_server():
		match_controller.phase_changed.connect(_on_phase_changed)
	for h in _houses():
		h.door_used.connect(_on_house_door)
	hideout.entrance_used.connect(_on_hideout_door)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_check_timer += delta
	if _check_timer < 0.25:
		return
	_check_timer = 0.0
	for id in _state.keys():
		_enforce(id)


func state_of(peer_id: int) -> PresenceRules.State:
	return _state.get(peer_id, PresenceRules.State.OUTSIDE)


func home_of(peer_id: int) -> House:
	return _homes.get(peer_id)


## Client-side best knowledge of a presence state (the server announces every change).
var _known: Dictionary = {}


func state_of_local(peer_id: int) -> PresenceRules.State:
	return _known.get(peer_id, PresenceRules.State.OUTSIDE)


## Peer who lives in `house`, or 0.
func owner_of(house: House) -> int:
	for id in _homes:
		if _homes[id] == house:
			return id
	return 0


func homes() -> Dictionary:
	return _homes.duplicate()


#region Server logic

func _on_phase_changed(new_phase: Phase.Id) -> void:
	if new_phase == Phase.Id.DAY and _homes.is_empty():
		_assign_homes(match_controller.get_player_ids())
		for id in _homes:
			_set_state(id, PresenceRules.State.HOME)  # everyone starts the match indoors
		return
	for id in _state.keys():
		if life.is_ghost(id):
			continue
		var role := role_director.role_of(id)
		# Start the Mafia turn where the team chooses its shared target.
		# This also brings a Mafia player home from any leftover outdoor position.
		if new_phase == Phase.Id.MAFIA and role == Roles.Id.MAFIA and life.is_alive(id) and _homes.has(id):
			_set_state(id, PresenceRules.State.HIDEOUT)
			continue
		var out := state_of(id) == PresenceRules.State.OUTSIDE
		var in_hideout := state_of(id) == PresenceRules.State.HIDEOUT
		if (out and not PresenceRules.may_be_outside(new_phase, role)) \
				or (in_hideout and not PresenceRules.may_enter_hideout(new_phase, role)):
			if out:
				curfew_forced.emit(id)
			_set_state(id, PresenceRules.State.HOME)


func _assign_homes(ids: Array) -> void:
	var sorted_ids := ids.duplicate()
	sorted_ids.sort()
	if BotPeers.is_online():
		_set_homes.rpc(sorted_ids)
	_set_homes(sorted_ids)


@rpc("authority", "call_remote", "reliable")
func _set_homes(sorted_ids: Array) -> void:
	var houses := _houses()
	_homes.clear()
	for i in mini(sorted_ids.size(), houses.size()):
		var id := int(sorted_ids[i])
		_homes[id] = houses[i]
		houses[i].set_owner_name(PlayerNames.of(id))


func _houses() -> Array:
	var hs := get_tree().get_nodes_in_group("houses")
	hs.sort_custom(func(a: Node, b: Node) -> bool: return str(a.name) < str(b.name))
	return hs


func _position_for(peer_id: int, state: PresenceRules.State) -> Vector2:
	match state:
		PresenceRules.State.HOME:
			return _homes[peer_id].inside_position()
		PresenceRules.State.HIDEOUT:
			return hideout.inside_position()
	return Vector2.ZERO


func _set_state(peer_id: int, state: PresenceRules.State, outside_pos := Vector2.ZERO) -> void:
	_state[peer_id] = state
	var pos := outside_pos if state == PresenceRules.State.OUTSIDE else _position_for(peer_id, state)
	if BotPeers.is_online():
		_apply_presence.rpc(peer_id, state, pos)
	else:
		_apply_presence(peer_id, state, pos)


## Re-send state when a client's position contradicts it.
func _enforce(peer_id: int) -> void:
	var node := players.get_node_or_null(str(peer_id)) as Player
	if node == null:
		return
	if life.is_ghost(peer_id):
		return
	var st := state_of(peer_id)
	var role := role_director.role_of(peer_id)
	if st == PresenceRules.State.OUTSIDE:
		if not PresenceRules.may_be_outside(match_controller.phase, role) and _homes.has(peer_id):
			curfew_forced.emit(peer_id)
			_set_state(peer_id, PresenceRules.State.HOME)
	elif node.global_position.distance_to(_position_for(peer_id, st)) > 6.0:
		if BotPeers.is_online():
			_apply_presence.rpc(peer_id, st, _position_for(peer_id, st))
		else:
			_apply_presence(peer_id, st, _position_for(peer_id, st))


## Server: put a player outdoors at an exact spot (e.g. the gallows).
func teleport_outside(peer_id: int, pos: Vector2) -> void:
	_set_state(peer_id, PresenceRules.State.OUTSIDE, pos)


## Server: send a player back inside their house.
## Server: a new ghost steps out beside their house; ghosts are never indoors or on curfew.
func release_ghost(peer_id: int) -> void:
	if _homes.has(peer_id):
		_set_state(peer_id, PresenceRules.State.OUTSIDE, _homes[peer_id].exit_position())


func send_home(peer_id: int) -> void:
	if _homes.has(peer_id):
		_set_state(peer_id, PresenceRules.State.HOME)


func server_request_exit(peer_id: int) -> bool:
	var st := state_of(peer_id)
	if st == PresenceRules.State.OUTSIDE or not _homes.has(peer_id) or not life.is_alive(peer_id):
		return false
	if not PresenceRules.may_be_outside(match_controller.phase, role_director.role_of(peer_id)):
		return false
	if detective_ops and not detective_ops.may_leave(peer_id):
		return false  # the Detective must pick Briefcase or Pistol first
	var pos: Vector2 = _homes[peer_id].exit_position() if st == PresenceRules.State.HOME else hideout.exit_position()
	_set_state(peer_id, PresenceRules.State.OUTSIDE, pos)
	return true


func server_request_enter_home(peer_id: int) -> bool:
	if state_of(peer_id) != PresenceRules.State.OUTSIDE or not _homes.has(peer_id) or not life.is_alive(peer_id):
		return false
	if not is_near(peer_id, _homes[peer_id].entrance_position()):
		return false
	_set_state(peer_id, PresenceRules.State.HOME)
	return true


func server_request_enter_hideout(peer_id: int) -> bool:
	if state_of(peer_id) != PresenceRules.State.OUTSIDE or not _homes.has(peer_id) or not life.is_alive(peer_id):
		return false
	if not PresenceRules.may_enter_hideout(match_controller.phase, role_director.role_of(peer_id)):
		return false
	if not is_near(peer_id, hideout.entrance_position()):
		return false
	_set_state(peer_id, PresenceRules.State.HIDEOUT)
	return true


func is_near(peer_id: int, point: Vector2) -> bool:
	var node := players.get_node_or_null(str(peer_id)) as Player
	return node != null and node.global_position.distance_to(point) <= door_range

#endregion

#region Requests from the local player

func request_exit() -> void:
	_send(&"_rpc_exit", server_request_exit)


func _on_house_door(house: House) -> void:
	var me := multiplayer.get_unique_id()
	if _homes.get(me) == house:
		_send(&"_rpc_enter_home", server_request_enter_home)


func _on_hideout_door() -> void:
	_send(&"_rpc_enter_hideout", server_request_enter_hideout)


func _send(rpc_name: StringName, local_handler: Callable) -> void:
	if multiplayer.is_server():
		local_handler.call(multiplayer.get_unique_id())
	else:
		rpc_id(1, rpc_name)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_exit() -> void:
	if multiplayer.is_server():
		server_request_exit(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_enter_home() -> void:
	if multiplayer.is_server():
		server_request_enter_home(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_enter_hideout() -> void:
	if multiplayer.is_server():
		server_request_enter_hideout(multiplayer.get_remote_sender_id())

#endregion


## Server only. Bring a late joiner up to date.
func sync_to(peer_id: int) -> void:
	if _homes.is_empty():
		return
	_set_homes.rpc_id(peer_id, _sorted_home_ids())
	for id in _state:
		var st: PresenceRules.State = _state[id]
		var pos := Vector2.ZERO
		if st != PresenceRules.State.OUTSIDE:
			pos = _position_for(id, st)
		else:
			var n := players.get_node_or_null(str(id)) as Node2D
			pos = n.global_position if n else Vector2.ZERO
		_apply_presence.rpc_id(peer_id, id, st, pos)


func remap_peer(old_peer: int, new_peer: int) -> void:
	if _homes.has(old_peer):
		_homes[new_peer] = _homes[old_peer]
		_homes.erase(old_peer)
	if _state.has(old_peer):
		_state[new_peer] = _state[old_peer]
		_state.erase(old_peer)
	if _known.has(old_peer):
		_known[new_peer] = _known[old_peer]
		_known.erase(old_peer)


func _sorted_home_ids() -> Array:
	var ids := _homes.keys()
	ids.sort()
	return ids


@rpc("authority", "call_local", "reliable")
func _apply_presence(peer_id: int, state: int, pos: Vector2) -> void:
	var p := players.get_node_or_null(str(peer_id)) as Player
	if p:
		p.apply_presence(state as PresenceRules.State, pos)
	_known[peer_id] = state as PresenceRules.State
	presence_changed.emit(peer_id, state as PresenceRules.State)
