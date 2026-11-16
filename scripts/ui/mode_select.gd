extends Control
## The Play route: a private bot match or automatic EOS matchmaking.

const MENU := "res://scenes/menu/MainMenu.tscn"
const LOBBY := "res://scenes/lobby/Lobby.tscn"
const TRAINING := "res://scenes/menu/TrainingSelect.tscn"
const SINGLE_DESC := "Face a full cast of rivals in a private crime story. Their choices, votes and night moves can change the outcome."
const MULTI_DESC := "Search for an open case, join a random crew, or open a new room when the city is quiet."

@onready var _right: VBoxContainer = %Right
@onready var _logo: TextureRect = %Logo
@onready var _count: OptionButton = %BotCount


func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()
	%SingleButton.pressed.connect(_singleplayer)
	%TrainingButton.pressed.connect(func() -> void: Services.go(TRAINING))
	%MultiButton.pressed.connect(_multiplayer)
	%BackButton.pressed.connect(func() -> void: Services.go(MENU))
	%SingleButton.grab_focus()
	Services.music("menu")


func _layout() -> void:
	var size := get_viewport_rect().size
	var compact := size.x < 700.0
	var short := size.y < 620.0
	_right.offset_left = 16.0 if compact else size.x * 0.48
	_right.offset_right = size.x - (16.0 if compact else size.x * 0.045)
	_right.offset_top = 14.0 if short else (178.0 if compact else size.y * 0.075)
	_right.offset_bottom = size.y - (10.0 if short else (14.0 if compact else size.y * 0.05))
	_right.add_theme_constant_override("separation", 7 if short else 12)
	_logo.offset_left = 42.0 if compact else 48.0
	_logo.offset_right = minf(size.x - 42.0, 410.0) if compact else (360.0 if size.x < 900.0 else (410.0 if size.x < 1100.0 else 484.0))
	_logo.offset_top = 28.0 if compact else 38.0
	_logo.offset_bottom = 155.0 if compact else 188.0
	var headings := [$Right/SingleCard/VBox/Head/Name, $Right/MultiCard/VBox/Head/Name]
	for label in headings:
		label.add_theme_font_size_override("font_size", 22 if compact else 28)
	$Right/Heading.add_theme_font_size_override("font_size", 28 if compact else 36)
	$Right/Tagline.visible = not short and (not compact or size.y >= 760.0)
	$Right/SingleCard/VBox/Description.text = "A private case with AI rivals." if short else SINGLE_DESC
	$Right/MultiCard/VBox/Description.text = "Join an open case or host one." if short else MULTI_DESC
	$Right/SingleCard/VBox/Description.add_theme_font_size_override("font_size", 16 if short else 18)
	$Right/MultiCard/VBox/Description.add_theme_font_size_override("font_size", 16 if short else 18)
	%TrainingButton.custom_minimum_size.y = 38.0 if short else 42.0
	%SingleButton.custom_minimum_size.y = 44.0 if short else 52.0
	%MultiButton.custom_minimum_size.y = 44.0 if short else 52.0
	%BotCount.custom_minimum_size.y = 44.0 if short else 52.0
	%BackButton.custom_minimum_size.y = 40.0 if short else 48.0
	$Right/SingleCard/VBox/Actions/SingleButton.custom_minimum_size.x = 128.0 if compact else 170.0


func _singleplayer() -> void:
	var net := Services.node("Net")
	net.begin_singleplayer(_count.get_selected_id())
	Services.sfx("start")
	net.start_match()


func _multiplayer() -> void:
	var net := Services.node("Net")
	net.close()
	net.quick_match_requested = true
	net.open_online_tab = true
	Services.sfx("start")
	Services.go(LOBBY)
