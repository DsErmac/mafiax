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


func _ready() -> void:
	if multiplayer.is_server():
		match_controller.set_win_check(func() -> bool: return evaluate() != WinRules.Winner.NONE)
		match_controller.phase_changed.connect(_on_phase_changed)


## Server only.
func evaluate() -> WinRules.Winner:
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


func _on_phase_changed(new_phase: Phase.Id) -> void:
	if new_phase != Phase.Id.GAME_OVER:
		return
	var w := evaluate()
	var roles := role_director.roles_snapshot()
	for id in match_controller.get_player_ids():
		if id == multiplayer.get_unique_id():
			_game_over_rpc(w, roles)
		else:
			_game_over_rpc.rpc_id(id, w, roles)


@rpc("authority", "call_remote", "reliable")
func _game_over_rpc(w: int, roles: Dictionary) -> void:
	winner = w as WinRules.Winner
	revealed_roles = roles
	game_over.emit(winner, roles)
