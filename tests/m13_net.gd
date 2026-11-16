extends SceneTree
## Lobby moderation over ENet: ready-up, kick, ban.
##   godot --headless --script res://tests/m13_net.gd -- server
##   godot --headless --script res://tests/m13_net.gd -- client
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var net := root.get_node("Net")
	if OS.get_cmdline_user_args()[0] == "server":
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


func _check(name: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", name])
	failed = failed or not ok


func _server(net: Node) -> void:
	var joins := [0]
	root.multiplayer.peer_connected.connect(func(_i: int) -> void: joins[0] += 1)
	_check("host ok", net.host() == OK)
	_check("client connected", await _wait(func(): return root.multiplayer.get_peers().size() == 1, 25))
	var cid: int = root.multiplayer.get_peers()[0]
	_check("host needs no ready, client is not ready", await _wait(func(): return net.roster.has(cid) and net.not_ready_names().size() == 1, 5))
	_check("client ready reaches the server", await _wait(func(): return net.ready_peers.has(cid)))
	_check("all ready afterwards", net.not_ready_names().is_empty())
	net.kick(cid, true)
	_check("kicked client disconnects", await _wait(func(): return root.multiplayer.get_peers().is_empty(), 10))
	_check("ban recorded address", net.banned_addresses.size() == 1)
	_check("ready flag cleared on leave", not net.ready_peers.has(cid))
	# the same client tries again and must be dropped again
	_check("banned client reconnects but is dropped again", await _wait(func(): return joins[0] >= 2, 25) and await _wait(func(): return root.multiplayer.get_peers().is_empty(), 10))
	await create_timer(1.0).timeout


func _client(net: Node) -> void:
	var reasons: Array = []
	net.server_disconnected.connect(func() -> void: reasons.append(net.disconnect_reason))
	_check("join ok", net.join("127.0.0.1") == OK)
	_check("connected", await _wait(func(): return root.multiplayer.has_multiplayer_peer() and root.multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED, 20))
	await create_timer(0.5).timeout
	net.set_ready(true)
	_check("kicked with a reason", await _wait(func(): return reasons.size() == 1 and reasons[0].contains("banned"), 15))
	await create_timer(1.0).timeout
	net.join("127.0.0.1")
	_check("rejoin attempt dropped again", await _wait(func(): return reasons.size() == 2 and reasons[1].contains("banned"), 20))
