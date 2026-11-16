extends RefCounted
## Shared generated button art for menus and menu dialogs.

const TEXTURE := preload("res://assets/ui/button_noir.png")


static func apply(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxTexture.new()
		style.texture = TEXTURE
		# The generated plaque has wide transparent bands above and below its frame.
		# Crop them so the visible button surrounds its label at every control height.
		style.region_rect = Rect2(0, 27, 384, 74)
		style.texture_margin_left = 36.0
		style.texture_margin_right = 36.0
		style.texture_margin_top = 20.0
		style.texture_margin_bottom = 20.0
		style.modulate_color = Color(1.2, 1.2, 1.2) if state == "hover" or state == "focus" else (Color(0.7, 0.7, 0.7) if state == "pressed" else (Color(1, 1, 1, 0.45) if state == "disabled" else Color.WHITE))
		button.add_theme_stylebox_override(state, style)
