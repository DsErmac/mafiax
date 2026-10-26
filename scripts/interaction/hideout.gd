class_name Hideout
extends Node2D
## The secret Mafia hideout. Its door only becomes interactable for Mafia (client side,
## cosmetic); the server decides who may really enter.

signal entrance_used

@onready var _door: Interactable = $Entrance


func _ready() -> void:
	set_discovered(false)
	_door.interacted.connect(func(_by: Node) -> void: entrance_used.emit())


func set_discovered(on: bool) -> void:
	_door.set_deferred("monitorable", on)


func inside_position() -> Vector2:
	return global_position


func exit_position() -> Vector2:
	return $Entrance.global_position + Vector2(0, 36)


func entrance_position() -> Vector2:
	return $Entrance.global_position
