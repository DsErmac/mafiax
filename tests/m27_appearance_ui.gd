extends SceneTree
## Regression: the selector must change the actual town player, not just its label.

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
	var old_appearances: Dictionary = net.appearances.duplicate()
	gs.look_index = 0
	net.set_look(0)
	var town: Node = load("res://scenes/town/Town.tscn").instantiate()
	root.add_child(town)
	await process_frame
	var player := town.get_node_or_null("Players/1") as Player
	_check("practice player spawned", player != null)
	if player == null:
		quit(1)
		return
	var panel: Control = load("res://scenes/ui/SettingsPanel.tscn").instantiate()
	root.add_child(panel)
	await process_frame
	var preview := panel.get_node("Center/Card/VBox/Scroll/Sections/LookPreview") as PanelContainer
	var next := preview.find_child("NextLook", true, false) as Button
	var previous := preview.find_child("PreviousLook", true, false) as Button
	var label := preview.find_child("LookLabel", true, false) as Label
	var avatar := preview.find_child("LookAvatar", true, false) as TextureRect
	var character := preview.find_child("LookCharacter", true, false) as TextureRect
	var sprite := player.get_node("Sprite2D") as Sprite2D
	for look in range(1, 5):
		next.pressed.emit()
		await process_frame
		_check("look %d updates player and previews" % look,
			gs.look_index == look and player.color_index == look
			and sprite.texture.resource_path.ends_with("char_%d.png" % look)
			and avatar.texture.resource_path.ends_with("avatar_%d.png" % look)
			and (character.texture as AtlasTexture).atlas.resource_path.ends_with("char_%d.png" % look)
			and label.text.contains("LOOK %02d" % (look + 1)))
	next.pressed.emit()
	await process_frame
	_check("next wraps from fifth look to first", gs.look_index == 0 and player.color_index == 0)
	previous.pressed.emit()
	await process_frame
	_check("previous wraps from first look to fifth", gs.look_index == 4 and player.color_index == 4)
	_check("six animation frames are configured", sprite.hframes == 6)
	player._anim_t = 0.0
	player._animate(0.55)
	_check("idle animation changes frame", sprite.frame == 1)
	player.global_position += Vector2(2, 0)
	player._animate(0.12)
	_check("walking uses motion frames", sprite.frame >= 2 and sprite.frame <= 5)
	var reveal: Control = load("res://scenes/ui/RoleReveal.tscn").instantiate()
	root.add_child(reveal)
	await process_frame
	_check("role reveal shows selected character", (reveal.get_node("Center/Card/VBox/Portrait") as TextureRect).texture.resource_path.ends_with("avatar_4.png"))
	reveal.queue_free()
	panel.queue_free()
	town.queue_free()
	await process_frame
	gs.look_index = old_look
	gs.save_settings()
	net.appearances = old_appearances
	quit(1 if failed else 0)
