extends CanvasLayer
## Shown to a Dying player: one final sentence, then it is sealed.

@onready var _box: PanelContainer = $Panel
@onready var _input: LineEdit = $Panel/VBox/Input
@onready var _send: Button = $Panel/VBox/Send
@onready var _note: Label = $Panel/VBox/Note

var _words: LastWords
var _life: LifeTracker
var _left := 0.0
var _beat := 0.0
@onready var _overlay: TextureRect = $Overlay


func _ready() -> void:
	_fix_layer.call_deferred()


func bind(words: LastWords, life: LifeTracker) -> void:
	_words = words
	_life = life
	_send.pressed.connect(_submit)
	_input.text_submitted.connect(func(_t: String) -> void: _submit())
	life.my_state_changed.connect(_on_state)
	words.locked_in.connect(func(t: String) -> void:
		_input.editable = false
		_send.disabled = true
		_note.text = "Your last words are sealed: \"%s\"" % t)
	_box.visible = false


func _process(delta: float) -> void:
	if _overlay.visible:
		_beat -= delta
		_overlay.self_modulate.a = 0.45 + sin(Time.get_ticks_msec() / 150.0) * 0.25
		if _beat <= 0.0:
			_beat = 0.9
			Services.sfx("heartbeat", -4.0)
	if _box.visible and _left > 0.0:
		_left -= delta
		if not _words.submitted:
			_note.text = "You are dying (%d s)! You may say ONE sentence. It cannot be changed." % ceili(_left)


func _on_state(state: LifeState.Id, secs: float) -> void:
	_box.visible = state == LifeState.Id.DYING
	_overlay.visible = state == LifeState.Id.DYING
	if state == LifeState.Id.DYING:
		_left = secs
		_input.editable = true
		_input.clear()
		_send.disabled = false
		_input.grab_focus()
	else:
		_input.release_focus()


func _submit() -> void:
	if _input.editable and _input.text.strip_edges() != "":
		_words.submit(_input.text)


## Godot quirk: a CanvasLayer's `layer` loaded from a nested scene does not always reorder
## the layers until it is assigned again at runtime.
func _fix_layer() -> void:
	var l := layer
	layer = l + 1
	layer = l
