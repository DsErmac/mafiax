extends CanvasLayer
## Public daytime chat. Click the field to type, Enter sends and returns focus to the game.

@onready var _log: RichTextLabel = $Panel/VBox/Log
@onready var _input: LineEdit = $Panel/VBox/Input
@onready var _panel: PanelContainer = $Panel
@onready var _expand: Button = %ExpandButton
@onready var _toggle: Button = %ChatToggle

var _chat: PublicChat
var _match: MatchController
var _life: LifeTracker
var _chat_expanded := false
var _quick_button: Button
var _quick_panel: PanelContainer
var _quick_target: OptionButton
var _quick_grid: GridContainer
var _target_buttons: Array[Button] = []

const QUICK_LINES := [
	"I was at the fountain.",
	"Let's discuss %s.",
	"I checked %s's door.",
	"I suspect %s.",
	"Please gather at the fountain.",
]
const QUICK_SHORT := ["AT FOUNTAIN", "DISCUSS %s", "CHECKED %s", "SUSPECT %s", "GATHER HERE"]


func _ready() -> void:
	_build_quick_chat()
	get_viewport().size_changed.connect(_layout)
	_expand.pressed.connect(func() -> void:
		_chat_expanded = not _chat_expanded
		_layout())
	_toggle.pressed.connect(func() -> void:
		_chat_expanded = not _chat_expanded
		_layout())
	_layout.call_deferred()


func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	_panel.anchor_left = 0.0
	_panel.anchor_right = 0.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 0.0
	var mobile_vote := TouchControls.wanted() and view.x < 900.0 and _match != null and _match.phase == Phase.Id.VOTING
	_toggle.visible = mobile_vote
	layer = 5 if mobile_vote else 0
	_panel.theme_type_variation = &"GoldPanel" if mobile_vote else &"DarkPanel"
	if mobile_vote:
		var base := _panel.get_theme_stylebox("panel") as StyleBoxFlat
		if base:
			var opaque := base.duplicate() as StyleBoxFlat
			var bg := opaque.bg_color
			bg.a = 1.0
			opaque.bg_color = bg
			_panel.add_theme_stylebox_override("panel", opaque)
	else:
		_panel.remove_theme_stylebox_override("panel")
	if TouchControls.wanted() or view.x < 600.0:
		_expand.visible = true
		_expand.text = "Hide log" if _chat_expanded else "Show log"
		_panel.offset_left = 14.0
		_panel.offset_right = view.x - 14.0 if view.x < 600.0 else 404.0
		_panel.offset_top = 218.0 if mobile_vote else (220.0 if view.x < 900.0 else 170.0)
		var height := (250.0 if view.x < 600.0 else 150.0) if _chat_expanded else (132.0 if view.x < 600.0 else 110.0)
		_panel.offset_bottom = minf(view.y - 100.0, 550.0) if mobile_vote else _panel.offset_top + height
	else:
		_expand.visible = false
		_panel.offset_left = 14.0
		_panel.offset_right = 404.0
		_panel.offset_top = view.y - 300.0
		_panel.offset_bottom = view.y - 14.0
	if mobile_vote:
		_toggle.anchor_left = 0.0
		_toggle.anchor_right = 0.0
		_toggle.anchor_top = 0.0
		_toggle.anchor_bottom = 0.0
		_toggle.offset_left = view.x - 132.0
		_toggle.offset_right = view.x - 14.0
		_toggle.offset_top = 164.0
		_toggle.offset_bottom = 210.0
		_toggle.text = "Close chat" if _chat_expanded else "Chat"
	_apply_visibility()
	if _quick_panel:
		var short := view.y < 500.0
		_quick_grid.columns = 2 if short else 1
		for button in _target_buttons:
			button.custom_minimum_size.y = 30.0 if short else 36.0
			button.add_theme_font_size_override("font_size", 13 if short else 15)
		_refresh_quick_labels()
		var popup_width := minf(370.0, view.x - 28.0)
		_quick_panel.position = Vector2(clampf(_panel.offset_right + 12.0, 14.0, view.x - popup_width - 14.0),
			maxf(14.0, minf(_panel.offset_top, view.y - _quick_panel.get_combined_minimum_size().y - 14.0)))
		_quick_panel.size = Vector2(popup_width, 0.0)


func bind(chat: PublicChat, controller: MatchController, life: LifeTracker) -> void:
	_chat = chat
	_match = controller
	_life = life
	chat.message_received.connect(_on_message)
	_input.text_submitted.connect(func(t: String) -> void:
		chat.send(t)
		_input.clear()
		_input.release_focus())
	controller.phase_changed.connect(func(_p: Phase.Id) -> void: _update())
	life.my_state_changed.connect(func(_state: LifeState.Id, _seconds: float) -> void: _update())
	_update()


