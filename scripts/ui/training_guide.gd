extends Control
## Local-only field guide. Reads the same confirmed state that drives the real HUD.

const MODE := "res://scenes/menu/ModeSelect.tscn"

var _match: MatchController
var _roles: RoleDirector
var _presence: PresenceManager
var _life: LifeTracker
var _day: DayOps
var _mafia: MafiaOps
var _doctor: DoctorOps
var _detective: DetectiveOps
var _visited := false
var _voted := false
var _night_action_done := false
var _completed := false
var _card: PanelContainer
var _status: Label
var _hint: Label
var _finish: Button
var _collapsed := false
var _last_text := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card = PanelContainer.new()
	_card.theme = get_tree().root.theme
	_card.theme_type_variation = &"GoldPanel"
	add_child(_card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 5)
	_card.add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	_status = Label.new()
	_status.theme_type_variation = &"GoldLabel"
	_status.add_theme_font_size_override("font_size", 15)
	_status.add_theme_constant_override("outline_size", 0)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_status)
	var toggle := Button.new()
	toggle.text = "HIDE"
	toggle.theme_type_variation = &"SecondaryButton"
	toggle.add_theme_font_size_override("font_size", 13)
	toggle.add_theme_constant_override("outline_size", 0)
	toggle.custom_minimum_size = Vector2(65, 30)
	toggle.focus_mode = Control.FOCUS_NONE
	header.add_child(toggle)
	toggle.pressed.connect(func() -> void:
		_collapsed = not _collapsed
		_hint.visible = not _collapsed
		_finish.visible = not _collapsed and _lesson_complete()
		toggle.text = "SHOW" if _collapsed else "HIDE"
		_layout())
	_hint = Label.new()
	_hint.theme_type_variation = &"Label"
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.add_theme_constant_override("outline_size", 0)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(300, 60)
	body.add_child(_hint)
	_finish = Button.new()
	_finish.text = "FINISH TRAINING"
	_finish.theme_type_variation = &"SecondaryButton"
	_finish.add_theme_constant_override("outline_size", 0)
	_finish.custom_minimum_size.y = 38
	_finish.visible = false
	_finish.pressed.connect(func() -> void:
		Services.node("Net").close()
		Services.go(MODE))
	body.add_child(_finish)
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()


func bind(match_controller: MatchController, role_director: RoleDirector, presence: PresenceManager,
		life: LifeTracker, day: DayOps, mafia: MafiaOps, doctor: DoctorOps, detective: DetectiveOps) -> void:
	_match = match_controller
	_roles = role_director
	_presence = presence
	_life = life
	_day = day
	_mafia = mafia
	_doctor = doctor
	_detective = detective
	_day.id_card.connect(func(_id: int, _name: String, _house: String, _home: bool) -> void: _visited = true)
	_day.vote_acked.connect(func(target: int) -> void: _voted = target != 0)
	_doctor.patient_changed.connect(func(target: int) -> void:
		if target != 0:
			_night_action_done = true)
	_detective.action_status_changed.connect(func(done: bool) -> void:
		if done:
			_night_action_done = true)
	_mafia.team_attack_completed.connect(func() -> void:
		if _roles.my_role == Roles.Id.MAFIA:
			_night_action_done = true)
	_update()


func _process(_delta: float) -> void:
	if _match != null:
		_update()


