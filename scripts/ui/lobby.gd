extends Control
## Lobby: direct ENet rooms and relay-capable EOS P2P rooms.

const MAIN_MENU := "res://scenes/menu/MainMenu.tscn"
const MODE_SELECT := "res://scenes/menu/ModeSelect.tscn"
const TOWN := "res://scenes/town/Town.tscn"
const FRIENDS := preload("res://scenes/ui/FriendsPanel.tscn")
const BACK_ICON := preload("res://assets/ui/icon_exit.png")

@export var chip_scene: PackedScene

@onready var _back: Button = %BackButton
@onready var _my_name: Label = %MyName
@onready var _avatar: TextureRect = %Avatar
@onready var _count: Label = %CountLabel
@onready var _roster: VBoxContainer = %Roster
@onready var _hint: Label = %RoomHint
@onready var _start: Button = %StartButton
@onready var _tabs: TabContainer = %Tabs
@onready var _my_address: LineEdit = %MyAddress
@onready var _copy: Button = %CopyButton
@onready var _host: Button = %HostButton
@onready var _address: LineEdit = %AddressEdit
@onready var _join: Button = %JoinButton
@onready var _offline: Button = %OfflineButton
@onready var _status: Label = %StatusLabel
@onready var _eos_refresh: Button = %EosRefreshButton
@onready var _eos_join: Button = %EosJoinButton
@onready var _eos_create: Button = %EosCreateButton
@onready var _room_name: LineEdit = %RoomNameEdit
@onready var _list: ItemList = %LobbyList
@onready var _members: Label = %MembersLabel
@onready var _friends: Button = %FriendsButton
@onready var _voice_label: Label = %VoiceLabel
@onready var _mic: Button = %MicButton
@onready var _opts_row: GridContainer = %OptionsRow
@onready var _min_players: OptionButton = %MinSpin
@onready var _speed: OptionButton = %SpeedOption
@onready var _room_title: Label = $Margin/VBox/Main/RoomCard/VBox/Header/Title

var _found: Array = []
var _net: Node
var _auth: Node
var _voice: Node
var _chips: Dictionary = {}  # peer id -> chip
var _ready_btn: Button
var _doctor_check: CheckBox
var _jester_check: CheckBox
var _mapper: PortMapper
var _leaving := false
var _hosting_setup := false
var _quick_mode := false
var _quick_searching := false
var _quick_connected := false
var _quick_failed := false
var _quick_starting := false
var _quick_state := "Searching for an open case..."
var _quick_retry: Button


func _exit_tree() -> void:
	_leaving = true


