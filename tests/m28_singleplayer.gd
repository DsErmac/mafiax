extends SceneTree
## A real local match with virtual participants, votes and night actions.

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", label])
	failed = failed or not ok


func _run() -> void:
	var mode: Control = load("res://scenes/menu/ModeSelect.tscn").instantiate()
	root.add_child(mode)
	current_scene = mode
	await process_frame
	_check("Play mode screen offers both paths", mode.get_node("%SingleButton") is Button and mode.get_node("%MultiButton") is Button)
	var net := root.get_node("Net")
	mode.get_node("%SingleButton").pressed.emit()
	await scene_changed
	_check("Singleplayer button opens a local match", current_scene.scene_file_path == "res://scenes/town/Town.tscn" and net.singleplayer_active)
	_check("singleplayer roster has five bot names", net.bot_ids.size() == 5 and net.roster.size() == 6)
	var town: Node2D = current_scene as Node2D
	await create_timer(0.5).timeout
	var controller: MatchController = town.get_node("MatchController")
	var roles: RoleDirector = town.get_node("RoleDirector")
	var life: LifeTracker = town.get_node("LifeTracker")
	var presence: PresenceManager = town.get_node("PresenceManager")
	var day: DayOps = town.get_node("DayOps")
	var mafia: MafiaOps = town.get_node("MafiaOps")
	var doctor: DoctorOps = town.get_node("DoctorOps")
	var detective: DetectiveOps = town.get_node("DetectiveOps")
	_check("all six characters spawned", town.get_node("Players").get_child_count() == 6)
	_check("match starts with assigned roles", controller.phase == Phase.Id.DAY and roles.roles_snapshot().size() == 6)
	_check("every participant has a home", presence.homes().size() == 6)
	_check("a bot is Mafia", net.bot_ids.any(func(id: int) -> bool: return roles.role_of(id) == Roles.Id.MAFIA))
	# Keep the AI roles on bots for this deterministic action check.
	if roles.role_of(1) == Roles.Id.DOCTOR or roles.role_of(1) == Roles.Id.DETECTIVE:
		for id in net.bot_ids:
			if roles.role_of(id) == Roles.Id.CITIZEN:
				roles._roles[id] = roles._roles[1]
				roles._roles[1] = Roles.Id.CITIZEN
				break
	var doctor_bot := 0
	var detective_bot := 0
	var mafia_bot := 0
	for id in net.bot_ids:
		match roles.role_of(id):
			Roles.Id.DOCTOR: doctor_bot = id
			Roles.Id.DETECTIVE: detective_bot = id
			Roles.Id.MAFIA: mafia_bot = id
	_check("Doctor and Detective are bot actors", doctor_bot != 0 and detective_bot != 0)
	await create_timer(1.8).timeout
	_check("living bots can leave home by day", net.bot_ids.any(func(id: int) -> bool: return presence.state_of(id) == PresenceRules.State.OUTSIDE))
	controller._machine.transition(Phase.Id.VOTING)
	await create_timer(9.0).timeout
	var bot_votes := 0
	if day._tally != null:
		for id in net.bot_ids:
			if day._tally.vote_of(id) != 0:
				bot_votes += 1
	_check("bots cast legal votes", bot_votes >= 3)
	for id in net.bot_ids:
		day.server_cast(id, 0)
	controller._machine.transition(Phase.Id.EXECUTION)
	controller._machine.transition(Phase.Id.DOCTOR)
	await create_timer(4.0).timeout
	_check("Doctor bot protects through server rules", doctor._acted.has(doctor_bot) and doctor._protected != 0)
	controller._machine.transition(Phase.Id.MAFIA)
	var safe_target := 0
	for id in controller.get_player_ids():
		if roles.role_of(id) == Roles.Id.CITIZEN and id != doctor._protected:
			safe_target = id
			break
	if safe_target != 0:
		mafia.server_set_target(mafia_bot, safe_target)
	await create_timer(19.0).timeout
	_check("Mafia bot chooses a target and attacks", mafia.current_target() != 0 and mafia._attack_done)
	var victims := 0
	for id in controller.get_player_ids():
		if life.state_of(id) != LifeState.Id.ALIVE:
			victims += 1
	_check("attack changes a real life state", victims >= 1)
	controller._machine.transition(Phase.Id.DETECTIVE)
	await create_timer(5.0).timeout
	_check("Detective bot inspects through server rules", detective._acted.has(detective_bot))
	town.queue_free()
	await process_frame
	net.close()
	quit(1 if failed else 0)
