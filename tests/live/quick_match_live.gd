extends SceneTree
## Three-process EOS check: quick Play creates, joins, readies, and starts.

const LOBBY := "res://scenes/lobby/Lobby.tscn"
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	_failed = _failed or not ok


func _wait(cond: Callable, seconds: float = 30.0) -> bool:
	var elapsed := 0.0
	while elapsed < seconds:
		if cond.call():
			return true
		await create_timer(0.2).timeout
		elapsed += 0.2
	return false


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("Usage: -- host|client1|client2 <lobby-id file>")
		quit(1)
		return
	var side: String = args[0]
	var id_path: String = args[1]
	root.get_node("HPlatform").cache_directory = id_path.get_base_dir().path_join("eos-" + side)
	var net := root.get_node("Net")
	var eos := root.get_node("EosService")
	net.quick_match_requested = true
	var lobby := (load(LOBBY) as PackedScene).instantiate()
	root.add_child(lobby)
	current_scene = lobby
	_check(lobby._quick_mode, "Play opens automatic matchmaking")
	if side == "host":
		_check(await _wait(func() -> bool: return eos.in_lobby() and net.is_online(), 50) and eos.lobby.is_owner() and net.multiplayer.is_server(), "no-room search publishes a public match")
		if eos.in_lobby():
			var file := FileAccess.open(id_path, FileAccess.WRITE)
			if file:
				file.store_string(eos.lobby_id())
				file.close()
		var full: bool = await _wait(func() -> bool: return net.roster.size() == 3, 65)
		if not full:
			print("STATE host roster=%s ready=%s lobby=%s status=%s" % [net.roster, net.ready_peers, eos.lobby_id(), lobby._quick_state])
		_check(full, "two random players join the same roster")
		_check(await _wait(func() -> bool: return net.in_game and current_scene != null and current_scene.get_node_or_null("Players") != null, 40), "ready crew automatically enters Town")
		_check(not eos.is_match_open(eos.lobby), "active match stops appearing as open")
	else:
		_check(await _wait(func() -> bool: return FileAccess.file_exists(id_path), 55), "host published its match")
		var wanted := FileAccess.get_file_as_string(id_path).strip_edges()
		var joined: bool = await _wait(func() -> bool: return eos.in_lobby() and eos.lobby_id() == wanted and lobby._quick_connected, 60)
		if not joined:
			print("STATE %s wanted=%s lobby=%s online=%s searching=%s status=%s" % [side, wanted, eos.lobby_id(), net.is_online(), lobby._quick_searching, lobby._quick_state])
		_check(joined, "quick Play joins the open match")
		var entered: bool = await _wait(func() -> bool: return net.in_game and current_scene != null and current_scene.get_node_or_null("Players") != null, 55)
		if not entered:
			print("STATE %s in_game=%s scene=%s roster=%s ready=%s" % [side, net.in_game, current_scene.name if current_scene else "null", net.roster, net.ready_peers])
		_check(entered, "joined player automatically readies and enters Town")
	print("%s quick EOS matchmaking" % ("FAIL" if _failed else "PASS"))
	await create_timer(12.0 if side == "host" else 4.0).timeout
	root.get_node("AuthService").quit_game()
