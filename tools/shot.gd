extends SceneTree
## Screenshot helper (needs a display):
##   godot --path . --script tools/shot.gd -- <scene> <out.png> [wait_seconds] [setup_script]
## Set SHOT_SIZE=800x600 for layout review; SHOT_SCROLL_BOTTOM=1 captures the bottom of scrollable modal cards.
## Loads the scene, waits, saves the window contents. Used to eyeball UI during development.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var scene: PackedScene = load(a[0])
	var inst := scene.instantiate()
	root.add_child(inst)
	current_scene = inst
	if a.size() > 3 and a[3] != "":
		var s = load(a[3])
		if s: s.call("setup", inst, self)
	var requested_size := OS.get_environment("SHOT_SIZE").split("x")
	if requested_size.size() == 2:
		await create_timer(0.5).timeout
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var target := Vector2i(int(requested_size[0]), int(requested_size[1]))
		DisplayServer.window_set_size(target)
		root.size = target
		await process_frame
		if inst.has_method("_layout"):
			inst.call("_layout")
		print("window size ", DisplayServer.window_get_size(), " root ", root.size, " viewport ", root.get_visible_rect().size)
	if OS.get_environment("SHOT_SCROLL_BOTTOM") == "1":
		await process_frame
		var scroll := inst.get_node_or_null("Center/Card/VBox/Scroll") as ScrollContainer
		if not scroll:
			scroll = inst.get_node_or_null("Margin/VBox/Main/Tabs/Friends/DirectScroll") as ScrollContainer
		if scroll:
			scroll.scroll_vertical = 100000
	await create_timer(float(a[2]) if a.size() > 2 else 1.0).timeout
	var img := root.get_texture().get_image()
	img.save_png(a[1])
	print("saved ", a[1], " ", img.get_size())
	inst.queue_free()
	await process_frame
	quit()
