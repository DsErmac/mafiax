extends SceneTree
## The settings sheet exposes a working look preview and navigable sections.

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", label])
	failed = failed or not ok


func _run() -> void:
	var gs := root.get_node("GameSettings")
	var net := root.get_node("Net")
	var old_look: int = gs.look_index
	var old_motion: bool = gs.reduced_motion
	var panel: Control = load("res://scenes/ui/SettingsPanel.tscn").instantiate()
	root.add_child(panel)
	await process_frame
	var preview: Control = panel.get_node("Center/Card/VBox/Scroll/Sections/LookPreview")
	var label := preview.find_child("LookLabel", true, false) as Label
	var next := preview.find_child("NextLook", true, false) as Button
	var automatic := preview.find_child("AutoLook", true, false) as Button
	_check("profile shows character and avatar preview", label != null and preview.find_children("*", "TextureRect", true, false).size() == 2)
	next.pressed.emit()
	_check("chosen look saves and updates local appearance", gs.look_index >= 0
		and PlayerNames.color_index(1) == gs.look_index and label.text.contains("LOOK"))
	automatic.pressed.emit()
	_check("automatic look restores roster fallback", gs.look_index == -1 and label.text.contains("AUTO"))
	var nav := panel.get_node("Center/Card/VBox/SectionNav") as HFlowContainer
	var scroll := panel.get_node("Center/Card/VBox/Scroll") as ScrollContainer
	var voice := nav.get_child(3) as Button
	voice.pressed.emit()
	await process_frame
	_check("section buttons scroll to voice settings", scroll.scroll_vertical > 0)
	var motion := panel.find_child("ReducedMotionCheck", true, false) as CheckButton
	motion.button_pressed = not old_motion
	_check("reduced motion setting updates", gs.reduced_motion == not old_motion)
	panel.queue_free()
	await process_frame
	gs.look_index = old_look
	gs.reduced_motion = old_motion
	gs.save_settings()
	net.appearances.clear()
	quit(1 if failed else 0)
