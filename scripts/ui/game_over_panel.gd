extends CanvasLayer
## End-of-match summary: VICTORY / DEFEAT, everybody's real role, play again / leave.

const MAIN_MENU := "res://scenes/menu/MainMenu.tscn"
const COLORS := {
	Roles.Id.CITIZEN: Color("7fd0ff"),
	Roles.Id.MAFIA: Color("ff6b7b"),
	Roles.Id.DETECTIVE: Color("ffd36b"),
}

@onready var _box: Control = $Root
@onready var _card: PanelContainer = $Root/Center/Card
@onready var _title: Label = %Title
@onready var _sub: Label = %Sub
@onready var _rows: VBoxContainer = %Rows
@onready var _again: Button = %PlayAgain
@onready var _leave: Button = %LeaveButton
@onready var _confetti: CPUParticles2D = %Confetti


func _ready() -> void:
	_fix_layer.call_deferred()


func bind(judge: WinJudge, controller: MatchController, director: RoleDirector = null) -> void:
	_box.visible = false
	_again.visible = multiplayer.is_server()
	_again.pressed.connect(func() -> void: Services.node("Net").start_match())
	_leave.pressed.connect(func() -> void:
		Services.node("Net").close()
		Services.go(MAIN_MENU))
	judge.game_over.connect(func(w: WinRules.Winner, roles: Dictionary) -> void: _on_game_over(w, roles, director))


func _on_game_over(winner: WinRules.Winner, roles: Dictionary, director: RoleDirector) -> void:
	var me: Roles.Id = roles.get(multiplayer.get_unique_id(), Roles.Id.UNKNOWN)
	var won := false
	if winner == WinRules.Winner.TOWN:
		won = me != Roles.Id.MAFIA and me != Roles.Id.UNKNOWN
	elif winner == WinRules.Winner.MAFIA:
		won = me == Roles.Id.MAFIA
	if winner == WinRules.Winner.NONE:
		_title.text = "MATCH ENDED"
		_title.add_theme_color_override("font_color", Color("b8b0f0"))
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
	var ids := roles.keys()
	ids.sort_custom(func(a, b) -> bool: return roles[a] > roles[b] if roles[a] != roles[b] else a < b)
	for id in ids:
		_rows.add_child(_row(int(id), roles[id] as Roles.Id))
	await get_tree().create_timer(1.6).timeout
	_box.visible = true
	_box.modulate.a = 0.0
	_card.pivot_offset = _card.size / 2.0
	_card.scale = Vector2(0.7, 0.7)
	var t := create_tween().set_parallel(true)
	t.tween_property(_box, "modulate:a", 1.0, 0.3)
	t.tween_property(_card, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if winner != WinRules.Winner.NONE:
		Services.sfx("win" if won or me == Roles.Id.UNKNOWN else "lose")
	if won:
		_confetti.position = Vector2(get_viewport().get_visible_rect().size.x / 2.0, -20.0)
		_confetti.emitting = true


func _row(id: int, role: Roles.Id) -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = &"CardPanel"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var av := TextureRect.new()
	av.texture = load("res://assets/ui/avatar_%d.png" % PlayerNames.color_index(id))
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
