extends CanvasLayer
## In-game HUD: phase pill with countdown, town clock, role card, toasts, big phase banners,
## start panel and minimap. Also drives music/sounds that follow the phase.

const PHASES := {
	Phase.Id.LOBBY: {"title": "Lobby", "icon": "home", "sub": "Waiting for the match to start", "music": "day"},
	Phase.Id.DAY: {"title": "Day", "icon": "sun", "sub": "Talk, visit houses, find the Mafia", "banner": "A NEW DAY", "music": "day", "sfx": "whoosh"},
	Phase.Id.VOTING: {"title": "Voting", "icon": "ballot", "sub": "Vote who should be executed", "banner": "TIME TO VOTE", "music": "vote", "sfx": "gavel"},
	Phase.Id.EXECUTION: {"title": "The Gallows", "icon": "skull", "sub": "The Town has spoken...", "banner": "JUDGEMENT", "music": "vote", "sfx": "gavel"},
	Phase.Id.MAFIA: {"title": "Night - Mafia", "icon": "mask", "sub": "The Mafia is on the move", "banner": "NIGHT FALLS", "music": "night", "sfx": "night"},
	Phase.Id.DETECTIVE: {"title": "Night - Detective", "icon": "search", "sub": "The Detective is investigating", "banner": "THE DETECTIVE WALKS", "music": "night", "sfx": "tick"},
	Phase.Id.DOCTOR: {"title": "Night - Doctor", "icon": "heart", "sub": "The Doctor is making rounds", "banner": "THE DOCTOR WALKS", "music": "night", "sfx": "tick"},
	Phase.Id.DEATH_RESOLUTION: {"title": "Before Dawn", "icon": "moon", "sub": "The night ends...", "music": "night"},
	Phase.Id.MORNING: {"title": "Morning", "icon": "bell", "sub": "Who survived the night?", "banner": "GOOD MORNING", "music": "day", "sfx": "bell"},
	Phase.Id.GAME_OVER: {"title": "Game Over", "icon": "trophy", "sub": "", "music": ""},
}
const ROLE_INFO := {
	Roles.Id.CITIZEN: {"color": Color("8ec1c7"), "goal": "Find the Mafia and vote them out. Stay indoors at night."},
	Roles.Id.MAFIA: {"color": Color("e8877f"), "goal": "At night: choose a target in the hideout, leave, then attack at their house."},
	Roles.Id.DETECTIVE: {"color": Color("e7bd69"), "goal": "Investigate at night - then convince the Town."},
	Roles.Id.DOCTOR: {"color": Color("9fc8a3"), "goal": "Visit a house in your phase: that player survives a Mafia attack tonight."},
	Roles.Id.JESTER: {"color": Color("c7a4d9"), "goal": "Get the Town to execute YOU. If they do, you win alone!"},
}
const ROLE_REVEAL := preload("res://scenes/ui/RoleReveal.tscn")
const HOME_BACKGROUND := preload("res://assets/ui/bg_night_room.png")
const HIDEOUT_BACKGROUND := preload("res://assets/ui/bg_mafia_hideout.png")

@onready var _phase_icon: TextureRect = %PhaseIcon
@onready var _phase_name: Label = %PhaseName
@onready var _phase_sub: Label = %PhaseSub
@onready var _timer: Label = %TimerLabel
@onready var _bar: ProgressBar = %TimerBar
@onready var _clock: Label = %ClockLabel
@onready var _clock_icon: TextureRect = %ClockIcon
@onready var _day_chip: Label = %DayChip
@onready var _role_card: PanelContainer = %RoleCard
@onready var _portrait: TextureRect = %Portrait
@onready var _role_name: Label = %RoleName
@onready var _role_goal: Label = %RoleGoal
@onready var _toasts: VBoxContainer = %Toasts
@onready var _banner: Label = %Banner
@onready var _start_panel: PanelContainer = %StartPanel
@onready var _start_info: Label = %StartInfo
@onready var _start: Button = %StartButton
@onready var _wait_pill: PanelContainer = %WaitPill
@onready var _minimap: Control = %Minimap
@onready var _voice_chip: Button = %VoiceChip
@onready var _casebook_button: Button = %CasebookButton
@onready var _night_room: Control = $Root/NightRoom
@onready var _room_background: TextureRect = $Root/NightRoom/Background
@onready var _room_shade: ColorRect = $Root/NightRoom/Shade
@onready var _room_card: PanelContainer = $Root/NightRoom/Card
@onready var _room_icon: TextureRect = %Icon
@onready var _room_title: Label = %Title
@onready var _room_message: Label = %Message
@onready var _room_leave: Button = %LeaveRoom

