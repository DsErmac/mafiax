extends Control
## Main menu: logo, big buttons, account card, animated backdrop.

const LOBBY := "res://scenes/lobby/Lobby.tscn"
const AUTH := "res://scenes/menu/AuthScreen.tscn"
const SETTINGS := preload("res://scenes/ui/SettingsPanel.tscn")
const HOW_TO := preload("res://scenes/ui/HowToPlay.tscn")
const FRIENDS := preload("res://scenes/ui/FriendsPanel.tscn")
const ACHIEVEMENTS := preload("res://scenes/ui/AchievementsPanel.tscn")
const METHOD_COLORS := {1: Color("7fd0ff"), 2: Color("ffd54a"), 3: Color("b8b0f0")}

@onready var _play: Button = %PlayButton
@onready var _friends: Button = %FriendsButton
@onready var _ach: Button = %AchievementsButton
@onready var _how: Button = %HowButton
@onready var _settings: Button = %SettingsButton
@onready var _quit: Button = %QuitButton
@onready var _logo: Control = %Logo
@onready var _buttons: VBoxContainer = %Buttons
@onready var _name: LineEdit = %NameEdit
@onready var _avatar: TextureRect = %Avatar
@onready var _method: Label = %MethodLabel
@onready var _sign_out: Button = %SignOutButton
@onready var _notice: PanelContainer = %Notice
@onready var _notice_label: Label = %NoticeLabel
@onready var _stage: Node2D = %Stage

var _t := 0.0
var _friend_badge: Label
var _ach_badge: Label
var _auth: Node


func _ready() -> void:
	Services.music("menu")
	_auth = Services.node("AuthService")
	Services.node("FriendsService").set_activity("In the main menu")
	_play.pressed.connect(func() -> void:
		Services.sfx("start")
		Services.go(LOBBY))
	_friends.pressed.connect(func() -> void: _open(FRIENDS))
	_ach.pressed.connect(func() -> void: _open(ACHIEVEMENTS))
	_how.pressed.connect(func() -> void: _open(HOW_TO))
	_settings.pressed.connect(func() -> void: _open(SETTINGS))
	_quit.pressed.connect(func() -> void: get_tree().quit())
	_sign_out.pressed.connect(_on_sign_out)
	_setup_account_card()
	_friend_badge = _make_badge(_friends)
	_ach_badge = _make_badge(_ach)
	var fs := Services.node("FriendsService")
	fs.friends_changed.connect(_update_badges)
	Services.node("AchievementService").progress_changed.connect(_update_badges)
	_update_badges()
	var reason: String = Services.node("Net").disconnect_reason
	_notice.visible = reason != ""
	_notice_label.text = reason
	Services.node("Net").disconnect_reason = ""
	_build_stage()
	_intro()
	_play.grab_focus()


func _process(delta: float) -> void:
	_t += delta
	_logo.rotation = sin(_t * 1.2) * 0.012
	_logo.scale = Vector2.ONE * (1.0 + sin(_t * 2.0) * 0.012)
	var i := 0
	for c in _stage.get_children():
		var s := c as Sprite2D
		s.position.y = s.get_meta("base_y") - absf(sin(_t * 3.0 + i * 1.3)) * 14.0
		s.frame = 1 if sin(_t * 3.0 + i * 1.3) > 0 else 0
		i += 1


func _open(scene: PackedScene) -> void:
	var m := scene.instantiate()
	add_child(m)
	if m.has_signal("join_requested"):
		m.join_requested.connect(_on_join_requested)


## A friend's game was found through the friends list: go to the lobby and connect.
func _on_join_requested(info: Dictionary) -> void:
	Services.node("Net").pending_join = info
	Services.go(LOBBY)


func _setup_account_card() -> void:
	var gs := Services.settings()
	_name.text = gs.nickname
	var m: int = _auth.method
	_method.text = _auth.method_label().to_upper() if m != 0 else "NOT SIGNED IN"
	_method.add_theme_color_override("font_color", METHOD_COLORS.get(m, Color.WHITE))
	if m == 2:
		_name.editable = false  # Epic name is the in-game name
		_name.tooltip_text = "Your Epic Games name"
	else:
		_name.text_submitted.connect(func(_t: String) -> void: _commit_name())
		_name.focus_exited.connect(_commit_name)
	_update_avatar()


func _commit_name() -> void:
	var gs := Services.settings()
	gs.set_nickname(_name.text)
	_name.text = gs.nickname
	_update_avatar()


func _update_avatar() -> void:
	_avatar.texture = load("res://assets/ui/avatar_%d.png" % (absi(Services.settings().nickname.hash()) % 10))


func _on_sign_out() -> void:
	_sign_out.disabled = true
	await _auth.logout_async()
	Services.go(AUTH)


## Small red bubbles on the Friends / Trophies buttons.
func _make_badge(b: Button) -> Label:
	var p := PanelContainer.new()
	p.theme_type_variation = &"HeaderPanel"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	p.offset_left = -40.0
	p.offset_top = -12.0
	p.offset_right = 8.0
	p.offset_bottom = 20.0
	var l := Label.new()
	l.theme_type_variation = &"DarkLabel"
	l.add_theme_font_size_override("font_size", 17)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.visible = false
	b.add_child(p)
	return l


func _update_badges() -> void:
	var fs := Services.node("FriendsService")
	var pending: int = fs.pending_requests().size()
	var online: int = fs.online_count()
	var n := pending if pending > 0 else online
	_friend_badge.text = str(n)
	_friend_badge.get_parent().visible = n > 0
	var ach := Services.node("AchievementService")
	_ach_badge.text = "%d/%d" % [ach.unlocked_count(), AchievementDefs.ALL.size()]
	_ach_badge.get_parent().visible = true


func _build_stage() -> void:
	var order := [0, 3, 6, 1, 8]
	for k in order.size():
		var s := Sprite2D.new()
		s.texture = load("res://assets/sprites/char_%d.png" % order[k])
		s.hframes = 4
		s.scale = Vector2(3.0, 3.0)
		s.position = Vector2(k * 105.0, 0)
		s.set_meta("base_y", 0.0)
		_stage.add_child(s)


func _intro() -> void:
	var i := 0
	for b in _buttons.get_children():
		var c := b as Control
		c.modulate.a = 0.0
		var t := create_tween()
		t.tween_interval(0.12 * i + 0.1)
		t.tween_property(c, "modulate:a", 1.0, 0.3)
		i += 1
	_logo.modulate.a = 0.0
	_logo.pivot_offset = _logo.size / 2.0
	create_tween().tween_property(_logo, "modulate:a", 1.0, 0.5)
