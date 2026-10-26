extends RefCounted
## Drives the real UI flow: auth screen -> (offline) menu -> lobby -> practice town.
static func setup(inst, tree) -> void:
	var step := func(msg: String) -> void: print("FLOW ", msg)
	await tree.create_timer(1.2).timeout
	step.call("auth screen: " + str(tree.current_scene.name if tree.current_scene else inst.name))
	if is_instance_valid(inst):
		inst._play_offline()
	await tree.create_timer(3.5).timeout
	step.call("now: " + str(tree.current_scene.name))
	var menu = tree.current_scene
	if menu and menu.has_method("_open"):
		menu._open(preload("res://scenes/ui/AchievementsPanel.tscn"))
		await tree.create_timer(0.6).timeout
		menu._open(preload("res://scenes/ui/FriendsPanel.tscn"))
		await tree.create_timer(0.6).timeout
		menu._open(preload("res://scenes/ui/SettingsPanel.tscn"))
		await tree.create_timer(0.8).timeout
		for m in tree.get_nodes_in_group("modal"):
			m.queue_free()
	Services.go("res://scenes/lobby/Lobby.tscn")
	await tree.create_timer(3.5).timeout
	step.call("now: " + str(tree.current_scene.name))
	tree.current_scene._on_offline()
	await tree.create_timer(4.5).timeout
	step.call("now: " + str(tree.current_scene.name))
	var p = tree.current_scene.get_node("Players").get_child(0)
	Input.action_press("move_right")
	await tree.create_timer(1.0).timeout
	Input.action_release("move_right")
	step.call("player moved to " + str(p.global_position))
	Input.action_press("ui_cancel")
	Input.action_release("ui_cancel")
