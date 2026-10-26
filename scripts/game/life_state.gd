class_name LifeState
extends RefCounted

enum Id { ALIVE, DYING, DEAD, GHOST }


static func label(id: Id) -> String:
	return str(Id.find_key(id)).capitalize()
