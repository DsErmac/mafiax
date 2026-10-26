extends Control
## Tiny map in the corner: houses, plaza, gallows, you (yellow ring) and everyone you can see.

const WORLD := Rect2(-920, -620, 1840, 1240)

var players: Node2D
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _to_map(p: Vector2) -> Vector2:
	return (p - WORLD.position) / WORLD.size * size


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.18, 0.4, 0.2, 0.55))
	draw_line(_to_map(Vector2(-900, 0)), _to_map(Vector2(900, 0)), Color(0.8, 0.68, 0.5, 0.8), 3.0)
	draw_line(_to_map(Vector2(0, -600)), _to_map(Vector2(0, 600)), Color(0.8, 0.68, 0.5, 0.8), 3.0)
	draw_line(_to_map(Vector2(-880, 330)), _to_map(Vector2(880, 330)), Color(0.8, 0.68, 0.5, 0.8), 3.0)
	draw_circle(_to_map(Vector2.ZERO), 11.0, Color(0.35, 0.65, 1.0))
	for h in get_tree().get_nodes_in_group("houses"):
		var c := _to_map(h.global_position)
		draw_rect(Rect2(c - Vector2(4, 4), Vector2(8, 8)), Color(0.95, 0.75, 0.55))
	draw_rect(Rect2(_to_map(Vector2(230, -92)) - Vector2(3, 3), Vector2(6, 6)), Color(0.55, 0.35, 0.2))
	if players:
		for p in players.get_children():
			if not p.visible:
				continue
			var pl := p as Player
			var c := _to_map(pl.global_position)
			var col: Color = Color(1, 0.9, 0.3) if pl.is_local else Color(0.95, 0.95, 1.0, 0.95)
			if pl.is_ghost:
				col = Color(0.7, 0.9, 1.0, 0.8)
			draw_circle(c, 5.0 if pl.is_local else 3.5, col)
			if pl.is_local:
				draw_arc(c, 8.0 + sin(_t * 4.0) * 1.5, 0.0, TAU, 20, Color(1, 0.9, 0.3, 0.9), 2.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.06, 0.25), false, 3.0)
