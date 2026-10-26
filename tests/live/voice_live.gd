extends SceneTree
## LIVE test (needs config/eos_credentials.cfg and internet; uses guest accounts):
##   godot --headless --script res://tests/live/voice_live.gd -- host
##   godot --headless --script res://tests/live/voice_live.gd -- join
## Checks the whole voice chain except the actual audio: EOS login, EOS lobby with RTC room,
## sharing the room id over the game connection, joining it, identity mapping, and applying
## per-participant receive/send settings.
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

func _run() -> void:
	var host := OS.get_cmdline_user_args()[0] == "host"
	var auth := root.get_node("AuthService")
	var net := root.get_node("Net")
	var eos := root.get_node("EosService")
	var voice := root.get_node("VoiceService")
	_check("guest sign-in", await auth.login_guest_async())
	if host:
		_check("host the game", net.host() == OK)
		_check("create the EOS lobby with a voice room", await eos.create_lobby_async("127.0.0.1", 7777, 10, true))
		voice.announce_room(eos.lobby_id())
		_check("host voice is ACTIVE", await _wait(func(): return voice.state == voice.State.ACTIVE, 20))
		_check("a guest joins the game", await _wait(func(): return root.multiplayer.get_peers().size() == 1, 60))
		var peer: int = root.multiplayer.get_peers()[0]
		_check("peer <-> EOS id mapping known", net.puid_of(peer) != "" and net.peer_of_puid(net.puid_of(peer)) == peer)
		_check("both are in the voice room", await _wait(func(): return eos.lobby != null and eos.lobby.members.size() == 2, 20))
		voice.set_policy([peer], true)
		var puid: String = net.puid_of(peer)
		_check("policy: listening to the guest is switched on", await _wait(func(): return voice._applied_recv.get(puid, {}).get("on", false), 5))
		voice.set_policy([], true)
		_check("policy: ...and off again", await _wait(func(): return voice._applied_recv.get(puid, {}).get("on", true) == false, 5))
		voice.toggle_mute()
		_check("muting stops our transmission", await _wait(func(): return voice._applied_send == 2, 5))
		voice.toggle_mute()
		_check("unmuting resumes it", await _wait(func(): return voice._applied_send == 1, 5))
		voice.set_policy([], false)
		_check("policy can forbid speaking", await _wait(func(): return voice._applied_send == 2, 5))
		await create_timer(3.0).timeout
		await eos.leave_async()
	else:
		_check("join the host's game", net.join("127.0.0.1") == OK)
		_check("host announced a voice room", await _wait(func(): return net.voice_room_id != "", 30))
		_check("voice joins the room by itself", await _wait(func(): return voice.state == voice.State.ACTIVE, 30))
		_check("the roster carries the host's EOS id", await _wait(func(): return net.puid_of(1) != "", 10))
		await create_timer(12.0).timeout
		await eos.leave_async()
	quit(1 if failed else 0)
