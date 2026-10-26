extends Control
## Animated night-town backdrop for menus: drifting clouds, bobbing moon, mouse parallax.

@onready var _moon: TextureRect = $Moon
@onready var _far: TextureRect = $CityFar
@onready var _near: TextureRect = $CityNear
@onready var _clouds: Array[Node] = $Clouds.get_children()

var _t := 0.0
var _speeds: Array[float] = []
var _near_base := 0.0
var _far_base := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in _clouds.size():
		_speeds.append(8.0 + i * 5.0)
		(_clouds[i] as Control).position.x = i * 460.0 - 200.0
		(_clouds[i] as Control).position.y = 60.0 + i * 70.0
	_near_base = _near.position.x
	_far_base = _far.position.x


func _process(delta: float) -> void:
	_t += delta
	for i in _clouds.size():
		var c := _clouds[i] as Control
		c.position.x += _speeds[i] * delta
		if c.position.x > size.x + 40.0:
			c.position.x = -c.size.x - 20.0
	_moon.position.y = 70.0 + sin(_t * 0.6) * 6.0
	var m := (get_viewport().get_mouse_position() / get_viewport_rect().size) - Vector2(0.5, 0.5)
	_near.position.x = _near_base - m.x * 26.0
	_far.position.x = _far_base - m.x * 12.0
