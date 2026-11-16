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
	root.get_node("GameSettings").look_index = 3 if role == "server" else 7
	root.get_node("GameSettings").title_index = 4 if role == "server" else 2
	root.get_node("GameSettings").accent_index = 1 if role == "server" else 3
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
	var client_id: int = root.multiplayer.get_peers()[0]
	_check("host validates and shares chosen looks", await _wait(func(): return net.appearances.get(1) == 3 and net.appearances.get(client_id) == 7))
	_check("host validates and shares public dossiers", await _wait(func(): return net.profiles.get(1, {}).get("title") == 4 \
		and net.profiles.get(client_id, {}).get("title") == 2 and net.profiles.get(client_id, {}).get("accent") == 3))
	net.start_match()
	_check("2 players spawned on server", await _wait(func(): return _town_players() != null and _town_players().get_child_count() == 2))
	var ps := _town_players()
	var me: Player = ps.get_node("1")
	var other: Player = ps.get_node_or_null(str(root.multiplayer.get_peers()[0]))
	_check("server owns its player", me.is_local and me.is_multiplayer_authority())
	_check("remote player not local", other != null and not other.is_local)
	_check("remote character uses chosen look", await _wait(func(): return other.color_index == 7))
	_check("remote character shows public title", other.get_node("TitleLabel").text == "CASEKEEPER")
	net.set_look(4)
	net.set_profile(5, 4)
	_check("host look updates during match", await _wait(func(): return me.color_index == 4))
	_check("host dossier updates during match", await _wait(func(): return me.get_node("TitleLabel").text == "OLD HAND"))
	_check("client look updates during match", await _wait(func(): return other.color_index == 8))
	_check("client dossier updates during match", await _wait(func(): return other.get_node("TitleLabel").text == "STREETWISE" \
		and net.profiles.get(client_id, {}).get("accent") == 2))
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
	_check("client receives chosen looks", await _wait(func(): return net.appearances.get(1) == 3 and net.appearances.get(id) == 7))
	_check("client receives public dossiers", await _wait(func(): return net.profiles.get(1, {}).get("title") == 4 \
		and net.profiles.get(id, {}).get("title") == 2))
	_check("client character uses chosen look", me.color_index == 7)
	_check("client receives live host look", await _wait(func(): return host_p.color_index == 4))
	_check("client receives live host dossier", await _wait(func(): return host_p.get_node("TitleLabel").text == "OLD HAND"))
	net.set_look(8)
	net.set_profile(3, 2)
	Input.action_press("move_right")
	await create_timer(1.0).timeout
	Input.action_release("move_right")
	await create_timer(0.5).timeout
