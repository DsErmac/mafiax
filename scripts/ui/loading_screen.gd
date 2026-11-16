extends Control
## Full-screen loading overlay shown between scenes (owned by the SceneLoader autoload).

const TIPS := [
	"Citizens must stay indoors at night. The Mafia and the Detective take turns outside.",
	"The Detective's briefcase shows a player's TRUE role - but you still have to convince the Town.",
	"The pistol has exactly one bullet per match. Choose wisely.",
	"Last words are only what a dying player claimed. They are not proof!",
	"A tie in the vote means nobody is executed.",
	"Mafia can sneak away from their victim's house in any direction. Neighbours only see a shadow.",
	"Ghosts can watch everything, but the living can never see or hear them.",
	"Visit houses in the morning... if the ID cards aren't locked yet.",
	"Vote for someone suspicious - but remember the Mafia are voting too.",
	"Use the interact control near doors, the fountain and your own house.",
]

@onready var _bar: ProgressBar = %Bar
@onready var _runner: Sprite2D = %Runner
@onready var _tip: Label = %Tip
@onready var _dots: Label = %Dots
@onready var _spinner: TextureRect = %Spinner

var _t := 0.0
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	modulate.a = 0.0
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_spinner.pivot_offset = _spinner.size / 2.0
	_spinner.rotation += delta * 5.0
	_dots.text = "Loading" + ".".repeat(int(_t * 3.0) % 4)
	_runner.frame = 2 + int(_t * 10.0) % 4
	var span := _bar.size.x - 40.0
	_runner.position = Vector2(_bar.global_position.x - global_position.x + 20.0 + span * (_bar.value / 100.0), _bar.global_position.y - global_position.y - 20.0)


func fade_in() -> void:
	_bar.value = 0.0
	_tip.text = "TIP: " + TIPS[randi() % TIPS.size()]
	visible = true
	_kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.28)
	await _tween.finished


func fade_out() -> void:
	_kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.35)
	await _tween.finished
	visible = false


func set_progress(v: float) -> void:
	_bar.value = clampf(v, 0.0, 1.0) * 100.0


func _kill() -> void:
	if _tween:
		_tween.kill()
