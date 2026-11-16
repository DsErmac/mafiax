extends SceneTree
## Checks the player-facing state transitions added after M30.

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failed = failed or not ok


func _run() -> void:
	var town := (load("res://scenes/town/Town.tscn") as PackedScene).instantiate()
	root.add_child(town)
	current_scene = town
	await process_frame
	var hud = town.get_node("PhaseHud")
	var roles := town.get_node("RoleDirector") as RoleDirector
	roles._receive_role(Roles.Id.MAFIA, [])
	_check(hud._role_card.visible and hud._role_toggle.visible, "role card starts visible with a toggle")
	hud._role_toggle.pressed.emit()
	_check(not hud._role_card.visible and hud._role_toggle.text == "SHOW ROLE", "role card can be hidden")
	hud._role_toggle.pressed.emit()
	_check(hud._role_card.visible, "role card can be shown again")
	var reveal := hud.get_node_or_null("RoleReveal")
	if reveal:
		reveal.queue_free()
	var day := town.get_node("DayOps") as DayOps
	day._voting_open_rpc([1, 2, 3])
	var voting = town.get_node("VotingPanel")
	var no_focus := true
	for button in voting._buttons.values():
		no_focus = no_focus and button.focus_mode == Control.FOCUS_NONE
	_check(no_focus and voting._clear.focus_mode == Control.FOCUS_NONE, "vote options leave arrow keys for movement")
	var cinema = town._cutscenes
	_check(load(cinema.VIDEOS["attack"]) is VideoStream and load(cinema.VIDEOS["morning_report"]) is VideoStream \
		and load(cinema.VIDEOS["tie"]) is VideoStream, "new cutscene edits import as video")
	_check(load(cinema.VIDEOS["hideout"]) is VideoStream, "Flow hideout edit imports as video")
	_check(cinema.STILLS["hideout"] == "res://assets/ui/bg_mafia_hideout.png",
		"hideout arrival has matching reduced-motion still")
	var local_player := town.get_node("Players/1") as Player
	var home := town.get_node("HouseAlice") as House
	if local_player and home:
		home.set_owner_name("Nora")
		town._presence._homes[2] = home
		local_player._nearby = [home.get_node("Entrance")]
		local_player.presence = PresenceRules.State.OUTSIDE
		var seen := [""]
		local_player.prompt_changed.connect(func(value: String) -> void: seen[0] = value)
		town._ops._target_set(2)
		_check(seen[0].contains("Attack"), "changed target door refreshes the visible prompt")
		town._presence.presence_changed.emit(1, PresenceRules.State.HIDEOUT)
		_check(home.get_node("Entrance").prompt_text.contains("Attack"),
			"Detective panel does not reset Mafia target door on presence change")
	var controller := town.get_node("MatchController") as MatchController
	controller._machine.start()
	for phase in [Phase.Id.VOTING, Phase.Id.EXECUTION, Phase.Id.DOCTOR, Phase.Id.MAFIA]:
		controller._machine.transition(phase)
	town._presence._known[1] = PresenceRules.State.HIDEOUT
	hud._refresh_room()
	_check(hud._night_room.visible and not hud._room_card.visible
		and hud._room_background.texture.resource_path == "res://assets/ui/bg_mafia_hideout.png",
		"Mafia hideout image stays visible behind the planning panel")
	town._presence._known[1] = PresenceRules.State.OUTSIDE
	hud._refresh_room()
	_check(not hud._night_room.visible, "hideout image closes when Mafia goes outside")
	var gs := root.get_node("GameSettings")
	gs.text_scale = 1.2
	gs.apply()
	var book = town.get_node("CasebookPanel")
	for i in 40:
		book._facts.append("Day 1  •  Visited Willow House: Noor's ID card; away.")
	book._refresh()
	for viewport_size in [Vector2i(1917, 1078), Vector2i(800, 600), Vector2i(640, 360)]:
		root.size = viewport_size
		gs._update_canvas_size()
		await process_frame
		book._layout()
		book.open()
		await process_frame
		await process_frame
		var visible_height := root.get_visible_rect().size.y
		_check(book._card.get_global_rect().end.y <= visible_height - 4.0
			and book._entry.get_global_rect().end.y <= visible_height - 4.0,
			"casebook frame and note row fit at %s with 120 percent text and long history" % viewport_size)
	current_scene = null
	town.queue_free()
	await process_frame
	quit(1 if failed else 0)
