extends CanvasLayer
## Vote during the Voting phase with big player cards; shows the published tally afterwards.

@onready var _box: PanelContainer = $Panel
@onready var _cards: VBoxContainer = $Panel/VBox/Scroll/Cards
@onready var _clear: Button = $Panel/VBox/ClearButton
@onready var _status: Label = $Panel/VBox/Status
@onready var _result: Label = $Panel/VBox/Result
@onready var _scroll: ScrollContainer = $Panel/VBox/Scroll

var _ops: DayOps
var _match: MatchController
var _life: LifeTracker
var _buttons: Dictionary = {}  # peer id -> Button
var _group := ButtonGroup.new()
var _result_until := 0


func _ready() -> void:
	_fix_layer.call_deferred()
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()


func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	if TouchControls.wanted() and view.x < 900.0:
		_box.anchor_left = 0.0
		_box.anchor_right = 0.0
		_box.anchor_top = 0.0
		_box.anchor_bottom = 0.0
		var width := minf(316.0, view.x - 28.0) if view.x >= 600.0 else view.x - 28.0
		_box.offset_left = (view.x - width) / 2.0
		_box.offset_right = _box.offset_left + width
		_box.offset_top = 200.0 if view.x >= 600.0 else 218.0
		_box.offset_bottom = 560.0 if view.x >= 600.0 else minf(view.y - 210.0, 590.0)
	else:
		_box.anchor_left = 1.0
		_box.anchor_right = 1.0
		_box.anchor_top = 0.5
		_box.anchor_bottom = 0.5
		_box.offset_left = -330.0
		_box.offset_right = -14.0
		_box.offset_top = -170.0
		_box.offset_bottom = 190.0
	if _match:
		_update_visibility()


func bind(ops: DayOps, controller: MatchController, life: LifeTracker) -> void:
	_ops = ops
	_match = controller
	_life = life
	_group.allow_unpress = true
	_clear.pressed.connect(func() -> void: ops.request_cast(0))
	_clear.focus_mode = Control.FOCUS_NONE
	ops.voting_opened.connect(_on_opened)
	ops.vote_acked.connect(func(_t: int) -> void: _refresh_status())
	ops.tally_published.connect(_on_tally)
	controller.phase_changed.connect(func(_p: Phase.Id) -> void: _update_visibility())
	life.my_state_changed.connect(func(_s: LifeState.Id, _t: float) -> void: _update_visibility())
	_update_visibility()


func _process(_delta: float) -> void:
	if _result.text != "" and Time.get_ticks_msec() > _result_until and _match.phase != Phase.Id.VOTING:
		_result.text = ""
		_update_visibility()


func _update_visibility() -> void:
	var voting := _match.phase == Phase.Id.VOTING and _life.my_state == LifeState.Id.ALIVE
	var was := _box.visible
	_box.visible = voting or (_result.text != "" and _match.phase == Phase.Id.EXECUTION)
	_scroll.visible = voting
	_clear.visible = voting
	_status.visible = voting
	var prompt := get_parent().get_node_or_null("InteractionPrompt")
	if prompt and prompt.has_method("set_suppressed"):
		prompt.set_suppressed(_box.visible and TouchControls.wanted() and get_viewport().get_visible_rect().size.x < 900.0, "voting")
	if _box.visible and not was:
		_box.pivot_offset = _box.size / 2.0
		_box.scale = Vector2(0.85, 0.85)
		create_tween().tween_property(_box, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_opened(alive: Array) -> void:
	for c in _cards.get_children():
		c.queue_free()
	_buttons.clear()
	for id in alive:
		var pid := int(id)
		if pid == multiplayer.get_unique_id():
			continue
		var b := Button.new()
		b.theme_type_variation = &"CardButton"
		b.toggle_mode = true
		# Arrow keys remain movement controls after a mouse vote.
		b.focus_mode = Control.FOCUS_NONE
		b.button_group = _group
		b.text = PlayerNames.of(pid)
		b.icon = load("res://assets/ui/avatar_%d.png" % (PlayerNames.color_index(pid) % 5))
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 40)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 58)
		b.pressed.connect(func() -> void:
			if b.button_pressed:
				_ops.request_cast(pid)
			else:
				_ops.request_cast(0))
		_cards.add_child(b)
		_buttons[pid] = b
	_result.text = ""
	_refresh_status()
	_update_visibility()


func _refresh_status() -> void:
	for pid in _buttons:
		(_buttons[pid] as Button).set_pressed_no_signal(pid == _ops.my_vote)
	_status.text = "Your vote: " + ("nobody yet" if _ops.my_vote == 0 else PlayerNames.of(_ops.my_vote))
	if _ops.my_vote != 0:
		Services.sfx("vote")


func _on_tally(counts: Dictionary, executed_id: int, tie: bool) -> void:
	var parts: PackedStringArray = []
	for id in counts:
		parts.append("%s: %d" % [PlayerNames.of(int(id)), counts[id]])
	var verdict := "Nobody is executed."
	if executed_id != 0:
		verdict = "%s will be executed!" % PlayerNames.of(executed_id)
	elif tie:
		verdict = "It's a tie - nobody is executed."
	_result.text = "%s\n%s" % [", ".join(parts) if not parts.is_empty() else "No votes were cast.", verdict]
	_result_until = Time.get_ticks_msec() + 8000
	_update_visibility()
	Services.sfx("gavel")


## Godot quirk: a CanvasLayer's `layer` loaded from a nested scene does not always reorder
## the layers until it is assigned again at runtime.
func _fix_layer() -> void:
	var l := layer
	layer = l + 1
	layer = l
