class_name WinRules
extends RefCounted
## Pure victory rules. Town wins when no Mafia is left alive; Mafia win when the living
## Mafia are at least as many as the living Town (parity). If both happen at once
## (nobody left alive) the Town is credited, since no Mafia remains.

enum Winner { NONE, TOWN, MAFIA, JESTER }


## `roles`: peer -> Roles.Id of every participant; `alive`: peers still Alive.
static func evaluate(roles: Dictionary, alive: Array) -> Winner:
	if roles.is_empty():
		return Winner.NONE
	var mafia := 0
	var town := 0
	for id in alive:
		if not roles.has(id):
			continue  # spectators and strangers never count
		if roles[id] == Roles.Id.MAFIA:
			mafia += 1
		else:
			town += 1
	if mafia == 0:
		return Winner.TOWN
	if mafia >= town:
		return Winner.MAFIA
	return Winner.NONE


static func label(w: Winner) -> String:
	match w:
		Winner.TOWN: return "The Town wins!"
		Winner.MAFIA: return "The Mafia wins!"
		Winner.JESTER: return "The Jester wins! They tricked the Town into hanging them."
	return "The match ended early."
