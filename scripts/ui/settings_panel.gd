extends Modal
## Nickname & account, sound, voice chat, display.

const AUTH := "res://scenes/menu/AuthScreen.tscn"

@onready var _name: LineEdit = %NameEdit
@onready var _account: Label = %AccountLabel
@onready var _sign_out: Button = %SignOutButton
@onready var _music: HSlider = %MusicSlider
@onready var _sfx: HSlider = %SfxSlider
@onready var _full: CheckButton = %FullscreenCheck
@onready var _done: Button = %DoneButton
@onready var _voice_status: Label = %VoiceStatus
@onready var _mode: OptionButton = %ModeOption
@onready var _mic_vol: HSlider = %MicVolSlider
@onready var _voice_out: HSlider = %VoiceOutSlider
@onready var _input: OptionButton = %InputOption
@onready var _output: OptionButton = %OutputOption
@onready var _prox: CheckButton = %ProximityCheck

var _devices := {"inputs": [], "outputs": []}


func _after_ready() -> void:
	var gs := Services.settings()
	var auth := Services.node("AuthService")
	var voice := Services.node("VoiceService")
	_name.text = gs.nickname
	_name.editable = auth.method != 2
	_account.text = "Signed in: %s" % auth.method_label() if auth.signed_in else "Not signed in"
	_music.value = gs.music_volume
	_sfx.value = gs.sfx_volume
	_full.button_pressed = gs.fullscreen
	_mode.selected = gs.voice_mode
	_mic_vol.value = gs.mic_volume
	_voice_out.value = gs.voice_out_volume
	_prox.button_pressed = gs.voice_proximity
	_voice_status.text = "Status: " + voice.status_text
	_music.value_changed.connect(func(v: float) -> void:
		gs.music_volume = v
		gs.apply())
	_sfx.value_changed.connect(func(v: float) -> void:
		gs.sfx_volume = v
		gs.apply())
	_sfx.drag_ended.connect(func(_c: bool) -> void: Services.sfx("confirm"))
	_full.toggled.connect(func(on: bool) -> void:
		gs.fullscreen = on
		gs.apply())
	_mode.item_selected.connect(func(i: int) -> void:
		gs.voice_mode = i
		voice.set_mode(i))
	_mic_vol.value_changed.connect(func(v: float) -> void:
		gs.mic_volume = v
		voice.mic_volume = v)
	_voice_out.value_changed.connect(func(v: float) -> void:
		gs.voice_out_volume = v
		voice.out_volume = v)
	_prox.toggled.connect(func(on: bool) -> void:
		gs.voice_proximity = on
		voice.proximity = on)
	_input.item_selected.connect(func(i: int) -> void:
		var id: String = _devices.inputs[i].id
		gs.voice_input_device = id
		voice.set_input_device(id))
	_output.item_selected.connect(func(i: int) -> void:
		var id: String = _devices.outputs[i].id
		gs.voice_output_device = id
		voice.set_output_device(id))
	_name.text_submitted.connect(func(_t: String) -> void: _commit())
	_sign_out.disabled = not auth.signed_in
	_sign_out.pressed.connect(_on_sign_out)
	_done.pressed.connect(close)
	_load_devices()


func _load_devices() -> void:
	var voice := Services.node("VoiceService")
	var gs := Services.settings()
	if voice.state == voice.State.OFF:
		_input.add_item("Voice chat needs an online account")
		_output.add_item("Voice chat needs an online account")
		_input.disabled = true
		_output.disabled = true
		return
	_devices = await voice.list_devices_async()
	for d in _devices.inputs:
		_input.add_item(d.name + ("  (default)" if d.default else ""))
		if d.id == gs.voice_input_device:
			_input.selected = _input.item_count - 1
	for d in _devices.outputs:
		_output.add_item(d.name + ("  (default)" if d.default else ""))
		if d.id == gs.voice_output_device:
			_output.selected = _output.item_count - 1
	if _devices.inputs.is_empty():
		_input.add_item("No microphone found")
		_input.disabled = true
	if _devices.outputs.is_empty():
		_output.add_item("No speakers found")
		_output.disabled = true


func _on_sign_out() -> void:
	_sign_out.disabled = true
	_commit()
	await Services.node("AuthService").logout_async()
	Services.go(AUTH)
	queue_free()


func close() -> void:
	_commit()
	Services.settings().save_settings()
	super.close()


func _commit() -> void:
	if _name.editable:
		Services.settings().set_nickname(_name.text)
		_name.text = Services.settings().nickname
