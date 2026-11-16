class_name GameOverPanel
extends CanvasLayer
## End-of-match summary: VICTORY / DEFEAT, everybody's real role, play again / leave.

const MAIN_MENU := "res://scenes/menu/MainMenu.tscn"
const COLORS := {
	Roles.Id.CITIZEN: Color("8ec1c7"),
	Roles.Id.MAFIA: Color("e8877f"),
	Roles.Id.DETECTIVE: Color("e7bd69"),
	Roles.Id.DOCTOR: Color("9fc8a3"),
	Roles.Id.JESTER: Color("c7a4d9"),
}

@onready var _box: Control = $Root
@onready var _card: PanelContainer = $Root/Center/Card
@onready var _title: Label = %Title
@onready var _sub: Label = %Sub
@onready var _caption: Label = $Root/Center/Card/VBox/Caption
@onready var _scroll: ScrollContainer = $Root/Center/Card/VBox/Scroll
@onready var _rows: VBoxContainer = %Rows
@onready var _again: Button = %PlayAgain
@onready var _leave: Button = %LeaveButton

var _day: DayOps
var _report: MorningReport
var _controller: MatchController
var _timeline: VBoxContainer
var _tl_button: Button
var _cutscenes: CutsceneDirector
var _judge: WinJudge


func _ready() -> void:
	_fix_layer.call_deferred()
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()


func _layout() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var center := $Root/Center as CenterContainer
	center.anchor_left = 0.36 if viewport_size.x >= 800.0 else 0.0
	center.anchor_right = 1.0
	center.offset_left = 0.0
	center.offset_right = 0.0
	_card.custom_minimum_size.x = minf(620.0, viewport_size.x * 0.64 - 28.0) if viewport_size.x >= 800.0 else minf(620.0, viewport_size.x - 28.0)
	var short := viewport_size.y < 650.0
	_title.add_theme_font_size_override("font_size", 46 if short else 64)
	_sub.add_theme_font_size_override("font_size", 24 if short else 30)
	_scroll.custom_minimum_size.y = 160.0 if short else 230.0
	_again.custom_minimum_size.y = 48.0 if short else 64.0
	_leave.custom_minimum_size.y = 48.0 if short else 64.0
	$Root/Center/Card/VBox.add_theme_constant_override("separation", 6 if short else 10)
	$Root/Center/Card/VBox/Buttons.add_theme_constant_override("separation", 7 if short else 14)
	if _tl_button:
		_tl_button.custom_minimum_size.y = 38.0 if short else 44.0


func bind(judge: WinJudge, controller: MatchController, director: RoleDirector = null, day: DayOps = null, report: MorningReport = null, cutscenes: CutsceneDirector = null) -> void:
	_judge = judge
	_controller = controller
	_day = day
	_report = report
	_cutscenes = cutscenes
	_box.visible = false
	_again.visible = multiplayer.is_server()
	_again.pressed.connect(func() -> void: Services.node("Net").start_match())
	_tl_button = Button.new()
	_tl_button.text = "REPLAY THE CASE"
	_tl_button.theme_type_variation = &"SecondaryButton"
	_tl_button.add_theme_font_size_override("font_size", 18)
	_tl_button.custom_minimum_size.y = 44
	_tl_button.pressed.connect(_toggle_timeline)
	_rows.get_parent().get_parent().add_child(_tl_button)
	_rows.get_parent().get_parent().move_child(_tl_button, _rows.get_parent().get_index() + 1)
	_layout()
	_leave.pressed.connect(func() -> void:
		Services.node("Net").close()
		Services.go(MAIN_MENU))
	judge.game_over.connect(func(w: WinRules.Winner, roles: Dictionary) -> void: _on_game_over(w, roles, director))


