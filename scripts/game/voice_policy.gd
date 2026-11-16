class_name VoicePolicy
extends Node
## Server: turns the game state into per-player voice permissions (VoiceRules) and sends each
## player only their own: the list of peers they may hear and whether they may transmit.
## Enforcement happens in each client's VoiceService; the host is trusted (see docs/VOICE.md).

@export var match_controller: MatchController
@export var role_director: RoleDirector
@export var life: LifeTracker
@export var presence: PresenceManager

var _last: Dictionary = {}  # peer -> {"hear": [...], "speak": bool}
var _dirty := true
var _tick := 0.0


func _ready() -> void:
	if not multiplayer.is_server():
		return
	match_controller.phase_changed.connect(func(_p: Phase.Id) -> void: _dirty = true)
	presence.presence_changed.connect(func(_i: int, _s: PresenceRules.State) -> void: _dirty = true)
	life.dying_started.connect(func(_i: int, _s: float) -> void: _dirty = true)
	life.died.connect(func(_i: int) -> void: _dirty = true)
	life.became_ghost.connect(func(_i: int) -> void: _dirty = true)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not BotPeers.is_online():
		return
	_tick += delta
	if _tick < 0.2:
		return
	_tick = 0.0
	var ids := match_controller.get_player_ids()
	if ids.size() != _last.size():
		_dirty = true
	if _dirty:
		_dirty = false
		recompute()


func snapshot() -> Dictionary:
	var players := {}
	for id in match_controller.get_player_ids():
		players[id] = {
			"role": role_director.role_of(id),
			"life": life.state_of(id),
			"presence": presence.state_of(id),
		}
	return players


func recompute() -> Dictionary:
	var result := VoiceRules.compute(match_controller.phase, snapshot())
	for peer in result:
		if _last.get(peer, {}) != result[peer]:
			_deliver(peer, result[peer].hear, result[peer].speak)
	_last = result
	return result


func _deliver(peer: int, hear: Array, speak: bool) -> void:
	if peer == multiplayer.get_unique_id():
		_receive(hear, speak)
	else:
		_receive.rpc_id(peer, hear, speak)


@rpc("authority", "call_remote", "reliable")
func _receive(hear: Array, speak: bool) -> void:
	var v := Services.node("VoiceService")
	if v:
		v.set_policy(hear, speak)