func _build_quick_chat() -> void:
	_quick_button = Button.new()
	_quick_button.text = "QUICK CHAT"
	_quick_button.theme_type_variation = &"SecondaryButton"
	_quick_button.add_theme_font_size_override("font_size", 14)
	_quick_button.custom_minimum_size = Vector2(114, 32)
	_quick_button.focus_mode = Control.FOCUS_NONE
	$Panel/VBox/Title.add_child(_quick_button)
	_quick_button.pressed.connect(_toggle_quick_chat)
	_quick_panel = PanelContainer.new()
	_quick_panel.theme_type_variation = &"GoldPanel"
	_quick_panel.visible = false
	add_child(_quick_panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 5)
	_quick_panel.add_child(body)
	var title := Label.new()
	title.text = "STATEMENT  /  TOWN TALK"
	title.theme_type_variation = &"GoldLabel"
	title.add_theme_font_size_override("font_size", 17)
	body.add_child(title)
	_quick_target = OptionButton.new()
	_quick_target.theme_type_variation = &"SecondaryButton"
	_quick_target.custom_minimum_size.y = 36
	_quick_target.add_theme_font_size_override("font_size", 16)
	body.add_child(_quick_target)
	_quick_grid = GridContainer.new()
	_quick_grid.columns = 1
	_quick_grid.add_theme_constant_override("h_separation", 5)
	_quick_grid.add_theme_constant_override("v_separation", 4)
	body.add_child(_quick_grid)
	for index in QUICK_LINES.size():
		var button := Button.new()
		button.theme_type_variation = &"GhostButton"
		button.custom_minimum_size.y = 36
		button.add_theme_font_size_override("font_size", 15)
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void: _send_quick(index))
		_quick_grid.add_child(button)
		_target_buttons.append(button)
	var close := Button.new()
	close.text = "CLOSE"
	close.theme_type_variation = &"SecondaryButton"
	close.custom_minimum_size.y = 32
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(_close_quick_chat)
	body.add_child(close)
	_quick_target.item_selected.connect(func(_index: int) -> void: _refresh_quick_labels())


func _toggle_quick_chat() -> void:
	if _quick_panel.visible:
		_close_quick_chat()
		return
	_quick_target.clear()
	var ids: Array = Services.node("Net").roster.keys()
	ids.sort()
	for id in ids:
		if int(id) != multiplayer.get_unique_id():
			_quick_target.add_item(PlayerNames.of(int(id)), int(id))
	if _quick_target.item_count > 0:
		_quick_target.select(0)
	_refresh_quick_labels()
	_quick_panel.visible = true
	_layout()


func _close_quick_chat() -> void:
	_quick_panel.visible = false
	_quick_target.release_focus()


func _refresh_quick_labels() -> void:
	var has_target := _quick_target.item_count > 0
	var name := _quick_target.get_item_text(_quick_target.selected) if has_target else ""
	for i in _target_buttons.size():
		_target_buttons[i].disabled = QUICK_LINES[i].contains("%s") and not has_target
		if _quick_grid.columns == 2:
			_target_buttons[i].text = QUICK_SHORT[i] % name if QUICK_LINES[i].contains("%s") else QUICK_SHORT[i]
		else:
			_target_buttons[i].text = phrase_text(i, name)


static func phrase_text(index: int, target_name: String) -> String:
	if index < 0 or index >= QUICK_LINES.size():
		return ""
	return QUICK_LINES[index] % target_name if QUICK_LINES[index].contains("%s") else QUICK_LINES[index]


func _send_quick(index: int) -> void:
	if not _input.editable or _chat == null:
		return
	var has_target := _quick_target.item_count > 0
	if QUICK_LINES[index].contains("%s") and not has_target:
		return
	var name := _quick_target.get_item_text(_quick_target.selected) if has_target else ""
	_chat.send(phrase_text(index, name))
	_close_quick_chat()
	_input.release_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _panel.visible and _input.editable and not _input.has_focus() \
			and event is InputEventKey and event.pressed and not event.echo \
			and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
		_input.grab_focus()
		get_viewport().set_input_as_handled()


func _update() -> void:
	_layout()


func _apply_visibility() -> void:
	if _match == null:
		_panel.visible = false
		return
	var p := _match.phase
	var active := p == Phase.Id.DAY or p == Phase.Id.VOTING or p == Phase.Id.MORNING
	var mobile_vote := _toggle.visible
	_panel.visible = active and (not mobile_vote or _chat_expanded)
	var can_write := active and _life != null and _life.my_state == LifeState.Id.ALIVE
	_input.editable = can_write
	_quick_button.visible = can_write
	if not can_write and _quick_panel:
		_close_quick_chat()
	_input.placeholder_text = "Tap or click to chat..." if can_write else ("Ghosts can listen, not chat" if _life != null and _life.my_state == LifeState.Id.GHOST else "Chat unavailable")
	if not can_write and _input.has_focus():
		_input.release_focus()


func _on_message(sender: int, text: String) -> void:
	_log.append_text("[b]%s:[/b] %s\n" % [PlayerNames.of(sender), text.replace("[", "[lb]")])
