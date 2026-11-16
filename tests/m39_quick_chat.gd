extends SceneTree

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", label])
	failed = failed or not ok


func _run() -> void:
	var script := load("res://scripts/ui/day_chat_panel.gd")
	_check("targeted statement inserts the selected player", script.phrase_text(1, "Vera") == "Let's discuss Vera.")
	_check("untargeted statement remains unchanged", script.phrase_text(0, "Vera") == "I was at the fountain.")
	var net := root.get_node("Net")
	net.roster = {1: "Sardorbek", 2: "Vera", 3: "Iris"}
	var match_controller := MatchController.new()
	match_controller.settings = MatchSettings.new()
	root.add_child(match_controller)
	var life := LifeTracker.new()
	life.match_controller = match_controller
	root.add_child(life)
	var chat := PublicChat.new()
	chat.match_controller = match_controller
	chat.life = life
	root.add_child(chat)
	var panel: Variant = load("res://scenes/ui/DayChatPanel.tscn").instantiate()
	root.add_child(panel)
	match_controller.phase = Phase.Id.DAY
	panel.bind(chat, match_controller, life)
	await process_frame
	_check("quick chat appears alongside typed day chat", panel._quick_button.visible and panel._input.editable)
	panel._toggle_quick_chat()
	_check("player selector contains other players", panel._quick_panel.visible and panel._quick_target.item_count == 2)
	var heard: Array = []
	chat.message_received.connect(func(_sender: int, message: String) -> void: heard.append(message))
	panel._send_quick(1)
	_check("quick phrase travels through ordinary public chat", heard == ["Let's discuss Vera."] and not panel._quick_panel.visible)
	panel._toggle_quick_chat()
	panel._quick_target.grab_focus()
	panel._close_quick_chat()
	_check("closing statements releases movement-key focus", not panel._quick_target.has_focus())
	match_controller.phase = Phase.Id.MAFIA
	panel._update()
	_check("night closes quick chat", not panel._quick_button.visible and not panel._quick_panel.visible)
	panel.queue_free()
	chat.queue_free()
	life.queue_free()
	match_controller.queue_free()
	quit(1 if failed else 0)
