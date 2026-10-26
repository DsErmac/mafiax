class_name Compass
extends RefCounted
## Direction helpers for witness messages. North is -y (up on screen).

const HEADINGS := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]


## 8-way heading text of the movement from `from` to `to`, or "" if it barely moved.
static func heading(from: Vector2, to: Vector2, min_dist: float = 8.0) -> String:
	var d := to - from
	if d.length() < min_dist:
		return ""
	var idx := int(round(d.angle() / (PI / 4.0))) % 8
	if idx < 0:
		idx += 8
	return HEADINGS[idx]


## 4-way direction of `to` as seen from `from`: "east", "west", "north" or "south".
static func direction(from: Vector2, to: Vector2) -> String:
	var d := to - from
	if absf(d.x) >= absf(d.y):
		return "east" if d.x > 0 else "west"
	return "south" if d.y > 0 else "north"


## The `count` ids closest to `origin` (excluding `exclude`), nearest first.
static func nearest(positions: Dictionary, origin: Vector2, count: int, exclude: Variant) -> Array:
	var ids: Array = []
	for id in positions:
		if id != exclude:
			ids.append(id)
	ids.sort_custom(func(a, b) -> bool: return positions[a].distance_to(origin) < positions[b].distance_to(origin))
	return ids.slice(0, count)
