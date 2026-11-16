class_name MafiaOps
extends Node
## The Mafia's night: choose one shared victim, walk to their house, attack.
## The attacker is frozen and drawn as a black silhouette; the victim becomes Dying;
## the two neighbouring houses hear a noise and may watch the figure leave (direction
## only, never identity). Server decides everything; clients only get their own slice.

signal target_changed(target_id: int)
signal noise_heard(text: String)
signal sighting(text: String)
signal attack_result(ok: bool, text: String)
signal team_attack_completed
signal strike_recorded(attacker: int, target: int, blocked: bool)

@export var match_controller: MatchController
@export var role_director: RoleDirector
@export var presence: PresenceManager
@export var life: LifeTracker
@export var relay: PositionRelay
@export var players: Node2D

var target_id := 0  # Mafia clients: the current shared target
var team_attack_done := false  # Mafia clients: confirmed team action this night
## Server record of Mafia who were still outside when the phase ended.
var late_returners: Array[int] = []

var _target := 0
var _attack_done := false
var _night := 0  # invalidates running attack coroutines


func _ready() -> void:
	for h in get_tree().get_nodes_in_group("houses"):
		h.door_used.connect(_on_door)
	match_controller.phase_changed.connect(_on_phase_local)
	if multiplayer.is_server():
		match_controller.phase_changed.connect(_on_phase_changed)
		presence.curfew_forced.connect(_on_curfew_forced)


#region Client API

## Peers this Mafia client may pick (everyone but itself and its partners).
func candidates() -> Array[int]:
	var out: Array[int] = []
	for p in players.get_children():
		var id := p.name.to_int()
		if id != multiplayer.get_unique_id() and not role_director.my_teammates.has(id):
			out.append(id)
	out.sort()
	return out


func _on_door(house: House) -> void:
	if role_director.my_role == Roles.Id.MAFIA and target_id != 0 and presence.home_of(target_id) == house:
		request_attack()


func request_set_target(id: int) -> void:
	if multiplayer.is_server():
		server_set_target(multiplayer.get_unique_id(), id)
	else:
		_rpc_set_target.rpc_id(1, id)


