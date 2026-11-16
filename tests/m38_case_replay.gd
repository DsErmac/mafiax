extends SceneTree

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", label])
	failed = failed or not ok


func _run() -> void:
	var tally := VoteTally.new([1, 2, 3], [1, 2, 3])
	tally.cast(1, 2)
	var first := tally.snapshot()
	tally.cast(1, 3)
	_check("ballot snapshot is stable after a changed vote", int(first.get(1, 0)) == 2 and int(tally.snapshot().get(1, 0)) == 3)
	var roles := {1: Roles.Id.DETECTIVE, 2: Roles.Id.MAFIA, 3: Roles.Id.DOCTOR}
	var events := [
		{"day": 1, "kind": "ballot", "votes": {1: 2, 3: 2}, "executed": 0, "tie": true},
		{"day": 1, "kind": "care", "actor": 3, "target": 1},
		{"day": 1, "kind": "inspect", "actor": 1, "target": 2},
		{"day": 1, "kind": "strike", "actor": 2, "target": 1, "blocked": true},
	]
	var lines := GameOverPanel.replay_lines([], [[]], roles, events)
	var joined := ""
	for line in lines:
		joined += str(line.text) + "\n"
	_check("final ballots identify each voter and target", joined.contains("voted for") and joined.contains("ballot tied"))
	_check("Doctor's successful save appears in final record", joined.contains("protected") and joined.contains("Doctor saved"))
	_check("Detective result names the actual inspected role", joined.contains("inspected") and joined.contains("Mafia"))
	_check("public morning with no death remains visible", joined.contains("nobody died"))
	_check("ballot appears before night actions", int(lines[0].get("order", -1)) == 0 and lines[0].kind == "day")
	var judge := WinJudge.new()
	_check("new WinJudge has no exposed replay before game over", judge.replay_events.is_empty() and judge.revealed_roles.is_empty())
	quit(1 if failed else 0)
