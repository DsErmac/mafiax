extends SceneTree
## Text sizing must be reversible, and captions must follow local sound cues.

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", label])
	failed = failed or not ok


func _run() -> void:
	var gs := root.get_node("GameSettings")
	var audio := root.get_node("Audio")
	var old_scale: float = gs.text_scale
	var old_captions: bool = gs.sound_captions
	var old_sfx: float = gs.sfx_volume
	gs.text_scale = 1.0
	gs.apply()
	var normal_font := root.theme.get_font_size("font_size", "Label")
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 20)
	root.add_child(label)
	await process_frame
	gs.text_scale = 1.2
	gs.apply()
	_check("theme text grows at 120 percent", root.theme.get_font_size("font_size", "Label") > normal_font)
	_check("explicit label size grows at 120 percent", label.get_theme_font_size("font_size") == 24)
	gs.text_scale = 1.1
	gs.apply()
	_check("text size does not compound on repeat", label.get_theme_font_size("font_size") == 22)
	gs.text_scale = 1.0
	gs.apply()
	_check("normal text size restores original override", label.get_theme_font_size("font_size") == 20)
	gs.sfx_volume = 0.0
	gs.set_sound_captions(true)
	gs.apply()
	audio.play("knock")
	var card := audio.get_node("SoundCaptions/Canvas/CaptionCard") as PanelContainer
	_check("caption appears even with sound muted", card.visible and card.get_node("CaptionText").text == "[Knocking]")
	audio.play("click")
	_check("ordinary menu clicks do not replace caption", card.get_node("CaptionText").text == "[Knocking]")
	gs.set_sound_captions(false)
	_check("turning captions off hides the current cue", not card.visible)
	root.size = Vector2i(960, 540)
	gs._update_canvas_size()
	var panel: Control = load("res://scenes/ui/SettingsPanel.tscn").instantiate()
	root.add_child(panel)
	await process_frame
	await process_frame
	_check("settings exposes text size and captions", panel.find_child("TextSizeOption", true, false) != null
		and panel.find_child("SoundCaptionsCheck", true, false) != null)
	var option := panel.find_child("TextSizeOption", true, false) as OptionButton
	option.item_selected.emit(2)
	await process_frame
	var settings_card := panel.get_node("Center/Card") as PanelContainer
	var rect := settings_card.get_global_rect()
	_check("extra-large settings card fits landscape mobile viewport", rect.position.x >= -1.0
		and rect.end.x <= 961.0 and rect.position.y >= -1.0 and rect.end.y <= 541.0)
	panel.queue_free()
	label.queue_free()
	await process_frame
	gs.text_scale = old_scale
	gs.sfx_volume = old_sfx
	gs.set_sound_captions(old_captions)
	gs.apply()
	quit(1 if failed else 0)
