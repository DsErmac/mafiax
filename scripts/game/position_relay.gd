class_name PositionRelay
extends Node
## Server-relayed player positions (replaces MultiplayerSynchronizer).
## Owners send their position to the server only; the server validates speed and
## state, then forwards it ONLY to peers allowed to see that player.
## This is what keeps hidden night movement hidden from unauthorised clients.

@export var match_controller: MatchController
@export var role_director: RoleDirector
@export var presence: PresenceManager
@export var life: LifeTracker
@export var players: Node2D
@export var max_speed: float = 160.0

var _vis: Dictionary = {}      # observer -> {subject -> bool}   (server)
var _last: Dictionary = {}     # peer -> {pos, t}                (server)
var _locked: Dictionary = {}   # peer -> true                    (server)
var _witness: Dictionary = {}  # subject -> {observer -> expiry msec}
var _tick := 0.0


func _ready() -> void:
	if multiplayer.is_server():
		presence.presence_changed.connect(func(id: int, _s: PresenceRules.State) -> void: reset(id))


#region Server: bookkeeping

func reset(peer_id: int) -> void:
	var n := players.get_node_or_null(str(peer_id)) as Node2D
	if n:
		_last[peer_id] = {"pos": n.global_position, "t": Time.get_ticks_msec()}


func set_locked(peer_id: int, on: bool) -> void:
	if on:
		_locked[peer_id] = true
	else:
		_locked.erase(peer_id)


func grant_witness(subject: int, observers: Array, seconds: float) -> void:
	var expiry := Time.get_ticks_msec() + int(seconds * 1000.0)
	var m: Dictionary = _witness.get(subject, {})
	for o in observers:
		m[o] = expiry
	_witness[subject] = m


func has_witness(subject: int, observer: int) -> bool:
	var m: Dictionary = _witness.get(subject, {})
	return m.has(observer) and m[observer] > Time.get_ticks_msec()


func can_observer_see(observer: int, subject: int) -> bool:
	return VisibilityRules.can_see(match_controller.phase, role_director.role_of(observer),
		role_director.role_of(subject), observer, subject, presence.state_of(subject),
		has_witness(subject, observer), life.is_ghost(observer), life.is_ghost(subject))


func visible_to(observer: int, subject: int) -> bool:
	return _vis.get(observer, {}).get(subject, true)

#endregion

#region Local player -> server

func submit_local(pos: Vector2) -> void:
	if multiplayer.is_server():
		_server_accept(multiplayer.get_unique_id(), pos)
	else:
		_submit.rpc_id(1, pos)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _submit(pos: Vector2) -> void:
	if multiplayer.is_server():
		_server_accept(multiplayer.get_remote_sender_id(), pos)


func _server_accept(peer_id: int, pos: Vector2) -> bool:
	var node := players.get_node_or_null(str(peer_id)) as Node2D
	if node == null:
		return false
	if peer_id != multiplayer.get_unique_id():
		var ok := presence.state_of(peer_id) == PresenceRules.State.OUTSIDE and not _locked.has(peer_id)
		var last: Dictionary = _last.get(peer_id, {"pos": node.global_position, "t": Time.get_ticks_msec()})
		var dt := clampf((Time.get_ticks_msec() - last.t) / 1000.0, 0.02, 1.0)
		ok = ok and pos.distance_to(last.pos) <= max_speed * dt * 1.5 + 12.0
		if not ok:
			_correct.rpc_id(peer_id, node.global_position)
			return false
		node.global_position = pos
	_last[peer_id] = {"pos": node.global_position, "t": Time.get_ticks_msec()}
	for obs in match_controller.get_player_ids():
		if obs != peer_id and obs != multiplayer.get_unique_id() and visible_to(obs, peer_id):
			_remote_pos.rpc_id(obs, peer_id, node.global_position)
	return true


@rpc("authority", "call_remote", "reliable")
func _correct(pos: Vector2) -> void:
	var me := players.get_node_or_null(str(multiplayer.get_unique_id())) as Node2D
	if me:
		me.global_position = pos


@rpc("authority", "call_remote", "unreliable_ordered")
func _remote_pos(subject: int, pos: Vector2) -> void:
	var n := players.get_node_or_null(str(subject)) as Node2D
	if n:
		n.global_position = pos

#endregion

#region Server: visibility updates

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_tick += delta
	if _tick < 0.1:
		return
	_tick = 0.0
	refresh_visibility()


## Recompute who can see whom and tell observers about changes.
func refresh_visibility(force_observer: int = 0) -> void:
	var ids := match_controller.get_player_ids()
	for obs in ids:
		if obs == force_observer:
			_vis.erase(obs)
		for sub in ids:
			if sub == obs:
				continue
			var vis := can_observer_see(obs, sub)
			var row: Dictionary = _vis.get(obs, {})
			if row.get(sub, null) == vis:
				continue
			row[sub] = vis
			_vis[obs] = row
			var n := players.get_node_or_null(str(sub)) as Node2D
			var pos := n.global_position if n else Vector2.ZERO
			if obs == multiplayer.get_unique_id():
				_set_visible(sub, vis, pos)
			else:
				_set_visible.rpc_id(obs, sub, vis, pos)


@rpc("authority", "call_remote", "reliable")
func _set_visible(subject: int, vis: bool, pos: Vector2) -> void:
	var p := players.get_node_or_null(str(subject)) as Player
	if p:
		p.global_position = pos
		p.seen = vis
		p.refresh_visibility()

#endregion
