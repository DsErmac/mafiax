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
	Phase.Id.DEATH_RESOLUTION: {"title": "Before Dawn", "icon": "moon", "sub": "The night ends...", "music": "night"},
	Phase.Id.MORNING: {"title": "Morning", "icon": "bell", "sub": "Who survived the night?", "banner": "GOOD MORNING", "music": "day", "sfx": "bell"},
	Phase.Id.GAME_OVER: {"title": "Game Over", "icon": "trophy", "sub": "", "music": ""},
}
const ROLE_INFO := {
	Roles.Id.CITIZEN: {"color": Color("7fd0ff"), "goal": "Find the Mafia and vote them out. Stay indoors at night."},
	Roles.Id.MAFIA: {"color": Color("ff6b7b"), "goal": "Pick a victim in the hideout at night. Don't get caught."},
	Roles.Id.DETECTIVE: {"color": Color("ffd36b"), "goal": "Investigate at night - then convince the Town."},
}
const ROLE_REVEAL := preload("res://scenes/ui/RoleReveal.tscn")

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

var _match: MatchController
var _director: RoleDirector
var _players: Node2D
var _phase: Phase.Id = Phase.Id.LOBBY
var _last_tick := -1
var _revealed := false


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
	_voice_chip.pressed.connect(func() -> void: Services.node("VoiceService").toggle_mute())
	_banner.modulate.a = 0.0
	_on_phase(controller.phase, true)
	_update()


func bind_world(players: Node2D) -> void:
	_players = players
	_minimap.players = players


#region Toasts and banners

func show_message(text: String, seconds: float = 6.0, icon: String = "info") -> void:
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
	t.tween_interval(seconds)
	t.tween_property(toast, "modulate:a", 0.0, 0.5)
	t.tween_callback(toast.queue_free)


func _banner_show(text: String) -> void:
	_banner.text = text
	_banner.pivot_offset = _banner.size / 2.0
	_banner.scale = Vector2(1.6, 1.6)
	_banner.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_banner, "modulate:a", 1.0, 0.2)
	t.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(1.6)
	t.tween_property(_banner, "modulate:a", 0.0, 0.5)

#endregion

#region Phase / role reactions

func _on_phase(p: Phase.Id, silent: bool = false) -> void:
	_phase = p
	var info: Dictionary = PHASES[p]
	_phase_icon.texture = load("res://assets/ui/icon_%s.png" % info.icon)
	_phase_name.text = info.title
	_phase_sub.text = info.sub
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


func _on_role(r: Roles.Id = Roles.Id.UNKNOWN) -> void:
	var role := _director.my_role
	if role == Roles.Id.UNKNOWN or not ROLE_INFO.has(role):
		return
	var info: Dictionary = ROLE_INFO[role]
	_role_card.visible = true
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
	_pop(_role_card)
	if not _revealed:
		_revealed = true
		var reveal := ROLE_REVEAL.instantiate()
		reveal.role = role
		reveal.teammates = _director.my_teammates.duplicate()
		add_child(reveal)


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
	_voice_chip.text = text
	_voice_chip.icon = load("res://assets/ui/icon_%s.png" % icon)
	_voice_chip.theme_type_variation = variation
	_voice_chip.modulate = Color(0.6, 1.0, 0.7) if v.speaking.get(multiplayer.get_unique_id(), false) else Color.WHITE


func _update() -> void:
	_update_voice()
	var duration := _match.settings.duration_of(_match.phase)
	var left := maxf(_match.time_left, 0.0)
	if duration > 0.0:
		_timer.text = "%d:%02d" % [int(left) / 60, int(left) % 60]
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
	_clock.text = TownClock.format(mins)
	_day_chip.text = "DAY %d" % _match.day_number if _match.day_number > 0 else "LOBBY"
	var lobby := _match.phase == Phase.Id.LOBBY
	var count := _players.get_child_count() if _players else 1
	_start_panel.visible = lobby and multiplayer.is_server()
	_wait_pill.visible = lobby and not multiplayer.is_server()
	if lobby:
		var need: int = _match.settings.min_players
		_start_info.text = "Players: %d   (need %d to %d)" % [count, need, _match.settings.max_players]