var _match: MatchController
var _director: RoleDirector
var _players: Node2D
var _presence: PresenceManager
var _life: LifeTracker
var _mafia_ops: MafiaOps
var _doctor_ops: DoctorOps
var _detective_ops: DetectiveOps
var _phase: Phase.Id = Phase.Id.LOBBY
var _last_tick := -1
var _revealed := false
var _compact := false
var _banner_active := false
var _banner_tween: Tween
var _role_toggle: Button
var _role_hidden := false


func _ready() -> void:
	_banner.label_settings = _banner.label_settings.duplicate()
	_role_toggle = Button.new()
	_role_toggle.text = "HIDE ROLE"
	_role_toggle.theme_type_variation = &"SecondaryButton"
	_role_toggle.add_theme_font_size_override("font_size", 13)
	_role_toggle.focus_mode = Control.FOCUS_NONE
	_role_toggle.visible = false
	$Root.add_child(_role_toggle)
	_role_toggle.pressed.connect(_toggle_role_card)
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()


func _layout() -> void:
	var width := get_viewport().get_visible_rect().size.x
	_compact = width < 1100.0
	_room_background.stretch_mode = TextureRect.STRETCH_SCALE if width < 600.0 else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_layout_room_card()
	_refresh_objective()
	_phase_icon.custom_minimum_size = Vector2(36, 36) if _compact else Vector2(50, 50)
	_timer.custom_minimum_size.x = 76.0 if _compact else 104.0
	Services.settings().set_base_font_size(_timer, "font_size", 30 if _compact else 40)
	_portrait.visible = not _compact
	_role_goal.visible = not _compact
	_clock_icon.visible = not _compact
	_day_chip.visible = not _compact
	$Root/MapPanel.visible = not _compact
	_banner.label_settings.font_size = 42 if _compact else 76
	if _compact:
		_place($Root/TopCenter, 14, 12, width - 14, 92)
		_place(_role_card, 14, 102, width / 2.0 - 5, 154)
		_place(_role_toggle, width / 2.0 - 110, 108, width / 2.0 - 12, 142)
		_place($Root/ClockChip, width / 2.0 + 5, 102, width - 14, 154)
		_place(_voice_chip, 14, 164, width / 2.0 - 5, 212)
		_place(_casebook_button, width / 2.0 + 5, 164, width - 14, 212)
		_place(_toasts, 14, 318, minf(420.0, width - 14.0), 450)
		var start_width := minf(500.0, width - 28.0)
		var start_top := 430.0 if width < 600.0 else 230.0
		_place(_start_panel, (width - start_width) / 2.0, start_top, (width + start_width) / 2.0, start_top + 120.0)
		_place(_wait_pill, (width - start_width) / 2.0, start_top, (width + start_width) / 2.0, start_top + 60.0)
	else:
		_place($Root/TopCenter, (width - 460.0) / 2.0, 12, (width + 460.0) / 2.0, 110)
		_place(_role_card, 14, 12, 330, 122)
		_place(_role_toggle, 225, 17, 320, 51)
		_place($Root/ClockChip, width - 270, 12, width - 14, 70)
		_place($Root/MapPanel, width - 270, 80, width - 14, 232)
		_place(_voice_chip, width - 270, 240, width - 14, 292)
		_place(_casebook_button, width - 270, 300, width - 14, 352)
		_place(_toasts, 14, 134, 420, 400)
		_place(_start_panel, (width - 500.0) / 2.0, get_viewport().get_visible_rect().size.y - 220.0, (width + 500.0) / 2.0, get_viewport().get_visible_rect().size.y - 110.0)
		_place(_wait_pill, (width - 500.0) / 2.0, get_viewport().get_visible_rect().size.y - 170.0, (width + 500.0) / 2.0, get_viewport().get_visible_rect().size.y - 110.0)
	_update_voice()


