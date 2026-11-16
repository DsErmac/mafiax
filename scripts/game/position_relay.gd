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
var _sent_seq := 0
var _accepted_seq: Dictionary = {}  # client peer -> latest input sequence (server)
var _forward_seq: Dictionary = {}   # subject -> latest forwarded sequence (server)
var _received_seq: Dictionary = {}  # subject -> latest received sequence (client)


func _ready() -> void:
	if multiplayer.is_server():
		presence.presence_changed.connect(func(id: int, _s: PresenceRules.State) -> void: reset(id))


#region Server: bookkeeping

func reset(peer_id: int) -> void:
	var n := players.get_node_or_null(str(peer_id)) as Node2D
	if n:
		_last[peer_id] = {"pos": n.global_position, "t": Time.get_ticks_msec()}


func forget_peer(peer_id: int) -> void:
	_last.erase(peer_id)
	_accepted_seq.erase(peer_id)
	_forward_seq.erase(peer_id)
	_received_seq.erase(peer_id)
	_vis.erase(peer_id)


func remap_peer(old_peer: int, new_peer: int) -> void:
	for table in [_last, _locked, _accepted_seq, _forward_seq, _received_seq, _witness]:
		if table.has(old_peer):
			table[new_peer] = table[old_peer]
			table.erase(old_peer)
	if _vis.has(old_peer):
		_vis[new_peer] = _vis[old_peer]
		_vis.erase(old_peer)
	for observer in _vis:
		var row: Dictionary = _vis[observer]
		if row.has(old_peer):
			row[new_peer] = row[old_peer]
			row.erase(old_peer)
	for subject in _witness:
		var witnesses: Dictionary = _witness[subject]
		if witnesses.has(old_peer):
			witnesses[new_peer] = witnesses[old_peer]
			witnesses.erase(old_peer)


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
		_sent_seq += 1
		_submit.rpc_id(1, _sent_seq, pos)


@rpc("any_peer", "call_remote", "unreliable")
func _submit(seq: int, pos: Vector2) -> void:
	if multiplayer.is_server():
		var sender := multiplayer.get_remote_sender_id()
		if seq <= int(_accepted_seq.get(sender, 0)):
			return
		_accepted_seq[sender] = seq
		_server_accept(sender, pos)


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
			if not BotPeers.is_bot(peer_id):
				_correct.rpc_id(peer_id, node.global_position)
			return false
		node.global_position = pos
	_last[peer_id] = {"pos": node.global_position, "t": Time.get_ticks_msec()}
	var forward_seq := int(_forward_seq.get(peer_id, 0)) + 1
	_forward_seq[peer_id] = forward_seq
	for obs in match_controller.get_player_ids():
		if obs != peer_id and obs != multiplayer.get_unique_id() and not BotPeers.is_bot(obs) and visible_to(obs, peer_id):
			_remote_pos.rpc_id(obs, peer_id, forward_seq, node.global_position)
	return true


@rpc("authority", "call_remote", "reliable")
func _correct(pos: Vector2) -> void:
	var me := players.get_node_or_null(str(multiplayer.get_unique_id())) as Node2D
	if me:
		me.global_position = pos


@rpc("authority", "call_remote", "unreliable")
func _remote_pos(subject: int, seq: int, pos: Vector2) -> void:
	if seq <= int(_received_seq.get(subject, 0)):
		return
	_received_seq[subject] = seq
	var n := players.get_node_or_null(str(subject)) as Node2D
	if n and (not n is Player or (n as Player).seen):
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
		if BotPeers.is_bot(obs):
			continue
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
			# A position is only ever sent together with permission to see it.
			var pos := n.global_position if (n and vis) else Vector2.ZERO
			if obs == multiplayer.get_unique_id():
				_set_visible(sub, vis, pos)
			else:
				_set_visible.rpc_id(obs, sub, vis, pos)


@rpc("authority", "call_remote", "reliable")
func _set_visible(subject: int, vis: bool, pos: Vector2) -> void:
	var p := players.get_node_or_null(str(subject)) as Player
	if p:
		if vis:
			p.global_position = pos
		p.visibility_known = true
		p.seen = vis
		p.refresh_visibility()

#endregion
