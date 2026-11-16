extends SceneTree
## Full matches on natural timers (time_scale 10).  -- server|client  mafia|town
##  mafia: 3 players, a night kill gives parity -> Mafia wins.
##  town : 4 players, everyone votes for the Mafia (the host) -> Town wins.
var failed := false
var mode := ""
var _wired := false
var _my_id := 0
var _role := -1
var _early_reveal := false
var _early_replay := false
var _held_table := false
var _game_over: Array = []
var _reports: Array = []
var _role_card_seen := false
var _vote_panel_seen := false
var _vote_button_used := false
var _vote_ack_seen := false
var _end_screen_seen := false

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
	var args := OS.get_cmdline_user_args()
	mode = args[1]
	var net := root.get_node("Net")
	if args[0] == "server":
		await _server(net)
		quit(1 if failed else 0)
	else:
		await _client(net)

func _server(net: Node) -> void:
	var clients := 2 if mode == "mafia" else 3
	net.host()
	await _wait(func(): return root.multiplayer.get_peers().size() == clients, 40)
	net.start_match()
	await _wait(func(): return _s("Players") != null and _s("Players").get_child_count() == clients + 1, 45)
	var mc: MatchController = _s("MatchController")
	var rd: RoleDirector = _s("RoleDirector")
	var life: LifeTracker = _s("LifeTracker")
	var judge: WinJudge = _s("WinJudge")
	var day: DayOps = _s("DayOps")
	var chat: PublicChat = _s("PublicChat")
	var mops: MafiaOps = _s("MafiaOps")
	var dops: DetectiveOps = _s("DetectiveOps")
	var rep: MorningReport = _s("MorningReport")
	mc.settings.min_players = clients + 1
	mc.settings.time_scale = 10.0
	_check("match starts", mc.start_match())
	var peers := root.multiplayer.get_peers()
	var det: int = peers[0]
	var roles := {1: Roles.Id.MAFIA, det: Roles.Id.DETECTIVE}
	for i in range(1, peers.size()):
		roles[peers[i]] = Roles.Id.CITIZEN
	rd._roles = roles  # test override
	for p in peers: rd.sync_to(p)
	var reports: Array = []
	rep.report_received.connect(func(e): reports.append(e))
	_check("no winner while the match is running", judge.evaluate() == WinRules.Winner.NONE)
	if mode == "mafia":
		var cit: int = peers[1]
		_check("natural timers reach the night", await _wait(func(): return mc.phase == Phase.Id.MAFIA, 40))
		_check("the Mafia strikes the citizen", life.damage(cit))
		_check("natural timers reach game over", await _wait(func(): return mc.phase == Phase.Id.GAME_OVER, 40))
		_check("Mafia win by parity (1 v 1)", judge.winner == WinRules.Winner.MAFIA)
		_check("final report announces the night's victim", reports.size() == 1 and reports[0].size() == 1 and reports[0][0].id == cit)
	else:
		_check("natural timers reach game over", await _wait(func(): return mc.phase == Phase.Id.GAME_OVER, 60))
		_check("Town win after the Mafia is executed", judge.winner == WinRules.Winner.TOWN)
		_check("the executed player's role was revealed", day.executed_log.size() == 1 and day.executed_log[0].victim == 1 and day.executed_log[0].role == Roles.Id.MAFIA)
		_check("executed Mafia is a ghost", life.state_of(1) == LifeState.Id.GHOST)
	_check("game over reveals every role to everyone", judge.revealed_roles == roles)
	if mode == "town":
		_check("host case replay preserves the final ballots", judge.replay_events.any(func(e: Dictionary) -> bool: return e.get("kind") == "ballot" and not (e.get("votes", {}) as Dictionary).is_empty()))
	# nothing can happen once the match has ended
	var someone: int = peers[peers.size() - 1]
	_check("no actions after game over", not chat.server_submit(someone, "hi") and not day.server_cast(someone, 1)
		and not mops.server_set_target(1, someone) and not dops.server_choose(det, DetectiveTool.Id.BRIEFCASE)
		and day.server_visit(someone, det) == "" and not mops.server_attack(1))
	var frozen_phase := mc.phase
	# The cinematic credits lead into the interactive result after 12 seconds.
	await _wait(func(): return _s("GameOverPanel/Root") != null and _s("GameOverPanel/Root").visible, 16.0)
	_check("the match stays over", mc.phase == frozen_phase)
	_check("host end screen is visible", _s("GameOverPanel/Root").visible)

