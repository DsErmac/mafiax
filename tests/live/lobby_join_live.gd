extends SceneTree
## Two-process live check: an EOS P2P room is selected by name in the lobby UI.

const LOBBY := "res://scenes/lobby/Lobby.tscn"
var _failed := false
var _network_type := -1


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, description: String) -> void:
	print(("PASS " if ok else "FAIL ") + description)
	_failed = _failed or not ok


func _wait(cond: Callable, seconds: float = 20.0) -> bool:
	var elapsed := 0.0
	while elapsed < seconds:
		if cond.call():
			return true
		await create_timer(0.2).timeout
		elapsed += 0.2
	return false


func _connection_established(data: Dictionary) -> void:
	_network_type = int(data.get("network_type", -1))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("Usage: -- host|client <shared lobby-id file>")
		quit(1)
		return
	var host := args[0] == "host"
	var id_path: String = args[1]
	root.get_node("HPlatform").cache_directory = id_path.get_base_dir().path_join("eos-host" if host else "eos-client")
	var auth := root.get_node("AuthService")
	var eos := root.get_node("EosService")
	var net := root.get_node("Net")
	_check(await auth.login_guest_async(), "Epic guest login")
	if not auth.is_online():
		quit(1)
		return
	if host:
		var host_lobby := (load(LOBBY) as PackedScene).instantiate()
		root.add_child(host_lobby)
		current_scene = host_lobby
		host_lobby._room_name.text = "The Black Rose"
		host_lobby._on_eos_host()
		_check(await _wait(func() -> bool: return eos.in_lobby(), 30), "Host Online button publishes named room")
		_check(net.multiplayer.multiplayer_peer is EOSGMultiplayerPeer, "host gameplay uses EOS P2P peer")
		(net.multiplayer.multiplayer_peer as EOSGMultiplayerPeer).peer_connection_established.connect(_connection_established)
		if eos.in_lobby():
			var file := FileAccess.open(id_path, FileAccess.WRITE)
			if file:
				file.store_string(eos.lobby_id())
				file.close()
		_check(await _wait(func() -> bool: return net.roster.size() == 2, 45), "discovered-lobby client joins host roster through P2P")
		if OS.get_environment("TEST_FORCE_EOS_RELAY") == "1":
			_check(await _wait(func() -> bool: return _network_type == 2, 5), "connection uses Epic relay")
		_check(await _wait(func() -> bool: return net.ready_peers.size() == 1, 15), "Ready button reaches host through P2P")
		_check(not host_lobby._start.disabled, "Enter Town button enables when client is ready")
		host_lobby._start.pressed.emit()
		_check(await _wait(func() -> bool: return current_scene != null and current_scene.get_node_or_null("Players") != null and current_scene.get_node("Players").get_child_count() == 2, 30), "both players spawn in Town over P2P")
		_check(await _wait(func() -> bool: return net.roster.size() == 1, 25), "client leaves before host destroys the lobby")
	else:
		_check(await _wait(func() -> bool: return FileAccess.file_exists(id_path), 45), "host published lobby id")
		var id := FileAccess.get_file_as_string(id_path).strip_edges()
		var lobby := (load(LOBBY) as PackedScene).instantiate()
		root.add_child(lobby)
		current_scene = lobby
		var found := false
		for attempt in 6:
			await lobby._on_eos_refresh()
			for i in lobby._found.size():
				if lobby._found[i].lobby_id == id:
					lobby._list.select(i)
					found = true
					break
			if found:
				break
			await create_timer(1.0).timeout
		_check(found, "host appears in Online lobbies list")
		if found:
			_check(lobby._list.get_item_text(lobby._list.get_selected_items()[0]).begins_with("The Black Rose"), "custom room name appears in list")
			await lobby._on_eos_join()
			_check(await _wait(func() -> bool: return net.roster.size() == 2, 20), "Join button connects P2P and syncs roster")
			_check(net.multiplayer.multiplayer_peer is EOSGMultiplayerPeer, "gameplay uses EOS P2P peer")
			_check(eos.in_lobby() and eos.lobby_id() == id, "client joined the selected EOS lobby")
			lobby._ready_btn.pressed.emit()
			_check(await _wait(func() -> bool: return net.ready_peers.has(root.multiplayer.get_unique_id()) or net.in_game, 10), "Ready button acknowledges over P2P")
			_check(await _wait(func() -> bool: return current_scene != null and current_scene.get_node_or_null("Players") != null and current_scene.get_node("Players").get_child_count() == 2, 30), "client enters Town and sees both players")
	print("%s live named EOS P2P lobby join" % ("FAIL" if _failed else "PASS"))
	auth.quit_game()
