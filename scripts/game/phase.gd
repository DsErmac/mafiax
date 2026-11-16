class_name Phase
extends RefCounted
## Match phases and the allowed transition graph.

enum Id { LOBBY, DAY, VOTING, EXECUTION, MAFIA, DETECTIVE, DEATH_RESOLUTION, MORNING, GAME_OVER, DOCTOR }

## Where each phase goes when its timer runs out.
const NEXT := {
	Id.DAY: Id.VOTING,
	Id.VOTING: Id.EXECUTION,
	Id.EXECUTION: Id.MAFIA,
	Id.DOCTOR: Id.MAFIA,
	Id.MAFIA: Id.DETECTIVE,
	Id.DETECTIVE: Id.DEATH_RESOLUTION,
	Id.DEATH_RESOLUTION: Id.MORNING,
	Id.MORNING: Id.DAY,
}

## Extra legal edges beyond NEXT.
const EXTRA := {
	Id.LOBBY: [Id.DAY],
	Id.EXECUTION: [Id.GAME_OVER, Id.DOCTOR],
	Id.DEATH_RESOLUTION: [Id.GAME_OVER],
	Id.GAME_OVER: [Id.LOBBY],
}


## Where `from` goes when its timer runs out; the Doctor's phase exists only when a Doctor plays.
static func next_of(from: Id, doctor_in_game: bool) -> Id:
	if from == Id.EXECUTION and doctor_in_game:
		return Id.DOCTOR
	return NEXT.get(from, from)


static func is_legal(from: Id, to: Id) -> bool:
	if NEXT.get(from, -1) == to:
		return true
	if to in EXTRA.get(from, []):
		return true
	# Aborting (host termination) is allowed from any running phase.
	return to == Id.GAME_OVER and from != Id.LOBBY and from != Id.GAME_OVER


static func label(id: Id) -> String:
	return str(Id.find_key(id)).capitalize()
