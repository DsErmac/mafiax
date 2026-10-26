extends SceneTree
## Screenshot helper (needs a display):
##   godot --path . --script tools/shot.gd -- <scene> <out.png> [wait_seconds] [setup_script]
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
	await create_timer(float(a[2]) if a.size() > 2 else 1.0).timeout
	var img := root.get_texture().get_image()
	img.save_png(a[1])
	print("saved ", a[1], " ", img.get_size())
	quit()
