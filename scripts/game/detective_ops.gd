class_name DetectiveOps
extends Node
## The Detective's night. Before leaving home they must pick a tool for the night:
## Briefcase = inspect a player's ID (their TRUE role, sent only to the Detective),
## Pistol = shoot one player (one shot per match). One action per night, only inside
## the Detective phase (which never overlaps the Mafia phase).

signal tool_changed(tool: DetectiveTool.Id)
signal investigation_result(target_id: int, role: Roles.Id)
signal shot_fired(target_id: int)
signal action_failed(text: String)
signal action_status_changed(done: bool)
signal action_recorded(detective: int, target: int, tool: DetectiveTool.Id)

@export var match_controller: MatchController
@export var role_director: RoleDirector
@export var presence: PresenceManager
@export var life: LifeTracker

## Client (Detective only): what the server told us.
var my_tool: DetectiveTool.Id = DetectiveTool.Id.NONE
var my_pistol_used := false
var my_action_done := false
var results: Dictionary = {}  # target_id -> Roles.Id, every investigation so far

# Server state.
var _tool: Dictionary = {}  # peer -> DetectiveTool.Id for the current night
var _acted: Dictionary = {}  # peer -> true once tonight's action is spent
var _pistol_used: Dictionary = {}  # peer -> true for the rest of the match
var _result_history: Dictionary = {}  # detective peer -> {target -> true role}


func _ready() -> void:
	for h in get_tree().get_nodes_in_group("houses"):
		h.door_used.connect(_on_door)
	match_controller.phase_changed.connect(_on_phase_local)
	if multiplayer.is_server():
		match_controller.phase_changed.connect(_on_phase_changed)


#region Client API

func request_choose(tool: DetectiveTool.Id) -> void:
	if multiplayer.is_server():
		server_choose(multiplayer.get_unique_id(), tool)
	else:
		_rpc_choose.rpc_id(1, tool)


func request_act(target_id: int) -> void:
	if multiplayer.is_server():
		server_act(multiplayer.get_unique_id(), target_id)
	else:
		_rpc_act.rpc_id(1, target_id)


