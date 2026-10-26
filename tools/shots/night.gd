extends RefCounted
static func setup(inst, tree) -> void:
	var mc = inst.get_node("MatchController")
	mc._machine.start()
	mc._machine.transition(Phase.Id.VOTING)
	mc._machine.transition(Phase.Id.EXECUTION)
	mc._machine.transition(Phase.Id.MAFIA)
	inst.get_node("RoleDirector")._receive_role(Roles.Id.MAFIA, [2])
	await tree.create_timer(0.3).timeout
	for c in inst.get_node("PhaseHud").get_children():
		if c.name.begins_with("RoleReveal") or c is Control and c.get_script() and "role_reveal" in c.get_script().resource_path:
			c.queue_free()
	var p = inst.get_node("Players").get_child(0)
	p.global_position = Vector2(-330, -100)
