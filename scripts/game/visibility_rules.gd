class_name VisibilityRules
extends RefCounted
## Who may be told where a player is. Enforced by the server's PositionRelay:
## positions of players an observer may not see are never sent to that observer.


static func is_night(phase: Phase.Id) -> bool:
	return phase == Phase.Id.MAFIA or phase == Phase.Id.DETECTIVE or phase == Phase.Id.DEATH_RESOLUTION \
		or phase == Phase.Id.DOCTOR


## `witness` = the server granted this observer a temporary view of the subject
## (e.g. a neighbour watching the attacker leave).
static func can_see(phase: Phase.Id, observer_role: Roles.Id, subject_role: Roles.Id,
		observer_id: int, subject_id: int, subject_presence: PresenceRules.State, witness: bool,
		observer_ghost: bool = false, subject_ghost: bool = false) -> bool:
	if observer_id == subject_id:
		return true
	if subject_ghost:  # only fellow ghosts see ghosts
		return observer_ghost and subject_presence == PresenceRules.State.OUTSIDE
	if observer_ghost:  # spectators watch everyone who is outdoors, day or night
		return subject_presence == PresenceRules.State.OUTSIDE
	if subject_presence != PresenceRules.State.OUTSIDE:
		return false  # indoors: nobody sees you
	if not is_night(phase):
		return true
	if witness:
		return true
	return phase == Phase.Id.MAFIA and observer_role == Roles.Id.MAFIA and subject_role == Roles.Id.MAFIA