func _place(control: Control, left: float, top: float, right: float, bottom: float) -> void:
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 0.0
	control.anchor_bottom = 0.0
	control.offset_left = left
	control.offset_top = top
	control.offset_right = right
	control.offset_bottom = bottom


func bind(controller: MatchController, director: RoleDirector) -> void:
	_match = controller
	_director = director
	_start.pressed.connect(controller.start_match)
	controller.start_failed.connect(func(reason: String) -> void:
		show_message(reason, 6.0, "cross")
		Services.sfx("error"))
	controller.phase_changed.connect(_on_phase)
	director.role_received.connect(_on_role)
	_role_card.visible = false
	_role_toggle.visible = false
	_voice_chip.pressed.connect(func() -> void: Services.node("VoiceService").toggle_mute())
	_banner.modulate.a = 0.0
	_on_phase(controller.phase, true)
	_update()


func bind_world(players: Node2D) -> void:
	_players = players
	_minimap.players = players


func bind_casebook(casebook: CanvasLayer) -> void:
	_casebook_button.pressed.connect(casebook.toggle)


func bind_interior(presence: PresenceManager, life: LifeTracker) -> void:
	_presence = presence
	_life = life
	presence.presence_changed.connect(func(id: int, _state: PresenceRules.State) -> void:
		if id == multiplayer.get_unique_id():
			_refresh_room()
			_refresh_objective())
	life.my_state_changed.connect(func(_state: LifeState.Id, _seconds: float) -> void:
		_refresh_room()
		_refresh_objective())
	_room_leave.pressed.connect(presence.request_exit)
	_refresh_room()
	_refresh_objective()


func bind_objectives(mafia: MafiaOps, doctor: DoctorOps, detective: DetectiveOps) -> void:
	_mafia_ops = mafia
	_doctor_ops = doctor
	_detective_ops = detective
	mafia.target_changed.connect(func(_id: int) -> void: _refresh_objective())
	mafia.team_attack_completed.connect(_refresh_objective)
	doctor.patient_changed.connect(func(_id: int) -> void: _refresh_objective())
	detective.tool_changed.connect(func(_tool: DetectiveTool.Id) -> void: _refresh_objective())
	detective.action_status_changed.connect(func(_done: bool) -> void: _refresh_objective())
	_refresh_objective()


func _refresh_objective() -> void:
	if _match == null or _director == null:
		return
	var phase := _match.phase
	var role := _director.my_role
	var state := _presence.state_of_local(multiplayer.get_unique_id()) if _presence else PresenceRules.State.HOME
	var active := _life != null and _life.my_state == LifeState.Id.ALIVE
	var step := ""
	if active and role == Roles.Id.MAFIA and phase == Phase.Id.MAFIA and _mafia_ops:
		if _mafia_ops.team_attack_done:
			step = "4/4 Return home before dawn" if state == PresenceRules.State.OUTSIDE else "4/4 Night complete"
		elif _mafia_ops.target_id == 0:
			step = "1/4 Choose a team target"
		elif state == PresenceRules.State.HIDEOUT:
			step = "2/4 Leave the hideout"
		else:
			step = "3/4 Attack %s" % PlayerNames.of(_mafia_ops.target_id)
	elif active and role == Roles.Id.DOCTOR and phase == Phase.Id.DOCTOR and _doctor_ops:
		if _doctor_ops.my_patient != 0:
			step = "3/3 Return home and rest" if state == PresenceRules.State.OUTSIDE else "3/3 Protection set"
		elif state == PresenceRules.State.HOME:
			step = "1/3 Go outside"
		else:
			step = "2/3 Protect someone at a house"
	elif active and role == Roles.Id.DETECTIVE and phase == Phase.Id.DETECTIVE and _detective_ops:
		if _detective_ops.my_action_done:
			step = "4/4 Return home and rest" if state == PresenceRules.State.OUTSIDE else "4/4 Investigation complete"
		elif _detective_ops.my_tool == DetectiveTool.Id.NONE:
			step = "1/4 Choose a tool at home"
		elif state == PresenceRules.State.HOME:
			step = "2/4 Go outside"
		else:
			step = "3/4 Use your tool at a house"
	_phase_sub.text = step if step != "" else str(PHASES[phase].sub)
	_phase_sub.visible = not _compact or step != ""
	Services.settings().set_base_font_size(_phase_sub, "font_size", 14 if _compact and step != "" else 17)
	if step != "":
		_phase_sub.add_theme_color_override("font_color", ROLE_INFO[role].color)
	else:
		_phase_sub.remove_theme_color_override("font_color")


