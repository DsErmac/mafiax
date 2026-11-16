extends CanvasLayer
## Bottom-centre pill: key cap + what pressing it does.

@onready var _pill: PanelContainer = $Pill
@onready var _label: Label = $Pill/HBox/Text
@onready var _key: Label = $Pill/HBox/Cap/Key
@onready var _cap: PanelContainer = $Pill/HBox/Cap

var _shown := false
var _suppressed := false
var _suppressions: Dictionary = {}


func set_suppressed(value: bool, reason: String = "default") -> void:
	if value:
		_suppressions[reason] = true
	else:
		_suppressions.erase(reason)
	_suppressed = not _suppressions.is_empty()
	_pill.visible = _shown and not _suppressed


func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()


func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	_pill.anchor_left = 0.0
	_pill.anchor_right = 0.0
	_pill.anchor_top = 0.0
	_pill.anchor_bottom = 0.0
	if TouchControls.wanted():
		_cap.custom_minimum_size.x = 42.0
		Services.settings().set_base_font_size(_key, "font_size", 14)
		if _key.text == "E":
			_key.text = "USE"
		var width := minf(360.0 if view.x >= 600.0 and view.x < 900.0 else 400.0, view.x - 28.0)
		var reserved := TouchControls.stick_radius_for_width(view.x) * 2.0 + 30.0
		_pill.offset_left = view.x - width - 14.0 if view.x >= 600.0 and view.x < 900.0 else (view.x - width) / 2.0
		_pill.offset_right = _pill.offset_left + width
		_pill.offset_bottom = view.y - reserved
		_pill.offset_top = _pill.offset_bottom - 48.0
	else:
		_cap.custom_minimum_size.x = 34.0
		Services.settings().set_base_font_size(_key, "font_size", 18)
		if _key.text == "USE":
			_key.text = InputBindings.key_label("interact")
		_pill.offset_left = (view.x - 320.0) / 2.0
		_pill.offset_right = _pill.offset_left + 320.0
		_pill.offset_top = view.y - 78.0
		_pill.offset_bottom = view.y - 32.0


func set_text(text: String) -> void:
	if text == "":
		if _shown:
			_shown = false
			var t := create_tween()
			t.tween_property(_pill, "modulate:a", 0.0, 0.12)
			t.tween_callback(func() -> void: _pill.visible = _shown and not _suppressed)
		return
	var body := text
	_key.text = InputBindings.key_label("interact")
	if text.begins_with("["):
		var close := text.find("]")
		_key.text = text.substr(1, close - 1)
		body = text.substr(close + 1).strip_edges()
	if TouchControls.wanted() and _key.text == InputBindings.key_label("interact"):
		_key.text = "USE"
	_label.text = body
	if not _shown:
		_shown = true
		_pill.visible = not _suppressed
		_pill.modulate.a = 0.0
		var t := create_tween()
		t.tween_property(_pill, "modulate:a", 1.0, 0.15)
