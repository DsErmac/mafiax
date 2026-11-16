class_name PresenceRules
extends RefCounted
## Who may be outside their house in each phase. Pure rules, used by the server.

enum State { OUTSIDE, HOME, HIDEOUT }


static func may_be_outside(phase: Phase.Id, role: Roles.Id) -> bool:
	match phase:
		Phase.Id.MAFIA:
			return role == Roles.Id.MAFIA
		Phase.Id.DETECTIVE:
			return role == Roles.Id.DETECTIVE
		Phase.Id.DOCTOR:
			return role == Roles.Id.DOCTOR
		Phase.Id.DEATH_RESOLUTION:
			return false
		_:
			return true


static func may_enter_hideout(phase: Phase.Id, role: Roles.Id) -> bool:
	return phase == Phase.Id.MAFIA and role == Roles.Id.MAFIA
