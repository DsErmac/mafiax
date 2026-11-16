extends RefCounted


static func setup(inst: Node2D, tree: SceneTree) -> void:
	var match_controller := inst.get_node("MatchController") as MatchController
	match_controller.day_number = 4
	inst.get_node("DayNight")._on_phase(Phase.Id.MAFIA, 0.01)
	await tree.create_timer(0.3).timeout
	inst._cutscenes._dismiss()
	var reveal := inst.get_node_or_null("PhaseHud/RoleReveal")
	if reveal:
		reveal.close()
