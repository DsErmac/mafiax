extends RefCounted
## Sets up a populated private casebook for tools/shot.gd layout review.


static func setup(inst: Node, tree: SceneTree) -> void:
	tree.root.get_node("GameSettings").sound_captions = false
	if OS.has_environment("REVIEW_TEXT_SCALE"):
		var settings := tree.root.get_node("GameSettings")
		settings.text_scale = float(OS.get_environment("REVIEW_TEXT_SCALE"))
		settings.apply()
	var match_controller := inst.get_node("MatchController") as MatchController
	match_controller._machine.start()
	var book := inst.get_node("CasebookPanel")
	var day := inst.get_node("DayOps") as DayOps
	var report := inst.get_node("MorningReport") as MorningReport
	day.id_card.emit(2, "Noor", "Willow House", true)
	day.tally_published.emit({2: 3, 3: 1}, 2, false)
	report.report_received.emit([{"id": 3, "sentence": "I saw someone near the fountain"}])
	if OS.get_environment("REVIEW_STRESS") == "1":
		for i in 40:
			day.id_card.emit(2, "Noor", "Willow House", i % 2 == 0)
			report.report_received.emit([{"id": 3, "sentence": "The town should check the square again."}])
	if OS.get_environment("REVIEW_MORNING") != "1":
		if OS.get_environment("REVIEW_RECAP") == "1":
			book.open_recap()
		else:
			book.open()
	book.get("_edit").text = "Check who visited Willow House"
	book.call("_add_manual")
	await tree.create_timer(0.2).timeout
	var reveal := inst.get_node_or_null("PhaseHud/RoleReveal")
	if reveal:
		reveal.close()
	inst._cutscenes._dismiss()
	var card := book.get("_card") as PanelContainer
	var tabs := book.get("_tabs") as TabContainer
	print("casebook rect ", card.position, " ", card.size, " anchors ", card.anchor_top, " ", card.anchor_bottom,
		" offsets ", card.offset_top, " ", card.offset_bottom, " root ", (book.get("_root") as Control).size,
		" tabs ", tabs.position, " ", tabs.size, " min ", card.get_combined_minimum_size(),
		" viewport ", tree.root.get_visible_rect().size)
