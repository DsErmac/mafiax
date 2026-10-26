extends SceneTree
var failed := false
func _check(name: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", name])
	failed = failed or not ok

func _p(role: Roles.Id, life: LifeState.Id, pres: PresenceRules.State = PresenceRules.State.OUTSIDE) -> Dictionary:
	return {"role": role, "life": life, "presence": pres}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var P := Phase.Id
	var R := Roles.Id
	var L := LifeState.Id
	var H := PresenceRules.State.HIDEOUT
	var HOME := PresenceRules.State.HOME
	# players: 1 mafia, 2 mafia, 3 detective, 4 citizen, 5 citizen, 6 ghost, 7 dying citizen
	var world := {
		1: _p(R.MAFIA, L.ALIVE), 2: _p(R.MAFIA, L.ALIVE), 3: _p(R.DETECTIVE, L.ALIVE),
		4: _p(R.CITIZEN, L.ALIVE), 5: _p(R.CITIZEN, L.ALIVE), 6: _p(R.CITIZEN, L.GHOST), 7: _p(R.CITIZEN, L.DYING),
	}
	var lobby := VoiceRules.compute(P.LOBBY, world)
	_check("lobby: everybody hears everybody", lobby[4].hear == [1, 2, 3, 5, 6, 7] and lobby[4].speak)
	var day := VoiceRules.compute(P.DAY, world)
	_check("day: the living hear the living", day[4].hear == [1, 2, 3, 5] and day[4].speak)
	_check("day: the living never hear ghosts or the dying", not day[4].hear.has(6) and not day[4].hear.has(7))
	_check("day: ghosts hear every living voice", day[6].hear == [1, 2, 3, 4, 5] and day[6].speak)
	_check("day: ghosts are not heard by the living but by ghosts", not day[1].hear.has(6))
	_check("day: dying players are silent and deaf", not day[7].speak and day[7].hear.is_empty())
	var ghosts2 := world.duplicate(true)
	ghosts2[8] = _p(R.CITIZEN, L.GHOST)
	var d2 := VoiceRules.compute(P.DAY, ghosts2)
	_check("day: ghosts hear other ghosts", d2[6].hear.has(8) and d2[8].hear.has(6))
	for ph in [P.VOTING, P.EXECUTION, P.MORNING]:
		_check("%s: same as day" % Phase.label(ph), VoiceRules.compute(ph, world)[4].hear == day[4].hear)
	# night
	var night_world := world.duplicate(true)
	var n0 := VoiceRules.compute(P.MAFIA, night_world)
	_check("night: citizens and detective hear nothing and cannot speak", n0[4].hear.is_empty() and not n0[4].speak and n0[3].hear.is_empty() and not n0[3].speak)
	_check("night: mafia at home hear nothing", n0[1].hear.is_empty() and not n0[1].speak)
	night_world[1].presence = H
	night_world[2].presence = H
	var n1 := VoiceRules.compute(P.MAFIA, night_world)
	_check("night: mafia in the hideout hear each other", n1[1].hear == [2] and n1[1].speak and n1[2].hear == [1])
	_check("night: nobody else hears the hideout", n1[4].hear.is_empty() and n1[3].hear.is_empty())
	_check("night: ghosts overhear the hideout", n1[6].hear == [1, 2])
	night_world[2].presence = HOME
	var n2 := VoiceRules.compute(P.MAFIA, night_world)
	_check("night: a mafia at home is cut off from the hideout", n2[1].hear.is_empty() and not n2[2].speak)
	night_world[1].life = L.DYING
	_check("night: a dying mafia falls silent", not VoiceRules.compute(P.MAFIA, night_world)[1].speak)
	for ph in [P.DETECTIVE, P.DEATH_RESOLUTION]:
		var nd := VoiceRules.compute(ph, world)
		_check("%s: living are silent, ghosts still talk" % Phase.label(ph), nd[1].hear.is_empty() and not nd[1].speak and nd[6].speak)
	var mafia_phase_det_in_hideout := world.duplicate(true)
	mafia_phase_det_in_hideout[3].presence = H
	_check("night: a non-mafia in the hideout is still deaf", VoiceRules.compute(P.MAFIA, mafia_phase_det_in_hideout)[3].hear.is_empty())
	var over := VoiceRules.compute(P.GAME_OVER, world)
	_check("game over: everybody talks to everybody again", over[4].hear == [1, 2, 3, 5, 6, 7])
	_check("proximity: full volume nearby, quieter far away, never silent",
		VoiceRules.proximity_gain(100.0) == 1.0 and VoiceRules.proximity_gain(600.0) < 1.0 and VoiceRules.proximity_gain(5000.0) >= 0.18)
	_check("proximity: monotonic", VoiceRules.proximity_gain(300.0) >= VoiceRules.proximity_gain(500.0))

	# achievements
	var ids := {}
	var unique := true
	for d in AchievementDefs.ALL:
		if ids.has(d.id):
			unique = false
		ids[d.id] = true
	_check("achievement ids are unique and complete", unique and AchievementDefs.ALL.size() >= 15 and AchievementDefs.find("rookie").goal == 1)
	var svc := root.get_node("AchievementService")
	svc.use_test_profile("unit_test")
	var seen: Array = []
	svc.unlocked.connect(func(d): seen.append(d.id))
	svc.report("matches_played")
	_check("first match unlocks Rookie only", seen == ["rookie"] and svc.is_unlocked("rookie") and not svc.is_unlocked("seasoned"))
	for i in 9:
		svc.report("matches_played")
	_check("ten matches unlock Seasoned Citizen", svc.is_unlocked("seasoned") and svc.value("matches_played") == 10.0)
	svc.report("matches_played")
	_check("an unlocked achievement does not fire twice", seen.count("rookie") == 1 and seen.count("seasoned") == 1)
	svc.report("kills", 5)
	_check("one counter can finish several achievements", svc.is_unlocked("first_blood") and svc.is_unlocked("mastermind"))
	svc.report("nonexistent_stat", 3)
	svc.report("votes_cast", 0)
	_check("unknown stats and zero amounts change nothing", svc.value("votes_cast") == 0.0)
	var pts: int = svc.points()
	_check("points add up", pts == 10 + 40 + 20 + 45)
	svc.use_test_profile("unit_test")  # reload from disk
	_check("progress is saved and reloaded", svc.is_unlocked("rookie") and svc.value("kills") == 5.0)
	for i in 70:
		svc.report_voice(1.0)
	_check("voice time counts whole seconds", svc.value("voice_seconds") >= 69.0 and svc.is_unlocked("loud_clear"))
	svc.drop_test_profile()
	# names / sanitising
	_check("auth labels", root.get_node("AuthService").LABELS.size() == 4)
	quit(1 if failed else 0)
