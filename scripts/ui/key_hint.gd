extends Node2D
## A bobbing "E" key cap above whatever the local player can interact with.

var _target: Node2D
var _t := 0.0


func _ready() -> void:
	visible = false


func point_at(t: Node2D) -> void:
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