func _update() -> void:
	if _roles == null or _presence == null or _life == null:
		return
	var role := _roles.my_role
	var phase := _match.phase
	if phase == Phase.Id.MORNING and (_roles.my_role == Roles.Id.CITIZEN and _life.my_state == LifeState.Id.ALIVE or _night_action_done):
		_completed = true
	_card.visible = phase != Phase.Id.GAME_OVER and get_parent().get_parent().get_node_or_null("RoleReveal") == null
	var state := _presence.state_of_local(multiplayer.get_unique_id())
	var step := "01 / TOWN"
	var hint := "Your case is opening. Read your role card, then leave your house."
	match phase:
		Phase.Id.DAY:
			if _completed:
				step = "CASE COMPLETE"
				hint = "First lesson complete. Choose a real match when you're ready."
			elif state == PresenceRules.State.HOME:
				hint = "Leave your house with E or GO OUTSIDE. Walk toward another player's door."
			elif not _visited:
				hint = "Visit another player's door and press E to inspect their public ID card."
			else:
				hint = "Good. Press B to review your Casebook, then listen to the town's claims."
		Phase.Id.VOTING:
			step = "02 / BALLOT"
			hint = "Your vote is recorded. Watch the result." if _voted else "Open the ballot, choose a suspect, and cast your vote."
		Phase.Id.DOCTOR, Phase.Id.MAFIA, Phase.Id.DETECTIVE:
			step = "03 / NIGHT SHIFT"
			hint = _night_hint(role, phase, state)
		Phase.Id.MORNING:
			step = "CASE COMPLETE" if _lesson_complete() else "TRY AGAIN"
			hint = "Your first night is complete. Review the report, then choose a real match." if _lesson_complete() else "Your action was not confirmed. Keep playing and try again next night."
		Phase.Id.GAME_OVER:
			step = "CASE CLOSED"
			hint = "Review the revealed roles and final timeline."
		_:
			step = "03 / NIGHT SHIFT"
			hint = "Stay alert. The next phase will reveal what the town knows."
	if _life.my_state != LifeState.Id.ALIVE and phase != Phase.Id.GAME_OVER:
		hint = "Watch the public events. The Casebook keeps your confirmed clues."
	var composed := step + "|" + hint
	if composed == _last_text:
		return
	_last_text = composed
	_status.text = "FIELD TRAINING  •  " + step
	_hint.text = hint
	_finish.visible = not _collapsed and _lesson_complete()
	_layout()


func _lesson_complete() -> bool:
	return _completed


func _night_hint(role: Roles.Id, phase: Phase.Id, state: PresenceRules.State) -> String:
	if role == Roles.Id.MAFIA:
		if phase != Phase.Id.MAFIA:
			return "Wait in your room for the Mafia hour."
		if _mafia.team_attack_done:
			return "Your team struck. Return home before dawn." if state == PresenceRules.State.OUTSIDE else "Your team's night action is complete."
		if _mafia.target_id == 0:
			return "In the hideout, choose a target with your partner."
		if state == PresenceRules.State.HIDEOUT:
			return "Leave the hideout. Find the target's house on the town map."
		return "At %s's door, press E to attack. The server confirms the result." % PlayerNames.of(_mafia.target_id)
	if role == Roles.Id.DETECTIVE:
		if phase != Phase.Id.DETECTIVE:
			return "Wait for the Detective hour."
		if _detective.my_action_done:
			return "Investigation complete. Your result is private; note it in the Casebook."
		if _detective.my_tool == DetectiveTool.Id.NONE:
			return "Choose the BRIEFCASE in your room. Your choice locks for tonight."
		return "Leave your house, then press E at another player's door to inspect them."
	if role == Roles.Id.DOCTOR:
		if phase != Phase.Id.DOCTOR:
			return "Your shift is over. Wait for morning."
		if _doctor.my_patient != 0:
			return "Protection confirmed. Return home and wait for the report."
		return "Go outside, then press E at another player's door to protect them."
	return "Stay inside tonight. Review your Casebook while the town sleeps."


func _layout() -> void:
	if _card == null:
		return
	var view := get_viewport().get_visible_rect().size
	var width := minf(360.0, view.x * 0.42)
	var in_hideout := _match != null and _match.phase == Phase.Id.MAFIA and _presence != null \
		and _presence.state_of_local(multiplayer.get_unique_id()) == PresenceRules.State.HIDEOUT
	var left := 14.0 if in_hideout else view.x - width - 14.0
	var top := 220.0 if in_hideout else (365.0 if view.y >= 660.0 else 218.0)
	_card.position = Vector2(left, top)
	_card.size = Vector2(width, 0.0)
