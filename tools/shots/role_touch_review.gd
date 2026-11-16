extends RefCounted
## Capture the two role-specific panels on a compact landscape touch viewport.

static func setup(inst: Node, tree: SceneTree) -> void:
	var net := tree.root.get_node("Net")
	net.roster = {1: "Vincent", 2: "Nora", 3: "Leo"}
	tree.root.get_node("GameSettings").touch_controls = true
	if inst.get_node_or_null("TouchControls") == null:
		inst.add_child(TouchControls.new())
	var mc: MatchController = inst.get_node("MatchController")
	mc._machine.start()
	for phase in [Phase.Id.VOTING, Phase.Id.EXECUTION, Phase.Id.DOCTOR, Phase.Id.MAFIA]:
		mc._machine.transition(phase)
	var role := OS.get_environment("REVIEW_ROLE")
	if role == "detective":
		mc._machine.transition(Phase.Id.DETECTIVE)
		inst.get_node("RoleDirector")._receive_role(Roles.Id.DETECTIVE, [])
		inst.get_node("DetectivePanel")._refresh()
	else:
		inst.get_node("RoleDirector")._receive_role(Roles.Id.MAFIA, [])
		inst.get_node("MafiaChatPanel")._on_presence_changed(1, PresenceRules.State.HIDEOUT)
	inst.get_node("KeyHint").refresh_input_label()
	await tree.create_timer(0.4).timeout
	for child in inst.get_node("PhaseHud").get_children():
		if child.name.begins_with("RoleReveal"):
			child.queue_free()
