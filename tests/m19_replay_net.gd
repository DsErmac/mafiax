extends SceneTree
## A connected game-over screen must reload Town and start a clean second match.

var failed := false
var _first_town_id := 0
var _first_result_seen := false
var _second_town_seen := false
var _second_match_seen := false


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


func _scene(path: String) -> Node:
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
	if not await _wait(func(): return root.multiplayer.get_peers().size() == 2, 40.0):
		_check("two clients connect", false)
		return
	var peers := root.multiplayer.get_peers().duplicate()
	net.start_match()
	if not await _wait(func(): return _scene("Players") != null and _scene("Players").get_child_count() == 3, 40.0):
		_check("first Town has three players", false)
		return
	var old_town_id := current_scene.get_instance_id()
	var mc := _scene("MatchController") as MatchController
	mc.settings.min_players = 3
	_check("first match starts", mc.start_match())
	_check("host ends first match", mc.abort_match())
	if not await _wait(func(): return _scene("GameOverPanel/Root") != null and _scene("GameOverPanel/Root").visible, 8.0):
		_check("host sees game-over screen", false)
		return
	var again := _scene("GameOverPanel").get_node("%PlayAgain") as Button
	_check("host sees Play again button", again.visible)
	await create_timer(0.6).timeout
	again.pressed.emit()
	if not await _wait(func() -> bool: return current_scene != null and current_scene.get_instance_id() != old_town_id and _scene("Players") != null and _scene("Players").get_child_count() == 3, 40.0):
		_check("replay loads a fresh Town with all players", false)
		return
	_check("replay preserves connected peers", root.multiplayer.get_peers() == peers and net.roster.size() == 3)
	_check("replay clears the old result", not _scene("GameOverPanel/Root").visible
		and (_scene("MatchController") as MatchController).phase == Phase.Id.LOBBY
		and (_scene("WinJudge") as WinJudge).revealed_roles.is_empty())
	var next_mc := _scene("MatchController") as MatchController
	next_mc.settings.min_players = 3
	_check("second match starts", next_mc.start_match())
	_check("second match deals three roles", (_scene("RoleDirector") as RoleDirector).roles_snapshot().size() == 3)
	await create_timer(1.5).timeout


func _client(net: Node) -> void:
	_check("client joins", net.join("127.0.0.1") == OK)
	net.server_disconnected.connect(_finish)
	while true:
		_observe()
		await create_timer(0.05).timeout


func _observe() -> void:
	if current_scene == null or current_scene.name != "Town":
		return
	var town_id := current_scene.get_instance_id()
	if _first_town_id == 0:
		_first_town_id = town_id
	var mc := _scene("MatchController") as MatchController
	var rd := _scene("RoleDirector") as RoleDirector
	if town_id == _first_town_id:
		_first_result_seen = _first_result_seen or (mc.phase == Phase.Id.GAME_OVER
			and _scene("GameOverPanel/Root").visible)
	else:
		_second_town_seen = true
		_second_match_seen = _second_match_seen or (mc.phase == Phase.Id.DAY
			and rd.my_role != Roles.Id.UNKNOWN and not _scene("GameOverPanel/Root").visible
			and (_scene("WinJudge") as WinJudge).revealed_roles.is_empty())


func _finish() -> void:
	_check("client saw first game-over screen", _first_result_seen)
	_check("client entered a fresh Town", _second_town_seen)
	_check("client entered a clean second match", _second_match_seen)
	quit(1 if failed else 0)
