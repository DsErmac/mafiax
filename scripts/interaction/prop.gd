@tool
class_name Prop
extends Node2D
## Decoration with its base on the node's origin so Y-sorting looks right.
## Set `blocks` for trunks / benches the players must walk around.

@export var texture: Texture2D:
	set(v):
		texture = v
		_refresh()
@export var base_y: float = 0.0:
	set(v):
		base_y = v
		_refresh()
@export var blocks := false
@export var block_radius: float = 10.0
@export var flip := false:
	set(v):
		flip = v
		_refresh()


func _ready() -> void:
	_refresh()
	if blocks and not Engine.is_editor_hint():
		var body := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = block_radius
		shape.shape = circle
		body.add_child(shape)
		add_child(body)


func _refresh() -> void:
	if not is_inside_tree() or not has_node("Sprite2D"):
		return
	var s: Sprite2D = $Sprite2D
	s.texture = texture
	s.offset = Vector2(0, -base_y)
	s.flip_h = flip
