extends Node
## Autoload "Audio": sound effects, crossfaded music, and automatic button sounds.

const SFX_DIR := "res://assets/audio/sfx_%s.wav"
const MUSIC_DIR := "res://assets/audio/music_%s.wav"
const CAPTIONS := {
	"knock": "[Knocking]", "door": "[Door opens]", "attack": "[Attack]",
	"gunshot": "[Gunshot]", "gavel": "[Gavel strikes]", "bell": "[Bell rings]",
	"night": "[Night falls]", "heartbeat": "[Heartbeat]", "drop": "[Trapdoor opens]",
	"ghost": "[Ghostly sound]", "vote": "[Vote cast]",
}

var _cache: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _music: Array[AudioStreamPlayer] = []
var _current_music := ""
var _music_slot := 0
var _music_tween: Tween
var _caption_card: PanelContainer
var _caption_label: Label
var _caption_timer: Timer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var i := AudioServer.get_bus_count() - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_players.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "Music"
		m.volume_db = -80.0
		add_child(m)
		_music.append(m)
	var gs := get_node_or_null("/root/GameSettings")
	if gs:
		gs.changed.connect(_apply_volumes)
	_apply_volumes()
	_build_caption_ui()
	get_tree().node_added.connect(_on_node_added)


func _apply_volumes() -> void:
	var gs := get_node_or_null("/root/GameSettings")
	var mv: float = gs.music_volume if gs else 0.7
	var sv: float = gs.sfx_volume if gs else 0.9
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(mv, 0.0001)) - 4.0)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), mv <= 0.001)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(sv, 0.0001)))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), sv <= 0.001)
	if _caption_card and gs and not gs.sound_captions:
		_caption_card.hide()


func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


func play(sound: String, volume_db: float = 0.0, pitch_variance: float = 0.0) -> void:
	_show_caption(sound)
	if _sfx_players.is_empty():
		return  # not initialised yet (e.g. headless test scripts)
	var s := _stream(SFX_DIR % sound)
	if s == null:
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = s
			p.volume_db = volume_db
			p.pitch_scale = 1.0 + randf_range(-pitch_variance, pitch_variance)
			p.play()
			return
	# all busy: steal the first
	_sfx_players[0].stream = s
	_sfx_players[0].play()


func _build_caption_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "SoundCaptions"
	layer.layer = 88
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var canvas := Control.new()
	canvas.name = "Canvas"
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(canvas)
	_caption_card = PanelContainer.new()
	_caption_card.name = "CaptionCard"
	_caption_card.theme_type_variation = &"ToastPanel"
	_caption_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_caption_card)
	_caption_label = Label.new()
	_caption_label.name = "CaptionText"
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption_label.theme_type_variation = &"MutedLabel"
	_caption_label.add_theme_font_size_override("font_size", 18)
	_caption_card.add_child(_caption_label)
	_caption_card.hide()
	_caption_timer = Timer.new()
	_caption_timer.one_shot = true
	_caption_timer.timeout.connect(func() -> void: _caption_card.hide())
	add_child(_caption_timer)
	get_viewport().size_changed.connect(_layout_caption)
	_layout_caption.call_deferred()


func _layout_caption() -> void:
	if _caption_card == null:
		return
	var view := get_viewport().get_visible_rect().size
	var width := minf(310.0, view.x - 28.0)
	_caption_card.position = Vector2((view.x - width) / 2.0, view.y * 0.64 if view.x < 600.0 else view.y - 130.0)
	_caption_card.size = Vector2(width, 52.0)


func _show_caption(sound: String) -> void:
	var gs := get_node_or_null("/root/GameSettings")
	if _caption_card == null or gs == null or not gs.sound_captions or not CAPTIONS.has(sound):
		return
	_caption_label.text = CAPTIONS[sound]
	_caption_card.show()
	_caption_timer.start(2.2)


func play_music(track: String, fade: float = 1.2) -> void:
	if _music.is_empty():
		return
	if track == _current_music:
		return
	_current_music = track
	var s := _stream(MUSIC_DIR % track)
	var old := _music[_music_slot]
	_music_slot = 1 - _music_slot
	var nw := _music[_music_slot]
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_property(old, "volume_db", -80.0, fade)
	if s:
		var wav := s as AudioStreamWAV
		if wav and wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav = wav.duplicate()
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.data.size() / 2.0)  # 16-bit mono samples
			_cache[MUSIC_DIR % track] = wav
			s = wav
		nw.stream = s
		nw.volume_db = -80.0
		nw.play()
		_music_tween.tween_property(nw, "volume_db", 0.0, fade)
	_music_tween.chain().tween_callback(func() -> void:
		if old.volume_db <= -79.0:
			old.stop())


func stop_music(fade: float = 0.8) -> void:
	if _music.is_empty():
		return
	_current_music = ""
	for m in _music:
		var t := create_tween()
		t.tween_property(m, "volume_db", -80.0, fade)


#region Automatic button feedback

func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("silent"):
		var b := n as BaseButton
		b.mouse_entered.connect(func() -> void: _hover(b))
		b.pressed.connect(func() -> void: play("click", 0.0, 0.04))
		b.mouse_exited.connect(func() -> void: _unhover(b))


func _hover(b: BaseButton) -> void:
	if b.disabled:
		return
	play("hover", -6.0, 0.05)
	# Scaling clipped settings and scroll-list buttons against their containers.
	# The opaque hover style already gives visible feedback.


func _unhover(b: BaseButton) -> void:
	b.scale = Vector2.ONE

#endregion
