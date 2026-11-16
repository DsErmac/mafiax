extends SceneTree
## 3 instances: server (the Detective) + 2 clients (Mafia, Citizen).
var failed := false
var _got_private := []     # client: any detective-only or witness message received
var _states := {}
var _wired := false
var _role := -1
var _results: Array = []
var _fail_text: Array = []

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
		quit(1 if failed else 0)
	else:
		await _client(net)

func _server(net: Node) -> void:
	net.host()
	await _wait(func(): return root.multiplayer.get_peers().size() == 2, 30)
	net.start_match()
	await _wait(func(): return _s("Players") != null and _s("Players").get_child_count() == 3, 45)
	var mc: MatchController = _s("MatchController")
	var rd: RoleDirector = _s("RoleDirector")
	var pm: PresenceManager = _s("PresenceManager")
	var life: LifeTracker = _s("LifeTracker")
	var mops: MafiaOps = _s("MafiaOps")
	var dops: DetectiveOps = _s("DetectiveOps")
	mc.settings.min_players = 3
	mc.settings.dying_duration = 2.0
	_check("match starts with 3 players", mc.start_match())
	var peers := root.multiplayer.get_peers()
	var maf: int = peers[0]
	var cit: int = peers[1]
	rd._roles = {1: Roles.Id.DETECTIVE, maf: Roles.Id.MAFIA, cit: Roles.Id.CITIZEN}  # test override
	rd._receive_role(Roles.Id.DETECTIVE, [])
	rd.sync_to(maf); rd.sync_to(cit)
	var hud := _s("PhaseHud")
	var results: Array = []
	dops.investigation_result.connect(func(t, r): results.append([t, r]))
	var failures: Array = []
	dops.action_failed.connect(func(t): failures.append(t))
	await create_timer(1.0).timeout
	var m: MatchStateMachine = mc._machine
	var me: Player = _s("Players").get_node("1")

	var go := func(phases: Array) -> void:
		for p in phases:
			m.transition(p)
			await create_timer(0.4).timeout
	var to_door := func(target: int, dy: float = 20.0) -> void:
		me.global_position = pm.home_of(target).entrance_position() + Vector2(0, dy)
	var DAYS := [Phase.Id.VOTING, Phase.Id.EXECUTION, Phase.Id.MAFIA]
	var NEXT_NIGHT := [Phase.Id.DEATH_RESOLUTION, Phase.Id.MORNING, Phase.Id.DAY, Phase.Id.VOTING, Phase.Id.EXECUTION, Phase.Id.MAFIA, Phase.Id.DETECTIVE]

	await go.call(DAYS)
	_check("mafia phase: detective cannot choose a tool", not dops.server_choose(1, DetectiveTool.Id.BRIEFCASE))
	_check("mafia phase: detective cannot act", not dops.server_act(1, maf))
	await go.call([Phase.Id.DETECTIVE])
	_check("Detective sees choose-tool step", hud.get_node("%PhaseSub").text == "1/4 Choose a tool at home")
	_check("detective phase: mafia cannot attack", not mops.server_attack(maf))
	_check("detective phase: mafia cannot set target", not mops.server_set_target(maf, cit))
	_check("cannot leave home without a tool", not pm.server_request_exit(1))
	_check("cannot choose 'none'", not dops.server_choose(1, DetectiveTool.Id.NONE))
	_check("non-detective cannot choose", not dops.server_choose(cit, DetectiveTool.Id.BRIEFCASE))
	_check("choose briefcase", dops.server_choose(1, DetectiveTool.Id.BRIEFCASE) and dops.my_tool == DetectiveTool.Id.BRIEFCASE)
	_check("Detective sees leave-home step", hud.get_node("%PhaseSub").text == "2/4 Go outside")
	_check("tool is locked for the night", not dops.server_choose(1, DetectiveTool.Id.PISTOL))
	_check("may leave with a tool", pm.server_request_exit(1))
	_check("Detective sees visit-house step", hud.get_node("%PhaseSub").text == "3/4 Use your tool at a house")
	_check("cannot act on self / unknown / far", not dops.server_act(1, 1) and not dops.server_act(1, 999) and not dops.server_act(1, maf))
	to_door.call(maf)
	_check("briefcase: investigate the mafia", dops.server_act(1, maf))
	_check("Detective sees confirmed completion", dops.my_action_done and hud.get_node("%PhaseSub").text == "4/4 Return home and rest")
	_check("result is the TRUE role (Mafia)", results.size() == 1 and results[0] == [maf, Roles.Id.MAFIA] and dops.results[maf] == Roles.Id.MAFIA)
	to_door.call(cit)
	_check("one action per night", not dops.server_act(1, cit))

	# Night 2: the pistol.
	await go.call(NEXT_NIGHT)
	_check("sent home at death resolution, tool reset", pm.state_of(1) == PresenceRules.State.HOME and dops.my_tool == DetectiveTool.Id.NONE)
	_check("Detective step resets next night", not dops.my_action_done and hud.get_node("%PhaseSub").text == "1/4 Choose a tool at home")
	_check("choose pistol", dops.server_choose(1, DetectiveTool.Id.PISTOL))
	pm.server_request_exit(1)
	to_door.call(cit)
	_check("pistol: shoot the citizen", dops.server_act(1, cit))
	_check("victim is Dying", life.state_of(cit) == LifeState.Id.DYING)
	_check("pistol is spent", dops.pistol_used(1) and dops.my_pistol_used)
	_check("no investigation result from a shot", results.size() == 1)

	# Night 3: pistol unavailable; briefcase again (repeat investigations allowed).
	await go.call(NEXT_NIGHT)
	_check("victim is Dead (now a ghost) by now", life.state_of(cit) >= LifeState.Id.DEAD)
	_check("pistol cannot be chosen twice in a match", not dops.server_choose(1, DetectiveTool.Id.PISTOL))
	_check("choose briefcase again", dops.server_choose(1, DetectiveTool.Id.BRIEFCASE))
	pm.server_request_exit(1)
	to_door.call(cit)
	_check("no answer at a dead player's door", not dops.server_act(1, cit) and failures.size() == 1)
	to_door.call(maf)
	_check("second night investigation works", dops.server_act(1, maf) and results.size() == 2 and results[1] == [maf, Roles.Id.MAFIA])

	# Night 4: a dying detective cannot act.
	await go.call(NEXT_NIGHT)
	life.damage(1)
	_check("dying detective cannot choose or leave", not dops.server_choose(1, DetectiveTool.Id.BRIEFCASE) and not pm.server_request_exit(1))
	await create_timer(1.0).timeout