func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_net = Services.node("Net")
	_quick_mode = _net.quick_match_requested
	_net.quick_match_requested = false
	_auth = Services.node("AuthService")
	_voice = Services.node("VoiceService")
	Services.music("menu")
	_make_direct_scroll()
	_tabs.set_tab_title(0, "Direct / LAN")
	_tabs.set_tab_title(1, "Online lobbies")
	_room_name.text = "%s's Room" % Services.settings().nickname
	_room_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_my_address.text = "%s:%d" % [_guess_local_ip(), _net.DEFAULT_PORT]
	_back.pressed.connect(_on_back)
	_host.pressed.connect(_on_host)
	_join.pressed.connect(_on_join)
	_start.pressed.connect(func() -> void:
		Services.sfx("start")
		_net.start_match())
	_offline.pressed.connect(_on_offline)
	_copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_my_address.text)
		_say("Address copied to the clipboard.", "check"))
	_friends.pressed.connect(func() -> void:
		var m := FRIENDS.instantiate()
		m.join_requested.connect(_connect_to)
		add_child(m))
	_mic.pressed.connect(func() -> void: _voice.toggle_mute())
	_net.connected.connect(func() -> void:
		_quick_connected = true
		_say("Connected! Waiting for the crew to assemble..." if _quick_mode else "Connected! Waiting for the host to start...", "check"))
	_net.connection_failed.connect(func() -> void:
		_quick_failed = true
		var online_room: bool = Services.node("EosService").in_lobby()
		Services.node("EosService").leave_async()
		_say("Epic P2P could not reach the host. Check both games are updated and retry." if online_room else "Could not connect. Check the address and that the host is online.", "cross")
		Services.sfx("error")
		_refresh())
	_net.roster_changed.connect(_refresh)
	_net.ready_changed.connect(_refresh)
	_net.roster_changed.connect(_maybe_quick_start)
	_net.ready_changed.connect(_maybe_quick_start)
	_ready_btn = Button.new()
	_ready_btn.custom_minimum_size = Vector2(0, 64)
	_ready_btn.theme_type_variation = &"SuccessButton"
	_ready_btn.pressed.connect(func() -> void: _net.set_ready(not _net.ready_peers.has(multiplayer.get_unique_id())))
	_start.get_parent().add_child(_ready_btn)
	_start.get_parent().move_child(_ready_btn, _start.get_index())
	_quick_retry = Button.new()
	_quick_retry.text = "RETRY MATCHMAKING"
	_quick_retry.theme_type_variation = &"DangerButton"
	_quick_retry.custom_minimum_size.y = 56.0
	_quick_retry.visible = false
	_quick_retry.pressed.connect(_quick_match)
	_start.get_parent().add_child(_quick_retry)
	_start.get_parent().move_child(_quick_retry, _start.get_index())
	multiplayer.peer_connected.connect(func(_id: int) -> void: _refresh())
	multiplayer.peer_disconnected.connect(func(_id: int) -> void: _refresh())
	_doctor_check = _role_check("Doctor")
	_jester_check = _role_check("Jester")
	_min_players.select(3)
	_speed.select(0)
	_min_players.item_selected.connect(func(_i: int) -> void: _push_options())
	_speed.item_selected.connect(func(_i: int) -> void: _push_options())
	_net.match_options_changed.connect(_refresh)
	_eos_refresh.pressed.connect(_on_eos_refresh)
	_eos_join.pressed.connect(_on_eos_join)
	_eos_create.pressed.connect(_on_eos_host)
	var auto := Timer.new()
	auto.wait_time = 8.0
	auto.timeout.connect(_auto_refresh)
	add_child(auto)
	auto.start()
	_tabs.tab_changed.connect(func(t: int) -> void:
		if t == 1 and _found.is_empty() and not _quick_mode:
			_on_eos_refresh())
	if _net.open_online_tab:
		_net.open_online_tab = false
		_tabs.current_tab = 1
	var eos := Services.node("EosService")
	eos.status_changed.connect(func(t: String) -> void: _say(t, "info"))
	eos.lobby_changed.connect(_refresh_members)
	_voice.state_changed.connect(_refresh_voice)
	_voice.speaking_changed.connect(func(peer: int, on: bool) -> void:
		if _chips.has(peer):
			_chips[peer].set_speaking(on))
	_my_name.text = _auth.display_name if _auth.signed_in else Services.settings().nickname
	var gs := Services.settings()
	_avatar.texture = load("res://assets/ui/avatar_%d.png" % ((gs.look_index if gs.look_index >= 0 else absi(gs.nickname.hash())) % 5))
	_friends.disabled = false
	_refresh()
	_refresh_members()
	_refresh_voice()
	_layout()
	Services.node("FriendsService").set_activity("In a lobby")
	if not _net.pending_join.is_empty():
		var info: Dictionary = _net.pending_join
		_net.pending_join = {}
		_connect_to.call_deferred(info)
	elif _quick_mode:
		_quick_match.call_deferred()


func _make_direct_scroll() -> void:
	var tab := _tabs.get_child(0) as VBoxContainer
	var scroll := ScrollContainer.new()
	scroll.name = "DirectScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var content := VBoxContainer.new()
	content.name = "Content"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	tab.add_child(scroll)
	scroll.add_child(content)
	for child in tab.get_children():
		if child != scroll:
			child.reparent(content)


