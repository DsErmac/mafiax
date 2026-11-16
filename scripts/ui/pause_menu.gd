extends CanvasLayer
## Esc menu: resume, settings, leave. The game keeps running (it is online).

const MAIN_MENU := "res://scenes/menu/MainMenu.tscn"
const SETTINGS := preload("res://scenes/ui/SettingsPanel.tscn")

@onready var _root: Control = $Root
@onready var _card: Control = %Card
@onready var _resume: Button = %ResumeButton
@onready var _settings: Button = %SettingsButton
@onready var _leave: Button = %LeaveButton
@onready var _note: Label = %Note

var _modal_open := false


func _ready() -> void:
	_fix_layer.call_deferred()
	_root.visible = false
	_resume.pressed.connect(close)
	_settings.pressed.connect(func() -> void:
		var m := SETTINGS.instantiate()
		_modal_open = true
		m.closed.connect(func() -> void: _modal_open = false)
		add_child(m))
	_leave.pressed.connect(func() -> void:
		Services.node("Net").close()
		Services.node("EosService").leave_async()
		Services.go(MAIN_MENU))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _modal_open:
		get_viewport().set_input_as_handled()
		var casebook := get_parent().get_node_or_null("CasebookPanel")
		if casebook and casebook.is_open():
			casebook.close()
			return
		if _root.visible:
			close()
		else:
			open()


func open() -> void:
	_note.text = "You are the host - leaving ends the game for everyone." if multiplayer.is_server() and Services.node("Net").is_online() else ""
	_root.visible = true
	_root.modulate.a = 0.0
	_card.pivot_offset = _card.size / 2.0
	_card.scale = Vector2(0.85, 0.85)
	var t := create_tween().set_parallel(true)
	t.tween_property(_root, "modulate:a", 1.0, 0.15)
	t.tween_property(_card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Services.sfx("pop")


func close() -> void:
	Services.sfx("back")
	var t := create_tween()
	t.tween_property(_root, "modulate:a", 0.0, 0.12)
	await t.finished
	_root.visible = false


## Godot quirk: a CanvasLayer's `layer` loaded from a nested scene does not always reorder
## the layers until it is assigned again at runtime.
func _fix_layer() -> void:
	var l := layer
	layer = l + 1
	layer = l
