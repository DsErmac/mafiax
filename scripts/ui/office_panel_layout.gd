extends RefCounted
## Places office-backed modal cards to the right, as in the PDF compositions.


static func apply(panel: Control, desktop_width: float, desktop_height: float) -> void:
	var viewport_size := panel.get_viewport_rect().size
	var compact := viewport_size.x * 0.62 < desktop_width + 24.0
	var center := panel.get_node("Center") as CenterContainer
	var card := panel.get_node("Center/Card") as PanelContainer
	center.anchor_left = 0.38 if not compact else 0.0
	center.anchor_right = 1.0
	center.offset_left = 0.0
	center.offset_right = 0.0
	card.custom_minimum_size = Vector2(
		minf(desktop_width, viewport_size.x - 32.0),
		minf(desktop_height, viewport_size.y - 32.0))
