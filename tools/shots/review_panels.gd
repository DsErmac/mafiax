extends RefCounted
## Sample content for visual review of panels with runtime-only data.

static func setup(inst: Node, _tree: SceneTree) -> void:
	match OS.get_environment("REVIEW_PANEL"):
		"voting":
			inst.get_node("Panel").visible = true
			var cards: VBoxContainer = inst.get_node("Panel/VBox/Scroll/Cards")
			for name in ["Vincent Russo", "Nora Bell", "Salvatore Moretti", "Evelyn Hart"]:
				var button := Button.new()
				button.theme_type_variation = &"CardButton"
				button.text = name
				button.custom_minimum_size.y = 58
				cards.add_child(button)
			inst.get_node("Panel/VBox/Status").text = "Your vote: Nora Bell"
		"last_words":
			inst.get_node("Overlay").visible = true
			inst.get_node("Panel").visible = true
			inst.get_node("Panel/VBox/Note").text = "You are dying (18 s)! You may say ONE sentence. It cannot be changed."
		"game_over":
			inst.get_node("Root").visible = true
			var rows: VBoxContainer = inst.get_node("Root/Center/Card/VBox/Scroll/Rows")
			for pair in [["Vincent Russo", "Mafia"], ["Nora Bell", "Detective"], ["Salvatore Moretti", "Citizen"], ["Evelyn Hart", "Doctor"], ["Leo Marino", "Jester"]]:
				var row := HBoxContainer.new()
				var name := Label.new()
				name.text = pair[0]
				name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var role := Label.new()
				role.text = pair[1]
				row.add_child(name)
				row.add_child(role)
				rows.add_child(row)
		"role_mafia":
			inst.get_node("Center/Card/VBox/Portrait").texture = load("res://assets/ui/portrait_mafia.png")
			inst.get_node("Center/Card/VBox/Name").text = "MAFIA"
			inst.get_node("Center/Card/VBox/Name").add_theme_color_override("font_color", Color("e8877f"))
			inst.get_node("Center/Card/VBox/Line").text = "Pick a victim in the hideout,\nsneak to their house at night."
			var mates: Label = inst.get_node("Center/Card/VBox/Mates")
			mates.visible = true
			mates.text = "Your partners in crime: Nora Bell, Leo Marino"
