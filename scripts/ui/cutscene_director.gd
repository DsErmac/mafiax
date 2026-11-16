class_name CutsceneDirector
extends CanvasLayer
signal credits_finished
## Short, local-only cinematics. Video clips replace the painted frames when supplied.
## The match clock and server state never pause for presentation.

const VIDEOS := {
	"nightfall": "res://assets/videos/cutscenes/nightfall.ogv",
	"dawn": "res://assets/videos/cutscenes/dawn.ogv",
	"attack": "res://assets/videos/cutscenes/attack.ogv",
	"investigation": "res://assets/videos/cutscenes/investigation.ogv",
	"shot": "res://assets/videos/cutscenes/shot.ogv",
	"doctor": "res://assets/videos/cutscenes/doctor.ogv",
	"ballot": "res://assets/videos/cutscenes/ballot.ogv",
	"verdict": "res://assets/videos/cutscenes/verdict.ogv",
	"game_over": "res://assets/videos/cutscenes/game_over.ogv",
	"morning_report": "res://assets/videos/cutscenes/morning_report.ogv",
	"tie": "res://assets/videos/cutscenes/tie.ogv",
	"hideout": "res://assets/videos/cutscenes/hideout.ogv",
	"credits": "res://assets/videos/cutscenes/credits.ogv",
	"gathering": "res://assets/videos/cutscenes/gathering.ogv",
	"ghost": "res://assets/videos/cutscenes/ghost.ogv",
	"failed_strike": "res://assets/videos/cutscenes/failed_strike.ogv",
	"doctor_save": "res://assets/videos/cutscenes/doctor_save.ogv",
}
const VIDEO_ASPECT := 16.0 / 9.0
const CREDIT_FONT := preload("res://assets/fonts/LiberationSans-Bold.ttf")
const STILLS := {
	"nightfall": "res://assets/ui/bg_noir_town.png",
	"dawn": "res://assets/ui/cutscenes/dawn.png",
	"attack": "res://assets/ui/cutscenes/attack.png",
	"investigation": "res://assets/ui/cutscenes/detective.png",
	"shot": "res://assets/ui/cutscenes/detective.png",
	"doctor": "res://assets/ui/bg_night_room.png",
	"ballot": "res://assets/ui/cutscenes/verdict.png",
	"verdict": "res://assets/ui/cutscenes/verdict.png",
	"game_over": "res://assets/ui/cutscenes/dawn.png",
	"morning_report": "res://assets/ui/cutscenes/dawn.png",
	"tie": "res://assets/ui/cutscenes/verdict.png",
	"hideout": "res://assets/ui/bg_mafia_hideout.png",
	"credits": "res://assets/ui/bg_noir_office.png",
	"gathering": "res://assets/ui/bg_noir_town.png",
	"ghost": "res://assets/ui/cutscenes/dawn.png",
	"failed_strike": "res://assets/ui/bg_mafia_hideout.png",
	"doctor_save": "res://assets/ui/bg_night_room.png",
}

var current_event := ""
var _sequence := 0
var _screen: Control
var _still: TextureRect
var _video: VideoStreamPlayer
var _scrim: ColorRect
var _title: Label
var _detail: Label
var _skip: Button
var _skip_label: Label
var _event_frame: VBoxContainer
var _credits_ui: Control
var _credits_heading: Label
var _credits_winner: Label
var _credits_summary: Label
var _credits_scroll: ScrollContainer
var _credits_rows: VBoxContainer
var _credits_tween: Tween
var _credits_intro: Control
var _credits_outro: Label
var _credits_spacer: Control
var _credit_row_nodes: Array[HBoxContainer] = []
var _credit_name_labels: Array[Label] = []
var _credit_role_markers: Array[ColorRect] = []


