class_name RoleDirector
extends Node
## Server: assigns roles when the match starts and tells each peer ONLY its own role
## (Mafia also get their teammates). Clients never receive anyone else's role.

signal role_received

var my_role: Roles.Id = Roles.Id.UNKNOWN
var my_teammates: Array[int] = []  # Mafia only

var _roles: Dictionary = {}  # server only: peer_id -> Roles.Id
var _rng := RandomNumberGenerator.new()

@export var match_controller: MatchController


func _ready() -> void:
	_rng.randomize()
	if multiplayer.is_server():
		match_controller.phase_changed.connect(_on_phase_changed)


## Server only.
func role_of(peer_id: int) -> Roles.Id:
	return _roles.get(peer_id, Roles.Id.UNKNOWN)


## Server only. Copy of the full table (for victory checks and the game-over reveal).
func roles_snapshot() -> Dictionary:
	return _roles.duplicate()


## Server only. What a given peer is allowed to know.
func view_for(peer_id: int) -> Dictionary:
	var role := role_of(peer_id)
	var mates: Array[int] = []
	if role == Roles.Id.MAFIA:
		for id in _roles:
			if _roles[id] == Roles.Id.MAFIA and id != peer_id:
				mates.append(id)
	return {"role": role, "teammates": mates}


func _on_phase_changed(new_phase: Phase.Id) -> void:
	if new_phase != Phase.Id.DAY or not _roles.is_empty():
		return
	_roles = RoleAssigner.assign(match_controller.get_player_ids(), match_controller.settings, _rng)
	var net := Services.node("Net")
	if net != null and net.singleplayer_active and net.training_role != Roles.Id.UNKNOWN:
		var local_id := multiplayer.get_unique_id()
		var desired: Roles.Id = net.training_role
		if _roles.get(local_id, Roles.Id.UNKNOWN) != desired:
			for id in _roles:
				if id != local_id and _roles[id] == desired:
					_roles[id] = _roles[local_id]
					_roles[local_id] = desired
					break
	for id in _roles:
		var v := view_for(id)
		if id == multiplayer.get_unique_id():
			_receive_role(v.role, v.teammates)
		elif not BotPeers.is_bot(id):
			_receive_role.rpc_id(id, v.role, v.teammates)


## Server only. Late joiners get their role again; unknown peers get nothing.
func sync_to(peer_id: int) -> void:
	if _roles.has(peer_id):
		var v := view_for(peer_id)
		_receive_role.rpc_id(peer_id, v.role, v.teammates)


func remap_peer(old_peer: int, new_peer: int) -> void:
	if _roles.has(old_peer):
		_roles[new_peer] = _roles[old_peer]
		_roles.erase(old_peer)
	var i := my_teammates.find(old_peer)
	if i >= 0:
		my_teammates[i] = new_peer


@rpc("authority", "call_remote", "reliable")
func _receive_role(role: int, teammates: Array) -> void:
	my_role = role as Roles.Id
	my_teammates.clear()
	for t in teammates:
		my_teammates.append(int(t))
	role_received.emit()
