extends SceneTree
## 3 instances: server (Mafia) + 2 clients (Detective, Citizen) that vote automatically.
var failed := false
var _chat: Array = []
var _executed: Array = []
var _tallies: Array = []
var _cards: Array = []
var _states := {}
var _wired := false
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
	var day: DayOps = _s("DayOps")
	var chat: PublicChat = _s("PublicChat")
	var relay: PositionRelay = _s("PositionRelay")
	var gallows: Gallows = _s("Gallows")
	mc.settings.min_players = 3
	mc.settings.execution_reveal_delay = 1.5
	_check("match starts with 3 players", mc.start_match())
	var peers := root.multiplayer.get_peers()
	var det: int = peers[0]
	var cit: int = peers[1]
	rd._roles = {1: Roles.Id.MAFIA, det: Roles.Id.DETECTIVE, cit: Roles.Id.CITIZEN}  # test override
	rd.sync_to(det); rd.sync_to(cit)
	var cards: Array = []
	var locked := [0]
	var tallies: Array = []
	day.id_card.connect(func(o, n, h, a): cards.append([o, n, h, a]))
	day.id_locked.connect(func(): locked[0] += 1)
	day.tally_published.connect(func(c, e, t): tallies.append([c, e, t]))
	await create_timer(1.0).timeout
	var m: MatchStateMachine = mc._machine
	var me: Player = _s("Players").get_node("1")
	var go := func(phases: Array) -> void:
		for p in phases:
			m.transition(p)
			await create_timer(0.4).timeout
	var to_door := func(target: int) -> void:
		me.global_position = pm.home_of(target).entrance_position() + Vector2(0, 20)

	# --- Day 1: chat and visits
	_check("living player can chat by day", chat.server_submit(1, "hello town"))
	_check("chat is rate limited", not chat.server_submit(1, "spam"))
	_check("cannot vote outside the voting phase", not day.server_cast(1, cit))
	_check("visit needs to be outside", day.server_visit(1, det) == "")
	pm.server_request_exit(1)
	to_door.call(det)
	_check("visit shows an ID card", day.server_visit(1, det) == "card" and cards.size() == 1 and cards[0][0] == det)
	_check("ID card carries name + house only (no role)", cards[0].size() == 4 and not cards[0].has(Roles.Id.DETECTIVE))
	_check("cannot visit yourself or from far away", day.server_visit(1, 1) == "" and day.server_visit(1, cit) == "")

	# --- Day 1: voting
	await go.call([Phase.Id.VOTING])
	_check("candidates are all living players", day.candidates.size() == 3)
	_check("cannot vote for yourself", not day.server_cast(1, 1))
	_check("cannot vote for a stranger", not day.server_cast(1, 999))
	_check("valid vote", day.server_cast(1, cit) and day.my_vote == cit)
	_check("vote can be changed", day.server_cast(1, det) and day.my_vote == det and day.server_cast(1, cit) and day.my_vote == cit)
	_check("all three votes arrive", await _wait(func(): return day._tally.counts().values().reduce(func(a, b): return a + b, 0) == 3, 15))
	await go.call([Phase.Id.EXECUTION])
	_check("tally published: citizen 2, detective 1", tallies.size() == 1 and tallies[0][1] == cit and tallies[0][0] == {cit: 2, det: 1})
	var vp: Player = _s("Players").get_node(str(cit))
	_check("victim stands at the gallows, frozen, still alive", vp.global_position.distance_to(gallows.victim_position()) < 5.0 and relay._locked.has(cit) and life.state_of(cit) != LifeState.Id.DEAD)
	_check("role revealed and victim dies", await _wait(func(): return life.state_of(cit) >= LifeState.Id.DEAD, 6) and day.executed_log.size() == 1 and day.executed_log[0].role == Roles.Id.CITIZEN)
	_check("victim released and becomes a ghost", not relay._locked.has(cit) and life.state_of(cit) == LifeState.Id.GHOST and pm.state_of(cit) == PresenceRules.State.OUTSIDE)
	_check("dead players cannot chat", not chat.server_submit(cit, "boo"))

	# --- Night: no daytime chat; IDs locked in the morning
	await go.call([Phase.Id.MAFIA])
	_check("no public chat at night", not chat.server_submit(1, "night talk"))
	await go.call([Phase.Id.DETECTIVE, Phase.Id.DEATH_RESOLUTION, Phase.Id.MORNING])
	pm.server_request_exit(1)
	to_door.call(det)
	_check("morning: ID cards are locked", day.server_visit(1, det) == "locked" and locked[0] == 1 and cards.size() == 1)
	await create_timer(0.6).timeout
	_check("morning chat works", chat.server_submit(1, "good morning"))

	# --- Day 2: a tie
	await go.call([Phase.Id.DAY, Phase.Id.VOTING])
	_check("dead players are not candidates", day.candidates.size() == 2 and not day.candidates.has(cit))
	_check("host votes the detective", day.server_cast(1, det))
	_check("dead player cannot vote", not day._tally.cast(cit, det) and not day.server_cast(cit, det))
	_check("detective's vote arrives (tie 1-1)", await _wait(func(): return day._tally.counts() == {det: 1, 1: 1}, 15))
	await go.call([Phase.Id.EXECUTION])
	await create_timer(1.0).timeout
	_check("tie: nobody executed", tallies.size() == 2 and tallies[1][1] == 0 and tallies[1][2] == true and life.is_alive(1) and life.is_alive(det))
	await create_timer(0.8).timeout

func _client(net: Node) -> void:
	net.join("127.0.0.1")
	net.server_disconnected.connect(_finish)
	while true:
		var day: DayOps = _s("DayOps")
		var chat: PublicChat = _s("PublicChat")
		var rd: RoleDirector = _s("RoleDirector")
		var lt: LifeTracker = _s("LifeTracker")
		if day and chat and lt and not _wired:
			_wired = true
			chat.message_received.connect(func(s, t): _chat.append(t))
			day.executed.connect(func(v, r): _executed.append(r))
			day.tally_published.connect(func(c, e, t): _tallies.append([e, t]))
			day.id_card.connect(func(o, n, h, a): _cards.append(n))
			lt.my_state_changed.connect(func(s, _x): _states[s] = true)
			day.voting_opened.connect(func(alive): _auto_vote(day, alive))
		if rd:
			_role = rd.my_role
		await create_timer(0.05).timeout

func _auto_vote(day: DayOps, alive: Array) -> void:
	var me := root.multiplayer.get_unique_id()
	var others := alive.filter(func(i): return i != me and i != 1)
	if _role == Roles.Id.DETECTIVE:
		day.request_cast(others[0] if not others.is_empty() else 1)
	elif _role == Roles.Id.CITIZEN and not others.is_empty():
		day.request_cast(others[0])

func _finish() -> void:
	_check("client heard the town chat", _chat.has("hello town") and _chat.has("good morning") and not _chat.has("night talk") and not _chat.has("boo"))
	_check("client saw exactly one role reveal: Citizen", _executed == [Roles.Id.CITIZEN])
	_check("client saw both tallies (execution, then tie)", _tallies.size() == 2 and _tallies[0][0] != 0 and _tallies[1] == [0, true])
	_check("client got no ID cards it did not ask for", _cards.is_empty())
	if _role == Roles.Id.CITIZEN:
		_check("citizen died at the gallows and became a ghost", _states.has(LifeState.Id.DEAD) and _states.has(LifeState.Id.GHOST))
	quit(1 if failed else 0)