func _ready() -> void:
	layer = 80
	_screen = Control.new()
	_screen.name = "CinematicScreen"
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.clip_contents = true
	_screen.mouse_filter = Control.MOUSE_FILTER_STOP
	_screen.visible = false
	add_child(_screen)
	_still = TextureRect.new()
	_still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_screen.add_child(_still)
	_video = VideoStreamPlayer.new()
	_video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_video.set("expand", true)
	_video.visible = false
	_video.finished.connect(_on_video_finished)
	_screen.add_child(_video)
	_scrim = ColorRect.new()
	_scrim.color = Color(0.04, 0.045, 0.065, 0.38)
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(_scrim)
	var frame := VBoxContainer.new()
	_event_frame = frame
	frame.anchor_left = 0.06
	frame.anchor_top = 0.67
	frame.anchor_right = 0.94
	frame.anchor_bottom = 0.90
	frame.add_theme_constant_override("separation", 10)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(frame)
	_build_credits_ui()
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_color", Color("f4e4c2"))
	_title.add_theme_color_override("font_outline_color", Color("101017"))
	_title.add_theme_constant_override("outline_size", 8)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	frame.add_child(_title)
	_detail = Label.new()
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_detail.add_theme_color_override("font_color", Color("f0e7db"))
	_detail.add_theme_color_override("font_outline_color", Color("101017"))
	_detail.add_theme_constant_override("outline_size", 6)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	frame.add_child(_detail)
	_skip = Button.new()
	_skip.text = ""
	_skip.add_theme_color_override("font_color", Color("f4e4c2"))
	_skip.add_theme_color_override("font_hover_color", Color("fff2d8"))
	_skip.add_theme_color_override("font_pressed_color", Color("e1c58b"))
	_skip.add_theme_constant_override("outline_size", 2)
	for state_name in ["normal", "hover", "pressed", "focus"]:
		var plaque := StyleBoxFlat.new()
		plaque.bg_color = Color("242831") if state_name == "hover" else Color("131820")
		plaque.border_color = Color("d7a84e") if state_name == "focus" else Color("987948")
		plaque.set_border_width_all(2)
		plaque.set_corner_radius_all(12)
		_skip.add_theme_stylebox_override(state_name, plaque)
	_skip.anchor_left = 1.0
	_skip.anchor_right = 1.0
	_skip.offset_left = -120.0
	_skip.offset_top = 18.0
	_skip.offset_right = -18.0
	_skip.offset_bottom = 65.0
	_skip.pressed.connect(_dismiss)
	_screen.add_child(_skip)
	_skip.add_theme_font_override("font", CREDIT_FONT)
	_skip_label = Label.new()
	_skip_label.text = "SKIP"
	_skip_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_skip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_skip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip_label.add_theme_color_override("font_color", Color("f4e4c2"))
	_skip_label.add_theme_constant_override("outline_size", 2)
	_skip.add_child(_skip_label)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _build_credits_ui() -> void:
	_credits_ui = Control.new()
	_credits_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_credits_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credits_ui.visible = false
	_screen.add_child(_credits_ui)
	_credits_heading = Label.new()
	_credits_heading.text = "THE FINAL RECORD"
	_credits_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credits_heading.add_theme_color_override("font_color", Color("e6c688"))
	_credits_ui.add_child(_credits_heading)
	_credits_winner = Label.new()
	_credits_winner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credits_winner.add_theme_color_override("font_color", Color("fff0d6"))
	_credits_winner.add_theme_color_override("font_outline_color", Color("121821"))
	_credits_winner.add_theme_constant_override("outline_size", 7)
	_credits_ui.add_child(_credits_winner)
	_credits_summary = Label.new()
	_credits_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credits_summary.add_theme_color_override("font_color", Color("d2dce2"))
	_credits_ui.add_child(_credits_summary)
	_credits_scroll = ScrollContainer.new()
	_credits_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_credits_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credits_scroll.clip_contents = true
	_credits_ui.add_child(_credits_scroll)
	_credits_rows = VBoxContainer.new()
	_credits_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_credits_rows.add_theme_constant_override("separation", 9)
	_credits_scroll.add_child(_credits_rows)
	_credits_intro = Control.new()
	_credits_rows.add_child(_credits_intro)
	for i in 10:
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 36.0
		row.add_theme_constant_override("separation", 16)
		row.visible = false
		_credits_rows.add_child(row)
		_credit_row_nodes.append(row)
		var name_label := Label.new()
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.add_theme_color_override("font_color", Color("f2e9db"))
		name_label.add_theme_constant_override("outline_size", 2)
		row.add_child(name_label)
		name_label.add_theme_font_override("font", CREDIT_FONT)
		Services.settings().set_base_font_size(name_label, "font_size", 17)
		_credit_name_labels.append(name_label)
		var role_marker := ColorRect.new()
		role_marker.custom_minimum_size = Vector2(12, 22)
		role_marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(role_marker)
		_credit_role_markers.append(role_marker)
	_credits_outro = Label.new()
	_credits_outro.text = "CASE CLOSED  ·  MAFIAX"
	_credits_outro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credits_outro.custom_minimum_size.y = 36.0
	_credits_outro.add_theme_color_override("font_color", Color("e6c688"))
	_credits_outro.add_theme_constant_override("outline_size", 2)
	_credits_rows.add_child(_credits_outro)
	_credits_outro.add_theme_font_override("font", CREDIT_FONT)
	Services.settings().set_base_font_size(_credits_outro, "font_size", 18)
	_credits_spacer = Control.new()
	_credits_rows.add_child(_credits_spacer)