func _click_host_vote() -> void:
	var voting := _s("VotingPanel")
	if voting == null:
		return
	var button := voting._buttons.get(1) as Button
	if button:
		button.set_pressed_no_signal(true)
		button.pressed.emit()
		_vote_button_used = true

func _client(net: Node) -> void:
	net.join("127.0.0.1")
	net.server_disconnected.connect(_finish)
	while true:
		var rd: RoleDirector = _s("RoleDirector")
		var judge: WinJudge = _s("WinJudge")
		var day: DayOps = _s("DayOps")
		var rep: MorningReport = _s("MorningReport")
		var mc: MatchController = _s("MatchController")
		if judge and day and rep and not _wired:
			_wired = true
			judge.game_over.connect(func(w, r): _game_over.append([w, r]))
			rep.report_received.connect(func(e): _reports.append(e))
			if mode == "town":
				day.voting_opened.connect(func(_a): _click_host_vote.call_deferred())
		if rd:
			_role = rd.my_role
			_held_table = _held_table or not rd._roles.is_empty()
			var hud := _s("PhaseHud")
			if hud and _role != Roles.Id.UNKNOWN:
				_role_card_seen = _role_card_seen or (hud.get_node("%RoleCard").visible
					and hud.get_node("%RoleName").text == Roles.label(_role))
		if mc and mc.phase == Phase.Id.VOTING:
			_vote_panel_seen = _vote_panel_seen or _s("VotingPanel/Panel").visible
			if day:
				_vote_ack_seen = _vote_ack_seen or day.my_vote == 1
		if mc and mc.phase == Phase.Id.GAME_OVER:
			var over := _s("GameOverPanel")
			if over and over.get_node("Root").visible:
				var expected := "DEFEAT" if mode == "mafia" else "VICTORY!"
				_end_screen_seen = _end_screen_seen or over.get_node("%Title").text == expected
		if judge and mc and mc.phase != Phase.Id.GAME_OVER and not judge.revealed_roles.is_empty():
			_early_reveal = true
		if judge and mc and mc.phase != Phase.Id.GAME_OVER and not judge.replay_events.is_empty():
			_early_replay = true
		if root.multiplayer.get_unique_id() > 1:
			_my_id = root.multiplayer.get_unique_id()
		await create_timer(0.05).timeout

func _finish() -> void:
	var want := WinRules.Winner.MAFIA if mode == "mafia" else WinRules.Winner.TOWN
	_check("client was told the winner (once)", _game_over.size() == 1 and _game_over[0][0] == want)
	if _game_over.size() == 1:
		var roles: Dictionary = _game_over[0][1]
		var n_m := roles.values().count(Roles.Id.MAFIA)
		_check("client got the full role list", roles.size() == (3 if mode == "mafia" else 4) and n_m == 1 and roles.values().count(Roles.Id.DETECTIVE) == 1)
		_check("revealed role matches the one it was dealt", roles.get(_my_id, -1) == _role)
	_check("roles stayed secret until the end", not _early_reveal and not _held_table)
	_check("case replay stayed private until the end", not _early_replay)
	if mode == "town":
		_check("client received final ballots with case replay", (_s("WinJudge") as WinJudge).replay_events.any(func(e: Dictionary) -> bool: return e.get("kind") == "ballot"))
	_check("assigned role appears on HUD", _role_card_seen)
	_check("voting panel appears", _vote_panel_seen)
	_check("winner appears on the end screen", _end_screen_seen)
	if mode == "town":
		_check("vote card press was accepted", _vote_button_used and _vote_ack_seen)
	if mode == "mafia":
		_check("client saw the final report", _reports.size() == 1 and _reports[0].size() == 1)
	quit(1 if failed else 0)
