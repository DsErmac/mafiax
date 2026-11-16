extends Modal
## Player profile, audio, voice chat, display, and controls.

const AUTH := "res://scenes/menu/AuthScreen.tscn"

@onready var _name: LineEdit = %NameEdit
@onready var _account: Label = %AccountLabel
@onready var _sign_out: Button = %SignOutButton
@onready var _music: HSlider = %MusicSlider
@onready var _sfx: HSlider = %SfxSlider
@onready var _full: CheckButton = %FullscreenCheck
@onready var _done: Button = %DoneButton
@onready var _voice_status: Label = %VoiceStatus
@onready var _mode: OptionButton = %ModeOption
@onready var _mic_vol: HSlider = %MicVolSlider
@onready var _voice_out: HSlider = %VoiceOutSlider
@onready var _input: OptionButton = %InputOption
@onready var _output: OptionButton = %OutputOption
@onready var _prox: CheckButton = %ProximityCheck

var _devices := {"inputs": [], "outputs": []}


func _after_ready() -> void:
	var gs := Services.settings()
	var auth := Services.node("AuthService")
	var voice := Services.node("VoiceService")
	_name.text = gs.nickname
	_name.editable = auth.method != 2
	_account.text = "Signed in: %s" % auth.method_label() if auth.signed_in else "Not signed in"
	_music.value = gs.music_volume
	_sfx.value = gs.sfx_volume
	_full.button_pressed = gs.fullscreen
	_mode.selected = gs.voice_mode
	_mic_vol.value = gs.mic_volume
	_voice_out.value = gs.voice_out_volume
	_prox.button_pressed = gs.voice_proximity
	_voice_status.text = "Status: " + voice.status_text
	_add_section_nav()
	_add_profile_preview(gs)
	_add_public_cosmetics(gs)
	_add_style_picker(gs)
	_add_chat_and_touch(gs)
	_add_accessibility(gs)
	_add_controls()
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()
	_music.value_changed.connect(func(v: float) -> void:
		gs.music_volume = v
		gs.apply())
	_sfx.value_changed.connect(func(v: float) -> void:
		gs.sfx_volume = v
		gs.apply())
	_sfx.drag_ended.connect(func(_c: bool) -> void: Services.sfx("confirm"))
	_full.toggled.connect(func(on: bool) -> void:
		gs.fullscreen = on
		gs.apply())
	_mode.item_selected.connect(func(i: int) -> void:
		gs.voice_mode = i
		voice.set_mode(i))
	_mic_vol.value_changed.connect(func(v: float) -> void:
		gs.mic_volume = v
		voice.mic_volume = v)
	_voice_out.value_changed.connect(func(v: float) -> void:
		gs.voice_out_volume = v
		voice.out_volume = v)
	_prox.toggled.connect(func(on: bool) -> void:
		gs.voice_proximity = on
		voice.proximity = on)
	_input.item_selected.connect(func(i: int) -> void:
		var id: String = _devices.inputs[i].id
		gs.voice_input_device = id
		voice.set_input_device(id))
	_output.item_selected.connect(func(i: int) -> void:
		var id: String = _devices.outputs[i].id
		gs.voice_output_device = id
		voice.set_output_device(id))
	_name.text_submitted.connect(func(_t: String) -> void: _commit())
	_sign_out.disabled = not auth.signed_in
	_sign_out.pressed.connect(_on_sign_out)
	_done.pressed.connect(close)
	_load_devices()


func _layout() -> void:
	var space := get_viewport_rect().size
	# The PDF's right-side card needs at least 660 px. Center it when a
	# landscape phone or small desktop window leaves less room on the right.
	var compact := space.x < 1120.0
	var center := $Center as CenterContainer
	center.anchor_left = 0.44 if not compact else 0.0
	center.anchor_right = 1.0
	center.offset_left = 0.0
	center.offset_right = 0.0
	_card.custom_minimum_size = Vector2(minf(660.0, space.x - 32.0), minf(640.0, space.y - 32.0))
	var sections: VBoxContainer = $Center/Card/VBox/Scroll/Sections
	for row_name in ["MusicRow", "SfxRow", "ModeRow", "MicVolRow", "VoiceOutRow", "InRow", "OutRow", "TextSizeRow"]:
		var label: Label = sections.get_node("%s/Label" % row_name)
		label.custom_minimum_size.x = 100.0 if compact else (184.0 if row_name in ["InRow", "OutRow"] else 150.0)
	var preview := sections.get_node("LookPreview") as PanelContainer
	var avatar := preview.find_child("LookAvatar", true, false) as TextureRect
	var character := preview.find_child("LookCharacter", true, false) as TextureRect
	avatar.custom_minimum_size = Vector2(54, 72) if compact else Vector2(76, 88)
	character.custom_minimum_size = Vector2(42, 72) if compact else Vector2(68, 88)


