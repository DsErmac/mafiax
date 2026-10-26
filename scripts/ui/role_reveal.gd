extends Control
## "You are the MAFIA" splash shown once when the roles are dealt.

var role: Roles.Id = Roles.Id.CITIZEN
var teammates: Array[int] = []

const INFO := {
	Roles.Id.CITIZEN: {"color": Color("7fd0ff"), "line": "Find the Mafia and vote them out.\nStay indoors at night!"},
	Roles.Id.MAFIA: {"color": Color("ff6b7b"), "line": "Pick a victim in the hideout,\nsneak to their house at night."},
	Roles.Id.DETECTIVE: {"color": Color("ffd36b"), "line": "Visit houses at night:\nthe briefcase shows the truth."},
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
	var info: Dictionary = INFO[role]
	_portrait.texture = load("res://assets/ui/portrait_%s.png" % Roles.label(role).to_lower())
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
	_card.scale = Vector2(0.2, 0.2)
	_card.rotation = -0.25
	Services.sfx("reveal")
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "modulate:a", 1.0, 0.25)
	t.tween_property(_card, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_card, "rotation", 0.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var h := create_tween().set_loops()
	h.tween_property(_hint, "modulate:a", 0.35, 0.7)
	h.tween_property(_hint, "modulate:a", 1.0, 0.7)
	get_tree().create_timer(6.5).timeout.connect(close)


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed):
		close()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		close()


func close() -> void:
	if _closing or not is_inside_tree():
		return
	_closing = true
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "modulate:a", 0.0, 0.3)
	t.tween_property(_card, "scale", Vector2(1.2, 1.2), 0.3)
	await t.finished
	queue_free()
