extends CanvasLayer
## A match-scoped, local-only notebook. It listens only to facts delivered to this peer.
## There are deliberately no RPC methods or shared state here.

var _match: MatchController
var _facts: Array[String] = []
var _claims: Array[String] = []
var _notes: Array[String] = []
var _recap_events: Dictionary = {}  # day -> public events received by this peer
var _root: Control
var _card: PanelContainer
var _frame: Control
var _body: VBoxContainer
var _tabs: TabContainer
var _recap_box: VBoxContainer
var _entry: HBoxContainer
var _footer_space: Control
var _hint: Label
var _edit: LineEdit
var _kind: OptionButton


func _ready() -> void:
	layer = 10
	_build_ui()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_root.visible = false


func bind(controller: MatchController, day: DayOps, report: MorningReport) -> void:
	_match = controller
	controller.phase_changed.connect(_on_phase)
	day.tally_published.connect(_on_tally)
	day.executed.connect(_on_executed)
	day.id_card.connect(_on_id_card)
	report.report_received.connect(_on_report)
	_on_phase(controller.phase)


func reconnect_snapshot() -> Dictionary:
	return {
		"facts": _facts.duplicate(),
		"claims": _claims.duplicate(),
		"notes": _notes.duplicate(),
		"recap": _recap_events.duplicate(true),
	}


func restore_reconnect_snapshot(snapshot: Dictionary) -> void:
	_facts.assign(snapshot.get("facts", []))
	_claims.assign(snapshot.get("claims", []))
	_notes.assign(snapshot.get("notes", []))
	_recap_events = snapshot.get("recap", {}).duplicate(true)
	_refresh()


func is_open() -> bool:
	return _root.visible


func open() -> void:
	if _match == null or _match.phase == Phase.Id.LOBBY or _match.phase == Phase.Id.GAME_OVER:
		return
	_root.visible = true
	_set_player_blocked(true)
	_refresh()
	if _tabs.current_tab != 3:
		_edit.grab_focus()


func open_recap() -> void:
	open()
	if is_open():
		_tabs.current_tab = 3
		_on_tab_changed(3)


func close() -> void:
	_root.visible = false
	_set_player_blocked(false)
	_edit.release_focus()


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("casebook") and not event.is_echo():
		if _root.visible and _edit.has_focus():
			return
		get_viewport().set_input_as_handled()
		toggle()


func _on_phase(phase: Phase.Id) -> void:
	if phase == Phase.Id.LOBBY:
		_facts.clear()
		_claims.clear()
		_notes.clear()
		_recap_events.clear()
		_refresh()
	if phase == Phase.Id.LOBBY or phase == Phase.Id.GAME_OVER:
		close()


func _on_tally(counts: Dictionary, executed_id: int, tie: bool) -> void:
	var votes: Array[String] = []
	var ids := counts.keys()
	ids.sort()
	for id in ids:
		votes.append("%s: %d" % [PlayerNames.of(int(id)), int(counts[id])])
	var result := "Tie; no execution" if tie else ("%s selected" % PlayerNames.of(executed_id) if executed_id != 0 else "No execution")
	var summary := "%s. %s." % [", ".join(votes) if not votes.is_empty() else "no votes", result]
	_add_fact("Vote: " + summary)
	_record_public("VOTE", summary)


func _on_executed(victim: int, role: Roles.Id) -> void:
	var summary := "%s was executed and revealed as %s." % [PlayerNames.of(victim), Roles.label(role)]
	_add_fact(summary)
	_record_public("EXECUTION", summary)


func _on_id_card(_owner_id: int, display_name: String, house_name: String, at_home: bool) -> void:
	_add_fact("Visited %s: %s's ID card; %s." % [house_name, display_name, "home" if at_home else "away"])


func _on_report(entries: Array) -> void:
	if entries.is_empty():
		_add_fact("Morning report: nobody died last night.")
		_record_public("MORNING", "Nobody died during Night %d." % _match.day_number)
	for entry in entries:
		var name := PlayerNames.of(int(entry.get("id", 0)))
		_add_fact("Morning report: %s died last night. Role unknown." % name)
		_record_public("MORNING", "%s died during Night %d. Role not revealed." % [name, _match.day_number])
		var sentence := str(entry.get("sentence", "")).strip_edges()
		if not sentence.is_empty():
			_add_claim("%s's last words: %s" % [name, sentence])
			_record_public("CLAIM", "%s's last words: “%s” (unverified)." % [name, sentence])


func _record_public(kind: String, value: String) -> void:
	var day := maxi(_match.day_number, 1)
	var events: Array = _recap_events.get(day, [])
	events.append({"kind": kind, "text": value})
	_recap_events[day] = events
	_refresh_recap()


func _add_fact(value: String) -> void:
	_facts.append("Day %d  •  %s" % [_match.day_number, value])
	_refresh()


func _add_claim(value: String) -> void:
	_claims.append("Day %d  •  %s" % [_match.day_number, value])
	_refresh()


func _add_manual() -> void:
	var value := _edit.text.strip_edges()
	if value.is_empty():
		return
	if _kind.selected == 0:
		_notes.append("Day %d  •  %s" % [_match.day_number, value])
	else:
		_add_claim(value)
	_edit.clear()
	_refresh()
	_edit.grab_focus()


func _refresh() -> void:
	if _tabs == null:
		return
	var collections := [_facts, _claims, _notes]
	var empty := ["Confirmed events will appear here.", "Last words and claims you enter appear here. Treat them as unverified.", "Write down your suspicions and plans."]
	for i in 3:
		var view := _tabs.get_child(i) as RichTextLabel
		var items: Array = collections[i]
		view.text = empty[i] if items.is_empty() else "\n\n".join(items)
	_refresh_recap()