func _client(net: Node) -> void:
	net.join("127.0.0.1")
	net.server_disconnected.connect(_finish)
	while true:
		var dops: DetectiveOps = _s("DetectiveOps")
		var mops: MafiaOps = _s("MafiaOps")
		var rd: RoleDirector = _s("RoleDirector")
		var lt: LifeTracker = _s("LifeTracker")
		if dops and mops and not _wired:
			_wired = true
			dops.investigation_result.connect(func(t, r): _got_private.append("result"))
			dops.shot_fired.connect(func(t): _got_private.append("shot"))
			dops.action_failed.connect(func(t): _got_private.append("failed"))
			dops.tool_changed.connect(func(t): _got_private.append("tool"))
			_s("LifeTracker").my_state_changed.connect(func(s, _x): _states[s] = true)
			mops.noise_heard.connect(func(t): _got_private.append("noise"))
			mops.sighting.connect(func(t): _got_private.append("sighting"))
		if rd:
			_role = rd.my_role
		if lt:
			_states[lt.my_state] = true
		await create_timer(0.05).timeout

func _finish() -> void:
	_check("client got no detective info or witness messages", _got_private.is_empty())
	if _role == Roles.Id.CITIZEN:
		_check("citizen victim saw Dying then Dead", _states.has(LifeState.Id.DYING) and _states.has(LifeState.Id.DEAD))
	elif _role == Roles.Id.MAFIA:
		_check("mafia client stayed alive and uninformed", not _states.has(LifeState.Id.DYING))
	else:
		_check("client role is mafia or citizen", false)
	quit(1 if failed else 0)
