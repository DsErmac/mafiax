extends SceneTree
## 3 instances: server + 2 clients. ... --script res://tests/m6_net.gd -- server|client
var failed := false
# client records
var _noise: Array[String] = []
var _sight: Array[String] = []
var _states := {}
var _vis_samples: Array[bool] = []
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
	var ops: MafiaOps = _s("MafiaOps")
	var life: LifeTracker = _s("LifeTracker")
	var relay: PositionRelay = _s("PositionRelay")
	mc.settings.min_players = 3
	mc.settings.dying_duration = 2.0
	mc.settings.attack_duration = 1.0
	mc.settings.sighting_duration = 3.0
	mc.start_match()
	var peers := root.multiplayer.get_peers()
	var det: int = peers[0]
	var cit: int = peers[1]
	rd._roles = {1: Roles.Id.MAFIA, det: Roles.Id.DETECTIVE, cit: Roles.Id.CITIZEN}  # test override
	rd.sync_to(det); rd.sync_to(cit)
	await create_timer(1.0).timeout
	var m: MatchStateMachine = mc._machine
	m.transition(Phase.Id.VOTING); m.transition(Phase.Id.EXECUTION); m.transition(Phase.Id.MAFIA)
	await create_timer(1.0).timeout
	var me: Player = _s("Players").get_node("1")
	_check("mafia starts inside hideout", pm.state_of(1) == PresenceRules.State.HIDEOUT)
	_check("attack from inside hideout rejected", not ops.server_attack(1))
	_check("mafia can leave hideout", pm.server_request_exit(1))
	_check("target outside hideout rejected", not ops.server_set_target(1, cit))
	me.global_position = _s("Hideout").entrance_position() + Vector2(0, 20)
	_check("mafia in hideout", pm.server_request_enter_hideout(1))
	_check("cannot target a mafia", not ops.server_set_target(1, 1))
	_check("cannot target unknown peer", not ops.server_set_target(1, 999))
	_check("non-mafia cannot set target", not ops.server_set_target(cit, det))
	_check("mafia sets target", ops.server_set_target(1, cit) and ops.current_target() == cit)
	_check("attack from inside hideout rejected", not ops.server_attack(1))
	pm.server_request_exit(1)
	_check("attack far from victim rejected", not ops.server_attack(1))
	var house := pm.home_of(cit)
	me.global_position = house.entrance_position() + Vector2(0, 20)
	_check("non-mafia cannot attack", not ops.server_attack(det))
	_check("attack succeeds at victim's door", ops.server_attack(1))
	_check("victim is Dying", life.state_of(cit) == LifeState.Id.DYING)
	_check("second attack in same night rejected", not ops.server_attack(1))
	await create_timer(0.3).timeout
	_check("attacker frozen and silhouetted", me.locked and me.get_node("Sprite2D").modulate == Color.BLACK and not me.get_node("NameLabel").visible)
	_check("detective is a witness, victim is not", relay.has_witness(1, det) and not relay.has_witness(1, cit))
	_check("witness may see attacker, victim may not", relay.can_observer_see(det, 1) and not relay.can_observer_see(cit, 1))
	await create_timer(1.0).timeout
	_check("attacker released after attack", not me.locked)
	for i in 5:  # walk away eastwards (the escape route) while the detective watches
		me.global_position += Vector2(40, 0)
		await create_timer(0.5).timeout
	await create_timer(1.2).timeout
	_check("silhouette ends with sighting window", me.get_node("Sprite2D").modulate == Color.WHITE and me.get_node("NameLabel").visible)
	_check("victim died after dying timer", life.state_of(cit) == LifeState.Id.DEAD)
	_check("dead player cannot leave home", not pm.server_request_exit(cit))
	m.transition(Phase.Id.DETECTIVE)
	await create_timer(0.5).timeout
	_check("mafia caught outside at deadline is sent home and recorded", pm.state_of(1) == PresenceRules.State.HOME and ops.late_returners == [1])
	await create_timer(1.0).timeout

func _client(net: Node) -> void:
	net.join("127.0.0.1")
	net.server_disconnected.connect(_finish)
	while true:
		var ops: MafiaOps = _s("MafiaOps")
		var rd: RoleDirector = _s("RoleDirector")
		var lt: LifeTracker = _s("LifeTracker")
		var mc: MatchController = _s("MatchController")
		var atk := _s("Players").get_node_or_null("1") if _s("Players") else null
		if ops and not _wired:
			_wired = true
			ops.noise_heard.connect(func(t): _noise.append(t))
			ops.sighting.connect(func(t): _sight.append(t))
		if rd:
			_role = rd.my_role
		if lt:
			_states[lt.my_state] = true
		if atk and mc and mc.phase == Phase.Id.MAFIA:
			_vis_samples.append(atk.visible)
		await create_timer(0.05).timeout

func _finish() -> void:
	if _role == Roles.Id.DETECTIVE:
		_check("detective heard the struggle", _noise.size() == 1 and _noise[0].contains("struggle"))
		_check("detective glimpsed figure heading east", _sight.size() >= 1 and _sight.any(func(t): return t.contains("east")))
		_check("attacker hidden before the attack", _vis_samples.size() > 0 and _vis_samples[0] == false)
		_check("attacker visible during the witness window", _vis_samples.has(true))
		_check("attacker hidden again afterwards", _vis_samples.size() > 0 and _vis_samples.back() == false)
	elif _role == Roles.Id.CITIZEN:
		_check("victim heard no neighbour noise", _noise.is_empty() and _sight.is_empty())
		_check("victim learned of dying then death", _states.has(LifeState.Id.DYING) and _states.has(LifeState.Id.DEAD))
		_check("victim never saw the attacker", not _vis_samples.has(true))
	else:
		_check("client has detective or citizen role", false)
	quit(1 if failed else 0)
