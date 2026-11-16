class_name DayOps
extends Node
## The Town's day: house visits (public ID cards, never roles), the vote, and the
## gallows. The server tallies; clients see only candidates, their own vote, and the
## published result. The executed player's role is revealed to everyone at the gallows.

signal voting_opened(candidates: Array)
signal vote_acked(target: int)
signal tally_published(counts: Dictionary, executed: int, tie: bool)
signal ballot_closed(votes: Dictionary, executed: int, tie: bool)
signal executed(victim: int, role: Roles.Id)
signal id_card(owner_id: int, display_name: String, house_name: String, at_home: bool)
signal id_locked

@export var match_controller: MatchController
@export var role_director: RoleDirector
@export var presence: PresenceManager
@export var life: LifeTracker
@export var relay: PositionRelay
@export var gallows: Gallows
@export var players: Node2D

# Client view.
var candidates: Array[int] = []
var my_vote := 0
var executed_log: Array = []  # [{victim, role}] - public

# Server state.
var _tally: VoteTally
var _last_phase: Phase.Id = Phase.Id.LOBBY
var _executing := 0


func _ready() -> void:
	for h in get_tree().get_nodes_in_group("houses"):
		h.door_used.connect(_on_door)
	if multiplayer.is_server():
		match_controller.phase_changed.connect(_on_phase_changed)


#region Client API

func request_cast(target: int) -> void:
	if multiplayer.is_server():
		server_cast(multiplayer.get_unique_id(), target)
	else:
		_rpc_cast.rpc_id(1, target)


func request_visit(owner_id: int) -> void:
	if multiplayer.is_server():
		server_visit(multiplayer.get_unique_id(), owner_id)
	else:
		_rpc_visit.rpc_id(1, owner_id)


