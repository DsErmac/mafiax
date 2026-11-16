extends CanvasLayer
## Shown only to a Mafia player who is inside the hideout.

@onready var _log: RichTextLabel = $Panel/VBox/Log
@onready var _input: LineEdit = $Panel/VBox/Input

var _chat: MafiaChat
var _ops: MafiaOps
var _presence: PresenceManager
@onready var _option: OptionButton = $Panel/VBox/TargetRow/Option
@onready var _set: Button = $Panel/VBox/TargetRow/SetButton
@onready var _target_label: Label = $Panel/VBox/TargetLabel
@onready var _leave: Button = $Panel/VBox/LeaveButton


func _ready() -> void:
	layer = 5
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()


func _layout() -> void:
	var panel := $Panel as PanelContainer
	var view := get_viewport().get_visible_rect().size
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	if TouchControls.wanted():
		var width := minf(440.0, maxf(320.0, view.x * 0.44))
		panel.offset_left = -width - 14.0
		panel.offset_right = -14.0
		panel.offset_top = -minf(390.0, view.y - 120.0)
		panel.offset_bottom = -14.0
	else:
		var width := minf(480.0, maxf(320.0, view.x * 0.42))
		panel.offset_left = -width - 14.0
		panel.offset_right = -14.0
		panel.offset_top = -minf(390.0, view.y - 130.0)
		panel.offset_bottom = -14.0


func bind(chat: MafiaChat, presence: PresenceManager, ops: MafiaOps) -> void:
	_chat = chat
	_ops = ops
	_presence = presence
	_set.pressed.connect(_on_set_target)
	_leave.pressed.connect(_on_leave)
	ops.target_changed.connect(func(id: int) -> void: _target_label.text = "Team target: " + _name(id))
	visible = false
	chat.message_received.connect(_on_message)
	presence.presence_changed.connect(_on_presence_changed)
	_input.text_submitted.connect(_on_submit)


func _on_presence_changed(peer_id: int, state: PresenceRules.State) -> void:
	if peer_id != multiplayer.get_unique_id():
		return
	visible = state == PresenceRules.State.HIDEOUT
	var prompt := get_parent().get_node_or_null("InteractionPrompt")
	if prompt and prompt.has_method("set_suppressed"):
		prompt.set_suppressed(visible, "mafia_panel")
	for touch in get_tree().get_nodes_in_group("touch_controls"):
		if touch is TouchControls:
			touch.set_suppressed(visible)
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


func _on_leave() -> void:
	_presence.request_exit()


func _name(id: int) -> String:
	return PlayerNames.of(id)
