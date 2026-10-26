extends RefCounted
static func setup(inst, tree) -> void:
	var a = tree.root.get_node("AchievementService")
	a.use_test_profile("shot")
	for s in ["matches_played", "wins_town", "survived", "kills"]:
		a.report(s, 1)
	a.report("matches_played", 5)
	a.report("votes_cast", 12)
	a.report("chat_sent", 31)
	inst._open(preload("res://scenes/ui/AchievementsPanel.tscn"))
