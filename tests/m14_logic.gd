extends SceneTree
## Doctor / Jester rules that need no networking.
var failed := false
func _check(name: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", name])
	failed = failed or not ok

func _initialize() -> void:
	var s := MatchSettings.new()
	s.doctor_count = 1
	s.jester_count = 1
	_check("6 players with doctor + jester valid", RoleAssigner.validate(6, s) == "")
	var roles := RoleAssigner.assign(range(1, 7), s, RandomNumberGenerator.new())
	var c := {}
	for id in roles:
		c[roles[id]] = c.get(roles[id], 0) + 1
	_check("exactly one doctor, one jester, one detective", c.get(Roles.Id.DOCTOR, 0) == 1 and c.get(Roles.Id.JESTER, 0) == 1 and c.get(Roles.Id.DETECTIVE, 0) == 1)
	_check("everybody has a role", roles.size() == 6 and not roles.values().has(Roles.Id.UNKNOWN))
	s.doctor_count = 2
	_check("two doctors rejected", RoleAssigner.validate(6, s) != "")
	s.doctor_count = 1
	s.mafia_count = 3
	s.min_players = 3
	_check("too many special roles for the table rejected", RoleAssigner.validate(5, s) != "")

	# phase graph
	_check("no doctor: execution -> mafia", Phase.next_of(Phase.Id.EXECUTION, false) == Phase.Id.MAFIA)
	_check("doctor: execution -> doctor -> mafia", Phase.next_of(Phase.Id.EXECUTION, true) == Phase.Id.DOCTOR and Phase.next_of(Phase.Id.DOCTOR, true) == Phase.Id.MAFIA)
	_check("doctor edges are legal", Phase.is_legal(Phase.Id.EXECUTION, Phase.Id.DOCTOR) and Phase.is_legal(Phase.Id.DOCTOR, Phase.Id.MAFIA))
	_check("doctor cannot jump to detective", not Phase.is_legal(Phase.Id.DOCTOR, Phase.Id.DETECTIVE))
	var ms := MatchSettings.new()
	ms.time_scale = 100.0
	ms.doctor_count = 1
	var m := MatchStateMachine.new(ms)
	m.start()
	var seen: Array = []
	m.phase_changed.connect(func(_o, n): seen.append(n))
	for i in 3000:
		m.tick(0.05)
		if m.day_number == 2:
			break
	_check("cycle with doctor", seen == [Phase.Id.VOTING, Phase.Id.EXECUTION, Phase.Id.DOCTOR, Phase.Id.MAFIA, Phase.Id.DETECTIVE, Phase.Id.DEATH_RESOLUTION, Phase.Id.MORNING, Phase.Id.DAY])

	# presence + visibility
	_check("only the doctor roams in the doctor phase", PresenceRules.may_be_outside(Phase.Id.DOCTOR, Roles.Id.DOCTOR) and not PresenceRules.may_be_outside(Phase.Id.DOCTOR, Roles.Id.MAFIA) and not PresenceRules.may_be_outside(Phase.Id.DOCTOR, Roles.Id.DETECTIVE) and not PresenceRules.may_be_outside(Phase.Id.DOCTOR, Roles.Id.JESTER))
	_check("doctor phase is night", VisibilityRules.is_night(Phase.Id.DOCTOR))
	_check("doctor invisible to the town", not VisibilityRules.can_see(Phase.Id.DOCTOR, Roles.Id.CITIZEN, Roles.Id.DOCTOR, 2, 3, PresenceRules.State.OUTSIDE, false))

	# win rules: jester counts as non-mafia for parity
	_check("jester alive counts for the town side", WinRules.evaluate({1: Roles.Id.MAFIA, 2: Roles.Id.CITIZEN, 3: Roles.Id.JESTER}, [1, 2, 3]) == WinRules.Winner.NONE)
	_check("jester label", WinRules.label(WinRules.Winner.JESTER).contains("Jester"))
	quit(1 if failed else 0)