func _layout() -> void:
	if not is_inside_tree():
		return
	var compact := get_viewport().get_visible_rect().size.x < 900.0
	Services.settings().set_base_font_size(_title, "font_size", 30 if compact else 56)
	Services.settings().set_base_font_size(_detail, "font_size", 17 if compact else 26)
	_skip.offset_left = -112.0 if compact else -120.0
	if current_event == "credits":
		_skip.offset_left = -190.0
	Services.settings().set_base_font_size(_skip_label, "font_size", 15 if compact else 18)
	var size := get_viewport().get_visible_rect().size
	var left := size.x * (0.15 if compact else 0.22)
	var width := size.x - left * 2.0
	_credits_heading.position = Vector2(left, size.y * 0.12)
	_credits_heading.size = Vector2(width, 30)
	_credits_winner.position = Vector2(left, size.y * 0.18)
	_credits_winner.size = Vector2(width, 56)
	_credits_summary.position = Vector2(left, size.y * 0.28)
	_credits_summary.size = Vector2(width, 35)
	_credits_scroll.position = Vector2(left, size.y * 0.37)
	_credits_scroll.size = Vector2(width, size.y * 0.48)
	_credits_intro.custom_minimum_size.y = _credits_scroll.size.y * 0.58
	_credits_spacer.custom_minimum_size.y = _credits_scroll.size.y * 0.72
	Services.settings().set_base_font_size(_credits_heading, "font_size", 17 if compact else 23)
	Services.settings().set_base_font_size(_credits_winner, "font_size", 32 if compact else 49)
	Services.settings().set_base_font_size(_credits_summary, "font_size", 15 if compact else 20)
	for i in _credit_name_labels.size():
		Services.settings().set_base_font_size(_credit_name_labels[i], "font_size", 17 if compact else 22)
		_credit_row_nodes[i].custom_minimum_size.y = 36.0 if compact else 42.0
	Services.settings().set_base_font_size(_credits_outro, "font_size", 18 if compact else 24)
	# The video player stretches to its own rectangle. Keep that rectangle 16:9
	# while cropping the sides on supported landscape aspect ratios such as 4:3.
	var viewport_size := get_viewport().get_visible_rect().size
	var video_size := Vector2(
		maxf(viewport_size.x, viewport_size.y * VIDEO_ASPECT),
		maxf(viewport_size.y, viewport_size.x / VIDEO_ASPECT)
	)
	_video.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_video.position = (viewport_size - video_size) * 0.5
	_video.size = video_size


