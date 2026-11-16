extends Modal
## Friends / Requests / Recent players. Opened from the main menu and the lobby.

const OfficePanelLayout := preload("res://scripts/ui/office_panel_layout.gd")

signal join_requested(info: Dictionary)

enum Tab { FRIENDS, REQUESTS, RECENT }

@onready var _tabs: HBoxContainer = %Tabs
@onready var _list: VBoxContainer = %List
@onready var _foot: Label = %Foot
@onready var _close: Button = %CloseButton
@onready var _refresh: Button = %RefreshButton

var _service: Node
var _tab := Tab.FRIENDS
var _group := ButtonGroup.new()


func _after_ready() -> void:
	get_viewport().size_changed.connect(func() -> void: OfficePanelLayout.apply(self, 700.0, 600.0))
	OfficePanelLayout.apply(self, 700.0, 600.0)
	_service = Services.node("FriendsService")
	_close.pressed.connect(close)
	_refresh.pressed.connect(func() -> void:
		_service.refresh_async()
		Services.sfx("pop"))
	var names := ["Friends", "Requests", "Recent players"]
	for i in names.size():
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = _group
		b.text = names[i]
		b.theme_type_variation = &"CardButton"
		b.custom_minimum_size = Vector2(0, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			_tab = i as Tab
			_rebuild())
		_tabs.add_child(b)
		if i == 0:
			b.button_pressed = true
	_service.friends_changed.connect(_rebuild)
	_service.recent_changed.connect(_rebuild)
	_service.refresh_async()
	_rebuild()


func _rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	var pending: int = _service.pending_requests().size()
	(_tabs.get_child(1) as Button).text = "Requests (%d)" % pending if pending > 0 else "Requests"
	_refresh.disabled = _service.refreshing or not _service.available()
	_foot.text = ""
	match _tab:
		Tab.FRIENDS:
			_build_friends()
		Tab.REQUESTS:
			_build_requests()
		Tab.RECENT:
			_build_recent()


func _unavailable() -> bool:
	var why: String = _service.unavailable_reason()
	if why != "":
		_empty("shield", "Friends are not available", why)
		return true
	return false


func _build_friends() -> void:
	if _unavailable():
		return
	var list: Array = _service.accepted()
	if list.is_empty():
		_empty("people", "No friends yet", "Add Epic friends from the Recent players tab, or in the Epic Games launcher.")
		return
	var online: int = _service.online_count()
	_foot.text = "%d friends, %d online" % [list.size(), online]
	for f in list:
		var buttons: Array = []
		if f.lobby_id != "":
			buttons.append({"text": "JOIN", "variation": &"SuccessButton", "call": func() -> void: _join(f)})
		_list.add_child(_row(f.name, f.activity if f.online else "Offline", f.online, buttons, f.epic_id))


func _build_requests() -> void:
	if _unavailable():
		return
	var reqs: Array = _service.pending_requests()
	var sent: Array = _service.friends.filter(func(f: Dictionary) -> bool: return f.status == EOS.Friends.FriendsStatus.InviteSent)
	if reqs.is_empty() and sent.is_empty():
		_empty("check", "No pending requests", "When someone sends you a friend request it shows up here.")
		return
	for f in reqs:
		_list.add_child(_row(f.name, "wants to be your friend", true, [
			{"text": "ACCEPT", "variation": &"SuccessButton", "call": func() -> void: _service.accept_async(f.epic_id)},
			{"text": "DECLINE", "variation": &"DangerButton", "call": func() -> void: _service.reject_async(f.epic_id)},
		], f.epic_id))
	for f in sent:
		_list.add_child(_row(f.name, "request sent", false, [], f.epic_id))


func _build_recent() -> void:
	var recent: Array = _service.recent
	if recent.is_empty():
		_empty("people", "Nobody yet", "Players you share a room with show up here. Only players signed in with Epic can be added.")
		return
	for r in recent:
		var buttons: Array = []
		if _service.available():
			if _service.is_friend(r.epic_id):
				buttons.append({"text": "FRIENDS", "variation": &"GhostButton", "disabled": true})
			else:
				buttons.append({"text": "ADD", "variation": &"SecondaryButton", "call": func() -> void: _service.send_request_async(r.epic_id)})
		_list.add_child(_row(r.name, "played together", false, buttons, r.epic_id))
	if not _service.available():
		_foot.text = _service.unavailable_reason()


func _join(f: Dictionary) -> void:
	_foot.text = "Joining %s..." % f.name
	var info: Dictionary = await _service.join_friend_async(f)
	if info.is_empty():
		_foot.text = "Could not join - the game may be full or closed."
		Services.sfx("error")
		return
	join_requested.emit(info)
	close()


func _empty(icon: String, title: String, text: String) -> void:
	var box := VBoxContainer.new()
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 8)
	var ic := TextureRect.new()
	ic.texture = load("res://assets/ui/icon_%s.png" % icon)
	ic.custom_minimum_size = Vector2(0, 72)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(ic)
	var t := Label.new()
	t.text = title
	t.theme_type_variation = &"TitleLabel"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var d := Label.new()
	d.text = text
	d.theme_type_variation = &"MutedLabel"
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(520, 0)
	box.add_child(d)
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.custom_minimum_size = Vector2(0, 240)
	center.add_child(box)
	_list.add_child(center)


func _row(title: String, sub: String, online: bool, buttons: Array, seed_text: String) -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = &"CardPanel"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var av := TextureRect.new()
	av.texture = load("res://assets/ui/avatar_%d.png" % (absi(seed_text.hash()) % 5))
	av.custom_minimum_size = Vector2(54, 54)
	av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(av)
	var dot := TextureRect.new()
	dot.texture = load("res://assets/vfx/dot.png")
	dot.custom_minimum_size = Vector2(14, 14)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dot.modulate = Color("47d16c") if online else Color("6a6488")
	h.add_child(dot)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", -2)
	var n := Label.new()
	n.text = title
	n.clip_text = true
	col.add_child(n)
	var s := Label.new()
	s.text = sub
	s.theme_type_variation = &"MutedLabel"
	s.add_theme_font_size_override("font_size", 16)
	s.clip_text = true
	col.add_child(s)
	h.add_child(col)
	for b in buttons:
		var btn := Button.new()
		btn.text = b.text
		btn.theme_type_variation = b.variation
		btn.add_theme_font_size_override("font_size", 18)
		btn.custom_minimum_size = Vector2(110, 48)
		btn.disabled = b.get("disabled", false)
		if b.has("call"):
			btn.pressed.connect(b.call)
		h.add_child(btn)
	p.add_child(h)
	return p
