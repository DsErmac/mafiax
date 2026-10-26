extends CanvasLayer
## Public daytime chat. Click the field to type, Enter sends and returns focus to the game.

@onready var _log: RichTextLabel = $Panel/VBox/Log
@onready var _input: LineEdit = $Panel/VBox/Input
@onready var _panel: PanelContainer = $Panel

var _chat: PublicChat
var _match: MatchController


func bind(chat: PublicChat, controller: MatchController) -> void:
	_chat = chat
	_match = controller
	chat.message_received.connect(_on_message)
	_input.text_submitted.connect(func(t: String) -> void:
		chat.send(t)
		_input.clear()
		_input.release_focus())
	controller.phase_changed.connect(func(_p: Phase.Id) -> void: _update())
	_update()


func _unhandled_input(event: InputEvent) -> void:
	if _panel.visible and _input.editable and not _input.has_focus() \
			and event is InputEventKey and event.pressed and not event.echo \
			and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
		_input.grab_focus()
		get_viewport().set_input_as_handled()


func _update() -> void:
	var p := _match.phase
	_panel.visible = p == Phase.Id.DAY or p == Phase.Id.VOTING or p == Phase.Id.MORNING
	_input.editable = _panel.visible


func _on_message(sender: int, text: String) -> void:
	_log.append_text("[b]%s:[/b] %s\n" % [PlayerNames.of(sender), text.replace("[", "[lb]")])
