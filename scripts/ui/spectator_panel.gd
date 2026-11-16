extends CanvasLayer
## Local ghost camera. Targets come only from the server-approved visible players;
## the camera never requests positions, reveals roles, or sends an RPC.

var _match: MatchController
var _life: LifeTracker
var _players: Node2D
var _root: Control
var _panel: PanelContainer
var _status: Label
var _previous: Button
var _next: Button
var _roam: Button
var _camera: Camera2D
var _target_id := 0
var _refresh_timer := 0.0


func _ready() -> void:
	layer = 5
	_build_ui()
	_camera = Camera2D.new()
	_camera.name = "SpectatorCamera"
	_camera.enabled = false
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 9.0
	get_parent().add_child.call_deferred(_camera)
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()
	_panel.visible = false


func _exit_tree() -> void:
	var me := _local_player()
	if me:
		me.spectating = false
	if is_instance_valid(_camera):
		_camera.queue_free()


func bind(controller: MatchController, life: LifeTracker, players: Node2D) -> void:
	_match = controller
	_life = life
	_players = players
	controller.phase_changed.connect(func(_phase: Phase.Id) -> void: _update_controls())
	life.my_state_changed.connect(func(_state: LifeState.Id, _seconds: float) -> void: _update_controls())
	_update_controls()


func _process(delta: float) -> void:
	if _match == null or _life == null:
		return
	_refresh_timer += delta
	if _refresh_timer >= 0.2:
		_refresh_timer = 0.0
		_update_controls()
	if _target_id != 0:
		var target := _target(_target_id)
		if target == null or not _is_available(target):
			_follow(0)
			var hud := get_parent().get_node_or_null("PhaseHud")
			if hud:
				hud.show_message("Target left view. Free roam restored.", 4.0, "ghost")
		else:
			_camera.global_position = target.global_position


func _unhandled_input(event: InputEvent) -> void:
	if not _panel.visible or not event.is_action_pressed("spectate_next") or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	_cycle(-1 if event is InputEventKey and event.shift_pressed else 1)


func _local_player() -> Player:
	if _players == null:
		return null
	return _players.get_node_or_null(str(multiplayer.get_unique_id())) as Player


func _target(id: int) -> Player:
	return _players.get_node_or_null(str(id)) as Player if _players else null


func _is_available(player: Player) -> bool:
	return player != null and player.is_inside_tree() and player.name.to_int() != multiplayer.get_unique_id() \
		and player.visibility_known and player.seen and player.visible \
		and player.presence == PresenceRules.State.OUTSIDE


func _candidate_ids() -> Array[int]:
	var ids: Array[int] = []
	if _players == null:
		return ids
	for node in _players.get_children():
		var player := node as Player
		if _is_available(player):
			ids.append(player.name.to_int())
	ids.sort()
	return ids


func _cycle(direction: int) -> void:
	if not _panel.visible:
		return
	var sequence: Array[int] = [0]
	sequence.append_array(_candidate_ids())
	var index := sequence.find(_target_id)
	if index < 0:
		index = 0
	_follow(sequence[posmod(index + direction, sequence.size())])


func _follow(id: int) -> void:
	if id != 0 and not _is_available(_target(id)):
		id = 0
	_target_id = id
	var me := _local_player()
	if me == null:
		return
	var own_camera := me.get_node("Camera2D") as Camera2D
	if id == 0:
		me.spectating = false
		_camera.enabled = false
		own_camera.make_current()
	else:
		me.spectating = true
		_camera.zoom = own_camera.zoom
		_camera.limit_left = own_camera.limit_left
		_camera.limit_top = own_camera.limit_top
		_camera.limit_right = own_camera.limit_right
		_camera.limit_bottom = own_camera.limit_bottom
		_camera.global_position = _target(id).global_position
		_camera.enabled = true
		_camera.make_current()
		_camera.reset_smoothing()
	_update_controls()


func _update_controls() -> void:
	if _match == null or _life == null:
		return
	var me := _local_player()
	var active := _life.my_state == LifeState.Id.GHOST and me != null \
		and _match.phase != Phase.Id.LOBBY and _match.phase != Phase.Id.GAME_OVER
	_panel.visible = active
	if not active:
		if _target_id != 0:
			_follow(0)
		return
	if not me.is_ghost:
		me.set_ghost(true)
	var ids := _candidate_ids()
	_previous.disabled = ids.is_empty()
	_next.disabled = ids.is_empty()
	_roam.disabled = _target_id == 0
	_status.text = "Following %s" % PlayerNames.of(_target_id) if _target_id != 0 \
		else ("Ghost view • Free roam" if not ids.is_empty() else "Ghost view • No one outdoors")
	var key := InputBindings.key_label("spectate_next")
	_next.tooltip_text = "%s: next player" % key
	_previous.tooltip_text = "Shift+%s: previous player" % key


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_panel = PanelContainer.new()
	_panel.theme_type_variation = &"GoldPanel"
	_root.add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_panel.add_child(row)
	_previous = Button.new()
	_previous.text = "<"
	_previous.custom_minimum_size.x = 48.0
	_previous.theme_type_variation = &"SecondaryButton"
	_previous.pressed.connect(func() -> void: _cycle(-1))
	row.add_child(_previous)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.clip_text = true
	row.add_child(_status)
	_next = Button.new()
	_next.text = ">"
	_next.custom_minimum_size.x = 48.0
	_next.theme_type_variation = &"SecondaryButton"
	_next.pressed.connect(func() -> void: _cycle(1))
	row.add_child(_next)
	_roam = Button.new()
	_roam.text = "ROAM"
	_roam.theme_type_variation = &"GhostButton"
	_roam.pressed.connect(func() -> void: _follow(0))
	row.add_child(_roam)


func _layout() -> void:
	if _panel == null:
		return
	var view := get_viewport().get_visible_rect().size
	var width := minf(440.0, view.x - 28.0)
	var top := 220.0 if view.x < 900.0 else 134.0
	_panel.position = Vector2((view.x - width) / 2.0, top)
	_panel.size = Vector2(width, 66.0)
	_panel.set_deferred("size", Vector2(width, 66.0))
