extends SceneTree
## A fountain call must reach both host and remote client, and repeat calls are throttled.

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failed = failed or not ok


func _wait(condition: Callable, seconds: float = 25.0) -> bool:
	var elapsed := 0.0
	while elapsed < seconds:
		if condition.call():
			return true
		await create_timer(0.1).timeout
		elapsed += 0.1
	return false


func _run() -> void:
	var net := root.get_node("Net")
	if OS.get_cmdline_user_args()[0] == "server":
		_check(net.host() == OK, "host opens")
		_check(await _wait(func() -> bool: return root.multiplayer.get_peers().size() == 1), "client connects")
		net.start_match()
		_check(await _wait(func() -> bool: return current_scene != null and current_scene.name == "Town" \
			and current_scene.get_node("Players").get_child_count() == 2), "both peers enter Town")
		var town := current_scene
		var match_controller := town.get_node("MatchController") as MatchController
		match_controller.phase = Phase.Id.DAY
		(town.get_node("Players/1") as Player).global_position = town.get_node("Fountain").global_position
		town._server_gather(1)
		_check(town.get_node("PhaseHud")._banner.text == "GATHER AT THE FOUNTAIN", "host sees large gathering banner")
		var first: int = town._last_gather_msec
		town._server_gather(1)
		_check(town._last_gather_msec == first, "repeat gathering is throttled")
		await create_timer(2.0).timeout
		quit(1 if failed else 0)
	else:
		_check(net.join("127.0.0.1") == OK, "client joins")
		_check(await _wait(func() -> bool: return current_scene != null and current_scene.name == "Town"), "client enters Town")
		_check(await _wait(func() -> bool: return current_scene.get_node("PhaseHud")._banner.text == "GATHER AT THE FOUNTAIN"), "client sees large gathering banner")
		quit(1 if failed else 0)
