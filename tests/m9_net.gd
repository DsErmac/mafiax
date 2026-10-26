extends SceneTree
## 3 instances: server (Mafia, dies) + Detective client (survives) + Citizen client (dies).
var failed := false
var _states := {}
var _reports: Array = []
var _report_phase := -1
var _locked_in := 0
var _early_report := false
var _wired := false
var _role := -1
var _my_id := 0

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
	var lw: LastWords = _s("LastWords")
	var rep: MorningReport = _s("MorningReport")
	var relay: PositionRelay = _s("PositionRelay")
	var day: DayOps = _s("DayOps")
	var chat: PublicChat = _s("PublicChat")
	var mops: MafiaOps = _s("MafiaOps")
	mc.settings.min_players = 3
	mc.settings.dying_duration = 8.0
	_check("match starts with 3 players", mc.start_match())
	var peers := root.multiplayer.get_peers()
	var det: int = peers[0]
	var cit: int = peers[1]
	rd._roles = {1: Roles.Id.MAFIA, det: Roles.Id.DETECTIVE, cit: Roles.Id.CITIZEN}  # test override
	rd.sync_to(det); rd.sync_to(cit)
	var reports: Array = []
	rep.report_received.connect(func(e): reports.append(e))
	await create_timer(1.0).timeout
	var m: MatchStateMachine = mc._machine
	var go := func(phases: Array) -> void:
		for p in phases:
			m.transition(p)
			await create_timer(0.4).timeout
	await go.call([Phase.Id.VOTING, Phase.Id.EXECUTION, Phase.Id.MAFIA])

	# Two attacks in one night (Mafia vs Detective pistol-style): both pending at once.
	_check("two simultaneous victims enter Dying", life.damage(cit) and life.damage(1) and life.state_of(cit) == LifeState.Id.DYING and life.state_of(1) == LifeState.Id.DYING)
	_check("dying host gives last words", lw.server_submit(1, "Revenge"))
	_check("host's sentence is locked", not lw.server_submit(1, "Never mind") and lw.sentence_of(1) == "Revenge")
	_check("alive detective cannot give last words", not lw.server_submit(det, "I am fine"))
	_check("citizen's sentence arrives", await _wait(func(): return lw.sentence_of(cit) != "", 8))
	await create_timer(1.0).timeout
	_check("citizen's later edit was rejected", lw.sentence_of(cit) == "It was dark")
	_check("dying players cannot leave home", not pm.server_request_exit(cit) and not pm.server_request_exit(1))
	_check("nothing is announced before the morning", reports.is_empty())

	await go.call([Phase.Id.DETECTIVE, Phase.Id.DEATH_RESOLUTION])
	_check("pending deaths resolve together", life.state_of(cit) == LifeState.Id.DEAD and life.state_of(1) == LifeState.Id.DEAD)
	_check("no last words after death", not lw.server_submit(1, "late"))
	_check("still no announcement during the night", reports.is_empty())

	await go.call([Phase.Id.MORNING])
	_check("morning report lists both victims with their words, in order", reports.size() == 1 and reports[0] == [{"id": cit, "sentence": "It was dark"}, {"id": 1, "sentence": "Revenge"}])
	_check("report holds no roles", reports[0][0].keys() == ["id", "sentence"])
	_check("sentences are consumed", lw.sentence_of(cit) == "" and lw.sentence_of(1) == "")
	_check("the night's dead became ghosts, outdoors", life.state_of(cit) == LifeState.Id.GHOST and life.state_of(1) == LifeState.Id.GHOST and pm.state_of(cit) == PresenceRules.State.OUTSIDE and pm.state_of(1) == PresenceRules.State.OUTSIDE)

	# Ghost restrictions
	_check("ghosts cannot enter houses or hideout", not pm.server_request_enter_home(1) and not pm.server_request_enter_hideout(1))
	_check("ghosts cannot speak to the town", not chat.server_submit(1, "boo") and not chat.server_submit(cit, "boo"))
	_check("living still can", chat.server_submit(det, "good morning"))
	_check("ghosts cannot use mafia powers", not mops.server_set_target(1, det) and not mops.server_attack(1))
	pm.server_request_exit(det)
	await create_timer(0.3).timeout
	_check("living cannot see ghosts", not relay.can_observer_see(det, 1) and not relay.can_observer_see(det, cit))
	_check("ghosts see each other and the living outdoors", relay.can_observer_see(cit, 1) and relay.can_observer_see(1, cit) and relay.can_observer_see(cit, det))
	var cp := (_s("Players").get_node(str(cit)) as Node2D).global_position
	_check("ghost can move; teleporting is rejected", relay._server_accept(cit, cp + Vector2(10, 0)) and not relay._server_accept(cit, cp + Vector2(600, 0)))
	await go.call([Phase.Id.DAY, Phase.Id.VOTING])
	_check("ghosts are not on the ballot", day.candidates == [det])
	_check("ghosts cannot vote or visit", not day.server_cast(1, det) and not day.server_cast(cit, det) and day.server_visit(cit, det) == "")
	await create_timer(1.5).timeout

func _client(net: Node) -> void:
	net.join("127.0.0.1")
	net.server_disconnected.connect(_finish)
	while true:
		var lw: LastWords = _s("LastWords")
		var lt: LifeTracker = _s("LifeTracker")
		var rep: MorningReport = _s("MorningReport")
		var mc: MatchController = _s("MatchController")
		var rd: RoleDirector = _s("RoleDirector")
		if lw and lt and rep and not _wired:
			_wired = true
			lt.my_state_changed.connect(func(s, _x): _on_state(s, lw))
			lw.locked_in.connect(func(_t): _locked_in += 1)
			rep.report_received.connect(func(e): _reports.append(e); _report_phase = mc.phase)
		if rep and mc and not rep.reports.is_empty() and mc.phase != Phase.Id.MORNING and mc.phase != Phase.Id.DAY and mc.phase != Phase.Id.VOTING:
			_early_report = true
		if rd:
			_role = rd.my_role
		if root.multiplayer.get_unique_id() > 1:
			_my_id = root.multiplayer.get_unique_id()
		await create_timer(0.05).timeout

func _on_state(s: int, lw: LastWords) -> void:
	_states[s] = true
	if s == LifeState.Id.DYING:
		lw.submit("It was dark")
		await create_timer(0.3).timeout
		lw.submit("changed my mind")

func _finish() -> void:
	_check("client got exactly one report, in the morning", _reports.size() == 1 and _report_phase == Phase.Id.MORNING and not _early_report)
	_check("report text matches", _reports.size() == 1 and _reports[0].map(func(e): return e.sentence) == ["It was dark", "Revenge"])
	if _role == Roles.Id.CITIZEN:
		_check("victim: Dying -> Dead -> Ghost", _states.has(LifeState.Id.DYING) and _states.has(LifeState.Id.DEAD) and _states.has(LifeState.Id.GHOST))
		_check("victim's second sentence was refused", _locked_in == 1)
	elif _role == Roles.Id.DETECTIVE:
		_check("survivor never changed state", _states.keys() == [LifeState.Id.ALIVE] or _states.is_empty())
		var ps := _s("Players")
		var others_hidden := true
		if ps:
			for p in ps.get_children():
				if p.name != str(_my_id) and p.visible:
					others_hidden = false
		_check("survivor sees no ghosts", others_hidden)
	else:
		_check("client role is detective or citizen", false)
	quit(1 if failed else 0)