func _refresh_room() -> void:
	if _match == null or _director == null or _presence == null or _life == null:
		return
	var role := _director.my_role
	var phase := _match.phase
	var alive := _life.my_state == LifeState.Id.ALIVE
	var local_state := _presence.state_of_local(multiplayer.get_unique_id())
	var inside_hideout := phase == Phase.Id.MAFIA and role == Roles.Id.MAFIA \
		and local_state == PresenceRules.State.HIDEOUT
	var show_room := VisibilityRules.is_night(phase) and role != Roles.Id.UNKNOWN \
		and _life.my_state != LifeState.Id.GHOST \
		and (local_state == PresenceRules.State.HOME or inside_hideout)
	_night_room.visible = show_room
	_room_card.visible = show_room and not inside_hideout and not _banner_active
	var prompt := get_parent().get_node_or_null("InteractionPrompt")
	if prompt and prompt.has_method("set_suppressed"):
		prompt.set_suppressed(show_room, "night_room")
	if not show_room:
		return
	_room_background.texture = HIDEOUT_BACKGROUND if inside_hideout else HOME_BACKGROUND
	_room_shade.color.a = 0.08 if inside_hideout else 0.28
	var accent := ROLE_INFO.get(role, {}).get("color", Color("d7a84e")) as Color
	_room_title.add_theme_color_override("font_color", accent)
	_room_background.modulate = Color.WHITE if inside_hideout else Color.WHITE.lerp(accent, 0.10)
	var icon := "home"
	var title := "Inside your room"
	var message := "Review your casebook or wait for morning."
	match role:
		Roles.Id.MAFIA:
			icon = "mask"
			title = "Your night is over" if phase != Phase.Id.DOCTOR else "Your turn is coming"
			message = "Stay hidden until morning." if phase != Phase.Id.DOCTOR else "Wait for the Mafia hour."
		Roles.Id.DETECTIVE:
			icon = "search"
			if phase == Phase.Id.DETECTIVE:
				title = "Detective's hour"
				message = "Choose your tool, then go outside to investigate."
			elif phase == Phase.Id.DOCTOR or phase == Phase.Id.MAFIA:
				title = "Your turn is coming"
				message = "Wait until the Mafia hour ends."
			else:
				title = "Investigation complete"
				message = "Wait for morning."
		Roles.Id.DOCTOR:
			icon = "heart"
			title = "Doctor's hour" if phase == Phase.Id.DOCTOR else "Your rounds are over"
			message = "Go outside and protect someone before the Mafia moves." if phase == Phase.Id.DOCTOR else "Rest here until morning."
		Roles.Id.JESTER:
			icon = "crown"
			title = "The town sleeps"
			message = "Stay inside and plan for tomorrow in your casebook."
	if not alive:
		icon = "heart"
		title = "Resting indoors"
		message = "You cannot leave while wounded."
	_room_icon.texture = load("res://assets/ui/icon_%s.png" % icon)
	_room_title.text = title
	_room_message.text = message
	_room_leave.visible = alive and PresenceRules.may_be_outside(phase, role)
	_layout_room_card()


func _layout_room_card() -> void:
	var view := get_viewport().get_visible_rect().size
	var width := minf(520.0, view.x - 28.0)
	var top := maxf(190.0, view.y * 0.32)
	var height := 180.0 if _room_leave.visible else 130.0
	_place(_room_card, (view.x - width) / 2.0, top, (view.x + width) / 2.0, top + height)


#region Toasts and banners