func _load_devices() -> void:
	var voice := Services.node("VoiceService")
	var gs := Services.settings()
	if voice.state == voice.State.OFF:
		_input.add_item("Sign in for voice")
		_output.add_item("Sign in for voice")
		_input.disabled = true
		_output.disabled = true
		return
	_devices = await voice.list_devices_async()
	for d in _devices.inputs:
		_input.add_item(d.name + ("  (default)" if d.default else ""))
		if d.id == gs.voice_input_device:
			_input.selected = _input.item_count - 1
	for d in _devices.outputs:
		_output.add_item(d.name + ("  (default)" if d.default else ""))
		if d.id == gs.voice_output_device:
			_output.selected = _output.item_count - 1
	if _devices.inputs.is_empty():
		_input.add_item("No microphone found")
		_input.disabled = true
	if _devices.outputs.is_empty():
		_output.add_item("No speakers found")
		_output.disabled = true


func _on_sign_out() -> void:
	_sign_out.disabled = true
	_commit()
	await Services.node("AuthService").logout_async()
	Services.go(AUTH)
	queue_free()


func close() -> void:
	_commit()
	Services.settings().save_settings()
	super.close()


func _commit() -> void:
	if _name.editable:
		Services.settings().set_nickname(_name.text)
		_name.text = Services.settings().nickname


## "Interface style" row, built in code just above the Fullscreen toggle.
func _add_style_picker(gs: Node) -> void:
	var row := VBoxContainer.new()
	var lbl := Label.new()
	lbl.text = "Interface style"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var opt := OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var i := 0
	for id in gs.STYLES:
		opt.add_item(gs.STYLES[id][0], i)
		opt.set_item_metadata(i, id)
		if id == gs.ui_style:
			opt.selected = i
		i += 1
	opt.item_selected.connect(func(idx: int) -> void:
		gs.ui_style = opt.get_item_metadata(idx)
		gs.save_settings()
		gs.apply()
		Services.sfx("confirm"))
	row.add_child(opt)
	_full.get_parent().add_child(row)
	_full.get_parent().move_child(row, _full.get_index())


func _add_chat_and_touch(gs: Node) -> void:
	var filter := CheckButton.new()
	filter.text = "Hide bad words in chat"
	filter.button_pressed = gs.chat_filter
	filter.toggled.connect(func(on: bool) -> void: gs.chat_filter = on)
	var touch := CheckButton.new()
	touch.text = "On-screen touch controls"
	touch.button_pressed = gs.touch_controls
	touch.toggled.connect(func(on: bool) -> void: gs.touch_controls = on)
	var motion := CheckButton.new()
	motion.name = "ReducedMotionCheck"
	motion.text = "Reduce interface motion"
	motion.tooltip_text = "Turn off button zoom and menu entrance animations"
	motion.button_pressed = gs.reduced_motion
	motion.toggled.connect(func(on: bool) -> void:
		gs.reduced_motion = on
		gs.save_settings())
	var tips := CheckButton.new()
	tips.text = "Show gameplay tips"
	tips.button_pressed = gs.show_tips
	tips.toggled.connect(func(on: bool) -> void: gs.show_tips = on)
	for c in [filter, touch, motion, tips]:
		_full.get_parent().add_child(c)
		_full.get_parent().move_child(c, _full.get_index())


func _add_accessibility(gs: Node) -> void:
	var captions := CheckButton.new()
	captions.name = "SoundCaptionsCheck"
	captions.text = "Caption important sounds"
	captions.tooltip_text = "Show short text for local cues such as knocks and gunshots"
	captions.button_pressed = gs.sound_captions
	captions.toggled.connect(func(on: bool) -> void:
		gs.set_sound_captions(on))
	var sections := $Center/Card/VBox/Scroll/Sections as VBoxContainer
	sections.add_child(captions)
	sections.move_child(captions, sections.get_node("SfxRow").get_index() + 1)
	var row := HBoxContainer.new()
	row.name = "TextSizeRow"
	row.add_theme_constant_override("separation", 14)
	var label := Label.new()
	label.name = "Label"
	label.text = "Text size"
	label.custom_minimum_size.x = 150
	row.add_child(label)
	var option := OptionButton.new()
	option.name = "TextSizeOption"
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.fit_to_longest_item = false
	option.clip_text = true
	for entry in [["Standard", 1.0], ["Large · 110%", 1.1], ["Extra large · 120%", 1.2]]:
		option.add_item(entry[0])
		option.set_item_metadata(option.item_count - 1, entry[1])
		if is_equal_approx(float(gs.text_scale), float(entry[1])):
			option.selected = option.item_count - 1
	option.item_selected.connect(func(i: int) -> void:
		gs.text_scale = float(option.get_item_metadata(i))
		gs.save_settings()
		gs.apply())
	row.add_child(option)
	sections.add_child(row)
	sections.move_child(row, _full.get_index())


