extends SceneTree
var failed := false
func _check(name: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", name])
	failed = failed or not ok

func _initialize() -> void:
	var s := MatchSettings.new()
	_check("5 players rejected", RoleAssigner.validate(5, s) != "")
	_check("11 players rejected", RoleAssigner.validate(11, s) != "")
	for n in range(6, 11):
		_check("%d players valid" % n, RoleAssigner.validate(n, s) == "")
		var ids := range(1, n + 1)
		var roles := RoleAssigner.assign(ids, s, RandomNumberGenerator.new())
		var c := {Roles.Id.MAFIA: 0, Roles.Id.DETECTIVE: 0, Roles.Id.CITIZEN: 0}
		for id in roles: c[roles[id]] += 1
		_check("%d: counts add up, 1 detective, mafia < town" % n,
			roles.size() == n and c[Roles.Id.DETECTIVE] == 1 and c[Roles.Id.MAFIA] >= 1 and c[Roles.Id.MAFIA] < n - c[Roles.Id.MAFIA])
	var bad := MatchSettings.new()
	bad.mafia_count = 4
	_check("4 mafia of 6 rejected", RoleAssigner.validate(6, bad) != "")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var a := RoleAssigner.assign(range(1, 9), s, rng)
	rng.seed = 7
	_check("seeded assignment deterministic", a == RoleAssigner.assign(range(1, 9), s, rng))
	# presence rules
	_check("citizen home at night", not PresenceRules.may_be_outside(Phase.Id.MAFIA, Roles.Id.CITIZEN) and not PresenceRules.may_be_outside(Phase.Id.DETECTIVE, Roles.Id.CITIZEN))
	_check("mafia out only in mafia phase", PresenceRules.may_be_outside(Phase.Id.MAFIA, Roles.Id.MAFIA) and not PresenceRules.may_be_outside(Phase.Id.DETECTIVE, Roles.Id.MAFIA))
	_check("detective out only in detective phase", PresenceRules.may_be_outside(Phase.Id.DETECTIVE, Roles.Id.DETECTIVE) and not PresenceRules.may_be_outside(Phase.Id.MAFIA, Roles.Id.DETECTIVE))
	_check("everyone home in death resolution", not PresenceRules.may_be_outside(Phase.Id.DEATH_RESOLUTION, Roles.Id.MAFIA))
	_check("day free for all", PresenceRules.may_be_outside(Phase.Id.DAY, Roles.Id.CITIZEN))
	_check("hideout mafia-only, mafia phase only", PresenceRules.may_enter_hideout(Phase.Id.MAFIA, Roles.Id.MAFIA) and not PresenceRules.may_enter_hideout(Phase.Id.MAFIA, Roles.Id.DETECTIVE) and not PresenceRules.may_enter_hideout(Phase.Id.DAY, Roles.Id.MAFIA))
	# clock
	_check("mafia phase start 12:00 AM", TownClock.format(TownClock.minutes(Phase.Id.MAFIA, 90, 90)) == "12:00 AM")
	_check("detective phase start 1:30 AM", TownClock.format(TownClock.minutes(Phase.Id.DETECTIVE, 90, 90)) == "1:30 AM")
	_check("detective phase end 3:00 AM", TownClock.format(TownClock.minutes(Phase.Id.DETECTIVE, 0, 90)) == "3:00 AM")
	_check("lobby has no clock", TownClock.minutes(Phase.Id.LOBBY, 0, 0) == -1)
	quit(1 if failed else 0)
