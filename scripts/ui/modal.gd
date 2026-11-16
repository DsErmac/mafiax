class_name Modal
extends Control
## Base for pop-up cards: dimmed background, pop-in animation, Esc / click outside closes.

signal closed

@onready var _card: Control = %Card


func _ready() -> void:
	add_to_group("modal")
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not Services.settings().reduced_motion:
		modulate.a = 0.0
		_card.pivot_offset = _card.size / 2.0
		_card.scale = Vector2(0.86, 0.86)
		var t := create_tween().set_parallel(true)
		t.tween_property(self, "modulate:a", 1.0, 0.16)
		t.tween_property(_card, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Services.sfx("pop")
	if has_node("%Dim"):
		(get_node("%Dim") as Control).gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed:
				close())
	_after_ready()


func _after_ready() -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and is_inside_tree():
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	Services.sfx("back")
	if Services.settings().reduced_motion:
		closed.emit()
		queue_free()
		return
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "modulate:a", 0.0, 0.14)
	t.tween_property(_card, "scale", Vector2(0.92, 0.92), 0.14)
	await t.finished
	closed.emit()
	queue_free()
