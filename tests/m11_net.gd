extends SceneTree
## Voice permissions over the network: server (Mafia) + Detective client + Citizen client.
var failed := false
var _snaps: Dictionary = {}  # phase -> {hear, speak}
var _wired := false
var _my_id := 0
var _role := -1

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
	var pol: VoicePolicy = _s("VoicePolicy")
	var vs := root.get_node("VoiceService")
	mc.settings.min_players = 3
	_check("match starts", mc.start_match())
	var peers := root.multiplayer.get_peers()
	var det: int = peers[0]
	var cit: int = peers[1]
	rd._roles = {1: Roles.Id.MAFIA, det: Roles.Id.DETECTIVE, cit: Roles.Id.CITIZEN}  # test override
	for p in peers: rd.sync_to(p)
	var m: MatchStateMachine = mc._machine
	var go := func(phases: Array) -> void:
		for p in phases:
			m.transition(p)
			await create_timer(1.0).timeout
	await create_timer(1.0).timeout
	var day := pol.recompute()
	_check("day: server computes mutual hearing for the living", day[cit].hear == [1, det].duplicate() or day[cit].hear.size() == 2)
	_check("server's own client got its policy", vs.policy_set() and vs.hear_list().size() == 2 and vs.policy_allows_speaking())
	await go.call([Phase.Id.VOTING, Phase.Id.EXECUTION, Phase.Id.MAFIA])
	_check("night: mafia arrives in hideout with private voice", pm.state_of(1) == PresenceRules.State.HIDEOUT and vs.policy_allows_speaking() and vs.hear_list().is_empty())
	_check("mafia can leave hideout", pm.server_request_exit(1))
	await create_timer(0.4).timeout
	_check("night: mafia outside hideout is silent", vs.hear_list().is_empty() and not vs.policy_allows_speaking())
	(_s("Players").get_node("1") as Player).global_position = _s("Hideout").entrance_position() + Vector2(0, 20)
	_check("mafia enters the hideout", pm.server_request_enter_hideout(1))
	await create_timer(1.0).timeout
	_check("night: the lone mafia in the hideout may speak but hears no one", vs.policy_allows_speaking() and vs.hear_list().is_empty())
	_check("night: citizen's policy is silence", pol._last[cit] == {"hear": [], "speak": false})
	life.damage(cit)
	await go.call([Phase.Id.DETECTIVE])
	_check("dying citizen has no voice", pol._last[cit] == {"hear": [], "speak": false})
	await go.call([Phase.Id.DEATH_RESOLUTION, Phase.Id.MORNING])
	_check("morning: the dead citizen is now a ghost who hears the living", life.state_of(cit) == LifeState.Id.GHOST and pol._last[cit].speak and pol._last[cit].hear == [1, det].duplicate())
	_check("morning: the living no longer hear the ghost", not pol._last[det].hear.has(cit) and not pol._last[1].hear.has(cit))
	_check("morning: server (alive) hears only the detective", vs.hear_list() == [det])
	await go.call([Phase.Id.DAY])
	await create_timer(1.0).timeout

func _client(net: Node) -> void:
	net.join("127.0.0.1")
	net.server_disconnected.connect(_finish)
	while true:
		var mc: MatchController = _s("MatchController")
		var rd: RoleDirector = _s("RoleDirector")
		var vs := root.get_node("VoiceService")
		if mc and rd:
			if not _wired:
				_wired = true
				mc.phase_changed.connect(func(p): _snap_later(p, vs))
				_snap_later(mc.phase, vs)  # in case the match already started
			_role = rd.my_role
		if root.multiplayer.get_unique_id() > 1:
			_my_id = root.multiplayer.get_unique_id()
		await create_timer(0.05).timeout

func _snap_later(p: int, vs: Node) -> void:
	await create_timer(0.7).timeout
	if _snaps.has(p):
		return  # keep the first look at each phase
	_snaps[p] = {"hear": vs.hear_list(), "speak": vs.policy_allows_speaking(), "set": vs.policy_set()}

func _finish() -> void:
	var day: Dictionary = _snaps.get(Phase.Id.DAY, {})
	var night: Dictionary = _snaps.get(Phase.Id.MAFIA, {})
	var detp: Dictionary = _snaps.get(Phase.Id.DETECTIVE, {})
	var morning: Dictionary = _snaps.get(Phase.Id.MORNING, {})
	_check("client received a policy by day (hears both others)", day.get("set", false) and day.hear.size() == 2 and day.speak)
	_check("client is silenced at night", night.get("hear", [1]).is_empty() and not night.get("speak", true))
	_check("client stays silent in the detective phase", detp.get("hear", [1]).is_empty() and not detp.get("speak", true))
	if _role == Roles.Id.CITIZEN:
		_check("the dead citizen hears the living as a ghost", morning.get("hear", []).size() == 2 and morning.get("speak", false))
	elif _role == Roles.Id.DETECTIVE:
		_check("the detective hears only the mafia host now (no ghosts)", morning.get("hear", []) == [1])
	else:
		_check("role is detective or citizen", false)
	quit(1 if failed else 0)
