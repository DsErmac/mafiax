extends SceneTree
## 3 instances: server (the Doctor) + 2 clients (Mafia, Citizen). Doctor protection vs attack, Jester win.
var failed := false
var _wired := false
var _role := -1
var _states := {}
var _attack: Array = []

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
	var doc: DoctorOps = _s("DoctorOps")
	mc.settings.min_players = 3
	mc.settings.doctor_count = 1
	mc.settings.dying_duration = 2.0
	_check("match starts", mc.start_match())
	var peers := root.multiplayer.get_peers()
	var maf: int = peers[0]
	var cit: int = peers[1]
	rd._roles = {1: Roles.Id.DOCTOR, maf: Roles.Id.MAFIA, cit: Roles.Id.CITIZEN}
	rd._receive_role(Roles.Id.DOCTOR, [])
	rd.sync_to(maf); rd.sync_to(cit)
	var hud := _s("PhaseHud")
	await create_timer(1.0).timeout
	var m: MatchStateMachine = mc._machine
	var me: Player = _s("Players").get_node("1")
	var go := func(phases: Array) -> void:
		for p in phases:
			m.transition(p)
			await create_timer(0.4).timeout
	var to_door := func(who: Node2D, target: int) -> void:
		who.global_position = pm.home_of(target).entrance_position() + Vector2(0, 20)
	var CYCLE := [Phase.Id.DEATH_RESOLUTION, Phase.Id.MORNING, Phase.Id.DAY, Phase.Id.VOTING, Phase.Id.EXECUTION, Phase.Id.DOCTOR]

	await go.call([Phase.Id.VOTING, Phase.Id.EXECUTION])
	_check("doctor cannot protect outside their phase", not doc.server_protect(1, cit))
	await go.call([Phase.Id.DOCTOR])
	_check("Doctor sees leave-home step", hud.get_node("%PhaseSub").text == "1/3 Go outside")
	_check("mafia cannot leave home in the doctor phase", not pm.server_request_exit(maf))
	_check("doctor cannot protect from indoors", not doc.server_protect(1, cit))
	_check("doctor leaves home", pm.server_request_exit(1))
	_check("Doctor sees protect-house step", hud.get_node("%PhaseSub").text == "2/3 Protect someone at a house")
	_check("cannot protect self or far away", not doc.server_protect(1, 1) and not doc.server_protect(1, cit))
	to_door.call(me, cit)
	_check("doctor protects the citizen", doc.server_protect(1, cit) and doc.is_protected(cit))
	_check("Doctor sees confirmed protection", doc.my_patient == cit and hud.get_node("%PhaseSub").text == "3/3 Return home and rest")
	_check("one visit per night", not doc.server_protect(1, maf))
	await go.call([Phase.Id.MAFIA])
	_check("doctor is sent home for the mafia phase", pm.state_of(1) == PresenceRules.State.HOME)
	_check("mafia arrives in hideout", pm.state_of(maf) == PresenceRules.State.HIDEOUT)
	_check("mafia picks the protected citizen", mops.server_set_target(maf, cit))
	_check("mafia leaves hideout for attack", pm.server_request_exit(maf))
	var mp: Player = _s("Players").get_node(str(maf))
	to_door.call(mp, cit)
	_check("attack resolves", mops.server_attack(maf))
	_check("protected citizen is NOT damaged", life.state_of(cit) == LifeState.Id.ALIVE)
	_check("protection is used up", not doc.is_protected(cit))

	# Night 2: the same patient twice in a row is refused, a different one works.
	await go.call([Phase.Id.DETECTIVE])
	await go.call(CYCLE)
	_check("Doctor step resets next night", doc.my_patient == 0 and hud.get_node("%PhaseSub").text == "1/3 Go outside")
	_check("doctor leaves home again", pm.server_request_exit(1))
	to_door.call(me, cit)
	_check("same patient two nights in a row refused", not doc.server_protect(1, cit))
	to_door.call(me, maf)
	_check("a different patient is fine", doc.server_protect(1, maf))

	# Jester: executed by the Town wins the game; killed by the Mafia does not.
	var judge: WinJudge = _s("WinJudge")
	rd._roles = {1: Roles.Id.JESTER, maf: Roles.Id.MAFIA, cit: Roles.Id.CITIZEN}
	_check("no winner yet", judge.evaluate() == WinRules.Winner.NONE)
	_s("DayOps").executed.emit(1, Roles.Id.JESTER)
	_check("executed jester wins", judge.evaluate() == WinRules.Winner.JESTER)
	await create_timer(1.0).timeout

func _client(net: Node) -> void:
	net.join("127.0.0.1")
	net.server_disconnected.connect(_finish)
	while true:
		var mops: MafiaOps = _s("MafiaOps")
		var rd: RoleDirector = _s("RoleDirector")
		var lt: LifeTracker = _s("LifeTracker")
		if mops and not _wired:
			_wired = true
			mops.attack_result.connect(func(ok, t): _attack.append([ok, t]))
		if rd:
			_role = rd.my_role
		if lt:
			_states[lt.my_state] = true
		await create_timer(0.05).timeout

func _finish() -> void:
	if _role == Roles.Id.MAFIA:
		_check("mafia was told the attack failed", _attack.size() == 1 and _attack[0][0] == false and _attack[0][1].contains("protected"))
	elif _role == Roles.Id.CITIZEN:
		_check("citizen never got hurt and heard nothing", not _states.has(LifeState.Id.DYING) and _attack.is_empty())
	else:
		_check("client role is mafia or citizen", false)
	quit(1 if failed else 0)
