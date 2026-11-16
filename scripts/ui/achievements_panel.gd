extends Modal
## Trophy room: every achievement with progress, plus a few profile counters.

const OfficePanelLayout := preload("res://scripts/ui/office_panel_layout.gd")

enum Filter { ALL, UNLOCKED, LOCKED }

@onready var _list: VBoxContainer = %List
@onready var _tabs: HBoxContainer = %Tabs
@onready var _points: Label = %Points
@onready var _summary: ProgressBar = %Summary
@onready var _summary_text: Label = %SummaryText
@onready var _stats: Label = %Stats
@onready var _close: Button = %CloseButton
@onready var _sync: Label = %SyncNote

var _service: Node
var _filter := Filter.ALL
var _group := ButtonGroup.new()


func _after_ready() -> void:
	get_viewport().size_changed.connect(func() -> void: OfficePanelLayout.apply(self, 720.0, 640.0))
	OfficePanelLayout.apply(self, 720.0, 640.0)
	_service = Services.node("AchievementService")
	_close.pressed.connect(close)
	var names := ["All", "Unlocked", "Locked"]
	for i in names.size():
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = _group
		b.text = names[i]
		b.theme_type_variation = &"CardButton"
		b.custom_minimum_size = Vector2(0, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			_filter = i as Filter
			_rebuild())
		_tabs.add_child(b)
		if i == 0:
			b.button_pressed = true
	_service.unlocked.connect(func(_d: Dictionary) -> void: _rebuild())
	var auth := Services.node("AuthService")
	_sync.text = "Synced with your Epic account." if auth.method == 2 else "Saved on this computer. Sign in with Epic to sync them to your account."
	_rebuild()


func _rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	var done: int = _service.unlocked_count()
	var total := AchievementDefs.ALL.size()
	_summary.max_value = total
	_summary.value = done
	_summary_text.text = "%d / %d unlocked" % [done, total]
	_points.text = "%d / %d pts" % [_service.points(), AchievementDefs.total_points()]
	_stats.text = "Matches: %d     Wins: %d     Votes: %d     Voice: %d min" % [
		int(_service.value("matches_played")),
		int(_service.value("wins_town") + _service.value("wins_mafia") + _service.value("wins_jester")),
		int(_service.value("votes_cast")),
		int(_service.value("voice_seconds") / 60.0)]
	var defs := AchievementDefs.ALL.duplicate()
	defs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ua: bool = _service.is_unlocked(a.id)
		var ub: bool = _service.is_unlocked(b.id)
		return ua and not ub)
	for d in defs:
		var got: bool = _service.is_unlocked(d.id)
		if (_filter == Filter.UNLOCKED and not got) or (_filter == Filter.LOCKED and got):
			continue
		_list.add_child(_row(d, got))


func _row(d: Dictionary, got: bool) -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = &"CardPanel"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	# badge: circle + glyph
	var badge := Control.new()
	badge.custom_minimum_size = Vector2(66, 66)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/badge_%s.png" % ("on" if got else "off"))
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	badge.add_child(bg)
	var glyph := TextureRect.new()
	glyph.texture = load("res://assets/ui/icon_info.png" if (d.get("secret", false) and not got) else "res://assets/ui/icon_%s.png" % d.icon)
	glyph.set_anchors_preset(Control.PRESET_FULL_RECT)
	glyph.offset_left = 14
	glyph.offset_top = 13
	glyph.offset_right = -14
	glyph.offset_bottom = -15
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.modulate = Color.WHITE if got else Color(0.55, 0.52, 0.7, 0.9)
	badge.add_child(glyph)
	h.add_child(badge)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 0)
	var secret_locked: bool = d.get("secret", false) and not got
	var t := Label.new()
	t.text = "Secret achievement" if secret_locked else d.title
	t.theme_type_variation = &"GoldLabel" if got else &"Label"
	t.add_theme_font_size_override("font_size", 22)
	col.add_child(t)
	var s := Label.new()
	s.text = "Keep playing to find out." if secret_locked else d.desc
	s.theme_type_variation = &"MutedLabel"
	s.add_theme_font_size_override("font_size", 16)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(s)
	if not got and int(d.goal) > 1 and not hidden:
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 16)
		bar.max_value = d.goal
		bar.value = minf(_service.value(d.stat), float(d.goal))
		bar.show_percentage = false
		col.add_child(bar)
	h.add_child(col)
	var right := VBoxContainer.new()
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pts := Label.new()
	pts.text = "+%d" % d.points
	pts.theme_type_variation = &"GoldLabel" if got else &"MutedLabel"
	pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(pts)
	var state := Label.new()
	if got:
		state.text = "UNLOCKED"
		state.add_theme_color_override("font_color", Color("6df08e"))
	elif not hidden and int(d.goal) > 1:
		state.text = "%d/%d" % [int(minf(_service.value(d.stat), float(d.goal))), int(d.goal)]
		state.theme_type_variation = &"MutedLabel"
	else:
		state.text = "LOCKED"
		state.theme_type_variation = &"MutedLabel"
	state.add_theme_font_size_override("font_size", 15)
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(state)
	h.add_child(right)
	p.add_child(h)
	return p
