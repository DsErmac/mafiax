class_name VoiceRules
extends RefCounted
## Who may talk to whom. Pure rules; the server feeds them and tells each player privately
## which voices they may hear and whether their own mic may transmit.
##
##  Lobby / Game over : everybody hears everybody.
##  Day, Voting, Gallows, Morning : the living talk to each other (like the town chat).
##  Night : silence - except Mafia inside their hideout during the Mafia phase.
##  Dying / dead (before becoming a ghost) : silent.
##  Ghosts : hear everyone (they spectate), but only ghosts can hear them.


## players: peer -> {"role": Roles.Id, "life": LifeState.Id, "presence": PresenceRules.State}
## returns: peer -> {"hear": Array[int] (sorted), "speak": bool}
static func compute(phase: Phase.Id, players: Dictionary) -> Dictionary:
	var out := {}
	for listener in players:
		var hear: Array[int] = []
		for speaker in players:
			if speaker != listener and can_hear(phase, players[listener], players[speaker]):
				hear.append(speaker)
		hear.sort()
		out[listener] = {"hear": hear, "speak": can_speak(phase, players[listener])}
	return out


static func can_speak(phase: Phase.Id, p: Dictionary) -> bool:
	var life: LifeState.Id = p.life
	if phase == Phase.Id.LOBBY or phase == Phase.Id.GAME_OVER:
		return true
	if life == LifeState.Id.GHOST:
		return true  # but only ghosts can hear it (see can_hear)
	if life != LifeState.Id.ALIVE:
		return false
	match phase:
		Phase.Id.DAY, Phase.Id.VOTING, Phase.Id.EXECUTION, Phase.Id.MORNING:
			return true
		Phase.Id.MAFIA:
			return p.role == Roles.Id.MAFIA and p.presence == PresenceRules.State.HIDEOUT
	return false


static func can_hear(phase: Phase.Id, listener: Dictionary, speaker: Dictionary) -> bool:
	if not can_speak(phase, speaker):
		return false
	if phase == Phase.Id.LOBBY or phase == Phase.Id.GAME_OVER:
		return true
	var l: LifeState.Id = listener.life
	var s: LifeState.Id = speaker.life
	if l == LifeState.Id.GHOST:
		return true  # spectators hear every voice that is actually being transmitted
	if s == LifeState.Id.GHOST:
		return false  # the living never hear ghosts
	if l != LifeState.Id.ALIVE:
		return false
	if phase == Phase.Id.MAFIA:
		return listener.role == Roles.Id.MAFIA and listener.presence == PresenceRules.State.HIDEOUT
	return true


## Gain 0..1 for a speaker at `distance` pixels (proximity voice by day).
static func proximity_gain(distance: float, full_range: float = 260.0, fade_range: float = 760.0, floor_gain: float = 0.18) -> float:
	if distance <= full_range:
		return 1.0
	return clampf(1.0 - (distance - full_range) / fade_range, floor_gain, 1.0)
