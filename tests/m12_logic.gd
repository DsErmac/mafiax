extends SceneTree
var failed := false
func _check(name: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", name])
	failed = failed or not ok

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var net := root.get_node("Net")
	net.set_match_options(2, 9.0)
	_check("host options are clamped (min 3, speed 3)", net.match_options == {"min_players": 3, "speed": 3.0, "doctor": false, "jester": false})
	net.set_match_options(5, 2.0)
	_check("valid options are kept", net.match_options == {"min_players": 5, "speed": 2.0, "doctor": false, "jester": false})
	var shared: MatchSettings = load("res://resources/settings/default_match_settings.tres")
	var mc := MatchController.new()
	mc.settings = shared
	root.add_child(mc)
	_check("match controller applies the options on its own copy", mc.settings.min_players == 5 and mc.settings.time_scale == 2.0 and mc.settings != shared)
	_check("the shared settings resource is untouched", shared.min_players == 6 and shared.time_scale == 1.0)
	_check("scaled durations follow the speed option", is_equal_approx(mc.settings.duration_of(Phase.Id.DAY), 60.0))
	_check("validation uses the lowered minimum", RoleAssigner.validate(5, mc.settings) == "" and RoleAssigner.validate(4, mc.settings) != "")
	net.set_match_options(6, 1.0)
	# voice: personal mutes
	var v := root.get_node("VoiceService")
	v.set_peer_muted(42, true)
	_check("a muted player stays muted until unmuted", v.is_peer_muted(42) and not v.is_peer_muted(43))
	v.set_peer_muted(42, false)
	_check("unmuting works", not v.is_peer_muted(42))
	# names while practising alone
	_check("offline you are called by your nickname", PlayerNames.of(1) == root.get_node("GameSettings").nickname)
	# quit guard
	_check("close requests are handled by the auth service", not get_root().get_tree().auto_accept_quit)
	quit(1 if failed else 0)
