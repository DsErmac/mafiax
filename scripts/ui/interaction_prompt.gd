extends CanvasLayer
## Bottom-centre pill: key cap + what pressing it does.

@onready var _pill: PanelContainer = $Pill
@onready var _label: Label = $Pill/HBox/Text
@onready var _key: Label = $Pill/HBox/Cap/Key

var _shown := false


func set_text(text: String) -> void:
	if text == "":
		if _shown:
			_shown = false
			var t := create_tween()
			t.tween_property(_pill, "modulate:a", 0.0, 0.12)
			t.tween_callback(func() -> void: _pill.visible = _shown)
		return
	var body := text
	_key.text = "E"
	if text.begins_with("["):
		var close := text.find("]")
		_key.text = text.substr(1, close - 1)
		body = text.substr(close + 1).strip_edges()
	_label.text = body
	if not _shown:
		_shown = true
		_pill.visible = true
		_pill.modulate.a = 0.0
		var t := create_tween()
		t.tween_property(_pill, "modulate:a", 1.0, 0.15)