func _on_door(house: House) -> void:
	var p := match_controller.phase
	if p != Phase.Id.DAY and p != Phase.Id.VOTING and p != Phase.Id.MORNING:
		return
	var owner_id := presence.owner_of(house)
	if owner_id != 0 and owner_id != multiplayer.get_unique_id():
		request_visit(owner_id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_cast(target: int) -> void:
	if multiplayer.is_server():
		server_cast(multiplayer.get_remote_sender_id(), target)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_visit(owner_id: int) -> void:
	if multiplayer.is_server():
		server_visit(multiplayer.get_remote_sender_id(), owner_id)

#endregion

## Server: a participant disconnected.
func player_left(peer: int) -> void:
	if _tally:
		_tally.remove_player(peer)
	if _executing == peer:
		_executing = 0
		relay.set_locked(peer, false)


func remap_peer(old_peer: int, new_peer: int) -> void:
	if _tally:
		_tally.remap_player(old_peer, new_peer)
	if _executing == old_peer:
		_executing = new_peer
	for entry in executed_log:
		if int(entry.get("victim", 0)) == old_peer:
			entry["victim"] = new_peer
	var i := candidates.find(old_peer)
	if i >= 0:
		candidates[i] = new_peer
	if my_vote == old_peer:
		my_vote = new_peer


func sync_to(peer_id: int) -> void:
	if match_controller.phase == Phase.Id.VOTING and _tally:
		_voting_open_rpc.rpc_id(peer_id, _tally.targets)
		_vote_acked_rpc.rpc_id(peer_id, _tally.vote_of(peer_id))


#region Server: voting

func _alive_ids() -> Array:
	var out: Array = []
	for id in match_controller.get_player_ids():
		if life.is_alive(id):
			out.append(id)
	return out


## target 0 clears the vote. Only living players vote, only for living others, only in Voting.
func server_cast(voter: int, target: int) -> bool:
	if _tally == null or match_controller.phase != Phase.Id.VOTING:
		return false
	var ok := _tally.clear(voter) if target == 0 else _tally.cast(voter, target)
	if ok:
		_send_to(voter, _vote_acked_rpc, _tally.vote_of(voter))
	return ok


func _on_phase_changed(new_phase: Phase.Id) -> void:
	var old := _last_phase
	_last_phase = new_phase
	if new_phase == Phase.Id.VOTING:
		var alive := _alive_ids()
		_tally = VoteTally.new(alive, alive)
		for id in match_controller.get_player_ids():
			if not BotPeers.is_bot(id):
				_send_to(id, _voting_open_rpc, alive)
	elif old == Phase.Id.VOTING:
		_close_voting()
	if new_phase != Phase.Id.EXECUTION and _executing != 0:
		_finish_execution(_executing)  # phase cut short: carry the sentence out now
	if new_phase == Phase.Id.LOBBY:
		_tally = null


func _close_voting() -> void:
	if _tally == null:
		return
	var res := _tally.result()
	ballot_closed.emit(_tally.snapshot(), res.executed, res.tie)
	_tally = null
	for id in match_controller.get_player_ids():
		if id == multiplayer.get_unique_id():
			_tally_rpc(res.counts, res.executed, res.tie)
		elif not BotPeers.is_bot(id):
			_tally_rpc.rpc_id(id, res.counts, res.executed, res.tie)
	if res.executed != 0:
		_run_execution(res.executed)

#endregion

#region Server: gallows

func _run_execution(victim: int) -> void:
	_executing = victim
	var s := match_controller.settings
	var delay := s.scaled(s.execution_reveal_delay)
	presence.teleport_outside(victim, gallows.victim_position())
	relay.set_locked(victim, true)
	_fx_everywhere(victim, true)
	await get_tree().create_timer(delay * 0.5).timeout
	if _executing != victim:
		return
	if BotPeers.is_online():
		_drop.rpc()
	gallows.play_drop()
	await get_tree().create_timer(delay * 0.5).timeout
	if _executing == victim:
		_finish_execution(victim)


func _finish_execution(victim: int) -> void:
	_executing = 0
	var role := role_director.role_of(victim)
	life.force_dead(victim)
	relay.set_locked(victim, false)
	_fx_everywhere(victim, false)
	life.to_ghost(victim)
	presence.release_ghost(victim)
	for id in match_controller.get_player_ids():
		if id == multiplayer.get_unique_id():
			_reveal(victim, role)
		elif not BotPeers.is_bot(id):
			_reveal.rpc_id(id, victim, role)


func _fx_everywhere(victim: int, frozen: bool) -> void:
	if BotPeers.is_online():
		_fx.rpc(victim, frozen)
	_fx_local(victim, frozen)

#endregion

#region Server: house visits

## Daytime visit: shows the owner's public ID card (name and house only - never a role).
## Returns "card", "locked" or "" (rejected).
func server_visit(visitor: int, owner_id: int) -> String:
	var p := match_controller.phase
	if p != Phase.Id.DAY and p != Phase.Id.VOTING and p != Phase.Id.MORNING:
		return ""
	if not life.is_alive(visitor) or visitor == owner_id \
			or presence.state_of(visitor) != PresenceRules.State.OUTSIDE:
		return ""
	var house := presence.home_of(owner_id)
	if house == null or not match_controller.get_player_ids().has(owner_id) \
			or not presence.is_near(visitor, house.entrance_position()):
		return ""
	if p == Phase.Id.MORNING:  # IDs are locked while the Town is still waking up
		if visitor == multiplayer.get_unique_id():
			id_locked.emit()
		elif not BotPeers.is_bot(visitor):
			_id_locked_rpc.rpc_id(visitor)
		return "locked"
	var at_home := presence.state_of(owner_id) == PresenceRules.State.HOME
	var nm := PlayerNames.of(owner_id)
	if visitor == multiplayer.get_unique_id():
		id_card.emit(owner_id, nm, str(house.name), at_home)
	elif not BotPeers.is_bot(visitor):
		_id_card_rpc.rpc_id(visitor, owner_id, nm, str(house.name), at_home)
	return "card"

#endregion

#region Delivery

func _send_to(peer: int, remote: Callable, value: Variant) -> void:
	if peer == multiplayer.get_unique_id():
		remote.call(value)
	elif not BotPeers.is_bot(peer):
		remote.rpc_id(peer, value)


@rpc("authority", "call_remote", "reliable")
func _voting_open_rpc(alive: Array) -> void:
	candidates.clear()
	for id in alive:
		candidates.append(int(id))
	my_vote = 0
	voting_opened.emit(alive)


@rpc("authority", "call_remote", "reliable")
func _vote_acked_rpc(target: int) -> void:
	my_vote = target
	vote_acked.emit(target)


@rpc("authority", "call_remote", "reliable")
func _tally_rpc(counts: Dictionary, executed_id: int, tie: bool) -> void:
	tally_published.emit(counts, executed_id, tie)


@rpc("authority", "call_remote", "reliable")
func _drop() -> void:
	gallows.play_drop()


@rpc("authority", "call_remote", "reliable")
func _reveal(victim: int, role: int) -> void:
	executed_log.append({"victim": victim, "role": role, "day": match_controller.day_number})
	executed.emit(victim, role as Roles.Id)


@rpc("authority", "call_remote", "reliable")
func _fx(victim: int, frozen: bool) -> void:
	_fx_local(victim, frozen)


func _fx_local(victim: int, frozen: bool) -> void:
	var p := players.get_node_or_null(str(victim)) as Player
	if p:
		p.set_attack_fx(false, false, frozen)


@rpc("authority", "call_remote", "reliable")
func _id_card_rpc(owner_id: int, nm: String, house_name: String, at_home: bool) -> void:
	id_card.emit(owner_id, nm, house_name, at_home)


@rpc("authority", "call_remote", "reliable")
func _id_locked_rpc() -> void:
	id_locked.emit()

#endregion
