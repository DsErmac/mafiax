extends Control
## Painted noir menu background and generated button plaques for the main menu.

const NoirButtonStyle := preload("res://scripts/ui/noir_button_style.gd")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if get_parent().name == "MainMenu":
		_style_buttons.call_deferred()


func _style_buttons() -> void:
	_style_children(get_parent().get_node("Buttons"))


func _style_children(node: Node) -> void:
	if node is Button:
		NoirButtonStyle.apply(node)
	for child in node.get_children():
		_style_children(child)