func show_event(kind: String, title: String, detail: String = "", urgent: bool = false) -> void:
	if not STILLS.has(kind) or current_event == "credits" or (current_event != "" and not urgent):
		return
	_sequence += 1
	var ticket := _sequence
	current_event = kind
	_credits_ui.visible = false
	_event_frame.visible = true
	_skip_label.text = "SKIP"
	_skip.offset_left = -112.0 if get_viewport().get_visible_rect().size.x < 900.0 else -120.0
	_title.text = title
	_detail.text = detail
	_still.texture = load(STILLS[kind])
	var reduced: bool = bool(Services.settings().reduced_motion)
	var video_path: String = VIDEOS.get(kind, "")
	var stream: VideoStream = null
	if not reduced and ResourceLoader.exists(video_path):
		stream = load(video_path) as VideoStream
	_video.stop()
	_video.visible = stream != null
	_still.visible = stream == null
	var shade := _scrim.color
	shade.a = 0.18 if stream != null else 0.38
	_scrim.color = shade
	_video.stream = stream
	_screen.visible = true
	if stream != null:
		_video.play()
	else:
		_auto_dismiss(1.3 if reduced else 2.4, ticket)
	# A damaged or stalled clip can never hold the player's screen indefinitely.
	_auto_dismiss(5.0, ticket)


func show_credits(winner: WinRules.Winner, roles: Dictionary, day_count: int, executions: int, night_deaths: int) -> void:
	_sequence += 1
	var ticket := _sequence
	current_event = "credits"
	_event_frame.visible = false
	_credits_ui.visible = true
	_skip_label.text = "VIEW RESULTS"
	_skip.offset_left = -190.0
	_credits_winner.text = WinRules.label(winner).to_upper()
	_credits_summary.text = "%d DAYS  ·  %d EXECUTED  ·  %d LOST AT NIGHT" % [day_count, executions, night_deaths]
	var ids := roles.keys()
	ids.sort_custom(func(a, b) -> bool: return int(a) < int(b))
	for i in _credit_row_nodes.size():
		_credit_row_nodes[i].visible = i < ids.size()
		if i < ids.size():
			var id := int(ids[i])
			var role: Roles.Id = roles[id] as Roles.Id
			_credit_name_labels[i].text = PlayerNames.of(id) + "  /  " + Roles.label(role).to_upper() + ("  /  YOU" if id == multiplayer.get_unique_id() else "")
			_credit_role_markers[i].color = Color("e7bd69") if role == Roles.Id.DETECTIVE else Color("e8877f") if role == Roles.Id.MAFIA else Color("9fc8a3") if role == Roles.Id.DOCTOR else Color("c7a4d9") if role == Roles.Id.JESTER else Color("8ec1c7")
	_still.texture = load(STILLS.credits)
	var stream: VideoStream = null
	if not Services.settings().reduced_motion and ResourceLoader.exists(VIDEOS.credits):
		stream = load(VIDEOS.credits) as VideoStream
	_video.stop()
	_video.stream = stream
	_video.visible = stream != null
	_still.visible = stream == null
	_scrim.color = Color(0.035, 0.045, 0.065, 0.48)
	_screen.visible = true
	if stream != null:
		_video.play()
	_start_credits_roll.call_deferred(ticket)
	_auto_dismiss(12.0 if stream != null else 8.0, ticket)


func _start_credits_roll(ticket: int) -> void:
	await get_tree().process_frame
	if ticket != _sequence:
		return
	if Services.settings().reduced_motion:
		return
	if _credits_tween:
		_credits_tween.kill()
	_credits_scroll.scroll_vertical = 0
	var distance := maxi(0, int(_credits_rows.size.y - _credits_scroll.size.y))
	_credits_tween = create_tween()
	_credits_tween.tween_interval(0.7)
	_credits_tween.tween_property(_credits_scroll, "scroll_vertical", distance, 10.3).set_trans(Tween.TRANS_LINEAR)


func _on_video_finished() -> void:
	if current_event == "credits":
		_video.play()
	else:
		_dismiss()


func _auto_dismiss(seconds: float, ticket: int) -> void:
	await get_tree().create_timer(seconds).timeout
	if is_inside_tree() and ticket == _sequence:
		_dismiss()


func _dismiss() -> void:
	var was_credits := current_event == "credits"
	_sequence += 1
	if _credits_tween:
		_credits_tween.kill()
	_video.stop()
	_video.stream = null
	_screen.visible = false
	current_event = ""
	if was_credits:
		credits_finished.emit()
