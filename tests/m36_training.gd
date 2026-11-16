extends SceneTree
## Guided training uses normal bot rules, guarantees the chosen role, and stays local.

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", label])
	failed = failed or not ok


func _run() -> void:
	var net := root.get_node("Net")
	var roles_to_try: Array[Roles.Id] = [Roles.Id.CITIZEN, Roles.Id.MAFIA, Roles.Id.DETECTIVE, Roles.Id.DOCTOR]
	for role in roles_to_try:
		var selector: Control = load("res://scenes/menu/TrainingSelect.tscn").instantiate()
		root.add_child(selector)
		current_scene = selector
		await process_frame
		selector._choose(role)
		_check("training role choice %s" % Roles.label(role), selector._selected == role and selector._description.text != "")
		selector._start()
		await scene_changed
		await create_timer(0.4).timeout
		var town := current_scene
		var director: RoleDirector = town.get_node("RoleDirector")
		var guide := town.get_node_or_null("PhaseHud/Root/TrainingGuide")
		_check("chosen %s role starts in a bot match" % Roles.label(role), net.singleplayer_active and net.bot_ids.size() == 5 and director.my_role == role)
		_check("guide follows real %s role" % Roles.label(role), guide != null and guide._roles == director and guide._hint.text != "")
		var match_controller: MatchController = town.get_node("MatchController")
		match_controller.phase = Phase.Id.MORNING
		guide._update()
		if role != Roles.Id.CITIZEN:
			_check("%s lesson waits for a confirmed night action" % Roles.label(role), not guide._lesson_complete())
			guide._night_action_done = true
			guide._update()
			_check("%s lesson completes after the action" % Roles.label(role), guide._lesson_complete())
		else:
			_check("Citizen lesson completes by surviving the night", guide._lesson_complete())
		match_controller.phase = Phase.Id.DAY
		guide._update()
		_check("finished %s lesson remains available after morning" % Roles.label(role), guide._lesson_complete())
		net.close()
		town.queue_free()
		await process_frame
	current_scene = null
	quit(1 if failed else 0)
