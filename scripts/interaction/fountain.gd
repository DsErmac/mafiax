extends StaticBody2D

signal gathering_requested

@onready var _spot: Interactable = $Interactable


func _ready() -> void:
	_spot.interacted.connect(func(_by: Node) -> void: gathering_requested.emit())
