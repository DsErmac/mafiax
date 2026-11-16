extends RefCounted
## Show the day-chat statement chooser against a representative Town roster.


static func setup(inst: CanvasLayer, tree: SceneTree) -> void:
	var net := tree.root.get_node("Net")
	net.roster = {1: "Sardorbek", 2: "Vera", 3: "Iris", 4: "Marlowe"}
	var match_controller := MatchController.new()
	match_controller.settings = MatchSettings.new()
	tree.root.add_child(match_controller)
	match_controller.phase = Phase.Id.DAY
	var life := LifeTracker.new()
	life.match_controller = match_controller
	tree.root.add_child(life)
	var chat := PublicChat.new()
	chat.match_controller = match_controller
	chat.life = life
	tree.root.add_child(chat)
	inst.bind(chat, match_controller, life)
	inst._on_message(2, "Someone rang the bell near the fountain.")
	inst._on_message(3, "Let's compare where everyone was.")
	inst._toggle_quick_chat()
