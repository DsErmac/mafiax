extends CanvasLayer
## Detective-only: pick Briefcase or Pistol at home, and a private log of what you learned.

@onready var _box: PanelContainer = $Panel
@onready var _brief: Button = $Panel/VBox/Buttons/BriefcaseButton
@onready var _pistol: Button = $Panel/VBox/Buttons/PistolButton
@onready var _status: Label = $Panel/VBox/Status
@onready var _log: RichTextLabel = $Panel/VBox/Log

var _ops: DetectiveOps
var _director: RoleDirector
var _match: MatchController
var _presence: PresenceManager
var _life: LifeTracker
var _prompts_active := false


func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()


func _layout() -> void:
	if TouchControls.wanted():
		var rect := TouchControls.role_panel_rect(get_viewport().get_visible_rect().size)
		if _ops and _ops.results.is_empty():
			rect.size.y = minf(rect.size.y, 220.0)
		_box.anchor_left = 0.0
		_box.anchor_right = 0.0
		_box.anchor_top = 0.0
		_box.anchor_bottom = 0.0
		_box.offset_left = rect.position.x
		_box.offset_right = rect.end.x
		_box.offset_top = rect.position.y
		_box.offset_bottom = rect.end.y
	else:
		_box.anchor_left = 1.0
		_box.anchor_right = 1.0
		_box.anchor_top = 1.0
		_box.anchor_bottom = 1.0
		_box.offset_left = -404.0
		_box.offset_right = -14.0
		_box.offset_top = -300.0
		_box.offset_bottom = -14.0


func bind(ops: DetectiveOps, presence: PresenceManager, director: RoleDirector,
		controller: MatchController, life: LifeTracker) -> void:
	_ops = ops
	_director = director
	_match = controller
	_presence = presence
	_life = life
	_brief.pressed.connect(func() -> void: ops.request_choose(DetectiveTool.Id.BRIEFCASE))
	_pistol.pressed.connect(func() -> void: ops.request_choose(DetectiveTool.Id.PISTOL))
	ops.tool_changed.connect(func(_t: DetectiveTool.Id) -> void: _refresh())
	ops.investigation_result.connect(_on_result)
	ops.shot_fired.connect(func(t: int) -> void: _add("You fired at %s." % _name(t)))
	ops.action_failed.connect(func(t: String) -> void: _add(t))
	controller.phase_changed.connect(func(_p: Phase.Id) -> void: _refresh())
	director.role_received.connect(_refresh)
	presence.presence_changed.connect(func(_id: int, _s: PresenceRules.State) -> void: _refresh())
	life.my_state_changed.connect(func(_s: LifeState.Id, _t: float) -> void: _refresh())
	_refresh()


func _refresh() -> void:
	var me := multiplayer.get_unique_id()
	var is_det := _director.my_role == Roles.Id.DETECTIVE
	var night := _match.phase == Phase.Id.DETECTIVE
	var alive := _life.my_state == LifeState.Id.ALIVE
	_box.visible = is_det and alive and (night or not _ops.results.is_empty())
	var prompt := get_parent().get_node_or_null("InteractionPrompt")
	if prompt and prompt.has_method("set_suppressed"):
		prompt.set_suppressed(_box.visible and TouchControls.wanted(), "detective_panel")
	_apply_prompts(is_det and night)
	var choosing := is_det and night and alive and _ops.my_tool == DetectiveTool.Id.NONE \
		and _presence.state_of_local(me) == PresenceRules.State.HOME
	$Panel/VBox/Buttons.visible = choosing
	_pistol.disabled = _ops.my_pistol_used
	_pistol.text = "SPENT" if _ops.my_pistol_used else "PISTOL"
	if is_det and night and _ops.my_tool != DetectiveTool.Id.NONE:
		var key := "USE" if TouchControls.wanted() else InputBindings.key_label("interact")
		_status.text = "Tonight: %s. Visit a house and press %s." % [DetectiveTool.label(_ops.my_tool), key]
	elif is_det and night:
		_status.text = "Choose a tool before leaving home. The pistol has one shot per match."
	else:
		_status.text = "Detective notes"
	_layout()


func _apply_prompts(active: bool) -> void:
	if not active and not _prompts_active:
		return
	for h in get_tree().get_nodes_in_group("houses"):
		var owner_id := _presence.owner_of(h)
		if active and _ops.my_tool != DetectiveTool.Id.NONE and owner_id != 0 and owner_id != multiplayer.get_unique_id():
			var verb := "Inspect ID of" if _ops.my_tool == DetectiveTool.Id.BRIEFCASE else "Shoot"
			h.set_custom_prompt("%s %s" % [verb, _name(owner_id)])
		elif active or h.owner_name != "":
			h.set_custom_prompt("")
	_prompts_active = active
	var player := get_parent().get_node_or_null("Players/%d" % multiplayer.get_unique_id()) as Player
	if player:
		player.refresh_prompt()


func _on_result(target: int, role: Roles.Id) -> void:
	_add("ID check: %s is %s." % [_name(target), Roles.label(role)])
	_layout()


func _add(text: String) -> void:
	_log.append_text(text.replace("[", "[lb]") + "\n")


func _name(id: int) -> String:
	return PlayerNames.of(id)