func _layout() -> void:
	if not is_inside_tree():
		return
	var compact := get_viewport().get_visible_rect().size.x < 900.0
	var margin := $Margin as MarginContainer
	var room := $Margin/VBox/Main/RoomCard as PanelContainer
	var main := $Margin/VBox/Main as HBoxContainer
	var tabs := %Tabs as TabContainer
	var top := $Margin/VBox/Top as HBoxContainer
	var back := %BackButton as Button
	var friends := %FriendsButton as Button
	var profile := $Margin/VBox/Top/Profile as PanelContainer
	var title := $Margin/VBox/Top/Title as Label
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 14 if compact else 40)
	margin.add_theme_constant_override("margin_top", 12 if compact else 22)
	margin.add_theme_constant_override("margin_bottom", 12 if compact else 22)
	back.custom_minimum_size.x = 96.0 if compact else 150.0
	back.icon = null if compact else BACK_ICON
	friends.custom_minimum_size.x = 108.0 if compact else 170.0
	profile.visible = not compact
	title.visible = not compact
	top.add_theme_constant_override("separation", 8 if compact else 0)
	tabs.custom_minimum_size.x = 0.0 if compact else 620.0
	_opts_row.columns = 2 if compact else 6
	if compact:
		main.alignment = BoxContainer.ALIGNMENT_BEGIN
		tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var in_room: bool = _quick_mode or (_net != null and _net.is_online())
		room.visible = in_room
		tabs.visible = not in_room
	else:
		room.visible = _quick_mode or (_net != null and _net.is_online())
		tabs.visible = not _quick_mode
		tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL if room.visible else Control.SIZE_SHRINK_END
		main.alignment = BoxContainer.ALIGNMENT_BEGIN if room.visible else BoxContainer.ALIGNMENT_END
	if _voice:
		_refresh_voice()


func _say(text: String, icon: String = "info") -> void:
	_status.text = text
	var rect := _status.get_parent().get_child(0) as TextureRect
	rect.texture = load("res://assets/ui/icon_%s.png" % icon)


#region Hosting and joining

func _on_host() -> void:
	var err: Error = _net.host()
	if err != OK:
		_say("Could not host: %s" % error_string(err), "cross")
		Services.sfx("error")
		_refresh()
		return
	Services.sfx("confirm")
	_say("You are hosting! Asking your router to open the port...", "home")
	_hosting_setup = true
	_refresh()
	_mapper = PortMapper.new()
	_net.add_child(_mapper)
	_net.port_mapper = _mapper
	_mapper.map_port(_net.DEFAULT_PORT)
	var res: Array = await _mapper.finished
	if _leaving or not _net.is_online() or not multiplayer.is_server():
		return
	if res[0] and res[1] != "":
		_my_address.text = "%s:%d" % [res[1], _net.DEFAULT_PORT]
		_say("Port opened automatically. Share this public address with friends anywhere.", "check")
	else:
		_say("%s Share the LAN address, or use a VPN / manual port-forward (see docs)." % res[2], "info")
	_hosting_setup = false
	_refresh()


## Public EOS room: P2P gameplay uses EOS relay when direct connectivity fails.
func _on_eos_host() -> bool:
	if not _auth.is_online() or _net.is_online():
		_say("Sign in as a guest or with Epic to host online.", "info")
		return false
	_hosting_setup = true
	_eos_create.disabled = true
	var err: int = _net.host_eos()
	if err != OK:
		_hosting_setup = false
		_say("Could not host online: %s" % error_string(err), "cross")
		_refresh()
		return false
	if _quick_mode:
		_min_players.select(0)
		_net.set_match_options(3, 1.0)
	_refresh()
	var eos := Services.node("EosService")
	var room_name: String = eos.clean_room_name(_room_name.text)
	_room_name.text = room_name
	_say("Opening %s on Epic Online Services..." % room_name, "info")
	var created: bool = await eos.create_lobby_async("", 0, _net.MAX_PLAYERS, true, room_name, eos.TRANSPORT_P2P)
	if _leaving or not _net.is_online() or not multiplayer.is_server():
		if created:
			eos.leave_async()
		return false
	if created:
		_voice.announce_room(eos.lobby_id())
		Services.node("FriendsService").set_activity("Hosting a game", eos.lobby_id())
		_say("%s is online. Friends can join across regions." % room_name, "home")
	else:
		_net.close()
		_say("Could not publish the online room. Try again.", "cross")
	_hosting_setup = false
	_refresh()
	return created


