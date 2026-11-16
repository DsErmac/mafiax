extends RefCounted
## Populates the town HUD for repeatable resolution captures.

static func setup(inst: Node, tree: SceneTree) -> void:
	var net := tree.root.get_node("Net")
	net.roster = {1: "Vincent", 2: "Nora", 3: "Leo", 4: "Evelyn"}
	var match_controller: MatchController = inst.get_node("MatchController")
	if OS.get_environment("REVIEW_HUD") != "lobby":
		match_controller._machine.start()
	if OS.get_environment("REVIEW_HUD") == "vote":
		match_controller._machine.transition(Phase.Id.VOTING)
		inst.get_node("DayOps")._voting_open_rpc([1, 2, 3, 4])
		inst.get_node("DayOps")._vote_acked_rpc(3)
		inst.get_node("DayChatPanel/Panel").visible = true
	if OS.get_environment("REVIEW_HUD") != "lobby":
		inst.get_node("RoleDirector")._receive_role(Roles.Id.CITIZEN, [])
	tree.root.get_node("GameSettings").touch_controls = true
	if inst.get_node_or_null("TouchControls") == null:
		inst.add_child(TouchControls.new())
	inst.get_node("KeyHint").refresh_input_label()
	inst.get_node("DayChatPanel")._layout()
	inst.get_node("InteractionPrompt")._layout()
	if OS.get_environment("REVIEW_HUD") == "lobby":
		inst.get_node("InteractionPrompt").set_suppressed(true, "lobby")
	if OS.get_environment("REVIEW_CHAT_OPEN") == "1":
		var chat_panel := inst.get_node("DayChatPanel")
		chat_panel._chat_expanded = true
		chat_panel._layout()
	await tree.create_timer(0.3).timeout
	for child in inst.get_node("PhaseHud").get_children():
		if child.name.begins_with("RoleReveal"):
			child.queue_free()
