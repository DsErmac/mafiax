extends RefCounted
## Repeatable room and game-history captures with tools/shot.gd.


static func setup(inst: Node, tree: SceneTree) -> void:
	var role := Roles.Id.DOCTOR if OS.get_environment("REVIEW_ROLE") == "doctor" else Roles.Id.CITIZEN
	var director := inst.get_node("RoleDirector") as RoleDirector
	director._roles = {1: role}
	director._receive_role(role, [])
	var match_controller := inst.get_node("MatchController") as MatchController
	match_controller._machine.start()
	match_controller._machine.transition(Phase.Id.VOTING)
	match_controller._machine.transition(Phase.Id.EXECUTION)
	if role == Roles.Id.DOCTOR:
		match_controller._machine.transition(Phase.Id.DOCTOR)
	else:
		match_controller._machine.transition(Phase.Id.MAFIA)
	if OS.get_environment("REVIEW_TIMELINE") == "1":
		var over := inst.get_node("GameOverPanel") as GameOverPanel
		over._build_timeline({1: role})
		over.get_node("Root").visible = true
		over._toggle_timeline()
	await tree.create_timer(0.2).timeout
	var reveal := inst.get_node("PhaseHud").get_node_or_null("RoleReveal")
	if reveal:
		reveal.close()
