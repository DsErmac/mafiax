extends Control
## PDF-aligned office dossier for starting a guided, real-rule bot match.

const MODE := "res://scenes/menu/ModeSelect.tscn"
const BACKDROP := preload("res://assets/ui/bg_noir_office.png")
const ROLES: Array[Roles.Id] = [Roles.Id.CITIZEN, Roles.Id.MAFIA, Roles.Id.DETECTIVE, Roles.Id.DOCTOR]
const DETAILS := {
	Roles.Id.CITIZEN: "Walk the town, inspect a door, discuss clues and cast a vote. At night, keep watch from your room.",
	Roles.Id.MAFIA: "Meet your partner in the hideout, choose a target, leave by the cellar door and attack at their house.",
	Roles.Id.DETECTIVE: "Choose the briefcase, leave your house and inspect a suspect's door. Your result is private.",
	Roles.Id.DOCTOR: "During your night shift, go outside and protect one person at their house.",
}

var _selected: Roles.Id = Roles.Id.MAFIA
var _panel: PanelContainer
var _heading: Label
var _description: Label
var _role_buttons: Dictionary = {}
var _begin: Button
var _stages: VBoxContainer


func _ready() -> void:
	var backdrop := TextureRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.texture = BACKDROP
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.04, 0.035, 0.05, 0.12)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_panel = PanelContainer.new()
	_panel.theme_type_variation = &"GoldPanel"
	add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 9)
	scroll.add_child(body)
	var eyebrow := Label.new()
	eyebrow.text = "MAFIAX  /  FIELD TRAINING"
	eyebrow.theme_type_variation = &"GoldLabel"
	eyebrow.add_theme_font_size_override("font_size", 16)
	body.add_child(eyebrow)
	_heading = Label.new()
	_heading.text = "CHOOSE YOUR ROLE"
	_heading.theme_type_variation = &"HeaderLabel"
	_heading.add_theme_font_size_override("font_size", 34)
	body.add_child(_heading)
	var sub := Label.new()
	sub.text = "A short first-night case with five AI rivals. Complete your role action, then choose a real match."
	sub.theme_type_variation = &"MutedLabel"
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(sub)
	var divider := ColorRect.new()
	divider.custom_minimum_size.y = 2
	divider.color = Color("af844c")
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(divider)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	var labels := ["01  CITIZEN", "02  MAFIA", "03  DETECTIVE", "04  DOCTOR"]
	for i in ROLES.size():
		var role := ROLES[i]
		var button := Button.new()
		button.text = labels[i]
		button.theme_type_variation = &"CardButton"
		button.custom_minimum_size = Vector2(190, 66)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 18)
		button.pressed.connect(func() -> void: _choose(role))
		grid.add_child(button)
		_role_buttons[role] = button
	_description = Label.new()
	_description.theme_type_variation = &"MutedLabel"
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.custom_minimum_size.y = 52
	body.add_child(_description)
	_begin = Button.new()
	_begin.text = "BEGIN GUIDED CASE"
	_begin.theme_type_variation = &"DangerButton"
	_begin.custom_minimum_size.y = 54
	_begin.pressed.connect(_start)
	body.add_child(_begin)
	var back := Button.new()
	back.text = "BACK TO PLAY"
	back.theme_type_variation = &"SecondaryButton"
	back.custom_minimum_size.y = 48
	back.pressed.connect(func() -> void: Services.go(MODE))
	body.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(spacer)
	_stages = VBoxContainer.new()
	_stages.add_theme_constant_override("separation", 8)
	body.add_child(_stages)
	var stages_title := Label.new()
	stages_title.text = "THE PROCEDURE"
	stages_title.theme_type_variation = &"GoldLabel"
	stages_title.add_theme_font_size_override("font_size", 15)
	_stages.add_child(stages_title)
	var stages_row := HBoxContainer.new()
	stages_row.add_theme_constant_override("separation", 8)
	_stages.add_child(stages_row)
	for stage in ["01  EXPLORE", "02  VOTE", "03  NIGHT SHIFT"]:
		var chip := Label.new()
		chip.text = stage
		chip.theme_type_variation = &"MutedLabel"
		chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.add_theme_font_size_override("font_size", 15)
		stages_row.add_child(chip)
	_choose(_selected)
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()
	Services.music("menu")
	_begin.grab_focus()


func _choose(role: Roles.Id) -> void:
	_selected = role
	_description.text = DETAILS[role]
	for candidate in _role_buttons:
		var button: Button = _role_buttons[candidate]
		button.modulate = Color("f0c477") if candidate == role else Color.WHITE
		button.text = button.text.trim_suffix("  ✓") + ("  ✓" if candidate == role else "")


func _layout() -> void:
	var view := get_viewport_rect().size
	var width := minf(620.0, view.x * 0.53) if view.x >= 800.0 else view.x - 24.0
	var left := view.x - width - (maxf(18.0, view.x * 0.035) if view.x >= 800.0 else 12.0)
	_panel.position = Vector2(left, 16.0)
	_panel.size = Vector2(width, view.y - 32.0)
	_heading.add_theme_font_size_override("font_size", 30 if view.x < 1000.0 else 34)
	_stages.visible = view.y >= 650.0
	for button in _role_buttons.values():
		button.custom_minimum_size = Vector2(150 if view.x < 1000.0 else 190, 58 if view.y < 600.0 else 66)


func _start() -> void:
	var net := Services.node("Net")
	net.begin_training(_selected)
	Services.sfx("start")
	net.start_match()
