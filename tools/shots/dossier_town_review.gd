extends RefCounted
## Show the local public title and accent above the world character.

static func setup(inst: Node, tree: SceneTree) -> void:
	var gs := tree.root.get_node("GameSettings")
	gs.title_index = 4
	gs.accent_index = 3
	tree.root.get_node("Net").set_profile(4, 3)
	inst._refresh_looks()
	var reveal := inst.get_node_or_null("PhaseHud/RoleReveal")
	if reveal:
		reveal.queue_free()
