extends SceneTree
## 3 instances: server + 2 clients.  ... --script res://tests/m5_net.gd -- server|client
var failed := false
var _last_role := -1
var _hidden_ok := true
var _roles_leaked := false

func _initialize() -> void:
	_run.call_deferred()
func _check(name: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", name])
	failed = failed or not ok
func _wait(cond: Callable, secs: float = 20.0) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call(): return true
		await create_timer(0.1).timeout
		t += 0.1
	return false
func _s(n: String) -> Node:
	return current_scene.get_node_or_null(n) if current_scene else null

func _run() -> void:
	var net := root.get_node("Net")
	if OS.get_cmdline_user_args()[0] == "server":
		await _server(net)
	else:
		await _client(net)
	quit(1 if failed else 0)

func _server(net: Node) -> void:
	net.host()
	await _wait(func(): return root.multiplayer.get_peers().size() == 2, 30)
	net.start_match()
	await _wait(func(): return _s("Players") != null and _s("Players").get_child_count() == 3)
	var mc: MatchController = _s("MatchController")
	var rd: RoleDirector = _s("RoleDirector")
	var pm: PresenceManager = _s("PresenceManager")
	var chat: MafiaChat = _s("MafiaChat")
	mc.settings.min_players = 3
	_check("too few players is rejected (min 6)", (func(): mc.settings.min_players = 6; var r := mc.start_match(); mc.settings.min_players = 3; return not r).call())
	mc.start_failed.connect(func(r): print("start_failed: ", r))
	_check("match starts with 3 players", mc.start_match())
	var peers := root.multiplayer.get_peers()
	var det: int = peers[0]
	var cit: int = peers[1]
	rd._roles = {1: Roles.Id.MAFIA, det: Roles.Id.DETECTIVE, cit: Roles.Id.CITIZEN}  # test override
	rd.sync_to(det); rd.sync_to(cit)
	await create_timer(1.0).timeout
	_check("everyone starts the match at home", pm.state_of(1) == 1 and pm.state_of(det) == 1 and pm.state_of(cit) == 1)
	_check("each player has a house", pm.home_of(1) != null and pm.home_of(det) != pm.home_of(cit))
	_check("remote player is hidden indoors", not _s("Players").get_node(str(cit)).visible)
	_check("citizen may leave home by day", pm.server_request_exit(cit) and pm.state_of(cit) == 0)
	_check("exit when already outside rejected", not pm.server_request_exit(cit))
	var m: MatchStateMachine = mc._machine
	m.transition(Phase.Id.VOTING); m.transition(Phase.Id.EXECUTION); m.transition(Phase.Id.MAFIA)
	await create_timer(0.5).timeout
	_check("night: outside citizen forced home", pm.state_of(cit) == 1)
	_check("night: citizen cannot leave", not pm.server_request_exit(cit))
	_check("mafia phase: detective cannot leave", not pm.server_request_exit(det))
	_check("mafia starts the night inside the hideout", pm.state_of(1) == PresenceRules.State.HIDEOUT and (_s("Players").get_node("1") as Player).global_position == _s("Hideout").inside_position())
	var mafia_panel := _s("MafiaChatPanel")
	_check("hideout opens with instructions and an exit button", mafia_panel.visible and mafia_panel.get_node("Panel/VBox/Instructions").text.contains("Set a target") and mafia_panel.get_node("Panel/VBox/LeaveButton").visible)
	_check("hideout panel suppresses the interaction prompt", not _s("InteractionPrompt/Pill").visible)
	mafia_panel.get_node("Panel/VBox/LeaveButton").pressed.emit()
	_check("hideout exit button lets Mafia leave", pm.state_of(1) == PresenceRules.State.OUTSIDE)
	var me: Player = _s("Players").get_node("1")
	me.global_position = _s("Hideout").entrance_position() + Vector2(0, 150)
	_check("hideout too far rejected", not pm.server_request_enter_hideout(1))
	me.global_position = _s("Hideout").entrance_position() + Vector2(0, 20)
	_check("chat rejected outside hideout", not chat._server_submit(1, "hi"))
	_check("mafia enters hideout", pm.server_request_enter_hideout(1) and pm.state_of(1) == 2)
	_check("mafia chat relayed", chat._server_submit(1, "psst"))
	_check("non-mafia chat rejected", not chat._server_submit(cit, "hello") and not chat._server_submit(det, "hello"))
	_check("detective cannot enter hideout", not pm.server_request_enter_hideout(det))
	m.transition(Phase.Id.DETECTIVE)
	await create_timer(0.5).timeout
	_check("detective phase: mafia thrown out of hideout to home", pm.state_of(1) == 1)
	_check("detective phase: needs a tool before leaving", not pm.server_request_exit(det))
	_s("DetectiveOps").server_choose(det, DetectiveTool.Id.BRIEFCASE)
	_check("detective phase: detective may leave with a tool", pm.server_request_exit(det))
	_check("detective phase: mafia may not leave", not pm.server_request_exit(1))
	_check("server view: citizen learns no teammates", rd.view_for(cit).teammates.is_empty())
	await create_timer(1.5).timeout

func _client(net: Node) -> void:
	net.join("127.0.0.1")
	net.server_disconnected.connect(_finish)
	while true:
		var rd: RoleDirector = _s("RoleDirector")
		if rd:
			_last_role = rd.my_role
			_roles_leaked = _roles_leaked or not rd._roles.is_empty()
		await create_timer(0.1).timeout

func _finish() -> void:
	_check("client knows its own role (%s)" % Roles.label(_last_role), _last_role == Roles.Id.DETECTIVE or _last_role == Roles.Id.CITIZEN)
	_check("client holds no role table", not _roles_leaked)
	quit(1 if failed else 0)
