extends CanvasLayer
## Autoload "Notifier": banners that can appear over any scene (achievements, invites, voice).

const MAX := 3

var _box: VBoxContainer


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_box.alignment = BoxContainer.ALIGNMENT_END
	_box.offset_left = -230.0
	_box.offset_right = 230.0
	_box.offset_top = -420.0
	_box.offset_bottom = -110.0
	_box.add_theme_constant_override("separation", 8)
	add_child(_box)


## kind: "info" | "gold" | "good" | "bad"
func show_toast(title: String, text: String = "", icon: String = "info", kind: String = "info", seconds: float = 3.25) -> void:
	var card := PanelContainer.new()
	card.theme_type_variation = &"GoldPanel" if kind == "gold" else &"ToastPanel"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var ic := TextureRect.new()
	ic.texture = load("res://assets/ui/icon_%s.png" % icon)
	ic.custom_minimum_size = Vector2(54, 54)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", -2)
	var t := Label.new()
	t.text = title
	t.theme_type_variation = &"TitleLabel"
	t.add_theme_font_size_override("font_size", 22)
	match kind:
		"gold": t.add_theme_color_override("font_color", Color("ffd54a"))
		"good": t.add_theme_color_override("font_color", Color("6df08e"))
		"bad": t.add_theme_color_override("font_color", Color("ff7a85"))
	col.add_child(t)
	if text != "":
		var d := Label.new()
		d.text = text
		d.theme_type_variation = &"MutedLabel"
		d.add_theme_font_size_override("font_size", 16)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(300, 0)
		col.add_child(d)
	row.add_child(col)
	card.add_child(row)
	card.modulate.a = 0.0
	_box.add_child(card)
	while _box.get_child_count() > MAX:
		var old := _box.get_child(0)
		_box.remove_child(old)
		old.queue_free()
	Services.sfx("win" if kind == "gold" else "toast", -6.0 if kind == "gold" else -3.0)
	var tw := create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.25)
	tw.tween_interval(clampf(seconds, 1.5, 4.0))
	tw.tween_property(card, "modulate:a", 0.0, 0.5)
	tw.tween_callback(card.queue_free)