func _on_join() -> void:
	_connect_to({"addr": _address.text.strip_edges(), "port": _net.DEFAULT_PORT})


func _connect_to(info: Dictionary) -> bool:
	var through_eos := str(info.get("transport", "")) == "eos_p2p"
	var err: int = _net.join_eos(str(info.get("host_puid", ""))) if through_eos else _net.join(str(info.get("addr", "")), int(info.get("port", _net.DEFAULT_PORT)))
	if err == OK:
		_say("Connecting through Epic Online Services..." if through_eos else "Connecting to %s..." % info.addr, "info")
	else:
		_quick_failed = true
		Services.node("EosService").leave_async()
		_say("Could not join: %s" % error_string(err), "cross")
		Services.sfx("error")
	_refresh()
	return err == OK


func _on_offline() -> void:
	_net.close()
	_net.in_game = true
	Services.sfx("start")
	Services.go(TOWN)


func _on_back() -> void:
	_leaving = true
	_net.close()
	Services.node("EosService").leave_async()
	Services.go(MODE_SELECT if _quick_mode else MAIN_MENU)

#endregion

#region Room roster

## Role picker: extra roles the host can switch on, shown next to the other match rules.
func _role_check(text: String) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.tooltip_text = "Adds the %s to the match." % text
	c.toggled.connect(func(_on: bool) -> void: _push_options())
	_opts_row.add_child(c)
	return c


func _push_options() -> void:
	_net.set_match_options(_min_players.get_selected_id(), [1.0, 2.0, 3.0][_speed.selected], _doctor_check.button_pressed, _jester_check.button_pressed)


func _refresh() -> void:
	if not is_inside_tree():
		return
	var online: bool = _net.is_online()
	var hosting := online and multiplayer.is_server()
	var joined := online and not multiplayer.is_server()
	_host.disabled = online
	_join.disabled = online
	_address.editable = not online
	_offline.disabled = online
	_start.visible = hosting and not _quick_mode
	_ready_btn.visible = joined and not _quick_mode
	var waiting: Array = _net.not_ready_names() if hosting else []
	_start.disabled = not waiting.is_empty() or _hosting_setup
	_eos_create.disabled = online or not _auth.is_online() or _hosting_setup
	_room_name.editable = not online
	_eos_refresh.disabled = online or not _auth.is_online()
	_eos_join.disabled = online or _found.is_empty()
	_ready_btn.text = "NOT READY" if _net.ready_peers.has(multiplayer.get_unique_id()) else "READY!"
	_opts_row.visible = hosting and not _quick_mode
	for c in _roster.get_children():
		c.queue_free()
	_chips.clear()
	var ids: Array = _net.roster.keys()
	ids.sort()
	for id in ids:
		var chip := chip_scene.instantiate()
		_roster.add_child(chip)
		chip.setup(id, _net.roster[id], id == 1, id == multiplayer.get_unique_id())
		if id != multiplayer.get_unique_id():
			chip.offer_friend(_net.epic_of(id))
		if id != 1:
			chip.show_ready(_net.ready_peers.has(id))
		if hosting and id != multiplayer.get_unique_id():
			chip.offer_moderation(
				func() -> void: _net.kick(id),
				func() -> void: _net.kick(id, true))
		_chips[id] = chip
	_count.text = "%d / %d" % [ids.size(), _net.MAX_PLAYERS]
	var o: Dictionary = _net.match_options
	var rules := "Rules: %d+ players, speed x%d%s%s." % [o.min_players, int(o.speed), ", Doctor" if o.get("doctor", false) else "", ", Jester" if o.get("jester", false) else ""]
	if hosting and not waiting.is_empty():
		_hint.text = "Waiting for: %s. %s" % [", ".join(waiting), rules]
	elif hosting:
		_hint.text = "Everyone is ready! Press ENTER TOWN. %s" % rules
	elif joined:
		_hint.text = "Press READY! so the host knows you are here. %s" % rules
	elif _quick_mode:
		_hint.text = _quick_state
	else:
		_hint.text = "Host a game or join a friend to fill the room."
	if _quick_mode and not online:
		_room_title.text = "FINDING A MATCH"
	_layout()


