extends StaticBody2D

@onready var _spot: Interactable = $Interactable


func _ready() -> void:
	_spot.interacted.connect(func(_by: Node) -> void:
		Services.sfx("pop", -4.0, 0.1)
		print("[Fountain] used"))
