extends SceneTree
var failed := false
func _check(name: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", name])
	failed = failed or not ok

func _initialize() -> void:
	var t := VoteTally.new([1, 2, 3, 4], [1, 2, 3, 4])
	_check("no votes -> nobody executed", t.result().executed == 0 and not t.result().tie)
	_check("valid vote", t.cast(1, 2))
	_check("self vote rejected", not t.cast(1, 1))
	_check("unknown voter rejected", not t.cast(9, 2))
	_check("unknown target rejected", not t.cast(1, 9))
	_check("single vote executes", t.result().executed == 2)
	t.cast(3, 2); t.cast(4, 1)
	_check("majority executes (2 vs 1)", t.result().executed == 2 and t.result().counts == {2: 2, 1: 1})
	_check("change vote moves it", t.cast(3, 1) and t.result().counts == {2: 1, 1: 2} and t.result().executed == 1)
	t.clear(4)
	_check("tie for highest -> no execution", t.result().counts == {2: 1, 1: 1} and t.result().tie and t.result().executed == 0)
	t.cast(2, 1)
	_check("a clear leader after change", t.result().executed == 1)
	_check("clear removes vote", t.clear(2) and t.vote_of(2) == 0 and t.clear(2))
	_check("ineligible voter cannot clear", not t.clear(9))
	var dead := VoteTally.new([1, 2], [1, 2, 3])  # peer 3 is a valid target but cannot vote
	_check("non-voter (dead) cannot vote", not dead.cast(3, 1))
	_check("two-way tie", (func(): dead.cast(1, 2); dead.cast(2, 1); return dead.result().tie and dead.result().executed == 0).call())
	var abst := VoteTally.new([1, 2, 3], [1, 2, 3])
	abst.cast(1, 2); abst.clear(1)
	_check("all abstain -> nobody executed", abst.result().executed == 0 and not abst.result().tie)
	quit(1 if failed else 0)
