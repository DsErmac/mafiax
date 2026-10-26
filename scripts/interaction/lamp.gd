extends Node2D
## Street lamp: its light is switched on at night by DayNight (group "night_lights").

@onready var _light: PointLight2D = $Light


func _ready() -> void:
	add_to_group("night_lights")
	_light.energy = 0.0
