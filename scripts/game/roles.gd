class_name Roles
extends RefCounted
## Role ids and display helpers. Hidden roles live only on the server (RoleDirector).

enum Id { UNKNOWN, CITIZEN, MAFIA, DETECTIVE, DOCTOR, JESTER }


static func label(id: Id) -> String:
	return str(Id.find_key(id)).capitalize()
