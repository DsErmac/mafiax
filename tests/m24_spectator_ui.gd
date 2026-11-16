extends SceneTree
## Local ghost camera only follows players for whom the server sent visibility.

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", label])
	failed = failed or not ok


func _run() -> void:
	var town: Node2D = load("res://scenes/town/Town.tscn").instantiate()
	root.add_child(town)
	var panel: Node = town.get_node("SpectatorPanel")
	var players := town.get_node("Players") as Node2D
	var me := players.get_node("1") as Player
	var match_controller := town.get_node("MatchController") as MatchController
	var life := town.get_node("LifeTracker") as LifeTracker
	town.get_node("PositionRelay").set_physics_process(false)
	_check("living player has no spectator controls", not panel.get("_panel").visible)
	match_controller.phase = Phase.Id.DAY
	match_controller.phase_changed.emit(Phase.Id.DAY)
	life._set_my_state(LifeState.Id.GHOST, 0.0)
	await process_frame
	_check("ghost controls appear", panel.get("_panel").visible and me.is_ghost)
	_check("ghost can read but cannot type town chat", not (town.get_node("DayChatPanel/Panel/VBox/Input") as LineEdit).editable)
	var visible_player := _add_player(players, 2, Vector2(140, 90), true, true, PresenceRules.State.OUTSIDE)
	_add_player(players, 3, Vector2(-140, 90), true, false, PresenceRules.State.OUTSIDE)
	_add_player(players, 4, Vector2(140, -90), false, true, PresenceRules.State.OUTSIDE)
	_add_player(players, 5, Vector2(-140, -90), true, true, PresenceRules.State.HOME)
	_check("only server-approved outdoor player is a target", panel.call("_candidate_ids") == [2])
	panel.call("_cycle", 1)
	_check("camera follows visible player", panel.get("_target_id") == 2 and me.spectating
		and root.get_camera_2d() == panel.get("_camera"))
	var start := me.global_position
	Input.action_press("move_right")
	for i in 8:
		await physics_frame
	Input.action_release("move_right")
	_check("ghost remains still while following", me.global_position.distance_to(start) < 1.0)
	panel.call("_cycle", 1)
	_check("cycle returns to free roam", panel.get("_target_id") == 0 and not me.spectating
		and root.get_camera_2d() == me.get_node("Camera2D"))
	panel.call("_cycle", -1)
	visible_player.apply_presence(PresenceRules.State.HOME, Vector2(0, 0))
	await create_timer(0.1).timeout
	_check("indoor target drops back to free roam", panel.get("_target_id") == 0
		and not me.spectating and panel.call("_candidate_ids").is_empty())
	match_controller.phase = Phase.Id.GAME_OVER
	match_controller.phase_changed.emit(Phase.Id.GAME_OVER)
	_check("controls hide at game over", not panel.get("_panel").visible)
	quit(1 if failed else 0)


func _add_player(players: Node2D, id: int, pos: Vector2, known: bool, seen: bool,
		state: PresenceRules.State) -> Player:
	var player := load("res://scenes/player/Player.tscn").instantiate() as Player
	player.name = str(id)
	player.position = pos
	players.add_child(player)
	player.visibility_known = known
	player.seen = seen
	player.apply_presence(state, pos)
	return player
