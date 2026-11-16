extends Modal

@onready var _roles: BoxContainer = $Center/Card/VBox/Scroll/Content/Roles
@onready var _phases: GridContainer = $Center/Card/VBox/Scroll/Content/Day


func _after_ready() -> void:
	%CloseButton.pressed.connect(close)
	var controls := $Center/Card/VBox/Scroll/Content/Controls as Label
	var key := InputBindings.key_label("interact")
	var casebook_key := InputBindings.key_label("casebook")
	var ghost_key := InputBindings.key_label("spectate_next")
	controls.text = "Move: WASD / Arrows     Interact: %s     Chat: Enter     Menu: Esc\nCasebook: %s     Ghost camera: %s to cycle, Shift+%s back; ROAM returns to you\nGamepad: left stick + A     Touch: joystick + USE button" % [key, casebook_key, ghost_key, ghost_key]
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()


func _layout() -> void:
	var space := get_viewport_rect().size
	var compact := space.x < 1100.0
	var center := $Center as CenterContainer
	center.anchor_left = 0.31 if not compact else 0.0
	center.anchor_right = 1.0
	_roles.vertical = compact
	_phases.columns = 3 if compact else 6
	for role_name in ["Citizen", "Mafia", "Detective"]:
		var card: BoxContainer = _roles.get_node("%s/V" % role_name)
		var portrait: TextureRect = card.get_node("Portrait")
		var name_label: Label = card.get_node("Details/Name")
		var description: Label = card.get_node("Details/Text")
		card.vertical = not compact
		portrait.custom_minimum_size = Vector2(100, 100) if compact else Vector2(0, 110)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if compact else HORIZONTAL_ALIGNMENT_CENTER
		description.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if compact else HORIZONTAL_ALIGNMENT_CENTER
	_card.custom_minimum_size = Vector2(minf(850.0, space.x * 0.69 - 28.0) if not compact else space.x - 32.0, minf(688.0, space.y - 32.0))
