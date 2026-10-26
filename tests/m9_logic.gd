extends SceneTree
var failed := false
func _check(name: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", name])
	failed = failed or not ok

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var mc := MatchController.new()
	mc.settings = MatchSettings.new()
	mc.settings.dying_duration = 10.0
	root.add_child(mc)
	var lt := LifeTracker.new()
	lt.match_controller = mc
	root.add_child(lt)
	var lw := LastWords.new()
	lw.life = lt
	root.add_child(lw)
	_check("alive cannot give last words", not lw.server_submit(7, "hi"))
	lt.damage(7)
	_check("empty sentence rejected", not lw.server_submit(7, "   "))
	_check("dying player gives last words", lw.server_submit(7, "  the butler did it  "))
	_check("sentence stored trimmed", lw.sentence_of(7) == "the butler did it")
	_check("second sentence rejected (locked)", not lw.server_submit(7, "no wait") and lw.sentence_of(7) == "the butler did it")
	lt.damage(8)
	_check("long sentence is cut to the limit", lw.server_submit(8, "x".repeat(500)) and lw.sentence_of(8).length() == LastWords.MAX_LEN)
	lt.damage(9)
	lt._kill(9)
	_check("dead player cannot give last words", not lw.server_submit(9, "too late"))
	_check("take() hands the sentence over once", lw.take(7) == "the butler did it" and lw.take(7) == "")
	_check("ghost only from dead", not lt.to_ghost(7) and lt.to_ghost(9) and lt.state_of(9) == LifeState.Id.GHOST)
	_check("ghost cannot be damaged or revived", not lt.damage(9) and not lt.to_ghost(9))
	lt._kill(7)
	_check("ghostify_dead converts only dead players", lt.ghostify_dead() == [7] and lt.state_of(8) == LifeState.Id.DYING)
	lt.force_dead(8)
	_check("force_dead works from Dying and never revives a ghost", lt.state_of(8) == LifeState.Id.DEAD and (func(): lt.force_dead(9); return lt.state_of(9) == LifeState.Id.GHOST).call())
	quit(1 if failed else 0)
