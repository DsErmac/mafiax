extends SceneTree
## Capture the real guided Town UI. Run in a hidden Godot window with SHOT_SIZE.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var output := args[0] if not args.is_empty() else "user://training-review.png"
	var net := root.get_node("Net")
	net.begin_training(Roles.Id.MAFIA)
	net.start_match()
	await scene_changed
	await create_timer(7.0).timeout
	var size_text := OS.get_environment("SHOT_SIZE").split("x")
	if size_text.size() == 2:
		var size := Vector2i(int(size_text[0]), int(size_text[1]))
		DisplayServer.window_set_size(size)
		root.size = size
		await process_frame
	await create_timer(1.0).timeout
	var guide := current_scene.get_node("PhaseHud/Root/TrainingGuide")
	print("guide card=", guide._card.get_rect(), " body=", guide._card.get_child(0).get_rect(), " status=", guide._status.get_rect(), " hint=", guide._hint.get_rect(), " status text=", guide._status.text, " hint text=", guide._hint.text, " status xform=", guide._status.get_global_transform(), " font=", guide._status.get_theme_font("font").resource_path)
	root.get_texture().get_image().save_png(output)
	print("saved ", output)
	net.close()
	quit()
