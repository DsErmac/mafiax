class_name ProfileCosmetics
extends RefCounted
## Public, role-neutral dossier cosmetics. Never derive these from secret match state.

const TITLES := ["NONE", "NIGHT OWL", "CASEKEEPER", "STREETWISE", "THE OBSERVER", "OLD HAND"]
const ACCENT_NAMES := ["Brass", "Rain teal", "Silver", "Copper", "Lavender"]
const ACCENT_COLORS := [
	Color("d7a84e"), Color("69b6bd"), Color("b9c3cf"), Color("c59068"), Color("b3a1d0"),
]


static func title_id(value: int) -> int:
	return clampi(value, 0, TITLES.size() - 1)


static func accent_id(value: int) -> int:
	return clampi(value, 0, ACCENT_NAMES.size() - 1)


static func sanitized(title: int, accent: int) -> Dictionary:
	return {"title": title_id(title), "accent": accent_id(accent)}


static func from_dictionary(value: Dictionary) -> Dictionary:
	var title_value = value.get("title", 0)
	var accent_value = value.get("accent", 0)
	return sanitized(title_value if title_value is int else 0, accent_value if accent_value is int else 0)


static func title(value: int) -> String:
	return TITLES[title_id(value)] if title_id(value) > 0 else ""


static func accent_color(value: int) -> Color:
	return ACCENT_COLORS[accent_id(value)]
