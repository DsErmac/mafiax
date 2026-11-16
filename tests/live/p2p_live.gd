extends SceneTree
## Two guest processes connect through EOSGMultiplayerPeer with no ENet socket.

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
		quit(1)
		return
	var host := args[0] == "host"
	var id_path: String = args[1]
	root.get_node("HPlatform").cache_directory = id_path.get_base_dir().path_join("eos-host" if host else "eos-client")
	var auth := root.get_node("AuthService")
	var net := root.get_node("Net")
	_check(await auth.login_guest_async(), "EOS guest login")
	if not auth.is_online():
		quit(1)
		return
	if host:
		_check(net.host_eos() == OK, "EOS P2P server starts")
		var file := FileAccess.open(id_path, FileAccess.WRITE)
		if file:
			file.store_string(auth.product_user_id)
			file.close()
		_check(await _wait(func() -> bool: return net.roster.size() == 2, 45), "EOS P2P client joins roster")
		_check(await _wait(func() -> bool: return net.roster.size() == 1, 25), "EOS P2P client disconnects")
	else:
		_check(await _wait(func() -> bool: return FileAccess.file_exists(id_path), 45), "host ID published")
		var host_puid := FileAccess.get_file_as_string(id_path).strip_edges()
		_check(net.join_eos(host_puid) == OK, "EOS P2P client starts")
		_check(await _wait(func() -> bool: return net.roster.size() == 2, 35), "EOS P2P roster syncs")
	print("%s live EOS P2P" % ("FAIL" if _failed else "PASS"))
	auth.quit_game()
