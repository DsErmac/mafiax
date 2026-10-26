extends SceneTree
## Run: ... --script res://tests/m4_net.gd -- server   and   -- client
var failed := false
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
func _mc() -> MatchController:
	return current_scene.get_node_or_null("MatchController") if current_scene else null
func _run() -> void:
	var net := root.get_node("Net")
	if OS.get_cmdline_user_args()[0] == "server":
		net.host()
		await _wait(func(): return root.multiplayer.get_peers().size() == 1)
		net.start_match()
		await _wait(func(): return _mc() != null and current_scene.get_node("Players").get_child_count() == 2)
		_check("server starts in lobby phase", _mc().phase == Phase.Id.LOBBY)
		_mc().settings = MatchSettings.new()
		_mc().settings.time_scale = 50.0
		_mc()._machine.settings = _mc().settings
		_check("server start_match", _mc()._machine.start())
		_check("server reaches voting", await _wait(func(): return _mc().phase == Phase.Id.VOTING, 10))
		await create_timer(1.0).timeout
	else:
		net.join("127.0.0.1")
		_check("client sees day phase", await _wait(func(): return _mc() != null and _mc().phase == Phase.Id.DAY, 25))
		_check("client sees voting phase", await _wait(func(): return _mc().phase == Phase.Id.VOTING, 15))
		var before: int = _mc().phase
		_mc().start_match()
		_check("client cannot start/advance match", _mc()._machine == null and _mc().phase == before)
		# Stay connected until the host is done: a participant leaving now would (rightly) end the match.
		net.server_disconnected.connect(func(): quit(1 if failed else 0))
		await create_timer(40.0).timeout
	quit(1 if failed else 0)