func show_message(text: String, seconds: float = 3.25, icon: String = "info") -> void:
	var toast := PanelContainer.new()
	toast.theme_type_variation = &"ToastPanel"
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var ic := TextureRect.new()
	ic.texture = load("res://assets/ui/icon_%s.png" % icon)
	ic.custom_minimum_size = Vector2(34, 34)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(300, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 19)
	row.add_child(l)
	toast.add_child(row)
	toast.modulate.a = 0.0
	_toasts.add_child(toast)
	while _toasts.get_child_count() > 4:
		_toasts.get_child(0).queue_free()
		_toasts.remove_child(_toasts.get_child(0))
	Services.sfx("toast", -4.0)
	var t := create_tween()
	t.tween_property(toast, "modulate:a", 1.0, 0.25)
	t.tween_interval(clampf(seconds, 1.5, 4.0))
	t.tween_property(toast, "modulate:a", 0.0, 0.5)
	t.tween_callback(toast.queue_free)


func show_gathering(name: String) -> void:
	_banner_show("GATHER AT THE FOUNTAIN")
	show_message("%s called everyone to the fountain. Gather in the town square." % name, 9.0, "bell")


func _banner_show(text: String) -> void:
	if _banner_tween and _banner_tween.is_running():
		_banner_tween.kill()
	_banner_active = true
	_refresh_room()
	_banner.text = text
	_banner.pivot_offset = _banner.size / 2.0
	_banner.scale = Vector2(1.6, 1.6)
	_banner.modulate.a = 0.0
	var t := create_tween()
	_banner_tween = t
	t.tween_property(_banner, "modulate:a", 1.0, 0.2)
	t.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(1.6)
	t.tween_property(_banner, "modulate:a", 0.0, 0.5)
	t.tween_callback(func() -> void:
		_banner_active = false
		_refresh_room())

#endregion

#region Phase / role reactions

func _on_phase(p: Phase.Id, silent: bool = false) -> void:
	_phase = p
	_casebook_button.visible = p != Phase.Id.LOBBY and p != Phase.Id.GAME_OVER
	if _banner_tween and _banner_tween.is_running():
		_banner_tween.kill()
	_banner_active = false
	_banner.modulate.a = 0.0
	_refresh_room()
	var info: Dictionary = PHASES[p]
	_phase_icon.texture = load("res://assets/ui/icon_%s.png" % info.icon)
	_phase_name.text = info.title
	_refresh_objective()
	var prompt := get_parent().get_node_or_null("InteractionPrompt")
	if prompt and prompt.has_method("set_suppressed"):
		prompt.set_suppressed(p == Phase.Id.LOBBY and TouchControls.wanted() and multiplayer.is_server(), "lobby")
	var night := VisibilityRules.is_night(p)
	_clock_icon.texture = load("res://assets/ui/icon_%s.png" % ("moon" if night else "sun"))
	_last_tick = -1
	if not silent:
		if info.has("banner"):
			_banner_show(info.banner)
		if info.has("sfx"):
			Services.sfx(info.sfx)
	if info.music != "":
		Services.music(info.music)
	elif p == Phase.Id.GAME_OVER:
		Services.node("Audio").stop_music(1.0)
	_pop(_phase_icon)


func _on_role(_r: Roles.Id = Roles.Id.UNKNOWN) -> void:
	_refresh_room()
	_refresh_objective()
	var role := _director.my_role
	if role == Roles.Id.UNKNOWN or not ROLE_INFO.has(role):
		return
	var info: Dictionary = ROLE_INFO[role]
	_role_card.visible = not _role_hidden
	_role_toggle.visible = true
	_portrait.texture = load("res://assets/ui/portrait_%s.png" % Roles.label(role).to_lower())
	_role_name.text = Roles.label(role)
	_role_name.add_theme_color_override("font_color", info.color)
	var goal: String = info.goal
	if not _director.my_teammates.is_empty():
		var names: PackedStringArray = []
		for id in _director.my_teammates:
			names.append(PlayerNames.of(id))
		goal += "\nPartners: " + ", ".join(names)
	_role_goal.text = goal
	if not _role_hidden:
		_pop(_role_card)
	if not _revealed:
		_revealed = true
		var reveal := ROLE_REVEAL.instantiate()
		reveal.role = role
		reveal.teammates = _director.my_teammates.duplicate()
		add_child(reveal)


