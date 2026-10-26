extends Control
## Lobby: host / join over ENet, a public EOS lobby that carries voice chat and lets people
## find the game, a live roster with voice indicators and friend buttons.

const MAIN_MENU := "res://scenes/menu/MainMenu.tscn"
const TOWN := "res://scenes/town/Town.tscn"
const FRIENDS := preload("res://scenes/ui/FriendsPanel.tscn")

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
@onready var _list: ItemList = %LobbyList
@onready var _members: Label = %MembersLabel
@onready var _friends: Button = %FriendsButton
@onready var _voice_label: Label = %VoiceLabel
@onready var _mic: Button = %MicButton
@onready var _opts_row: HBoxContainer = %OptionsRow
@onready var _min_players: OptionButton = %MinSpin
@onready var _speed: OptionButton = %SpeedOption

var _found: Array = []
var _net: Node
var _auth: Node
var _voice: Node
var _chips: Dictionary = {}  # peer id -> chip


func _ready() -> void:
	_net = Services.node("Net")
	_auth = Services.node("AuthService")
	_voice = Services.node("VoiceService")
	Services.music("menu")
	_tabs.set_tab_title(0, "Direct")
	_tabs.set_tab_title(1, "Online lobbies")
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
	_net.connected.connect(func() -> void: _say("Connected! Waiting for the host to start...", "check"))
	_net.connection_failed.connect(func() -> void:
		_say("Could not connect. Check the address and that the host is online.", "cross")
		Services.sfx("error")
		_refresh())
	_net.roster_changed.connect(_refresh)
	multiplayer.peer_connected.connect(func(_id: int) -> void: _refresh())
	multiplayer.peer_disconnected.connect(func(_id: int) -> void: _refresh())
	_min_players.select(3)
	_speed.select(0)
	_min_players.item_selected.connect(func(_i: int) -> void: _push_options())
	_speed.item_selected.connect(func(_i: int) -> void: _push_options())
	_net.match_options_changed.connect(_refresh)
	_eos_refresh.pressed.connect(_on_eos_refresh)
	_eos_join.pressed.connect(_on_eos_join)
	var auto := Timer.new()
	auto.wait_time = 8.0
	auto.timeout.connect(_auto_refresh)
	add_child(auto)
	auto.start()
	_tabs.tab_changed.connect(func(t: int) -> void:
		if t == 1 and _found.is_empty():
			_on_eos_refresh())
	var eos := Services.node("EosService")
	eos.status_changed.connect(func(t: String) -> void: _say(t, "info"))
	eos.lobby_changed.connect(_refresh_members)
	_voice.state_changed.connect(_refresh_voice)
	_voice.speaking_changed.connect(func(peer: int, on: bool) -> void:
		if _chips.has(peer):
			_chips[peer].set_speaking(on))
	_my_name.text = _auth.display_name if _auth.signed_in else Services.settings().nickname
	_avatar.texture = load("res://assets/ui/avatar_%d.png" % (absi(Services.settings().nickname.hash()) % 10))
	_friends.disabled = false
	_refresh()
	_refresh_members()
	_refresh_voice()
	Services.node("FriendsService").set_activity("In a lobby")
	if not _net.pending_join.is_empty():
		var info: Dictionary = _net.pending_join
		_net.pending_join = {}
		_connect_to.call_deferred(info)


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
	_say("You are hosting! Share your address with friends.", "home")
	_refresh()
	if _auth.is_online():
		await _open_online_room()


## Public EOS lobby: lets people find the game, carries voice, shows up for Epic friends.
func _open_online_room() -> void:
	var eos := Services.node("EosService")
	var ip := _my_address.text.get_slice(":", 0)
	_say("Opening the online room (voice chat)...", "info")
	if await eos.create_lobby_async(ip, _net.DEFAULT_PORT, _net.MAX_PLAYERS, true):
		_voice.announce_room(eos.lobby_id())
		Services.node("FriendsService").set_activity("Hosting a game", eos.lobby_id())
		_say("Hosting! Friends and online players can see your game, voice chat is ready.", "home")
	else:
		_say("Hosting without voice chat - the online room could not be created.", "info")


func _on_join() -> void:
	_connect_to({"addr": _address.text.strip_edges(), "port": _net.DEFAULT_PORT})


func _connect_to(info: Dictionary) -> void:
	var err: Error = _net.join(str(info.addr), int(info.get("port", _net.DEFAULT_PORT)))
	if err == OK:
		_say("Connecting to %s..." % info.addr, "info")
	else:
		_say("Could not join: %s" % error_string(err), "cross")
		Services.sfx("error")
	_refresh()


func _on_offline() -> void:
	_net.close()
	_net.in_game = true
	Services.sfx("start")
	Services.go(TOWN)


func _on_back() -> void:
	Services.node("EosService").leave_async()
	_net.close()
	Services.go(MAIN_MENU)

#endregion

#region Room roster

func _push_options() -> void:
	_net.set_match_options(_min_players.get_selected_id(), [1.0, 2.0, 3.0][_speed.selected])


func _refresh() -> void:
	var online: bool = _net.is_online()
	var hosting := online and multiplayer.is_server()
	var joined := online and not multiplayer.is_server()
	_host.disabled = online
	_join.disabled = online
	_address.editable = not online
	_offline.disabled = online
	_start.visible = hosting
	_opts_row.visible = hosting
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
		_chips[id] = chip
	_count.text = "%d / %d" % [ids.size(), _net.MAX_PLAYERS]
	var o: Dictionary = _net.match_options
	var rules := "Rules: %d+ players, speed x%d." % [o.min_players, int(o.speed)]
	if hosting:
		_hint.text = "You are the host. Press ENTER TOWN when everyone is here. %s" % rules
	elif joined:
		_hint.text = "Waiting for the host to start the game... %s" % rules
	else:
		_hint.text = "Host a game or join a friend to fill the room."


func _refresh_voice() -> void:
	var v: Node = _voice
	_voice_label.text = "Voice: " + v.status_text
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

func _auto_refresh() -> void:
	if _tabs.current_tab == 1 and not _net.is_online() and _auth.is_online() and not _eos_refresh.disabled:
		_on_eos_refresh(true)


func _on_eos_refresh(quiet: bool = false) -> void:
	if not _auth.is_online():
		_say("Sign in as a guest or with Epic to see online games.", "info")
		return
	var eos := Services.node("EosService")
	_eos_refresh.disabled = true
	var all: Array = await eos.search_async()
	_eos_refresh.disabled = false
	_found = all.filter(func(g: HLobby) -> bool: return g.available_slots > 0 and g.lobby_id != eos.lobby_id())
	_list.clear()
	for l in _found:
		var o: HLobbyMember = l.get_owner()
		_list.add_item("%s  (%d/%d)" % [o.display_name if o and o.display_name != "" else "Online game", l.members.size(), l.max_members])
	_eos_join.disabled = _found.is_empty()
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
		return
	_connect_to(target)


func _refresh_members() -> void:
	var l = Services.node("EosService").lobby
	if l == null:
		_members.text = ""
		return
	_members.text = "Online room: %d player(s)" % l.members.size()

#endregion
