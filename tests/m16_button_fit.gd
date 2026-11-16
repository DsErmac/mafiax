extends SceneTree
## Measure menu and match button labels at three supported landscape sizes.

const SCENES := [
	"res://scenes/menu/AuthScreen.tscn",
	"res://scenes/menu/MainMenu.tscn",
	"res://scenes/menu/ModeSelect.tscn",
	"res://scenes/menu/TrainingSelect.tscn",
	"res://scenes/lobby/Lobby.tscn",
	"res://scenes/ui/SettingsPanel.tscn",
	"res://scenes/ui/HowToPlay.tscn",
	"res://scenes/ui/FriendsPanel.tscn",
	"res://scenes/ui/AchievementsPanel.tscn",
	"res://scenes/ui/PauseMenu.tscn",
	"res://scenes/ui/RoleReveal.tscn",
	"res://scenes/ui/GameOverPanel.tscn",
	"res://scenes/ui/LastSentencePanel.tscn",
	"res://scenes/ui/MafiaChatPanel.tscn",
	"res://scenes/ui/DetectivePanel.tscn",
	"res://scenes/ui/MorningReportPanel.tscn",
	"res://scenes/ui/DayChatPanel.tscn",
	"res://scenes/ui/VotingPanel.tscn",
	"res://scenes/ui/PlayersPanel.tscn",
	"res://scenes/ui/PlayerChip.tscn",
	"res://scenes/ui/PhaseHud.tscn",
	"res://scenes/town/Town.tscn",
]

var _findings: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# The auth screen must stay put while measured, regardless of a saved login choice.
	root.get_node("AuthService").remember = false
	if OS.get_environment("TEST_TEXT_SCALE") != "":
		root.get_node("GameSettings").text_scale = float(OS.get_environment("TEST_TEXT_SCALE"))
		root.get_node("GameSettings").apply()
	for size in [Vector2i(1280, 720), Vector2i(960, 540), Vector2i(800, 600)]:
		root.size = size
		root.get_node("GameSettings")._update_canvas_size()
		for path in SCENES:
			var packed := load(path) as PackedScene
			if packed == null:
				print("SKIP missing ", path)
				continue
			var scene := packed.instantiate()
			root.add_child(scene)
			current_scene = scene
			await process_frame
			await process_frame
			_scan(scene, size, path)
			if path.ends_with("GameOverPanel.tscn"):
				scene._build_timeline({})
				scene.get_node("Root").visible = true
				scene._timeline.visible = true
				scene.get_node("%Rows").visible = false
				await process_frame
				var scroll := scene.get_node("Root/Center/Card/VBox/Scroll") as ScrollContainer
				var record_card := scene._timeline.get_child(0) as Control
				if record_card.size.x < minf(300.0, size.x - 80.0) or absf(record_card.size.x - scroll.size.x) > 2.0:
					_findings.append("%s game-over case-file width %.1f (scroll %.1f)" % [size, record_card.size.x, scroll.size.x])
			if path.ends_with("Lobby.tscn"):
				scene._tabs.current_tab = 1
				await process_frame
				_scan(scene, size, path + " [online]")
				scene._tabs.current_tab = 0
				root.get_node("Net").host()
				scene._refresh()
				await process_frame
				_scan(scene, size, path + " [hosting]")
				root.get_node("Net").close()
			if path.ends_with("Town.tscn"):
				root.get_node("Net").roster = {1: "Vincent", 2: "Nora", 3: "Leo", 4: "Evelyn"}
				scene.get_node("MatchController")._machine.start()
				scene.get_node("MatchController")._machine.transition(Phase.Id.VOTING)
				scene.get_node("DayOps")._voting_open_rpc([1, 2, 3, 4])
				await process_frame
				_scan(scene, size, path + " [voting]")
			scene.queue_free()
			await process_frame
			current_scene = null
	print("%s button labels fit with padding at 1280x720, 960x540, 800x600 (%d findings)" % ["PASS" if _findings.is_empty() else "FAIL", _findings.size()])
	for finding in _findings:
		print(finding)
	quit(0 if _findings.is_empty() else 1)


func _scan(node: Node, viewport_size: Vector2i, scene_path: String) -> void:
	if node is Button:
		var button := node as Button
		if button.text != "" and button.size.x > 0.0:
			var font := button.get_theme_font("font")
			var font_size := button.get_theme_font_size("font_size")
			var lines := button.text.split("\n")
			var text_width := 0.0
			for line in lines:
				text_width = maxf(text_width, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
			var text_height := font.get_height(font_size) * lines.size()
			var pad_x := 20.0  # At least 10px breathing room on each side.
			var pad_y := 10.0
			var icon_width := 0.0
			if button.icon:
				var max_icon := button.get_theme_constant("icon_max_width")
				icon_width = minf(button.icon.get_width(), max_icon) + button.get_theme_constant("h_separation") if max_icon > 0 else button.icon.get_width() + button.get_theme_constant("h_separation")
			if text_width + pad_x + icon_width > button.size.x or text_height + pad_y > button.size.y:
				_findings.append("%s %s %s %s text=%.1fx%.1f button=%.1fx%.1f padding=%.1fx%.1f icon=%.1f font=%d" % [viewport_size, scene_path, button.get_path(), button.text, text_width, text_height, button.size.x, button.size.y, pad_x, pad_y, icon_width, font_size])
	for child in node.get_children():
		_scan(child, viewport_size, scene_path)