func _refresh_voice() -> void:
	if not is_inside_tree():
		return
	var v: Node = _voice
	_voice_label.tooltip_text = "Voice: " + v.status_text
	_voice_label.text = ("Voice connected" if v.state == v.State.ACTIVE else "Voice unavailable") if get_viewport().get_visible_rect().size.x < 900.0 else _voice_label.tooltip_text
	_mic.visible = v.state == v.State.ACTIVE
	_mic.text = "Mic OFF" if v.muted else "Mic ON"
	_mic.theme_type_variation = &"DangerButton" if v.muted else &"IconButton"


func _guess_local_ip() -> String:
	var fallback := "127.0.0.1"
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			if a.begins_with("192.168.") or a.begins_with("10."):
				return a
			fallback = a
	return fallback

#endregion

#region Online lobbies list

## Automatic Play route: use an existing relay room, then publish our own if none
## can be joined. Manual Rooms still keeps its browser and host controls.
func _quick_match() -> void:
	if _quick_searching or _leaving or _net.is_online():
		return
	_quick_searching = true
	_quick_retry.hide()
	_quick_state = "Signing in to find a match..."
	_say(_quick_state, "search")
	_refresh()
	var eos := Services.node("EosService")
	if not await eos.setup_and_login_async(Services.settings().nickname):
		_quick_fail("Online sign-in failed. Check your connection and try again.")
		return
	if _leaving:
		_quick_searching = false
		return
	_quick_state = "Searching for an open case..."
	_say(_quick_state, "search")
	_refresh()
	# EOS search results can lag a newly published room by several seconds.
	# Keep checking before assuming the city is empty; a failed P2P join also retries.
	for attempt in 4:
		var all: Array = await eos.search_async()
		if OS.get_environment("TEST_QUICK_TRACE") == "1":
			print("TRACE quick search attempt=%d rooms=%d" % [attempt, all.size()])
		if _leaving:
			_quick_searching = false
			return
		var candidates: Array = all.filter(func(g: HLobby) -> bool:
			return g.available_slots > 0 and g.lobby_id != eos.lobby_id() and eos.transport_of(g) == eos.TRANSPORT_P2P and eos.is_match_open(g))
		candidates.shuffle()
		if OS.get_environment("TEST_QUICK_TRACE") == "1":
			print("TRACE quick candidates=%d" % candidates.size())
		for room in candidates:
			if _leaving:
				_quick_searching = false
				return
			_quick_state = "Joining %s..." % eos.room_name_of(room)
			_say(_quick_state, "search")
			_refresh()
			var target: Dictionary = await eos.join_async(room)
			if OS.get_environment("TEST_QUICK_TRACE") == "1":
				print("TRACE quick EOS join=%s id=%s" % [not target.is_empty(), room.lobby_id])
			if target.is_empty():
				continue
			_quick_connected = false
			_quick_failed = false
			if not _connect_to(target):
				if OS.get_environment("TEST_QUICK_TRACE") == "1":
					print("TRACE quick P2P create failed")
				await eos.leave_async()
				continue
			var elapsed := 0.0
			while not _quick_connected and not _quick_failed and elapsed < 15.0 and not _leaving:
				await get_tree().create_timer(0.25).timeout
				elapsed += 0.25
			if _quick_connected:
				if OS.get_environment("TEST_QUICK_TRACE") == "1":
					print("TRACE quick P2P connected")
				_quick_searching = false
				_quick_state = "Match found. Waiting for the crew..."
				_refresh()
				return
			_net.close()
			if OS.get_environment("TEST_QUICK_TRACE") == "1":
				print("TRACE quick P2P timeout failed=%s elapsed=%.2f" % [_quick_failed, elapsed])
			await eos.leave_async()
		if attempt < 3:
			_quick_state = "Checking for more open cases..."
			_say(_quick_state, "search")
			await get_tree().create_timer(1.5).timeout
	if _leaving:
		_quick_searching = false
		return
	_quick_state = "No open match. Opening a new case..."
	_say(_quick_state, "home")
	_refresh()
	_room_name.text = "Open Case · %s" % Services.settings().nickname
	var hosted: bool = await _on_eos_host()
	_quick_searching = false
	if _leaving:
		return
	if hosted:
		_quick_state = "Case open. Waiting for two more players..."
		_say(_quick_state, "check")
		_maybe_quick_start()
	else:
		_quick_fail("Could not open a match. Check your connection and retry.")
	_refresh()


