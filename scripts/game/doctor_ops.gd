class_name DoctorOps
extends Node
## The Doctor's night: in their own phase (before the Mafia's) the Doctor walks to a
## house and protects its owner. A protected player survives a Mafia attack that night
## (the attack simply fails). The Doctor may not protect the same player two nights in a
## row, and cannot protect themselves. Only the Doctor ever learns who was protected.

signal result(text: String)
signal saved
signal patient_changed(target_id: int)
signal care_recorded(doctor: int, patient: int)

@export var match_controller: MatchController
@export var role_director: RoleDirector
@export var presence: PresenceManager
@export var life: LifeTracker

var _protected := 0  # server: tonight's patient (0 = none)
var _tonight := 0  # server: tonight's patient, kept even after a save
var _last_patient := 0  # server: last night's patient
var _acted: Dictionary = {}  # server: doctor peer -> true once tonight's visit is spent
var my_patient := 0  # Doctor client: confirmed target for this night


func _ready() -> void:
	for h in get_tree().get_nodes_in_group("houses"):
		h.door_used.connect(_on_door)
	match_controller.phase_changed.connect(_on_phase_local)
	if multiplayer.is_server():
		match_controller.phase_changed.connect(_on_phase_changed)


#region Client API

func _on_door(house: House) -> void:
	if role_director.my_role != Roles.Id.DOCTOR or match_controller.phase != Phase.Id.DOCTOR:
		return
	var owner_id := presence.owner_of(house)
	if owner_id != 0 and owner_id != multiplayer.get_unique_id():
		if multiplayer.is_server():
			server_protect(multiplayer.get_unique_id(), owner_id)
		else:
			_rpc_protect.rpc_id(1, owner_id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_protect(target: int) -> void:
	if multiplayer.is_server():
		server_protect(multiplayer.get_remote_sender_id(), target)

#endregion

#region Server rules

func is_protected(peer: int) -> bool:
	return _protected != 0 and _protected == peer


func server_protect(doctor: int, target: int) -> bool:
	if role_director.role_of(doctor) != Roles.Id.DOCTOR or not life.is_alive(doctor) \
			or match_controller.phase != Phase.Id.DOCTOR or _acted.has(doctor) or target == doctor:
		return false
	if presence.state_of(doctor) != PresenceRules.State.OUTSIDE:
		return false
	var house := presence.home_of(target)
	if house == null or not match_controller.get_player_ids().has(target) \
			or not presence.is_near(doctor, house.entrance_position()):
		return false
	if not life.is_alive(target):
		_send(doctor, "No one answers the door.")
		return false
	if target == _last_patient:
		_send(doctor, "You treated %s last night. Pick someone else." % PlayerNames.of(target))
		return false
	_acted[doctor] = true
	_protected = target
	_tonight = target
	care_recorded.emit(doctor, target)
	if doctor == multiplayer.get_unique_id():
		_patient_set(target)
	elif not BotPeers.is_bot(doctor):
		_patient_set.rpc_id(doctor, target)
	_send(doctor, "%s is under your care tonight." % PlayerNames.of(target))
	return true


## Mafia hook (server): the attack on `target` was blocked. Tells the Doctor.
func notify_saved(target: int) -> void:
	for id in _acted:
		if role_director.role_of(id) == Roles.Id.DOCTOR:
			if id == multiplayer.get_unique_id():
				saved.emit()
			elif not BotPeers.is_bot(id):
				_saved_rpc.rpc_id(id)
			_send(id, "The Mafia struck %s tonight - you saved them!" % PlayerNames.of(target))
	_protected = 0


func remap_peer(old_peer: int, new_peer: int) -> void:
	if _protected == old_peer:
		_protected = new_peer
	if _tonight == old_peer:
		_tonight = new_peer
	if _last_patient == old_peer:
		_last_patient = new_peer
	if my_patient == old_peer:
		my_patient = new_peer
	if _acted.has(old_peer):
		_acted[new_peer] = _acted[old_peer]
		_acted.erase(old_peer)


func sync_to(peer_id: int) -> void:
	if role_director.role_of(peer_id) == Roles.Id.DOCTOR:
		_patient_set.rpc_id(peer_id, _tonight)


func _on_phase_changed(new_phase: Phase.Id) -> void:
	if new_phase == Phase.Id.DOCTOR:
		_acted.clear()
		_last_patient = _tonight
		_tonight = 0
		_protected = 0
	elif new_phase == Phase.Id.MORNING:
		_protected = 0
	elif new_phase == Phase.Id.LOBBY:
		_acted.clear()
		_protected = 0
		_tonight = 0
		_last_patient = 0


func _on_phase_local(new_phase: Phase.Id) -> void:
	if new_phase == Phase.Id.DOCTOR or new_phase == Phase.Id.LOBBY:
		my_patient = 0
		patient_changed.emit(0)


func _send(peer: int, text: String) -> void:
	if peer == multiplayer.get_unique_id():
		result.emit(text)
	elif not BotPeers.is_bot(peer):
		_result_rpc.rpc_id(peer, text)


@rpc("authority", "call_remote", "reliable")
func _result_rpc(text: String) -> void:
	result.emit(text)


@rpc("authority", "call_remote", "reliable")
func _patient_set(target_id: int) -> void:
	my_patient = target_id
	patient_changed.emit(target_id)


@rpc("authority", "call_remote", "reliable")
func _saved_rpc() -> void:
	saved.emit()

#endregion