func _on_game_over(winner: WinRules.Winner, roles: Dictionary, _director: RoleDirector) -> void:
	var me: Roles.Id = roles.get(multiplayer.get_unique_id(), Roles.Id.UNKNOWN)
	var won := false
	if winner == WinRules.Winner.TOWN:
		won = me != Roles.Id.MAFIA and me != Roles.Id.UNKNOWN and me != Roles.Id.JESTER
	elif winner == WinRules.Winner.MAFIA:
		won = me == Roles.Id.MAFIA
	elif winner == WinRules.Winner.JESTER:
		won = me == Roles.Id.JESTER
	if winner == WinRules.Winner.NONE:
		_title.text = "MATCH ENDED"
		_title.add_theme_color_override("font_color", Color("c7a4d9"))
	elif me == Roles.Id.UNKNOWN:
		_title.text = WinRules.label(winner).to_upper()
		_title.add_theme_color_override("font_color", Color("ffd54a"))
	elif won:
		_title.text = "VICTORY!"
		_title.add_theme_color_override("font_color", Color("ffd54a"))
	else:
		_title.text = "DEFEAT"
		_title.add_theme_color_override("font_color", Color("ff5a6a"))
	_sub.text = WinRules.label(winner)
	for c in _rows.get_children():
		c.queue_free()
	_build_timeline(roles)
	var ids := roles.keys()
	ids.sort_custom(func(a, b) -> bool: return roles[a] > roles[b] if roles[a] != roles[b] else a < b)
	for id in ids:
		_rows.add_child(_row(int(id), roles[id] as Roles.Id))
	if _cutscenes:
		var night_deaths := 0
		if _report:
			for entries in _report.reports:
				night_deaths += entries.size()
		_cutscenes.show_credits(winner, roles, maxi(1, _controller.day_number), _day.executed_log.size() if _day else 0, night_deaths)
		await _cutscenes.credits_finished
	else:
		await get_tree().create_timer(1.6).timeout
	if not is_inside_tree():
		return
	_box.visible = true
	_box.modulate.a = 0.0
	_card.pivot_offset = _card.size / 2.0
	_card.scale = Vector2(0.7, 0.7)
	var t := create_tween().set_parallel(true)
	t.tween_property(_box, "modulate:a", 1.0, 0.3)
	t.tween_property(_card, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if winner != WinRules.Winner.NONE:
		Services.sfx("win" if won or me == Roles.Id.UNKNOWN else "lose")


func _row(id: int, role: Roles.Id) -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = &"CardPanel"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var av := TextureRect.new()
	av.texture = load("res://assets/ui/avatar_%d.png" % (PlayerNames.color_index(id) % 5))
	av.custom_minimum_size = Vector2(40, 40)
	av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(av)
	var n := Label.new()
	n.text = PlayerNames.of(id) + ("  (you)" if id == multiplayer.get_unique_id() else "")
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(n)
	var r := Label.new()
	r.text = Roles.label(role)
	r.add_theme_color_override("font_color", COLORS.get(role, Color.WHITE))
	h.add_child(r)
	var port := TextureRect.new()
	port.texture = load("res://assets/ui/portrait_%s.png" % Roles.label(role).to_lower())
	port.custom_minimum_size = Vector2(40, 40)
	port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(port)
	var epic: String = Services.node("Net").epic_of(id)
	var fs := Services.node("FriendsService")
	if id != multiplayer.get_unique_id() and epic != "" and fs.available() and not fs.is_friend(epic):
		var add := Button.new()
		add.text = "+"
		add.theme_type_variation = &"SecondaryButton"
		add.tooltip_text = "Send a friend request"
		add.custom_minimum_size = Vector2(48, 40)
		add.add_theme_font_size_override("font_size", 22)
		add.pressed.connect(func() -> void:
			add.disabled = true
			add.text = "..."
			var ok: bool = await fs.send_request_async(epic)
			add.text = "OK" if ok else "!")
		h.add_child(add)
	p.add_child(h)
	return p


## Godot quirk: a CanvasLayer's `layer` loaded from a nested scene does not always reorder
## the layers until it is assigned again at runtime.
func _fix_layer() -> void:
	var l := layer
	layer = l + 1
	layer = l


## Chronological "what happened" list: every execution and every night's victims.
func _build_timeline(roles: Dictionary) -> void:
	if _timeline:
		_timeline.queue_free()
	_timeline = VBoxContainer.new()
	_timeline.add_theme_constant_override("separation", 10)
	_timeline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timeline.visible = false
	_rows.get_parent().add_child(_timeline)
	var lines := replay_lines(_day.executed_log if _day else [], _report.reports if _report else [], roles, _judge.replay_events if _judge else [])
	if lines.is_empty():
		lines = [{"day": 0, "text": "The case closed before a public verdict or morning report.", "kind": "muted"}]
	var current_day := -1
	var entries: VBoxContainer
	for l in lines:
		if int(l.day) != current_day:
			current_day = int(l.day)
			var card := PanelContainer.new()
			card.theme_type_variation = &"CardPanel"
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_timeline.add_child(card)
			entries = VBoxContainer.new()
			entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			entries.add_theme_constant_override("separation", 5)
			card.add_child(entries)
			var heading := Label.new()
			heading.text = "CASE CLOSED EARLY" if current_day == 0 else "DAY %02d  /  CASE RECORD" % current_day
			heading.theme_type_variation = &"GoldLabel"
			heading.add_theme_font_size_override("font_size", 17)
			entries.add_child(heading)
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 8)
		entries.add_child(row)
		var icon := TextureRect.new()
		icon.texture = load("res://assets/ui/icon_%s.png" % ("moon" if l.kind == "night" else ("ballot" if l.kind == "day" else "info")))
		icon.custom_minimum_size = Vector2(22, 22)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
		var lbl := Label.new()
		lbl.text = str(l.text).trim_prefix("Day %d - " % current_day).trim_prefix("Night %d - " % current_day)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.theme_type_variation = &"MutedLabel" if l.kind == "muted" else &"Label"
		if l.kind == "night":
			lbl.add_theme_color_override("font_color", Color("9db4ff"))
		elif l.kind == "day":
			lbl.add_theme_color_override("font_color", Color("ffd54a"))
		row.add_child(lbl)


