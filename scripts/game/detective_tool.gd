class_name DetectiveTool
extends RefCounted

enum Id { NONE, BRIEFCASE, PISTOL }


static func label(id: Id) -> String:
	return str(Id.find_key(id)).capitalize()
