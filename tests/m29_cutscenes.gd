extends SceneTree
## Local cinematic presentation and the separate character-shadow removal.

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	_failed = _failed or not ok


func _run() -> void:
	var player := (load("res://scenes/player/Player.tscn") as PackedScene).instantiate()
	_check(player.get_node_or_null("Shadow") == null, "character ground shadow is removed")
	player.free()
	var town := (load("res://scenes/town/Town.tscn") as PackedScene).instantiate()
	root.add_child(town)
	current_scene = town
	await process_frame
	var cinema = town._cutscenes
	var playable := true
	for kind in ["nightfall", "dawn", "attack", "investigation", "shot", "doctor", "ballot", "verdict", "game_over"]:
		playable = playable and load(cinema.VIDEOS[kind]) is VideoStream
	_check(playable, "all nine video edits load as Godot video streams")
	cinema.show_event("nightfall", "NIGHT FALLS", "The city closes its doors.")
	_check(cinema.current_event == "nightfall" and cinema._screen.visible, "nightfall cutscene opens")
	var has_video := ResourceLoader.exists("res://assets/videos/cutscenes/nightfall.ogv")
	_check(cinema._still.texture != null and cinema._video.visible == has_video, "nightfall uses video when imported, otherwise painted frame")
	cinema._skip.pressed.emit()
	_check(cinema.current_event == "" and not cinema._screen.visible, "cutscene can be skipped")
	var settings = Services.settings()
	var old_reduced: bool = settings.reduced_motion
	settings.reduced_motion = true
	cinema.show_event("dawn", "DAYBREAK", "The city waits for news.")
	_check(cinema._still.visible and not cinema._video.visible, "reduced motion uses the painted frame even with video installed")
	cinema._skip.pressed.emit()
	settings.reduced_motion = old_reduced
	town.get_node("DetectiveOps").investigation_result.emit(1, Roles.Id.MAFIA)
	_check(cinema.current_event == "investigation" and cinema._detail.text.contains("Mafia"), "private Detective result reaches the local cutscene")
	town.get_node("WinJudge").game_over.emit(WinRules.Winner.TOWN, {1: Roles.Id.CITIZEN, 2: Roles.Id.MAFIA, 3: Roles.Id.DETECTIVE})
	_check(cinema.current_event == "credits" and cinema._screen.visible, "final credits supersede a private cutscene")
	_check(cinema._video.visible and cinema._video.stream is VideoStream, "Flow ending video plays behind the credits")
	_check(cinema._credits_winner.text == WinRules.label(WinRules.Winner.TOWN).to_upper(), "winner is rendered as live credits text")
	var visible_roles := 0
	for row in cinema._credit_row_nodes:
		visible_roles += int(row.visible)
	_check(visible_roles == 3, "final roles are rendered in the credits roll")
	cinema._skip.pressed.emit()
	_check(cinema.current_event == "", "credits can be skipped to results")
	await process_frame
	_check(town.get_node("GameOverPanel/Root").visible, "skipping credits reveals the interactive result panel")
	current_scene = null
	town.queue_free()
	await process_frame
	quit(1 if _failed else 0)
