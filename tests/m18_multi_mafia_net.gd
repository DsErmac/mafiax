extends SceneTree
## Six connected players: both Mafia must reach the hideout and return home together.

var failed := false
var _role := Roles.Id.UNKNOWN
var _saw_mafia_hideout := false
var _saw_other_room := false
var _saw_mafia_after := false
var _saw_choose := false
var _saw_leave := false
var _saw_attack := false
var _saw_done := false
var _is_first_mafia := false


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", label])
	failed = failed or not ok


func _wait(condition: Callable, seconds: float = 30.0) -> bool:
	var elapsed := 0.0
	while elapsed < seconds:
		if condition.call():
			return true
		await create_timer(0.1).timeout
		elapsed += 0.1
	return false


func _town_node(path: String) -> Node:
	return current_scene.get_node_or_null(path) if current_scene else null


func _run() -> void:
	var net := root.get_node("Net")
	if OS.get_cmdline_user_args()[0] == "server":
		await _server(net)
		quit(1 if failed else 0)
	else:
		await _client(net)


func _server(net: Node) -> void:
	_check("host starts", net.host() == OK)
	_check("five clients connect", await _wait(func(): return root.multiplayer.get_peers().size() == 5, 40.0))
	net.start_match()
	_check("six players enter Town", await _wait(func(): return _town_node("Players") != null and _town_node("Players").get_child_count() == 6, 40.0))
	if failed:
		return
	var mc := _town_node("MatchController") as MatchController
	var rd := _town_node("RoleDirector") as RoleDirector
	var pm := _town_node("PresenceManager") as PresenceManager
	var chat := _town_node("MafiaChat") as MafiaChat
	var ops := _town_node("MafiaOps") as MafiaOps
	_check("six-player match starts", mc.start_match())
	var mafias: Array[int] = []
	for id in mc.get_player_ids():
		if rd.role_of(id) == Roles.Id.MAFIA:
			mafias.append(id)
	_check("two Mafia are assigned", mafias.size() == 2)
	if mafias.size() != 2:
		return
	mafias.sort()
	var machine := mc._machine
	_check("reach voting", machine.transition(Phase.Id.VOTING))
	_check("reach execution", machine.transition(Phase.Id.EXECUTION))
	_check("reach Mafia night", machine.transition(Phase.Id.MAFIA))
	await create_timer(1.2).timeout
	_observe()
	var hideout_position: Vector2 = _town_node("Hideout").inside_position()
	for id in mafias:
		var player := _town_node("Players").get_node(str(id)) as Player
		_check("Mafia %d teleported into hideout" % id, pm.state_of(id) == PresenceRules.State.HIDEOUT and player.global_position == hideout_position)
	_check("both Mafia can use private chat", chat._server_submit(mafias[0], "ready") and chat._server_submit(mafias[1], "ready"))
	var victim := 0
	for id in mc.get_player_ids():
		if not mafias.has(id):
			victim = id
			break
	_check("Mafia choose a shared target", ops.server_set_target(mafias[0], victim))
	await create_timer(0.5).timeout
	_observe()
	_check("first Mafia leaves hideout", pm.server_request_exit(mafias[0]))
	await create_timer(0.5).timeout
	_observe()
	_check("outside Mafia cannot use hideout chat", not chat._server_submit(mafias[0], "outside"))
	_check("second Mafia stays inside", pm.state_of(mafias[1]) == PresenceRules.State.HIDEOUT)
	var first := _town_node("Players").get_node(str(mafias[0])) as Player
	first.global_position = pm.home_of(victim).entrance_position() + Vector2(0, 20)
	_check("first Mafia completes the team attack", ops.server_attack(mafias[0]))
	await create_timer(0.5).timeout
	_observe()
	first.global_position = _town_node("Hideout").entrance_position() + Vector2(0, 20)
	_check("first Mafia can re-enter", pm.server_request_enter_hideout(mafias[0]))
	_check("reach Detective night", machine.transition(Phase.Id.DETECTIVE))
	await create_timer(1.2).timeout
	_observe()
	for id in mafias:
		_check("Mafia %d returned home" % id, pm.state_of(id) == PresenceRules.State.HOME)
	_check("host received the right night view", _saw_mafia_hideout and _saw_mafia_after if rd.my_role == Roles.Id.MAFIA else _saw_other_room)
	if rd.my_role == Roles.Id.MAFIA:
		_check("host Mafia saw confirmed night steps", _saw_choose and _saw_leave and _saw_done
			and (_saw_attack if mafias[0] == 1 else true))
	await create_timer(0.5).timeout


func _client(net: Node) -> void:
	_check("client joins", net.join("127.0.0.1") == OK)
	net.server_disconnected.connect(_finish)
	while true:
		_observe()
		await create_timer(0.05).timeout


func _observe() -> void:
	var mc := _town_node("MatchController") as MatchController
	var rd := _town_node("RoleDirector") as RoleDirector
	var pm := _town_node("PresenceManager") as PresenceManager
	if mc == null or rd == null or pm == null or rd.my_role == Roles.Id.UNKNOWN:
		return
	_role = rd.my_role
	if _role == Roles.Id.MAFIA and not rd.my_teammates.is_empty():
		_is_first_mafia = root.multiplayer.get_unique_id() < int(rd.my_teammates[0])
	var state := pm.state_of_local(root.multiplayer.get_unique_id())
	var room := _town_node("PhaseHud/Root/NightRoom")
	if mc.phase == Phase.Id.MAFIA:
		if _role == Roles.Id.MAFIA:
			_saw_mafia_hideout = _saw_mafia_hideout or (state == PresenceRules.State.HIDEOUT
				and _town_node("MafiaChatPanel").visible and room.visible
				and not room.get_node("Card").visible
				and room.get_node("Background").texture.resource_path == "res://assets/ui/bg_mafia_hideout.png")
			var text_now: String = _town_node("PhaseHud").get_node("%PhaseSub").text
			_saw_choose = _saw_choose or text_now == "1/4 Choose a team target"
			_saw_leave = _saw_leave or text_now == "2/4 Leave the hideout"
			_saw_attack = _saw_attack or text_now.begins_with("3/4 Attack ")
			_saw_done = _saw_done or text_now.begins_with("4/4 ")
		else:
			_saw_other_room = _saw_other_room or (state == PresenceRules.State.HOME and room.visible and not _town_node("MafiaChatPanel").visible)
	elif mc.phase == Phase.Id.DETECTIVE and _role == Roles.Id.MAFIA:
		_saw_mafia_after = _saw_mafia_after or (state == PresenceRules.State.HOME and room.visible and room.get_node("Card/VBox/Header/Title").text == "Your night is over")


func _finish() -> void:
	_check("client received a role", _role != Roles.Id.UNKNOWN)
	if _role == Roles.Id.MAFIA:
		_check("Mafia saw hideout then post-task room", _saw_mafia_hideout and _saw_mafia_after)
		_check("Mafia saw confirmed night steps", _saw_choose and _saw_leave and _saw_done
			and (_saw_attack if _is_first_mafia else true))
	else:
		_check("non-Mafia saw their night room", _saw_other_room)
	quit(1 if failed else 0)