func request_attack() -> void:
	if multiplayer.is_server():
		server_attack(multiplayer.get_unique_id())
	else:
		_rpc_attack.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_set_target(id: int) -> void:
	if multiplayer.is_server():
		server_set_target(multiplayer.get_remote_sender_id(), id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_attack() -> void:
	if multiplayer.is_server():
		server_attack(multiplayer.get_remote_sender_id())

#endregion

#region Server rules

func _is_active_mafia(peer: int) -> bool:
	return role_director.role_of(peer) == Roles.Id.MAFIA and life.is_alive(peer) \
		and match_controller.phase == Phase.Id.MAFIA


func server_set_target(sender: int, id: int) -> bool:
	if not _is_active_mafia(sender) or _attack_done:
		return false
	if presence.state_of(sender) != PresenceRules.State.HIDEOUT:
		return false  # the team decides in the hideout
	if not match_controller.get_player_ids().has(id) or role_director.role_of(id) == Roles.Id.MAFIA \
			or not life.is_alive(id):
		return false
	_target = id
	for peer in match_controller.get_player_ids():
		if role_director.role_of(peer) == Roles.Id.MAFIA:
			_send_int(_target_set, peer, id)
	return true


## Server: a participant disconnected.
func player_left(peer: int) -> void:
	if _target == peer:
		_target = 0
		for p in match_controller.get_player_ids():
			if role_director.role_of(p) == Roles.Id.MAFIA:
				_send_int(_target_set, p, 0)


func remap_peer(old_peer: int, new_peer: int) -> void:
	if _target == old_peer:
		_target = new_peer
	if target_id == old_peer:
		target_id = new_peer
	var i := late_returners.find(old_peer)
	if i >= 0:
		late_returners[i] = new_peer


func sync_to(peer_id: int) -> void:
	if role_director.role_of(peer_id) != Roles.Id.MAFIA:
		return
	_send_int(_target_set, peer_id, _target)
	if _attack_done:
		_send_int(_team_attack_set, peer_id, 1)


func current_target() -> int:
	return _target


func server_attack(attacker: int) -> bool:
	if not _is_active_mafia(attacker):
		return false
	if _attack_done:
		_send_bool_text(attack_result, attacker, false, "The team has already attacked tonight.")
		return false
	if _target == 0:
		_send_bool_text(attack_result, attacker, false, "Choose a target in the hideout first.")
		return false
	if presence.state_of(attacker) != PresenceRules.State.OUTSIDE:
		_send_bool_text(attack_result, attacker, false, "Leave the hideout before attacking.")
		return false
	var house := presence.home_of(_target)
	if house == null or not match_controller.get_player_ids().has(_target):
		_send_bool_text(attack_result, attacker, false, "Your target is no longer available. Choose another.")
		return false
	if presence.state_of(_target) != PresenceRules.State.HOME:
		_send_bool_text(attack_result, attacker, false, "The target is away from home. Wait or choose another.")
		return false
	if not presence.is_near(attacker, house.entrance_position()):
		_send_bool_text(attack_result, attacker, false, "Move closer to your target's door.")
		return false
	var doctor := get_node_or_null("../DoctorOps") as DoctorOps
	if doctor and doctor.is_protected(_target):
		_attack_done = true
		strike_recorded.emit(attacker, _target, true)
		_announce_attack_done()
		doctor.notify_saved(_target)
		_send_bool_text(attack_result, attacker, false, "%s was protected - the attack failed! Slip away." % PlayerNames.of(_target))
		return true
	if not life.damage(_target):
		_send_bool_text(attack_result, attacker, false, "The attack could not be completed.")
		return false
	_attack_done = true
	strike_recorded.emit(attacker, _target, false)
	_announce_attack_done()
	_run_attack(attacker, _target, house)
	return true


func _run_attack(attacker: int, _victim: int, house: House) -> void:
	var night := _night
	var s := match_controller.settings
	var attack_t := s.scaled(s.attack_duration)
	var sight_t := s.scaled(s.sighting_duration)
	var witnesses := _witnesses(house, attacker)
	relay.set_locked(attacker, true)
	relay.grant_witness(attacker, witnesses, attack_t + sight_t)
	if BotPeers.is_online():
		_fx.rpc(attacker, true, true, true)
	_fx_local(attacker, true, true, true)
	_send_bool_text(attack_result, attacker, true, "Attack done. Slip away and get home before the phase ends.")
	for w in witnesses:
		_send_text(_noise, w, "You hear a struggle from the house to the %s." % Compass.direction(presence.home_of(w).global_position, house.global_position))
	await get_tree().create_timer(attack_t).timeout
	if night != _night:
		return
	relay.set_locked(attacker, false)
	if BotPeers.is_online():
		_fx.rpc(attacker, true, false, false)
	_fx_local(attacker, true, false, false)
	var steps := maxi(1, int(sight_t))
	var prev := _pos(attacker)
	for i in steps:
		await get_tree().create_timer(sight_t / steps).timeout
		if night != _night:
			return
		var now := _pos(attacker)
		var h := Compass.heading(prev, now)
		prev = now
		for w in witnesses:
			_send_text(_sighting, w, "You glimpse a dark figure heading %s." % h if h != "" else "You glimpse a dark figure lingering outside.")
	if BotPeers.is_online():
		_fx.rpc(attacker, false, false, false)
	_fx_local(attacker, false, false, false)


## Owners of the two nearest houses to the victim who are Alive and indoors at home.
func _witnesses(victim_house: House, attacker: int) -> Array:
	var homes := presence.homes()
	var positions := {}
	for h in get_tree().get_nodes_in_group("houses"):
		positions[h.name] = h.global_position
	var near_names := Compass.nearest(positions, victim_house.global_position, 2, victim_house.name)
	var out: Array = []
	for peer in homes:
		if peer != attacker and near_names.has(homes[peer].name) and life.is_alive(peer) \
				and presence.state_of(peer) == PresenceRules.State.HOME:
			out.append(peer)
	return out


func _pos(peer: int) -> Vector2:
	var n := players.get_node_or_null(str(peer)) as Node2D
	return n.global_position if n else Vector2.ZERO


func _on_phase_changed(new_phase: Phase.Id) -> void:
	if new_phase == Phase.Id.MAFIA:
		_target = 0
		_attack_done = false
		late_returners.clear()
	elif new_phase != Phase.Id.MAFIA:
		# Night is over for the Mafia: end any presentation and stop the sighting window.
		_night += 1
		for p in players.get_children():
			var id := p.name.to_int()
			if role_director.role_of(id) == Roles.Id.MAFIA:
				relay.set_locked(id, false)
				if BotPeers.is_online():
					_fx.rpc(id, false, false, false)
				_fx_local(id, false, false, false)


func _on_phase_local(new_phase: Phase.Id) -> void:
	if new_phase == Phase.Id.MAFIA:
		target_id = 0
		team_attack_done = false


func _announce_attack_done() -> void:
	for peer in match_controller.get_player_ids():
		if role_director.role_of(peer) == Roles.Id.MAFIA:
			_send_int(_team_attack_set, peer, 1)


func _on_curfew_forced(peer_id: int) -> void:
	if role_director.role_of(peer_id) == Roles.Id.MAFIA and match_controller.phase != Phase.Id.MAFIA \
			and not late_returners.has(peer_id):
		late_returners.append(peer_id)

#endregion

#region Delivery helpers

func _send_int(c: Callable, peer: int, v: int) -> void:
	if peer == multiplayer.get_unique_id():
		c.call(v)
	elif not BotPeers.is_bot(peer):
		c.rpc_id(peer, v)


func _send_text(c: Callable, peer: int, text: String) -> void:
	if peer == multiplayer.get_unique_id():
		c.call(text)
	elif not BotPeers.is_bot(peer):
		c.rpc_id(peer, text)


func _send_bool_text(sig: Signal, peer: int, ok: bool, text: String) -> void:
	if peer == multiplayer.get_unique_id():
		sig.emit(ok, text)
	elif not BotPeers.is_bot(peer):
		_attack_result_rpc.rpc_id(peer, ok, text)


@rpc("authority", "call_remote", "reliable")
func _target_set(id: int) -> void:
	target_id = id
	target_changed.emit(id)


@rpc("authority", "call_remote", "reliable")
func _team_attack_set(_value: int) -> void:
	team_attack_done = true
	team_attack_completed.emit()


@rpc("authority", "call_remote", "reliable")
func _noise(text: String) -> void:
	noise_heard.emit(text)


@rpc("authority", "call_remote", "reliable")
func _sighting(text: String) -> void:
	sighting.emit(text)


@rpc("authority", "call_remote", "reliable")
func _attack_result_rpc(ok: bool, text: String) -> void:
	attack_result.emit(ok, text)


## Presentation on every peer: silhouette, animation, freeze.
@rpc("authority", "call_remote", "reliable")
func _fx(attacker: int, silhouette: bool, animating: bool, freeze: bool) -> void:
	_fx_local(attacker, silhouette, animating, freeze)


func _fx_local(attacker: int, silhouette: bool, animating: bool, freeze: bool) -> void:
	var p := players.get_node_or_null(str(attacker)) as Player
	if p:
		p.set_attack_fx(silhouette, animating, freeze)

#endregion
