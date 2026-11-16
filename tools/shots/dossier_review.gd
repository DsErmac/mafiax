extends RefCounted
## Open the public dossier controls or profile at a representative cosmetic selection.

static func setup(inst: Node, tree: SceneTree) -> void:
	var gs := tree.root.get_node("GameSettings")
	gs.title_index = 4
	gs.accent_index = 3
	if inst.has_node("Center/Card/VBox/Scroll/Sections/DossierCosmetics"):
		var dossier := inst.get_node("Center/Card/VBox/Scroll/Sections/DossierCosmetics")
		var title_option := dossier.find_child("TitleOption", true, false) as OptionButton
		var accent_option := dossier.find_child("AccentOption", true, false) as OptionButton
		title_option.select(4)
		accent_option.select(3)
		var preview := dossier.find_child("DossierPreview", true, false) as Label
		preview.text = gs.nickname + "  ·  THE OBSERVER"
		preview.add_theme_color_override("font_color", ProfileCosmetics.accent_color(3))
		await tree.create_timer(0.7).timeout
		var scroll := inst.get_node("Center/Card/VBox/Scroll") as ScrollContainer
		scroll.ensure_control_visible(dossier)
	else:
		inst._refresh()