func _on_door(house: House) -> void:
	if role_director.my_role != Roles.Id.DETECTIVE or my_tool == DetectiveTool.Id.NONE:
		return
	var owner_id := presence.owner_of(house)
	if owner_id != 0 and owner_id != multiplayer.get_unique_id():
		request_act(owner_id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_choose(tool: int) -> void:
	if multiplayer.is_server():
		server_choose(multiplayer.get_remote_sender_id(), tool as DetectiveTool.Id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_act(target_id: int) -> void:
	if multiplayer.is_server():
		server_act(multiplayer.get_remote_sender_id(), target_id)

#endregion

#region Server rules

func _is_active_detective(peer: int) -> bool:
	return role_director.role_of(peer) == Roles.Id.DETECTIVE and life.is_alive(peer) \
		and match_controller.phase == Phase.Id.DETECTIVE


## May this peer step out of their house right now? (Detective must hold a tool.)
func may_leave(peer: int) -> bool:
	if role_director.role_of(peer) == Roles.Id.DETECTIVE and match_controller.phase == Phase.Id.DETECTIVE:
		return _tool.get(peer, DetectiveTool.Id.NONE) != DetectiveTool.Id.NONE
	return true


func tool_of(peer: int) -> DetectiveTool.Id:
	return _tool.get(peer, DetectiveTool.Id.NONE)


func pistol_used(peer: int) -> bool:
	return _pistol_used.has(peer)


func server_choose(peer: int, tool: DetectiveTool.Id) -> bool:
	if not _is_active_detective(peer) or tool == DetectiveTool.Id.NONE \
			or tool > DetectiveTool.Id.PISTOL:
		return false
	if presence.state_of(peer) != PresenceRules.State.HOME:
		return false  # choose before leaving home
	if tool_of(peer) != DetectiveTool.Id.NONE:
		return false  # locked for the night
	if tool == DetectiveTool.Id.PISTOL and pistol_used(peer):
		return false
	_tool[peer] = tool
	_sync(peer)
	return true


func server_act(peer: int, target: int) -> bool:
	if not _is_active_detective(peer) or _acted.has(peer) or target == peer:
		return false
	var tool := tool_of(peer)
	if tool == DetectiveTool.Id.NONE or presence.state_of(peer) != PresenceRules.State.OUTSIDE:
		return false
	var house := presence.home_of(target)
	if house == null or not match_controller.get_player_ids().has(target) \
			or not presence.is_near(peer, house.entrance_position()):
		return false
	if life.state_of(target) >= LifeState.Id.DEAD:
		_deliver_failed(peer, "No one answers the door.")
		return false
	_acted[peer] = true
	action_recorded.emit(peer, target, tool)
	if tool == DetectiveTool.Id.BRIEFCASE:
		# The target is told nothing. Only the Detective learns the real role.
		var found_role := role_director.role_of(target)
		var history: Dictionary = _result_history.get(peer, {})
		history[target] = found_role
		_result_history[peer] = history
		_deliver_result(peer, target, found_role)
	else:
		_pistol_used[peer] = true  # consumed by firing, whatever the outcome
		life.damage(target)  # Alive -> Dying; no effect on someone already Dying
		_deliver_shot(peer, target)
	_sync(peer)
	return true


func _on_phase_changed(new_phase: Phase.Id) -> void:
	if new_phase == Phase.Id.LOBBY:
		_pistol_used.clear()
		_result_history.clear()
	if new_phase == Phase.Id.DETECTIVE or new_phase == Phase.Id.LOBBY or new_phase == Phase.Id.DAY:
		var peers := _tool.keys()
		_tool.clear()
		_acted.clear()
		for p in peers:
			_sync(p)


func remap_peer(old_peer: int, new_peer: int) -> void:
	for table in [_tool, _acted, _pistol_used, _result_history]:
		if table.has(old_peer):
			table[new_peer] = table[old_peer]
			table.erase(old_peer)
	# A detective's prior target can itself be the reconnecting participant.
	for detective in _result_history:
		var history: Dictionary = _result_history[detective]
		if history.has(old_peer):
			history[new_peer] = history[old_peer]
			history.erase(old_peer)
	if results.has(old_peer):
		results[new_peer] = results[old_peer]
		results.erase(old_peer)


func sync_to(peer_id: int) -> void:
	if role_director.role_of(peer_id) != Roles.Id.DETECTIVE:
		return
	_sync(peer_id)
	var history: Dictionary = _result_history.get(peer_id, {})
	for target in history:
		_deliver_result(peer_id, int(target), history[target])


func _on_phase_local(new_phase: Phase.Id) -> void:
	if role_director.my_role == Roles.Id.DETECTIVE and (new_phase == Phase.Id.DETECTIVE or new_phase == Phase.Id.LOBBY or new_phase == Phase.Id.DAY):
		my_tool = DetectiveTool.Id.NONE
		my_action_done = false
		tool_changed.emit(my_tool)
		action_status_changed.emit(false)

#endregion

#region Delivery (always rpc_id to the Detective only)

func _sync(peer: int) -> void:
	if peer == multiplayer.get_unique_id():
		_apply_state(tool_of(peer), pistol_used(peer), _acted.has(peer))
	elif not BotPeers.is_bot(peer):
		_apply_state.rpc_id(peer, tool_of(peer), pistol_used(peer), _acted.has(peer))


func _deliver_result(peer: int, target: int, role: Roles.Id) -> void:
	if peer == multiplayer.get_unique_id():
		_receive_result(target, role)
	elif not BotPeers.is_bot(peer):
		_receive_result.rpc_id(peer, target, role)


func _deliver_shot(peer: int, target: int) -> void:
	if peer == multiplayer.get_unique_id():
		_receive_shot(target)
	elif not BotPeers.is_bot(peer):
		_receive_shot.rpc_id(peer, target)


func _deliver_failed(peer: int, text: String) -> void:
	if peer == multiplayer.get_unique_id():
		_receive_failed(text)
	elif not BotPeers.is_bot(peer):
		_receive_failed.rpc_id(peer, text)


@rpc("authority", "call_remote", "reliable")
func _apply_state(tool: int, used: bool, done: bool) -> void:
	my_tool = tool as DetectiveTool.Id
	my_pistol_used = used
	my_action_done = done
	tool_changed.emit(my_tool)
	action_status_changed.emit(done)


@rpc("authority", "call_remote", "reliable")
func _receive_result(target: int, role: int) -> void:
	results[target] = role as Roles.Id
	investigation_result.emit(target, role as Roles.Id)


@rpc("authority", "call_remote", "reliable")
func _receive_shot(target: int) -> void:
	shot_fired.emit(target)


@rpc("authority", "call_remote", "reliable")
func _receive_failed(text: String) -> void:
	action_failed.emit(text)

#endregion