## Pure: executions ([{victim, role, day}]) and morning reports ([[{id}]]) -> ordered lines.
static func timeline_lines(executed_log: Array, reports: Array, roles: Dictionary) -> Array:
	var out: Array = []
	var last_day := maxi(reports.size() + 1, 1)
	for e in executed_log:
		last_day = maxi(last_day, int(e.get("day", 1)))
	for day in range(1, last_day + 1):
		for e in executed_log:
			if int(e.get("day", 1)) == day:
				out.append({"day": day, "kind": "day", "text": "Day %d - %s was executed (%s)." % [day, PlayerNames.of(int(e.victim)), Roles.label(e.role as Roles.Id)]})
		if day - 1 < reports.size():
			var rep: Array = reports[day - 1]
			if rep.is_empty():
				out.append({"day": day, "kind": "night", "text": "Night %d - nobody died." % day})
			for v in rep:
				var r: Roles.Id = roles.get(int(v.id), Roles.Id.UNKNOWN)
				out.append({"day": day, "kind": "night", "text": "Night %d - %s was killed (%s)." % [day, PlayerNames.of(int(v.id)), Roles.label(r)]})
	return out


## Full post-match record. The server keeps hidden actions private until WinJudge
## sends this log alongside the final role reveal.
static func replay_lines(executed_log: Array, reports: Array, roles: Dictionary, events: Array) -> Array:
	var out := timeline_lines(executed_log, reports, roles)
	for e in events:
		var day := int(e.get("day", 1))
		var kind := str(e.get("kind", ""))
		var actor := int(e.get("actor", 0))
		var target := int(e.get("target", 0))
		var line := ""
		var phase_order := 2
		match kind:
			"ballot":
				phase_order = 0
				var votes: Dictionary = e.get("votes", {})
				var voters := votes.keys()
				voters.sort()
				for voter in voters:
					out.append({"day": day, "kind": "day", "order": 0, "text": "%s voted for %s." % [PlayerNames.of(int(voter)), PlayerNames.of(int(votes[voter]))]})
				if votes.is_empty():
					out.append({"day": day, "kind": "day", "order": 0, "text": "No ballots were cast."})
				line = "The ballot tied; no one was executed." if bool(e.get("tie", false)) else ("No one was executed." if int(e.get("executed", 0)) == 0 else "%s received the verdict." % PlayerNames.of(int(e.executed)))
			"care":
				line = "Doctor %s protected %s." % [PlayerNames.of(actor), PlayerNames.of(target)]
			"inspect":
				line = "Detective %s inspected %s: %s." % [PlayerNames.of(actor), PlayerNames.of(target), Roles.label(roles.get(target, Roles.Id.UNKNOWN) as Roles.Id)]
			"shot":
				line = "Detective %s shot at %s." % [PlayerNames.of(actor), PlayerNames.of(target)]
			"strike":
				line = "Mafia %s attacked %s; %s." % [PlayerNames.of(actor), PlayerNames.of(target), "the Doctor saved them" if bool(e.get("blocked", false)) else "the strike landed"]
		if line != "":
			out.append({"day": day, "kind": "day" if kind == "ballot" else "night", "order": phase_order, "text": line})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.day != b.day:
			return int(a.day) < int(b.day)
		return int(a.get("order", 1 if a.kind == "day" else 5)) < int(b.get("order", 1 if b.kind == "day" else 5)))
	return out


func _toggle_timeline() -> void:
	var show_timeline := not _timeline.visible
	_timeline.visible = show_timeline
	_rows.visible = not show_timeline
	_caption.text = "CASE CLOSED  /  DAY BY DAY" if show_timeline else "EVERYONE'S REAL ROLE"
	_tl_button.text = "SHOW ROSTER" if show_timeline else "REPLAY THE CASE"
