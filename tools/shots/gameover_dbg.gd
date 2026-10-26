extends RefCounted
static func setup(inst, tree) -> void:
	var net = tree.root.get_node("Net")
	net.roster = {1: "Sardor", 2: "Alice", 3: "Bram", 4: "Cora"}
	inst.get_node("WinJudge")._game_over_rpc(WinRules.Winner.TOWN, {1: Roles.Id.CITIZEN, 2: Roles.Id.MAFIA, 3: Roles.Id.DETECTIVE, 4: Roles.Id.CITIZEN})
	await tree.create_timer(2.5).timeout
	var g = inst.get_node("GameOverPanel")
	print("layer ", g.layer, " root vis ", g.get_node("Root").visible, " size ", g.get_node("Root").size, " dim ", g.get_node("Root/Dim").size, " col ", g.get_node("Root/Dim").color, " mod ", g.get_node("Root").modulate)
	print("hud layer ", inst.get_node("PhaseHud").layer)
