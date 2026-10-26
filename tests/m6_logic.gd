extends SceneTree
var failed := false
func _check(name: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", name])
	failed = failed or not ok

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	# Compass
	_check("heading east", Compass.heading(Vector2.ZERO, Vector2(50, 0)) == "east")
	_check("heading north is -y", Compass.heading(Vector2.ZERO, Vector2(0, -50)) == "north")
	_check("heading south-west", Compass.heading(Vector2.ZERO, Vector2(-40, 40)) == "south-west")
	_check("tiny movement has no heading", Compass.heading(Vector2.ZERO, Vector2(2, 1)) == "")
	_check("direction west", Compass.direction(Vector2(100, 0), Vector2(0, 10)) == "west")
	_check("direction south", Compass.direction(Vector2.ZERO, Vector2(10, 90)) == "south")
	var near := Compass.nearest({"a": Vector2(0, 0), "b": Vector2(100, 0), "c": Vector2(300, 0), "d": Vector2(50, 0)}, Vector2(0, 0), 2, "a")
	_check("nearest excludes origin, sorted", near == ["d", "b"])
	# Visibility
	var P := Phase.Id
	var R := Roles.Id
	var O := PresenceRules.State.OUTSIDE
	_check("day: outdoor players visible", VisibilityRules.can_see(P.DAY, R.CITIZEN, R.CITIZEN, 2, 3, O, false))
	_check("indoors never visible", not VisibilityRules.can_see(P.DAY, R.CITIZEN, R.CITIZEN, 2, 3, PresenceRules.State.HOME, false))
	_check("night: stranger cannot see outdoor mafia", not VisibilityRules.can_see(P.MAFIA, R.CITIZEN, R.MAFIA, 2, 3, O, false))
	_check("night: detective cannot see outdoor mafia", not VisibilityRules.can_see(P.MAFIA, R.DETECTIVE, R.MAFIA, 2, 3, O, false))
	_check("night: mafia see mafia", VisibilityRules.can_see(P.MAFIA, R.MAFIA, R.MAFIA, 2, 3, O, false))
	_check("night: witness sees attacker", VisibilityRules.can_see(P.MAFIA, R.DETECTIVE, R.MAFIA, 2, 3, O, true))
	_check("always see yourself", VisibilityRules.can_see(P.MAFIA, R.CITIZEN, R.CITIZEN, 2, 2, PresenceRules.State.HOME, false))
	# ghosts
	_check("ghost sees outdoor mafia at night", VisibilityRules.can_see(P.MAFIA, R.CITIZEN, R.MAFIA, 2, 3, O, false, true, false))
	_check("ghost sees outdoor day players", VisibilityRules.can_see(P.DAY, R.CITIZEN, R.CITIZEN, 2, 3, O, false, true, false))
	_check("ghost does not see indoors", not VisibilityRules.can_see(P.DAY, R.CITIZEN, R.CITIZEN, 2, 3, PresenceRules.State.HOME, false, true, false))
	_check("living never see ghosts", not VisibilityRules.can_see(P.DAY, R.CITIZEN, R.CITIZEN, 2, 3, O, false, false, true) and not VisibilityRules.can_see(P.MAFIA, R.MAFIA, R.CITIZEN, 2, 3, O, true, false, true))
	_check("ghosts see ghosts", VisibilityRules.can_see(P.DAY, R.CITIZEN, R.CITIZEN, 2, 3, O, false, true, true))
	# LifeTracker
	var mc := MatchController.new()
	mc.settings = MatchSettings.new()
	mc.settings.dying_duration = 0.3
	root.add_child(mc)
	var lt := LifeTracker.new()
	lt.match_controller = mc
	root.add_child(lt)
	var died: Array = []
	lt.died.connect(func(id): died.append(id))
	_check("starts alive", lt.is_alive(5))
	_check("damage alive -> dying", lt.damage(5) and lt.state_of(5) == LifeState.Id.DYING)
	_check("cannot damage dying twice", not lt.damage(5))
	_check("other players unaffected", lt.is_alive(6))
	await create_timer(0.6).timeout
	_check("dying -> dead after timer", lt.state_of(5) == LifeState.Id.DEAD and died == [5])
	_check("cannot damage dead", not lt.damage(5))
	lt.damage(6)
	lt._on_phase_changed(Phase.Id.DEATH_RESOLUTION)
	_check("death resolution finalises pending dying", lt.state_of(6) == LifeState.Id.DEAD)
	quit(1 if failed else 0)