## Quick section buttons make the long settings sheet easier to navigate.
func _add_section_nav() -> void:
	var nav := HFlowContainer.new()
	nav.name = "SectionNav"
	nav.add_theme_constant_override("h_separation", 8)
	nav.add_theme_constant_override("v_separation", 6)
	var scroll := $Center/Card/VBox/Scroll as ScrollContainer
	var sections := $Center/Card/VBox/Scroll/Sections as VBoxContainer
	for pair in [["PROFILE", "ProfileTitle"], ["DOSSIER", "DossierCosmetics"], ["AUDIO", "SoundTitle"],
			["VOICE", "Voice chatTitle"], ["DISPLAY", "DisplayTitle"]]:
		var b := Button.new()
		b.text = pair[0]
		b.theme_type_variation = &"SecondaryButton"
		b.add_theme_font_size_override("font_size", 16)
		b.custom_minimum_size = Vector2(104, 40)
		b.pressed.connect(func() -> void:
			scroll.ensure_control_visible(sections.get_node(pair[1])))
		nav.add_child(b)
	scroll.get_parent().add_child(nav)
	scroll.get_parent().move_child(nav, scroll.get_index())


func _add_profile_preview(gs: Node) -> void:
	var card := PanelContainer.new()
	card.name = "LookPreview"
	card.theme_type_variation = &"CardPanel"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	var avatar := TextureRect.new()
	avatar.name = "LookAvatar"
	avatar.custom_minimum_size = Vector2(76, 88)
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(avatar)
	var character := TextureRect.new()
	character.name = "LookCharacter"
	character.custom_minimum_size = Vector2(68, 88)
	character.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	character.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(character)
	var controls := VBoxContainer.new()
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(controls)
	var label := Label.new()
	label.name = "LookLabel"
	label.theme_type_variation = &"GoldLabel"
	label.add_theme_font_size_override("font_size", 21)
	controls.add_child(label)
	var buttons := HBoxContainer.new()
	controls.add_child(buttons)
	var previous := Button.new()
	previous.name = "PreviousLook"
	previous.text = "<"
	previous.custom_minimum_size.x = 44
	buttons.add_child(previous)
	var next := Button.new()
	next.name = "NextLook"
	next.text = ">"
	next.custom_minimum_size.x = 44
	buttons.add_child(next)
	var automatic := Button.new()
	automatic.name = "AutoLook"
	automatic.text = "AUTO"
	automatic.tooltip_text = "Use your roster-assigned look"
	automatic.theme_type_variation = &"GhostButton"
	buttons.add_child(automatic)
	# GDScript captures scalar locals by value. The callbacks must share one
	# mutable selection so repeated clicks and the live preview stay in sync.
	var look_state := {"shown": int(gs.look_index) if gs.look_index >= 0 else PlayerNames.automatic_index(multiplayer.get_unique_id())}
	var update := func() -> void:
		var shown: int = look_state["shown"]
		avatar.texture = load("res://assets/ui/avatar_%d.png" % shown)
		var crop := AtlasTexture.new()
		crop.atlas = load("res://assets/sprites/char_%d.png" % shown)
		crop.region = Rect2(0, 0, 64, 64)
		character.texture = crop
		label.text = "LOOK %02d%s" % [shown + 1, "  ·  AUTO" if gs.look_index < 0 else ""]
	previous.pressed.connect(func() -> void:
		look_state["shown"] = posmod(int(look_state["shown"]) - 1, 5)
		_save_look(gs, int(look_state["shown"]))
		update.call())
	next.pressed.connect(func() -> void:
		look_state["shown"] = (int(look_state["shown"]) + 1) % 5
		_save_look(gs, int(look_state["shown"]))
		update.call())
	automatic.pressed.connect(func() -> void:
		_save_look(gs, -1)
		look_state["shown"] = PlayerNames.automatic_index(multiplayer.get_unique_id())
		update.call())
	update.call()
	var sections := $Center/Card/VBox/Scroll/Sections as VBoxContainer
	sections.add_child(card)
	sections.move_child(card, $Center/Card/VBox/Scroll/Sections/NameEdit.get_index() + 1)


func _save_look(gs: Node, selected: int) -> void:
	gs.look_index = selected
	gs.save_settings()
	Services.node("Net").set_look(selected)
	Services.sfx("confirm")


