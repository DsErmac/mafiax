extends RefCounted
## Representative post-match record for visual review; no gameplay data is altered.


static func setup(inst: Node, tree: SceneTree) -> void:
	var net := tree.root.get_node("Net")
	net.roster = {1: "Sardorbek", 2: "Marlowe", 3: "Vera", 4: "Iris"}
	var day := DayOps.new()
	day.executed_log = [{"victim": 3, "role": Roles.Id.CITIZEN, "day": 1}, {"victim": 2, "role": Roles.Id.MAFIA, "day": 2}]
	var report := MorningReport.new()
	report.reports = [[{"id": 4}], []]
	inst._day = day
	inst._report = report
	var judge := WinJudge.new()
	judge.replay_events = [
		{"day": 1, "kind": "ballot", "votes": {1: 2, 2: 3, 3: 2, 4: 2}, "executed": 3, "tie": false},
		{"day": 1, "kind": "care", "actor": 4, "target": 1},
		{"day": 1, "kind": "inspect", "actor": 4, "target": 2},
		{"day": 1, "kind": "strike", "actor": 2, "target": 1, "blocked": true},
		{"day": 2, "kind": "shot", "actor": 4, "target": 2},
	]
	inst._judge = judge
	var toggle := Button.new()
	toggle.text = "REPLAY THE CASE"
	toggle.theme_type_variation = &"SecondaryButton"
	toggle.custom_minimum_size.y = 44
	inst.get_node("Root/Center/Card/VBox").add_child(toggle)
	inst.get_node("Root/Center/Card/VBox").move_child(toggle, 4)
	inst._tl_button = toggle
	inst._build_timeline({2: Roles.Id.MAFIA, 3: Roles.Id.CITIZEN, 4: Roles.Id.DETECTIVE})
	inst._toggle_timeline()
	inst.get_node("Root").visible = true
	inst.get_node("Root/Center/Card/VBox/Title").text = "CASE CLOSED"
	inst.get_node("Root/Center/Card/VBox/Sub").text = "The Town wins"
