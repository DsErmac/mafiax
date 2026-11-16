extends Node2D
## A bobbing input hint above whatever the local player can interact with.

var _target: Node2D
var _t := 0.0


func _ready() -> void:
	visible = false
	refresh_input_label()


func refresh_input_label() -> void:
	var touch := TouchControls.wanted()
	$Cap/Key.text = "USE" if touch else InputBindings.key_label("interact")
	Services.settings().set_base_font_size($Cap/Key, "font_size", 14 if touch else 18)
	$Cap.offset_left = -22.0 if touch else -17.0
	$Cap.offset_right = 22.0 if touch else 17.0
	$Cap.offset_top = -17.0
	$Cap.offset_bottom = 17.0


func point_at(t: Node2D) -> void:
	refresh_input_label()
	_target = t
	visible = t != null
	if t:
		scale = Vector2(0.4, 0.4)
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	if _target and is_instance_valid(_target):
		global_position = _target.global_position + Vector2(0, -62.0 + sin(_t * 5.0) * 4.0)
	elif visible:
		visible = false
