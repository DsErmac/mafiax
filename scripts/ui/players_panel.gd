extends CanvasLayer
## Tab: who is in the game. Shows who is talking, lets you silence someone's voice just for
## yourself, and send a friend request. Shows nothing secret (no roles, no life state).

@onready var _box: PanelContainer = $Panel
@onready var _list: VBoxContainer = %List
@onready var _hint: Label = %Hint

var _net: Node
var _voice: Node
var _rows: Dictionary = {}  # peer -> {"speaker": TextureRect}


func _ready() -> void:
	_fix_layer.call_deferred()
	_net = Services.node("Net")
	_voice = Services.node("VoiceService")
	_box.visible = false
	_voice.speaking_changed.connect(func(peer: int, on: bool) -> void:
		if _rows.has(peer):
			_rows[peer].speaker.visible = on)
	_net.roster_changed.connect(func() -> void:
		if _box.visible:
			_rebuild())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("players_list"):
		get_viewport().set_input_as_handled()
		_box.visible = not _box.visible
		Services.sfx("pop")
		if _box.visible:
			_rebuild()


func _rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	_rows.clear()
	var ids: Array = _net.roster.keys()
	if ids.is_empty():
		ids = [multiplayer.get_unique_id()]
	ids.sort()
	var fs := Services.node("FriendsService")
	for id in ids:
		_list.add_child(_row(int(id), fs))
	_hint.text = "Tab to close.  Muting someone only silences them for you."


func _row(id: int, fs: Node) -> Control:
	var me := id == multiplayer.get_unique_id()
	var p := PanelContainer.new()
	p.theme_type_variation = &"CardPanel"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var av := TextureRect.new()
	av.texture = load("res://assets/ui/avatar_%d.png" % (PlayerNames.color_index(id) % 5))
	av.custom_minimum_size = Vector2(40, 40)
	av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(av)
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation", -4)
	h.add_child(identity)
	var n := Label.new()
	n.text = PlayerNames.of(id) + ("  (you)" if me else "")
	n.clip_text = true
	n.add_theme_color_override("font_color", PlayerNames.accent_of(id).lightened(0.32))
	identity.add_child(n)
	var title := PlayerNames.title_of(id)
	if title != "":
		var title_label := Label.new()
		title_label.text = title
		title_label.add_theme_font_size_override("font_size", 12)
		title_label.add_theme_color_override("font_color", PlayerNames.accent_of(id))
		identity.add_child(title_label)
	var sp := TextureRect.new()
	sp.texture = load("res://assets/ui/icon_volume.png")
	sp.custom_minimum_size = Vector2(26, 26)
	sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sp.visible = _voice.speaking.get(id, false)
	h.add_child(sp)
	_rows[id] = {"speaker": sp}
	if not me and _net.puid_of(id) != "":
		var mute := Button.new()
		mute.toggle_mode = true
		mute.button_pressed = _voice.is_peer_muted(id)
		mute.theme_type_variation = &"IconButton"
		mute.custom_minimum_size = Vector2(52, 44)
		mute.icon = load("res://assets/ui/icon_mute.png" if mute.button_pressed else "res://assets/ui/icon_volume.png")
		mute.expand_icon = true
		mute.add_theme_constant_override("icon_max_width", 26)
		mute.tooltip_text = "Silence this player's voice (only for you)"
		mute.toggled.connect(func(on: bool) -> void:
			_voice.set_peer_muted(id, on)
			mute.icon = load("res://assets/ui/icon_mute.png" if on else "res://assets/ui/icon_volume.png"))
		h.add_child(mute)
	var epic: String = _net.epic_of(id)
	if not me and epic != "" and fs.available() and not fs.is_friend(epic):
		var add := Button.new()
		add.text = "+"
		add.theme_type_variation = &"SecondaryButton"
		add.custom_minimum_size = Vector2(48, 44)
		add.add_theme_font_size_override("font_size", 22)
		add.tooltip_text = "Send a friend request"
		add.pressed.connect(func() -> void:
			add.disabled = true
			var ok: bool = await fs.send_request_async(epic)
			add.text = "OK" if ok else "!")
		h.add_child(add)
	p.add_child(h)
	return p


## Godot quirk: a nested scene's CanvasLayer `layer` only reorders after being assigned again.
func _fix_layer() -> void:
	var l := layer
	layer = l + 1
	layer = l
