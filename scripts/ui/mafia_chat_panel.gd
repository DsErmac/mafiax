extends CanvasLayer
## Shown only to a Mafia player who is inside the hideout.

@onready var _log: RichTextLabel = $Panel/VBox/Log
@onready var _input: LineEdit = $Panel/VBox/Input

var _chat: MafiaChat
var _ops: MafiaOps
@onready var _option: OptionButton = $Panel/VBox/TargetRow/Option
@onready var _set: Button = $Panel/VBox/TargetRow/SetButton
@onready var _target_label: Label = $Panel/VBox/TargetLabel


func bind(chat: MafiaChat, presence: PresenceManager, ops: MafiaOps) -> void:
	_chat = chat
	_ops = ops
	_set.pressed.connect(_on_set_target)
	ops.target_changed.connect(func(id: int) -> void: _target_label.text = "Team target: " + _name(id))
	visible = false
	chat.message_received.connect(_on_message)
	presence.presence_changed.connect(_on_presence_changed)
	_input.text_submitted.connect(_on_submit)


func _on_presence_changed(peer_id: int, state: PresenceRules.State) -> void:
	if peer_id != multiplayer.get_unique_id():
		return
	visible = state == PresenceRules.State.HIDEOUT
	if visible:
		_refill()
		_log.clear()
		_input.grab_focus()
	else:
		_input.release_focus()


func _on_message(sender: int, text: String) -> void:
	_log.append_text("[b]%s:[/b] %s\n" % [PlayerNames.of(sender), text.replace("[", "[lb]")])


func _on_submit(text: String) -> void:
	_chat.send(text)
	_input.clear()


func _refill() -> void:
	_option.clear()
	for id in _ops.candidates():
		_option.add_item(_name(id), id)


func _on_set_target() -> void:
	if _option.selected >= 0:
		_ops.request_set_target(_option.get_item_id(_option.selected))


func _name(id: int) -> String:
	return PlayerNames.of(id)