func _quick_fail(message: String) -> void:
	_quick_searching = false
	_quick_state = message
	_quick_retry.show()
	_say(message, "cross")
	_refresh()


func _maybe_quick_start() -> void:
	if not is_inside_tree() or not _quick_mode or _leaving or _hosting_setup or _quick_starting or not _net.is_online():
		return
	if multiplayer.is_server():
		var required := int(_net.match_options.get("min_players", 3))
		if _net.roster.size() >= required and _net.not_ready_names().is_empty():
			_quick_starting = true
			_net.start_match.call_deferred()
	elif _net.roster.has(multiplayer.get_unique_id()) and not _net.ready_peers.has(multiplayer.get_unique_id()):
		_net.set_ready(true)


func _auto_refresh() -> void:
	if not _quick_mode and _tabs.current_tab == 1 and not _net.is_online() and _auth.is_online() and not _eos_refresh.disabled:
		_on_eos_refresh(true)


func _on_eos_refresh(quiet: bool = false) -> void:
	if not _auth.is_online():
		_say("Sign in as a guest or with Epic to see online games.", "info")
		return
	var eos := Services.node("EosService")
	_eos_refresh.disabled = true
	var all: Array = await eos.search_async()
	_eos_refresh.disabled = false
	_found = all.filter(func(g: HLobby) -> bool: return g.available_slots > 0 and g.lobby_id != eos.lobby_id() and eos.transport_of(g) == eos.TRANSPORT_P2P and eos.is_match_open(g))
	_list.clear()
	for l in _found:
		_list.add_item("%s  (%d/%d)" % [eos.room_name_of(l), l.members.size(), l.max_members])
	_eos_join.disabled = _found.is_empty() or _net.is_online()
	if not quiet:
		_say("Found %d online games." % _found.size() if not _found.is_empty() else "No online games right now - host one!", "search")


func _on_eos_join() -> void:
	var sel := _list.get_selected_items()
	if sel.is_empty():
		_say("Pick a game from the list first.", "info")
		return
	var eos := Services.node("EosService")
	var target: Dictionary = await eos.join_async(_found[sel[0]])
	if target.is_empty():
		_say("Could not join this online room. It may be full or closed; refresh and retry.", "cross")
		return
	_connect_to(target)


func _refresh_members() -> void:
	if not is_inside_tree():
		return
	var l = Services.node("EosService").lobby
	if l == null:
		_members.text = ""
		_room_title.text = "Room"
		return
	_members.text = "Online room: %d player(s)" % l.members.size()
	_room_title.text = Services.node("EosService").room_name_of(l)

#endregion
