extends RefCounted
## Representative ending credits with live match data for landscape visual review.


static func setup(inst: Node, tree: SceneTree) -> void:
	if OS.get_environment("SHOT_REDUCED") == "1":
		Services.settings().reduced_motion = true
	var net := tree.root.get_node("Net")
	net.roster = {1: "Sardorbek", 2: "Marlowe", 3: "Vera", 4: "Iris", 5: "Bram"}
	inst._cutscenes.show_credits(
		WinRules.Winner.TOWN,
		{1: Roles.Id.DETECTIVE, 2: Roles.Id.MAFIA, 3: Roles.Id.CITIZEN, 4: Roles.Id.DOCTOR, 5: Roles.Id.CITIZEN},
		3, 2, 1
	)