func _toggle_role_card() -> void:
	_role_hidden = not _role_hidden
	_role_card.visible = not _role_hidden
	_role_toggle.text = "SHOW ROLE" if _role_hidden else "HIDE ROLE"


func _pop(c: Control) -> void:
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2(0.8, 0.8)
	create_tween().tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

#endregion


func _process(_delta: float) -> void:
	if _match:
		_update()


func _update_voice() -> void:
	var v := Services.node("VoiceService")
	if v == null:
		_voice_chip.text = "Voice off (offline)"
		_voice_chip.icon = load("res://assets/ui/icon_mute.png")
		_voice_chip.theme_type_variation = &"IconButton"
		_voice_chip.modulate = Color.WHITE
		_voice_chip.visible = not _compact
		return
	var icon := "volume"
	var text := "Voice off"
	var variation := &"IconButton"
	match v.state:
		v.State.OFF:
			icon = "mute"
			text = "Voice off (offline)"
		v.State.IDLE, v.State.CONNECTING:
			text = "Voice connecting..."
		v.State.ERROR:
			icon = "mute"
			text = "Voice unavailable"
		v.State.ACTIVE:
			if not v.policy_allows_speaking():
				icon = "mute"
				text = "Voice: quiet now"
			elif v.muted:
				icon = "mute"
				text = "Mic OFF  (M)"
				variation = &"DangerButton"
			elif v.mode == v.Mode.PUSH_TO_TALK:
				text = "Talking..." if v.ptt_down else "Hold V to talk"
			else:
				text = "Mic ON  (M)"
	if _compact:
		match v.state:
			v.State.OFF: text = "Voice off"
			v.State.IDLE, v.State.CONNECTING: text = "Connecting"
			v.State.ERROR: text = "Unavailable"
			v.State.ACTIVE:
				if not v.policy_allows_speaking():
					text = "Quiet now"
				elif v.muted:
					text = "Mic OFF"
				elif v.mode == v.Mode.PUSH_TO_TALK:
					text = "Talking" if v.ptt_down else "Hold V"
				else:
					text = "Mic ON"
	_voice_chip.text = text
	_voice_chip.icon = load("res://assets/ui/icon_%s.png" % icon)
	_voice_chip.theme_type_variation = variation
	_voice_chip.modulate = Color(0.6, 1.0, 0.7) if v.speaking.get(multiplayer.get_unique_id(), false) else Color.WHITE
	_voice_chip.visible = not (_compact and v.state == v.State.OFF)


func _update() -> void:
	_update_voice()
	var duration := _match.settings.duration_of(_match.phase)
	var left := maxf(_match.time_left, 0.0)
	if duration > 0.0:
		_timer.text = "%d:%02d" % [int(left / 60.0), int(left) % 60]
		_bar.visible = true
		_bar.max_value = duration
		_bar.value = left
		_bar.self_modulate = Color(1, 0.45, 0.4) if left < 10.0 else Color.WHITE
		if left < 6.0 and int(left) != _last_tick and left > 0.0:
			_last_tick = int(left)
			Services.sfx("tick", -6.0)
	else:
		_timer.text = ""
		_bar.visible = false
	var mins := TownClock.minutes(_match.phase, _match.time_left, duration)
	_clock.text = TownClock.format(mins) + ("  D%d" % _match.day_number if _compact and _match.day_number > 0 else "")
	_day_chip.text = "DAY %d" % _match.day_number if _match.day_number > 0 else "LOBBY"
	var lobby := _match.phase == Phase.Id.LOBBY
	var count := _players.get_child_count() if _players else 1
	_start_panel.visible = lobby and multiplayer.is_server()
	_wait_pill.visible = lobby and not multiplayer.is_server()
	$Root/ClockChip.visible = not lobby
	if lobby:
		var need: int = _match.settings.min_players
		_start_info.text = "Players: %d   (need %d to %d)" % [count, need, _match.settings.max_players]
