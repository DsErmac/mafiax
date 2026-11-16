class_name WinJudge
extends Node
## Server-side victory checks and the game-over reveal. The machine asks `evaluate()` when
## Execution and Death Resolution end; disconnects are checked immediately.
## Roles stay secret until the match is over, then everyone receives the full list.

signal game_over(winner: WinRules.Winner, roles: Dictionary)

@export var match_controller: MatchController
@export var role_director: RoleDirector
@export var life: LifeTracker

var winner: WinRules.Winner = WinRules.Winner.NONE  # client + server, valid after game_over
var revealed_roles: Dictionary = {}  # empty until the match ends
var replay_events: Array = []  # server log; delivered to clients only at Game Over
var _jester_won := false  # server: a Jester was executed by the Town


func _ready() -> void:
	if multiplayer.is_server():
		match_controller.set_win_check(func() -> bool: return evaluate() != WinRules.Winner.NONE)
		match_controller.phase_changed.connect(_on_phase_changed)
		var day := get_node_or_null("../DayOps") as DayOps
		if day:
			day.executed.connect(func(_v: int, role: Roles.Id) -> void:
				if role == Roles.Id.JESTER:
					_jester_won = true)
			day.ballot_closed.connect(func(votes: Dictionary, executed: int, tie: bool) -> void:
				_record("ballot", {"votes": votes, "executed": executed, "tie": tie}))
		var doctor := get_node_or_null("../DoctorOps") as DoctorOps
		if doctor:
			doctor.care_recorded.connect(func(actor: int, target: int) -> void:
				_record("care", {"actor": actor, "target": target}))
		var mafia := get_node_or_null("../MafiaOps") as MafiaOps
		if mafia:
			mafia.strike_recorded.connect(func(actor: int, target: int, blocked: bool) -> void:
				_record("strike", {"actor": actor, "target": target, "blocked": blocked}))
		var detective := get_node_or_null("../DetectiveOps") as DetectiveOps
		if detective:
			detective.action_recorded.connect(func(actor: int, target: int, tool: DetectiveTool.Id) -> void:
				_record("inspect" if tool == DetectiveTool.Id.BRIEFCASE else "shot", {"actor": actor, "target": target}))


func _record(kind: String, detail: Dictionary) -> void:
	var event := detail.duplicate(true)
	event["kind"] = kind
	event["day"] = match_controller.day_number
	replay_events.append(event)


## Server only.
func evaluate() -> WinRules.Winner:
	var net := Services.node("Net")
	if net != null and net.training_role != Roles.Id.UNKNOWN and match_controller.day_number <= 1:
		return WinRules.Winner.NONE  # A lesson always reaches its first morning.
	if _jester_won:
		return WinRules.Winner.JESTER
	var connected := match_controller.get_player_ids()
	var roles := {}
	var alive: Array = []
	for id in role_director.roles_snapshot():
		if connected.has(id):
			roles[id] = role_director.role_of(id)
			if life.is_alive(id):
				alive.append(id)
	return WinRules.evaluate(roles, alive)


## Server: call after removing the peer from the player list.
func player_left(_peer_id: int) -> void:
	var p := match_controller.phase
	if p == Phase.Id.LOBBY or p == Phase.Id.GAME_OVER:
		return
	var participants := 0
	for id in role_director.roles_snapshot():
		if match_controller.get_player_ids().has(id):
			participants += 1
	if participants < 2 or evaluate() != WinRules.Winner.NONE:
		match_controller.abort_match()


## A spectator arriving after Game Over may see the already-public final record.
func sync_to(peer_id: int) -> void:
	if multiplayer.is_server() and match_controller.phase == Phase.Id.GAME_OVER and not revealed_roles.is_empty():
		_game_over_rpc.rpc_id(peer_id, winner, revealed_roles, replay_events)


func remap_peer(old_peer: int, new_peer: int) -> void:
	if revealed_roles.has(old_peer):
		revealed_roles[new_peer] = revealed_roles[old_peer]
		revealed_roles.erase(old_peer)
	for event in replay_events:
		for key in ["actor", "target", "victim", "executed"]:
			if int(event.get(key, 0)) == old_peer:
				event[key] = new_peer
		if event.get("votes") is Dictionary:
			var votes: Dictionary = event.votes
			var remapped := {}
			for voter in votes:
				var next_voter := new_peer if int(voter) == old_peer else int(voter)
				var target := int(votes[voter])
				remapped[next_voter] = new_peer if target == old_peer else target
			event["votes"] = remapped


func _on_phase_changed(new_phase: Phase.Id) -> void:
	if new_phase == Phase.Id.LOBBY:
		_jester_won = false
		replay_events.clear()
	if new_phase != Phase.Id.GAME_OVER:
		return
	var w := evaluate()
	var roles := role_director.roles_snapshot()
	for id in match_controller.get_player_ids():
		if id == multiplayer.get_unique_id():
			_game_over_rpc(w, roles, replay_events)
		elif not BotPeers.is_bot(id):
			_game_over_rpc.rpc_id(id, w, roles, replay_events)


@rpc("authority", "call_remote", "reliable")
func _game_over_rpc(w: int, roles: Dictionary, events: Array = []) -> void:
	winner = w as WinRules.Winner
	revealed_roles = roles
	replay_events = events.duplicate(true)
	game_over.emit(winner, roles)
