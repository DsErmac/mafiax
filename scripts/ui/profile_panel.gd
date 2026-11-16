extends Modal
## Functional profile card in the right-hand PDF office composition.

const OfficePanelLayout := preload("res://scripts/ui/office_panel_layout.gd")
const SETTINGS := preload("res://scenes/ui/SettingsPanel.tscn")


func _after_ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout()
	_refresh()
	%EditButton.pressed.connect(_edit)
	%BackButton.pressed.connect(close)


func _layout() -> void:
	OfficePanelLayout.apply(self, 700.0, 470.0)
	var height := get_viewport_rect().size.y
	var short := height < 420.0
	var compact := get_viewport_rect().size.x < 600.0 or height < 600.0
	%Avatar.custom_minimum_size = Vector2(80, 80) if short else (Vector2(110, 110) if compact else Vector2(170, 170))
	$Center/Card/VBox/Title.visible = not short
	$Center/Card/VBox.add_theme_constant_override("separation", 5 if short else 14)
	$Center/Card/VBox/Identity.add_theme_constant_override("separation", 10 if short else 18)
	$Center/Card/VBox/Identity/Details.add_theme_constant_override("separation", 3 if short else 10)
	$Center/Card/VBox/Stats.add_theme_constant_override("separation", 8 if short else 14)
	%EditButton.custom_minimum_size.y = 44 if short else 64
	%BackButton.custom_minimum_size.y = 40 if short else 50
	for value in [%Matches, %Wins, %WinRate]:
		Services.settings().set_base_font_size(value, "font_size", 22 if short else 30)


func _refresh() -> void:
	var settings := Services.settings()
	var auth := Services.node("AuthService")
	var achievements := Services.node("AchievementService")
	var look: int = settings.look_index if settings.look_index >= 0 else PlayerNames.automatic_index(multiplayer.get_unique_id())
	%Avatar.texture = load("res://assets/ui/avatar_%d.png" % look)
	%Name.text = settings.nickname
	var title := ProfileCosmetics.title(settings.title_index)
	%PublicTitle.text = (title if title != "" else "NO PUBLIC TITLE") + "  ·  " + ProfileCosmetics.ACCENT_NAMES[settings.accent_index].to_upper()
	%PublicTitle.add_theme_color_override("font_color", ProfileCosmetics.accent_color(settings.accent_index))
	%Status.text = auth.method_label() if auth.signed_in else "Guest account"
	var matches := int(achievements.value("matches_played"))
	var wins := int(achievements.value("wins_town") + achievements.value("wins_mafia") + achievements.value("wins_jester"))
	%Matches.text = str(matches)
	%Wins.text = str(wins)
	%WinRate.text = "%d%%" % clampi(roundi(100.0 * wins / maxi(matches, 1)), 0, 100)


func _edit() -> void:
	var settings_panel := SETTINGS.instantiate()
	get_parent().add_child(settings_panel)
	settings_panel.closed.connect(_refresh)
