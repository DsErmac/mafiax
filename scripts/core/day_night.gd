extends CanvasModulate
## Tints the whole town by phase and switches street lamps, house windows and the local
## player's torch on at night. Purely visual; follows MatchController.phase.

@export var match_controller: MatchController

const DAY := Color(1, 1, 1)
const MOODS := {
	Phase.Id.LOBBY: Color(1, 1, 1),
	Phase.Id.DAY: Color(1, 1, 1),
	Phase.Id.MORNING: Color(1.0, 0.93, 0.82),
	Phase.Id.VOTING: Color(1.0, 0.82, 0.7),
	Phase.Id.EXECUTION: Color(0.86, 0.62, 0.62),
	Phase.Id.MAFIA: Color(0.56, 0.61, 0.72),
	Phase.Id.DETECTIVE: Color(0.56, 0.61, 0.72),
	Phase.Id.DOCTOR: Color(0.58, 0.63, 0.73),
	Phase.Id.DEATH_RESOLUTION: Color(0.52, 0.57, 0.69),
	Phase.Id.GAME_OVER: Color(0.95, 0.95, 1.0),
}

var night_amount := 0.0
var _tween: Tween
var _rain: ColorRect
var _rain_material: ShaderMaterial
var _weather_amount := 0.0
var _last_bell_day := 0
var _motion_off := false


func _ready() -> void:
	_build_rain()
	match_controller.phase_changed.connect(_on_phase)
	_on_phase(match_controller.phase, 0.01)
	get_tree().node_added.connect(func(_n: Node) -> void: _apply_lights.call_deferred())
	Services.settings().changed.connect(_apply_weather)


func _process(_delta: float) -> void:
	var reduced: bool = Services.settings().reduced_motion
	if reduced != _motion_off:
		_motion_off = reduced
		_apply_weather()


func _build_rain() -> void:
	_rain = ColorRect.new()
	_rain.name = "RainVeil"
	_rain.position = Vector2(-1100, -750)
	_rain.size = Vector2(2200, 1500)
	_rain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rain.z_index = 4
	_rain_material = ShaderMaterial.new()
	_rain_material.shader = preload("res://resources/shaders/town_rain.gdshader")
	_rain.material = _rain_material
	get_parent().add_child.call_deferred(_rain)


func _apply_weather() -> void:
	if _rain_material:
		_rain_material.set_shader_parameter("rain_amount", 0.0 if Services.settings().reduced_motion else _weather_amount)


func _on_phase(phase: Phase.Id, duration: float = 1.6) -> void:
	var target: Color = MOODS.get(phase, DAY)
	var night := 1.0 if VisibilityRules.is_night(phase) else 0.0
	_weather_amount = weather_for_day(match_controller.day_number, night > 0.0)
	_apply_weather()
	if phase == Phase.Id.DAY and match_controller.day_number > 1 and _last_bell_day != match_controller.day_number:
		_last_bell_day = match_controller.day_number
		Services.sfx("bell", -14.0)
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, "color", target, duration)
	_tween.tween_method(func(a: float) -> void:
		night_amount = a
		_apply_lights(), night_amount, night, duration)


func _apply_lights() -> void:
	for l in get_tree().get_nodes_in_group("night_lights"):
		(l.get_node("Light") as PointLight2D).energy = night_amount * 1.15
	for h in get_tree().get_nodes_in_group("glow_at_night"):
		var variation := 0.8 + float(abs(str(h.name).hash()) % 5) * 0.06
		h.set_night(night_amount * variation)
	for p in get_tree().get_nodes_in_group("player_light"):
		(p.get_node("Light") as PointLight2D).energy = night_amount * 0.65


static func weather_for_day(day: int, night: bool) -> float:
	return minf(0.52, 0.10 + maxi(day - 1, 0) * 0.065 + (0.10 if night else 0.0))
