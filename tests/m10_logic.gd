extends SceneTree
var failed := false
func _check(name: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", name])
	failed = failed or not ok

func _initialize() -> void:
	var M := Roles.Id.MAFIA
	var D := Roles.Id.DETECTIVE
	var C := Roles.Id.CITIZEN
	var W := WinRules.Winner
	var roles := {1: M, 2: M, 3: D, 4: C, 5: C, 6: C}
	_check("fresh match: nobody has won", WinRules.evaluate(roles, [1, 2, 3, 4, 5, 6]) == W.NONE)
	_check("no mafia left -> Town", WinRules.evaluate(roles, [3, 4, 5]) == W.TOWN)
	_check("one mafia vs three town -> continues", WinRules.evaluate(roles, [1, 3, 4, 5]) == W.NONE)
	_check("parity -> Mafia (1 v 1)", WinRules.evaluate(roles, [1, 4]) == W.MAFIA)
	_check("parity -> Mafia (2 v 2)", WinRules.evaluate(roles, [1, 2, 3, 4]) == W.MAFIA)
	_check("mafia outnumber town -> Mafia", WinRules.evaluate(roles, [1, 2, 4]) == W.MAFIA)
	_check("2 mafia vs 3 town -> continues", WinRules.evaluate(roles, [1, 2, 3, 4, 5]) == W.NONE)
	_check("everyone dead -> Town (no mafia left)", WinRules.evaluate(roles, []) == W.TOWN)
	_check("spectators / strangers never count", WinRules.evaluate(roles, [1, 4, 99, 98, 97]) == W.MAFIA and WinRules.evaluate(roles, [1, 3, 4, 5, 99, 98, 97]) == W.NONE)
	_check("no role table (lobby) -> nothing", WinRules.evaluate({}, [1, 2]) == W.NONE)
	_check("labels", WinRules.label(W.TOWN).contains("Town") and WinRules.label(W.MAFIA).contains("Mafia") and WinRules.label(W.NONE).contains("early"))
	# a leaving player's vote and the votes against them disappear
	var t := VoteTally.new([1, 2, 3, 4], [1, 2, 3, 4])
	t.cast(1, 3); t.cast(2, 3); t.cast(3, 4); t.cast(4, 2)
	t.remove_player(3)
	_check("leaver's own vote and votes for them are removed", t.counts() == {2: 1} and t.result().executed == 2)
	_check("leaver is no longer a voter or candidate", not t.cast(3, 1) and not t.cast(1, 3))
	quit(1 if failed else 0)
