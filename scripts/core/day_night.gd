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
	Phase.Id.MAFIA: Color(0.27, 0.31, 0.55),
	Phase.Id.DETECTIVE: Color(0.27, 0.31, 0.55),
	Phase.Id.DEATH_RESOLUTION: Color(0.22, 0.25, 0.46),
	Phase.Id.GAME_OVER: Color(0.95, 0.95, 1.0),
}

var night_amount := 0.0
var _tween: Tween


func _ready() -> void:
	match_controller.phase_changed.connect(_on_phase)
	_on_phase(match_controller.phase, 0.01)
	get_tree().node_added.connect(func(_n: Node) -> void: _apply_lights.call_deferred())


func _on_phase(phase: Phase.Id, duration: float = 1.6) -> void:
	var target: Color = MOODS.get(phase, DAY)
	var night := 1.0 if VisibilityRules.is_night(phase) else 0.0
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
		h.set_night(night_amount)
	for p in get_tree().get_nodes_in_group("player_light"):
		(p.get_node("Light") as PointLight2D).energy = night_amount * 0.65
