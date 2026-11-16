extends SceneTree
## Disconnect handling.  -- server|client  leave|quit|host  [late]
##  leave: a player leaves during the vote, a spectator joins mid-match.
##  quit : the only Mafia leaves -> Town wins immediately.
##  host : the host closes the game -> clients land on the main menu with a reason.
var failed := false
var mode := ""
var late := false
var _wired := false
var _role := -1
var _my_state := 0
var _tallies: Array = []
var _game_over: Array = []
var _left := false
var _spectator_controls_seen := false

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
	late = args.size() > 2 and args[2] == "late"
	var net := root.get_node("Net")
	if args[0] == "server":
		await _server(net)
		quit(1 if failed else 0)
	else:
		await _client(net)

func _server(net: Node) -> void:
	var clients: int = {"leave": 3, "quit": 2, "host": 1}[mode]
	net.host()
	await _wait(func(): return root.multiplayer.get_peers().size() == clients, 40)
	net.start_match()
	await _wait(func(): return _s("Players") != null and _s("Players").get_child_count() == clients + 1, 45)
	if mode == "host":
		await create_timer(1.0).timeout
		net.close()
		await create_timer(0.5).timeout
		_check("host closed the game", true)
		return
	var mc: MatchController = _s("MatchController")
	var rd: RoleDirector = _s("RoleDirector")
	var life: LifeTracker = _s("LifeTracker")
	var judge: WinJudge = _s("WinJudge")
	var day: DayOps = _s("DayOps")
	var chat: PublicChat = _s("PublicChat")
	var relay: PositionRelay = _s("PositionRelay")
	mc.settings.min_players = clients + 1
	_check("match starts", mc.start_match())
	var peers := root.multiplayer.get_peers()
	if mode == "quit":
		var maf: int = peers[0]
		var cit: int = peers[1]
		rd._roles = {1: Roles.Id.DETECTIVE, maf: Roles.Id.MAFIA, cit: Roles.Id.CITIZEN}  # test override
		rd.sync_to(maf); rd.sync_to(cit)
		_check("match is running (Day)", mc.phase == Phase.Id.DAY)
		_check("the Mafia disconnecting ends the match at once", await _wait(func(): return mc.phase == Phase.Id.GAME_OVER, 15))
		_check("Town wins", judge.winner == WinRules.Winner.TOWN)
		_check("the leaver's role is in the final reveal", judge.revealed_roles.get(maf, -1) == Roles.Id.MAFIA)
		await create_timer(1.0).timeout
		return
	# leave
	var det: int = peers[0]
	rd._roles = {1: Roles.Id.MAFIA, det: Roles.Id.DETECTIVE, peers[1]: Roles.Id.CITIZEN, peers[2]: Roles.Id.CITIZEN}  # test override
	for p in peers: rd.sync_to(p)
	await create_timer(1.0).timeout
	var tallies: Array = []
	day.tally_published.connect(func(c, e, t): tallies.append([c, e, t]))
	var m: MatchStateMachine = mc._machine
	m.transition(Phase.Id.VOTING)
	await create_timer(0.5).timeout
	_check("server votes for the player who is about to leave", day.server_cast(1, det))
	_check("the leaver's own vote arrives", await _wait(func(): return day._tally.counts() == {det: 1, 1: 1}, 15))
	_check("player leaves; their node is removed", await _wait(func(): return _s("Players").get_child_count() == 3, 15) and not _s("Players").has_node(str(det)))
	_check("their vote and the vote against them are gone", day._tally.counts() == {} and not day._tally.targets.has(det))
	_check("the match goes on with the rest", mc.phase == Phase.Id.VOTING and judge.evaluate() == WinRules.Winner.NONE)
	# a stranger arrives mid-match
	_check("a late joiner connects", await _wait(func(): return _s("Players").get_child_count() == 4, 45))
	var spect := 0
	for p in _s("Players").get_children():
		if p.name.to_int() != 1 and p.name.to_int() != peers[1] and p.name.to_int() != peers[2]:
			spect = p.name.to_int()
	_check("late joiner is only a spectator (ghost, no role)", spect != 0 and life.state_of(spect) == LifeState.Id.GHOST and rd.role_of(spect) == Roles.Id.UNKNOWN)
	await create_timer(0.4).timeout
	_check("living players cannot see the spectator", not relay.can_observer_see(1, spect) and not relay.can_observer_see(peers[1], spect))
	_check("spectator cannot vote or talk", not day.server_cast(spect, 1) and not chat.server_submit(spect, "hi"))
	_check("spectator does not count for the victory check", judge.evaluate() == WinRules.Winner.NONE and day._alive_ids().size() == 3)
	m.transition(Phase.Id.EXECUTION)
	await create_timer(1.0).timeout
	_check("the vote closes cleanly: nobody executed", tallies.size() == 1 and tallies[0][1] == 0 and tallies[0][0] == {})
	await create_timer(1.0).timeout

func _client(net: Node) -> void:
	if late:
		await create_timer(16.0).timeout
	net.join("127.0.0.1")
	net.server_disconnected.connect(_finish)
	while true:
		var rd: RoleDirector = _s("RoleDirector")
		var lt: LifeTracker = _s("LifeTracker")
		var day: DayOps = _s("DayOps")
		var judge: WinJudge = _s("WinJudge")
		if rd and lt and day and judge and not _wired:
			_wired = true
			lt.my_state_changed.connect(func(s, _x): _my_state = s)
			day.tally_published.connect(func(c, e, t): _tallies.append([e, t]))
			judge.game_over.connect(func(w, r): _game_over.append(w))
			if mode == "leave":
				day.voting_opened.connect(func(_a): _maybe_leave_after_vote(day, net))
		if lt:
			_my_state = lt.my_state
		if late and _my_state == LifeState.Id.GHOST:
			var spectator := _s("SpectatorPanel")
			_spectator_controls_seen = _spectator_controls_seen or (spectator != null
				and spectator.get("_panel").visible)
		if rd:
			_role = rd.my_role
		if mode == "quit" and rd and rd.my_role == Roles.Id.MAFIA and not _left:
			_left = true
			await create_timer(1.5).timeout
			net.close()
			_check("the Mafia left the game", true)
			quit(0)
			return
		await create_timer(0.05).timeout

func _maybe_leave_after_vote(day: DayOps, net: Node) -> void:
	if _role == Roles.Id.DETECTIVE and not _left:
		_left = true
		day.request_cast(1)
		await create_timer(0.8).timeout
		net.close()
		_check("the Detective left the game", true)
		quit(0)

func _finish() -> void:
	if mode == "host":
		await create_timer(0.8).timeout
		_check("client is back on the main menu", current_scene != null and current_scene.name == "MainMenu")
		_check("and told why", current_scene != null and current_scene.get_node("%NoticeLabel").text.contains("host closed"))
	elif mode == "quit":
		_check("remaining client heard Town won", _game_over == [WinRules.Winner.TOWN])
	elif late:
		_check("spectator was a ghost without a role", _my_state == LifeState.Id.GHOST and _role == Roles.Id.UNKNOWN)
		_check("late spectator saw camera controls", _spectator_controls_seen)
		_check("spectator was told the vote result", _tallies == [[0, false]])
	else:
		_check("stayed in the match and saw the empty tally", _tallies == [[0, false]])
	quit(1 if failed else 0)