func _add_public_cosmetics(gs: Node) -> void:
	var card := PanelContainer.new()
	card.name = "DossierCosmetics"
	card.theme_type_variation = &"CardPanel"
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 7)
	card.add_child(body)
	var heading := Label.new()
	heading.text = "PUBLIC DOSSIER"
	heading.theme_type_variation = &"GoldLabel"
	body.add_child(heading)
	var hint := Label.new()
	hint.text = "Title and nameplate trim appear to other players. They never reveal your role."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.theme_type_variation = &"MutedLabel"
	body.add_child(hint)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 10)
	body.add_child(title_row)
	var title_label := Label.new()
	title_label.text = "Public title"
	title_label.custom_minimum_size.x = 120
	title_row.add_child(title_label)
	var title_option := OptionButton.new()
	title_option.name = "TitleOption"
	title_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_option.fit_to_longest_item = false
	for item in ProfileCosmetics.TITLES:
		title_option.add_item("No title" if item == "NONE" else item)
	title_option.selected = ProfileCosmetics.title_id(gs.title_index)
	title_row.add_child(title_option)
	var accent_row := HBoxContainer.new()
	accent_row.add_theme_constant_override("separation", 10)
	body.add_child(accent_row)
	var accent_label := Label.new()
	accent_label.text = "Nameplate trim"
	accent_label.custom_minimum_size.x = 120
	accent_row.add_child(accent_label)
	var accent_option := OptionButton.new()
	accent_option.name = "AccentOption"
	accent_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	accent_option.fit_to_longest_item = false
	for item in ProfileCosmetics.ACCENT_NAMES:
		accent_option.add_item(item)
	accent_option.selected = ProfileCosmetics.accent_id(gs.accent_index)
	accent_row.add_child(accent_option)
	var preview := Label.new()
	preview.name = "DossierPreview"
	preview.add_theme_font_size_override("font_size", 20)
	preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(preview)
	var update := func() -> void:
		var title := ProfileCosmetics.title(gs.title_index)
		preview.text = gs.nickname + ("  ·  " + title if title != "" else "")
		preview.add_theme_color_override("font_color", ProfileCosmetics.accent_color(gs.accent_index))
	var save := func() -> void:
		gs.save_settings()
		Services.node("Net").set_profile(gs.title_index, gs.accent_index)
		Services.sfx("confirm")
		update.call()
	title_option.item_selected.connect(func(index: int) -> void:
		gs.title_index = ProfileCosmetics.title_id(index)
		save.call())
	accent_option.item_selected.connect(func(index: int) -> void:
		gs.accent_index = ProfileCosmetics.accent_id(index)
		save.call())
	update.call()
	var sections := $Center/Card/VBox/Scroll/Sections as VBoxContainer
	sections.add_child(card)
	sections.move_child(card, sections.get_node("LookPreview").get_index() + 1)


## "Controls" block: one button per action, click it and press the new key.
func _add_controls() -> void:
	var box := VBoxContainer.new()
	var title := Label.new()
	title.text = "CONTROLS"
	title.theme_type_variation = &"GoldLabel"
	box.add_child(title)
	var buttons := {}
	for action in InputBindings.ACTIONS:
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = InputBindings.ACTIONS[action]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var b := Button.new()
		b.text = InputBindings.key_label(action)
		b.custom_minimum_size = Vector2(160, 0)
		b.theme_type_variation = &"SecondaryButton"
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(func() -> void: _capture_key(action, b))
		row.add_child(b)
		buttons[action] = b
		box.add_child(row)
	var hint := Label.new()
	hint.text = "Gamepad: left stick move, A interact, RB push to talk, Y mute, Back player list."
	hint.theme_type_variation = &"MutedLabel"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	_full.get_parent().add_child(box)
	_full.get_parent().move_child(box, _full.get_index())


var _capturing: Button
var _capture_action := ""


func _capture_key(action: String, b: Button) -> void:
	if _capturing and _capturing != b:
		_capturing.text = InputBindings.key_label(_capture_action)
	_capturing = b
	_capture_action = action
	b.text = "Press a key..."


func _unhandled_key_input(event: InputEvent) -> void:
	if _capturing == null or not (event is InputEventKey and event.pressed and not event.echo):
		return
	get_viewport().set_input_as_handled()
	var b := _capturing
	_capturing = null
	if event.physical_keycode == KEY_ESCAPE:
		b.text = InputBindings.key_label(_capture_action)
		return
	var clash := InputBindings.rebind(_capture_action, event.physical_keycode)
	if clash != "":
		b.text = InputBindings.key_label(_capture_action)
		Services.sfx("error")
		var n := Services.node("Notifier")
		if n:
			n.show_toast("Key already in use", "'%s' uses that key." % InputBindings.ACTIONS[clash], "cross", "bad")
	else:
		b.text = InputBindings.key_label(_capture_action)
		Services.settings().save_settings()
