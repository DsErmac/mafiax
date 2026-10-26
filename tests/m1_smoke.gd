extends SceneTree
## Headless smoke test: godot --headless --script res://tests/m1_smoke.gd

func _init() -> void:
	var town: Node2D = load("res://scenes/town/Town.tscn").instantiate()
	root.add_child(town)
	town.get_node("Players").add_child(load("res://scenes/player/Player.tscn").instantiate())
	var p: Player = town.get_node("Players").get_child(0)
	p.get_node("Camera2D").enabled = false
	var prompts: Array[String] = []
	p.prompt_changed.connect(func(t: String) -> void: prompts.append(t))
	await physics_frame
	var start := p.global_position
	Input.action_press("move_right")
	for i in 30:
		await physics_frame
	Input.action_release("move_right")
	_check("player moves right", p.global_position.x > start.x + 10)
	# walk into a house wall: should be blocked
	p.global_position = Vector2(0, 100)
	Input.action_press("move_up")
	for i in 90:
		await physics_frame
	Input.action_release("move_up")
	_check("fountain blocks player", p.global_position.y > 30)
	# door prompt
	p.global_position = Vector2(-330, -220 + 48 + 24)
	for i in 5:
		await physics_frame
	_check("prompt near door", prompts.size() > 0 and prompts.back().contains("Knock"))
	quit()

func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		OS.set_environment("M1_FAIL", "1")
