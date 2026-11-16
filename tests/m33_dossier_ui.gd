extends SceneTree
## Public cosmetic choices must persist and appear in the world and profile UI.

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failed = failed or not ok


func _run() -> void:
	var gs := root.get_node("GameSettings")
	var net := root.get_node("Net")
	var old_title: int = gs.title_index
	var old_accent: int = gs.accent_index
	var old_profiles: Dictionary = net.profiles.duplicate(true)
	var old_roster: Dictionary = net.roster.duplicate()
	gs.title_index = 0
	gs.accent_index = 0
	net.roster = {1: gs.nickname}
	net.set_profile(0, 0)
	var town := (load("res://scenes/town/Town.tscn") as PackedScene).instantiate()
	root.add_child(town)
	await process_frame
	var player := town.get_node("Players/1") as Player
	var panel := (load("res://scenes/ui/SettingsPanel.tscn") as PackedScene).instantiate()
	root.add_child(panel)
	await process_frame
	var dossier := panel.get_node("Center/Card/VBox/Scroll/Sections/DossierCosmetics")
	var title_option := dossier.find_child("TitleOption", true, false) as OptionButton
	var accent_option := dossier.find_child("AccentOption", true, false) as OptionButton
	_check("settings exposes public title and accent", title_option.item_count == 6 and accent_option.item_count == 5)
	title_option.item_selected.emit(4)
	accent_option.item_selected.emit(3)
	await process_frame
	_check("settings synchronizes profile and world title", gs.title_index == 4 and gs.accent_index == 3
		and net.profiles.get(1, {}).get("title") == 4 and player.get_node("TitleLabel").text == "THE OBSERVER")
	var cfg := ConfigFile.new()
	_check("dossier saves both cosmetic choices", cfg.load(gs.PATH) == OK
		and int(cfg.get_value("player", "title", -1)) == 4 and int(cfg.get_value("player", "accent", -1)) == 3)
	var profile := (load("res://scenes/ui/ProfilePanel.tscn") as PackedScene).instantiate()
	root.add_child(profile)
	await process_frame
	_check("profile card previews public dossier", profile.get_node("%PublicTitle").text.contains("THE OBSERVER")
		and profile.get_node("%PublicTitle").text.contains("COPPER"))
	var achievements := root.get_node("AchievementService")
	var wins := int(achievements.value("wins_town") + achievements.value("wins_mafia") + achievements.value("wins_jester"))
	_check("profile shows matching avatar and complete win count",
		profile.get_node("%Avatar").texture.resource_path.ends_with("avatar_%d.png" % (PlayerNames.color_index(1) % 5))
		and profile.get_node("%Wins").text == str(wins) and profile.get_node("%WinRate").text.ends_with("%"))
	for viewport_size in [Vector2i(960, 540), Vector2i(640, 360)]:
		root.size = viewport_size
		gs._update_canvas_size()
		await process_frame
		profile._layout()
		await process_frame
		var card_rect: Rect2 = profile.get_node("%Card").get_global_rect()
		_check("profile card fits %s landscape" % viewport_size,
			card_rect.position.x >= 0.0 and card_rect.end.x <= viewport_size.x + 1.0
			and card_rect.position.y >= 0.0 and card_rect.end.y <= viewport_size.y + 1.0)
	var chip := (load("res://scenes/ui/PlayerChip.tscn") as PackedScene).instantiate()
	root.add_child(chip)
	await process_frame
	chip.setup(1, gs.nickname, true, true)
	_check("lobby roster shows the selected title", chip.get_node("%PublicTitle").visible
		and chip.get_node("%PublicTitle").text == "THE OBSERVER")
	player.set_attack_fx(true, false, false)
	_check("attacker silhouette hides public identity", not player.get_node("NameLabel").visible
		and not player.get_node("TitleLabel").visible)
	player.set_attack_fx(false, false, false)
	title_option.item_selected.emit(0)
	await process_frame
	_check("no-title selection hides the world label", not player.get_node("TitleLabel").visible)
	chip.queue_free()
	profile.queue_free()
	panel.queue_free()
	town.queue_free()
	await process_frame
	gs.title_index = old_title
	gs.accent_index = old_accent
	gs.save_settings()
	net.profiles = old_profiles
	net.roster = old_roster
	net.roster_changed.emit()
	quit(1 if failed else 0)