func _refresh_recap() -> void:
	if _recap_box == null:
		return
	for child in _recap_box.get_children():
		_recap_box.remove_child(child)
		child.queue_free()
	var days := _recap_events.keys()
	days.sort()
	if days.is_empty():
		var empty := Label.new()
		empty.text = "Public votes, executions, and morning news will appear here."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_recap_box.add_child(empty)
		return
	for day in days:
		var card := PanelContainer.new()
		card.theme_type_variation = &"CardPanel"
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_recap_box.add_child(card)
		var contents := VBoxContainer.new()
		contents.add_theme_constant_override("separation", 8)
		card.add_child(contents)
		var heading := Label.new()
		heading.text = "DAY %d  •  PUBLIC RECORD" % int(day)
		heading.theme_type_variation = &"TitleLabel"
		heading.add_theme_font_size_override("font_size", 20)
		contents.add_child(heading)
		for event in _recap_events[day]:
			var line := Label.new()
			line.text = "%s  •  %s" % [event.kind, event.text]
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if event.kind == "CLAIM":
				line.theme_type_variation = &"MutedLabel"
			contents.add_child(line)


func _on_tab_changed(index: int) -> void:
	_entry.visible = index != 3
	_footer_space.visible = index != 3
	if index == 3 and _edit.has_focus():
		_edit.release_focus()
	_hint.text = "Public record only. Last words are unverified; private clues stay in Facts." if index == 3 \
		else "Only you can see this. Facts are confirmed; claims are unverified."


func _set_player_blocked(blocked: bool) -> void:
	var players := get_parent().get_node_or_null("Players")
	if players:
		var player := players.get_node_or_null(str(multiplayer.get_unique_id())) as Player
		if player:
			player.ui_blocked = blocked


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.035, 0.025, 0.055, 0.84)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	_card = PanelContainer.new()
	_card.theme_type_variation = &"GoldPanel"
	_root.add_child(_card)
	# PanelContainer otherwise grows to the minimum height of its dynamic tab
	# contents and can push the note field below a landscape viewport.
	_frame = Control.new()
	_frame.clip_contents = true
	_card.add_child(_frame)
	_body = VBoxContainer.new()
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.add_theme_constant_override("separation", 12)
	_frame.add_child(_body)
	var header := HBoxContainer.new()
	_body.add_child(header)
	var title := Label.new()
	title.text = "PRIVATE CASEBOOK"
	title.theme_type_variation = &"TitleLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var dismiss := Button.new()
	dismiss.text = "CLOSE"
	dismiss.theme_type_variation = &"SecondaryButton"
	dismiss.pressed.connect(close)
	header.add_child(dismiss)
	_hint = Label.new()
	_hint.theme_type_variation = &"MutedLabel"
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(_hint)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(_tabs)
	for tab_name in ["FACT", "CLAIM", "NOTE"]:
		var view := RichTextLabel.new()
		view.name = tab_name
		view.scroll_active = true
		view.size_flags_vertical = Control.SIZE_EXPAND_FILL
		view.add_theme_font_size_override("normal_font_size", 18)
		_tabs.add_child(view)
	var recap_scroll := ScrollContainer.new()
	recap_scroll.name = "RECAP"
	recap_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	recap_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recap_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_child(recap_scroll)
	_recap_box = VBoxContainer.new()
	_recap_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recap_box.add_theme_constant_override("separation", 10)
	recap_scroll.add_child(_recap_box)
	_footer_space = Control.new()
	_footer_space.custom_minimum_size.y = 48.0
	_body.add_child(_footer_space)
	_entry = HBoxContainer.new()
	_entry.add_theme_constant_override("separation", 8)
	_entry.anchor_left = 0.0
	_entry.anchor_right = 1.0
	_entry.anchor_top = 1.0
	_entry.anchor_bottom = 1.0
	_entry.offset_top = -48.0
	_entry.offset_bottom = 0.0
	_frame.add_child(_entry)
	_kind = OptionButton.new()
	_kind.add_item("My note")
	_kind.add_item("Player claim")
	_entry.add_child(_kind)
	_edit = LineEdit.new()
	_edit.max_length = 160
	_edit.placeholder_text = "What did you notice?"
	_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit.text_submitted.connect(func(_value: String) -> void: _add_manual())
	_entry.add_child(_edit)
	var add := Button.new()
	add.text = "ADD"
	add.theme_type_variation = &"SecondaryButton"
	add.pressed.connect(_add_manual)
	_entry.add_child(add)
	_tabs.tab_changed.connect(_on_tab_changed)
	_on_tab_changed(0)
	_refresh()


func _layout() -> void:
	if _card == null:
		return
	var size := get_viewport().get_visible_rect().size
	var tight := size.y < 700.0
	var width := minf(700.0, size.x - 20.0)
	var height := minf(620.0, size.y - 20.0)
	_body.add_theme_constant_override("separation", 6 if tight else 12)
	var header := _body.get_child(0) as HBoxContainer
	Services.settings().set_base_font_size(header.get_child(0), "font_size", 23 if tight else 30)
	Services.settings().set_base_font_size(header.get_child(1), "font_size", 18 if tight else 24)
	Services.settings().set_base_font_size(_hint, "font_size", 15 if tight else 18)
	Services.settings().set_base_font_size(_tabs.get_tab_bar(), "font_size", 15 if tight else 18)
	_entry.custom_minimum_size.y = 38.0 if tight else 0.0
	_entry.offset_top = -42.0 if tight else -52.0
	_footer_space.custom_minimum_size.y = 42.0 if tight else 52.0
	_tabs.custom_minimum_size.y = 0.0
	_card.position = (size - Vector2(width, height)) / 2.0
	_card.size = Vector2(width, height)
