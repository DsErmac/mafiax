extends Control
## First screen: pick Epic / Guest / Offline. Guest sign-in stays explicit so a slow EOS
## setup cannot hold the first rendered frame; Offline always remains available.

const MAIN_MENU := "res://scenes/menu/MainMenu.tscn"

@onready var _cards: HBoxContainer = %Cards
@onready var _epic: Button = %EpicButton
@onready var _guest: Button = %GuestButton
@onready var _offline: Button = %OfflineButton
@onready var _busy: PanelContainer = %Busy
@onready var _busy_label: Label = %BusyLabel
@onready var _busy_hint: Label = %BusyHint
@onready var _spinner: TextureRect = %Spinner
@onready var _cancel: Button = %CancelButton
@onready var _error_pill: PanelContainer = %ErrorPill
@onready var _error: Label = %Error
@onready var _remember: CheckButton = %Remember
@onready var _logo: Control = %Logo

var _auth: Node
var _t := 0.0


func _ready() -> void:
	Services.music("menu")
	_auth = Services.node("AuthService")
	_remember.button_pressed = _auth.remember
	_remember.toggled.connect(func(on: bool) -> void: _auth.remember = on)
	_epic.pressed.connect(func() -> void: _sign_in("epic"))
	_guest.pressed.connect(func() -> void: _sign_in("guest"))
	_offline.pressed.connect(_play_offline)
	_cancel.pressed.connect(_on_cancel)
	_auth.status.connect(func(t: String) -> void:
		if t != "":
			_busy_label.text = t)
	var has_creds: bool = _auth.has_credentials()
	if not has_creds:
		_epic.disabled = true
		_guest.disabled = true
		_show_error("Online features are off: config/eos_credentials.cfg is missing or incomplete. You can still play offline.")
	_pop_in()
	if has_creds and _auth.signed_in:
		_enter()  # came back here while still signed in
		return
	var saved: int = _auth.saved_method()
	if saved == 3:
		_play_offline()
	elif has_creds and saved == 2:
		_sign_in("persistent")
	# A remembered Guest choice still keeps its device identity, but the player chooses
	# Guest each launch. EOS setup can stall before the first frame on some machines.



func _process(delta: float) -> void:
	_t += delta
	if _busy.visible:
		_spinner.pivot_offset = _spinner.size / 2.0
		_spinner.rotation += delta * 5.0
	_logo.scale = Vector2.ONE * (1.0 + sin(_t * 2.0) * 0.012)


func _pop_in() -> void:
	var i := 0
	for c in _cards.get_children():
		var card := c as Control
		card.modulate.a = 0.0
		var t := create_tween()
		t.tween_interval(0.1 * i + 0.1)
		t.tween_property(card, "modulate:a", 1.0, 0.35)
		i += 1


func _set_busy(on: bool, label: String = "", hint: String = "") -> void:
	_busy.visible = on
	_cards.modulate.a = 0.15 if on else 1.0
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE if on else Control.MOUSE_FILTER_PASS
	for b in [_epic, _guest, _offline]:
		b.disabled = on or (b != _offline and not _auth.has_credentials())
	_busy_label.text = label
	_busy_hint.text = hint
	if on:
		_error_pill.visible = false


func _show_error(text: String) -> void:
	_error.text = text
	_error_pill.visible = text != ""


func _sign_in(kind: String) -> void:
	var hint := ""
	var label := "Signing in..."
	match kind:
		"epic":
			label = "Opening your browser..."
			hint = "Sign in on the Epic Games page, then come back to the game."
		"persistent":
			label = "Signing you in..."
			hint = "Use \"Cancel\" to pick a different account."
		"guest":
			label = "Signing in as a guest..."
	_set_busy(true, label, hint)
	var ok := false
	match kind:
		"epic": ok = await _auth.login_epic_async()
		"persistent": ok = await _auth.login_persistent_async()
		"guest": ok = await _auth.login_guest_async()
	if not is_inside_tree():
		return
	if ok:
		Services.sfx("confirm")
		_busy_label.text = "Welcome, %s!" % _auth.display_name
		_busy_hint.text = ""
		await get_tree().create_timer(0.7).timeout
		_enter()
	else:
		_set_busy(false)
		Services.sfx("error")
		if _auth.last_error != "":
			_show_error(_auth.last_error)


func _on_cancel() -> void:
	_auth.cancel()
	_set_busy(false)


func _play_offline() -> void:
	_auth.play_offline()
	Services.sfx("confirm")
	_enter()


func _enter() -> void:
	Services.go(MAIN_MENU)
