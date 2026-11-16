extends RefCounted
## Renders the main menu in the style given by the STYLE env var.
static func setup(inst, tree) -> void:
	var gs = tree.root.get_node("GameSettings")
	gs.ui_style = OS.get_environment("STYLE")
	gs.apply()
