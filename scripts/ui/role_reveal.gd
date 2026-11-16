extends Control
## "You are the MAFIA" splash shown once when the roles are dealt.

var role: Roles.Id = Roles.Id.CITIZEN
var teammates: Array[int] = []

const INFO := {
	Roles.Id.CITIZEN: {"color": Color("8ec1c7"), "line": "Find the Mafia and vote them out.\nStay indoors at night!"},
	Roles.Id.MAFIA: {"color": Color("e8877f"), "line": "At night you appear in the hideout.\nChoose a target, then leave to attack."},
	Roles.Id.DETECTIVE: {"color": Color("e7bd69"), "line": "Visit houses at night:\nthe briefcase shows the truth."},
	Roles.Id.DOCTOR: {"color": Color("9fc8a3"), "line": "Walk to a house in the Doctor phase:\nthat player cannot be killed tonight."},
	Roles.Id.JESTER: {"color": Color("c7a4d9"), "line": "Act suspicious. If the Town\nhangs you, you win!"},
}

@onready var _card: Control = %Card
@onready var _portrait: TextureRect = %Portrait
@onready var _small: Label = %Small
@onready var _name: Label = %Name
@onready var _line: Label = %Line
@onready var _mates: Label = %Mates
@onready var _hint: Label = %Hint

var _closing := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()
	var info: Dictionary = INFO[role]
	_portrait.texture = load("res://assets/ui/avatar_%d.png" % (PlayerNames.color_index(multiplayer.get_unique_id()) % 5))
	_small.text = "YOU ARE THE"
	_name.text = Roles.label(role).to_upper()
	_name.add_theme_color_override("font_color", info.color)
	_line.text = info.line
	if teammates.is_empty():
		_mates.visible = false
	else:
		var names: PackedStringArray = []
		for id in teammates:
			names.append(PlayerNames.of(id))
		_mates.text = "Your partners in crime: " + ", ".join(names)
	modulate.a = 0.0
	_card.pivot_offset = _card.size / 2.0
	_card.scale = Vector2(0.96, 0.96)
	Services.sfx("reveal")
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "modulate:a", 1.0, 0.25)
	t.tween_property(_card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var h := create_tween().set_loops()
	h.tween_property(_hint, "modulate:a", 0.35, 0.7)
	h.tween_property(_hint, "modulate:a", 1.0, 0.7)
	get_tree().create_timer(6.5).timeout.connect(close)


func _layout() -> void:
	var space := get_viewport_rect().size
	var compact := space.x < 800.0
	var center := $Center as CenterContainer
	center.anchor_left = 0.36 if not compact else 0.0
	center.anchor_right = 1.0
	_card.custom_minimum_size.x = minf(600.0, space.x * 0.64 - 32.0) if not compact else minf(520.0, space.x - 32.0)


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed) or (event is InputEventKey and event.pressed):
		close()


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventKey and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		close()


func close() -> void:
	if _closing or not is_inside_tree():
		return
	_closing = true
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "modulate:a", 0.0, 0.3)
	t.tween_property(_card, "scale", Vector2(1.02, 1.02), 0.3)
	await t.finished
	queue_free()
