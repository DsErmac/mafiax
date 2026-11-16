class_name LifeTracker
extends Node
## Server-authoritative life states (Alive -> Dying -> Dead; Ghost arrives in M9).
## Only the affected player is told their own state; everyone else learns at the
## morning announcement (M9).

signal dying_started(peer_id: int, seconds: float)
signal died(peer_id: int)
signal became_ghost(peer_id: int)
signal my_state_changed(state: LifeState.Id, seconds: float)

@export var match_controller: MatchController

var my_state: LifeState.Id = LifeState.Id.ALIVE  # client: own state only
var _states: Dictionary = {}  # server: peer -> LifeState.Id
var _dying_left: Dictionary = {}  # server: peer -> seconds


func _ready() -> void:
	if multiplayer.is_server():
		match_controller.phase_changed.connect(_on_phase_changed)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	for id in _dying_left.keys():
		_dying_left[id] -= delta
		if _dying_left[id] <= 0.0:
			_kill(id)


func state_of(peer_id: int) -> LifeState.Id:
	return _states.get(peer_id, LifeState.Id.ALIVE)


func is_alive(peer_id: int) -> bool:
	return state_of(peer_id) == LifeState.Id.ALIVE


## Alive -> Dying. Returns false (and changes nothing) for anyone not Alive.
func damage(peer_id: int) -> bool:
	if not is_alive(peer_id):
		return false
	var secs := match_controller.settings.scaled(match_controller.settings.dying_duration)
	_states[peer_id] = LifeState.Id.DYING
	_dying_left[peer_id] = secs
	dying_started.emit(peer_id, secs)
	_notify(peer_id, LifeState.Id.DYING, secs)
	return true


func is_ghost(peer_id: int) -> bool:
	return state_of(peer_id) == LifeState.Id.GHOST


## Dead -> Ghost (spectator). Anything else is ignored.
func to_ghost(peer_id: int) -> bool:
	if state_of(peer_id) != LifeState.Id.DEAD:
		return false
	_states[peer_id] = LifeState.Id.GHOST
	became_ghost.emit(peer_id)
	_notify(peer_id, LifeState.Id.GHOST, 0.0)
	return true


## Every Dead player becomes a Ghost; returns who.
func ghostify_dead() -> Array:
	var out: Array = []
	for id in _states.keys():
		if to_ghost(id):
			out.append(id)
	return out


## Someone who joins a match in progress only watches.
func register_spectator(peer_id: int) -> void:
	_states[peer_id] = LifeState.Id.GHOST
	_notify(peer_id, LifeState.Id.GHOST, 0.0)


## Execution: Alive or Dying -> Dead immediately.
func force_dead(peer_id: int) -> void:
	if state_of(peer_id) < LifeState.Id.DEAD:
		_kill(peer_id)


func _kill(peer_id: int) -> void:
	_dying_left.erase(peer_id)
	_states[peer_id] = LifeState.Id.DEAD
	died.emit(peer_id)
	_notify(peer_id, LifeState.Id.DEAD, 0.0)


func _on_phase_changed(new_phase: Phase.Id) -> void:
	if new_phase == Phase.Id.DAY and _states.is_empty():
		for id in match_controller.get_player_ids():
			_states[id] = LifeState.Id.ALIVE
	elif new_phase == Phase.Id.DEATH_RESOLUTION:
		for id in _dying_left.keys():  # pending deaths resolve now
			_kill(id)
	elif new_phase == Phase.Id.LOBBY:
		_states.clear()
		_dying_left.clear()


func _notify(peer_id: int, state: LifeState.Id, secs: float) -> void:
	if peer_id == multiplayer.get_unique_id():
		_set_my_state(state, secs)
	elif not BotPeers.is_bot(peer_id):
		_set_my_state.rpc_id(peer_id, state, secs)


func remap_peer(old_peer: int, new_peer: int) -> void:
	if _states.has(old_peer):
		_states[new_peer] = _states[old_peer]
		_states.erase(old_peer)
	if _dying_left.has(old_peer):
		_dying_left[new_peer] = _dying_left[old_peer]
		_dying_left.erase(old_peer)


func sync_to(peer_id: int) -> void:
	_notify(peer_id, state_of(peer_id), float(_dying_left.get(peer_id, 0.0)))


@rpc("authority", "call_remote", "reliable")
func _set_my_state(state: int, secs: float) -> void:
	my_state = state as LifeState.Id
	my_state_changed.emit(my_state, secs)
