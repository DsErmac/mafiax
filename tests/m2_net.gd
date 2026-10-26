extends SceneTree
## Two-instance ENet test. Run (user args after --):
##   godot --headless --script res://tests/m2_net.gd -- server
##   godot --headless --script res://tests/m2_net.gd -- client
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var role := OS.get_cmdline_user_args()[0]
	var net := root.get_node("Net")
	if role == "server":
		await _server(net)
	else:
		await _client(net)
	quit(1 if failed else 0)


func _wait(cond: Callable, secs: float = 15.0) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		await create_timer(0.1).timeout
		t += 0.1
	return false


func _town_players() -> Node:
	var s := current_scene
	return s.get_node_or_null("Players") if s else null


func _check(name: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", name])
	failed = failed or not ok


func _server(net: Node) -> void:
	_check("host ok", net.host() == OK)
	_check("client connected", await _wait(func(): return root.multiplayer.get_peers().size() == 1, 20))
	net.start_match()
	_check("2 players spawned on server", await _wait(func(): return _town_players() != null and _town_players().get_child_count() == 2))
	var ps := _town_players()
	var me: Player = ps.get_node("1")
	var other: Player = ps.get_node_or_null(str(root.multiplayer.get_peers()[0]))
	_check("server owns its player", me.is_local and me.is_multiplayer_authority())
	_check("remote player not local", other != null and not other.is_local)
	var x0 := other.position.x
	_check("remote movement replicated", await _wait(func(): return other.position.x > x0 + 20, 10))
	_check("disconnect removes player", await _wait(func(): return _town_players().get_child_count() == 1, 10))
	await create_timer(0.5).timeout


func _client(net: Node) -> void:
	_check("join ok", net.join("127.0.0.1") == OK)
	_check("2 players spawned on client", await _wait(func(): return _town_players() != null and _town_players().get_child_count() == 2, 20))
	var ps := _town_players()
	var id := root.multiplayer.get_unique_id()
	var me: Player = ps.get_node(str(id))
	var host_p: Player = ps.get_node("1")
	_check("client owns own player", me.is_local and not host_p.is_local)
	Input.action_press("move_right")
	await create_timer(1.0).timeout
	Input.action_release("move_right")
	await create_timer(0.5).timeout
