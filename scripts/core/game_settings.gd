extends Node
## Autoload "GameSettings": player nickname and options, saved in user://settings.cfg.

signal changed

const PATH := "user://settings.cfg"
const NAME_MAX := 14

var nickname := ""
var music_volume := 0.7
var sfx_volume := 0.9
var fullscreen := false
var show_tips := true
var voice_mode := 0  # VoiceService.Mode: 0 open mic, 1 push-to-talk
var voice_proximity := true
var mic_volume := 1.0
var voice_out_volume := 1.0
var voice_input_device := ""
var voice_output_device := ""


func _ready() -> void:
	load_settings()
	apply()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		nickname = str(cfg.get_value("player", "nickname", ""))
		music_volume = float(cfg.get_value("audio", "music", music_volume))
		sfx_volume = float(cfg.get_value("audio", "sfx", sfx_volume))
		fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
		show_tips = bool(cfg.get_value("ui", "tips", show_tips))
		voice_mode = int(cfg.get_value("voice", "mode", voice_mode))
		voice_proximity = bool(cfg.get_value("voice", "proximity", voice_proximity))
		mic_volume = float(cfg.get_value("voice", "mic", mic_volume))
		voice_out_volume = float(cfg.get_value("voice", "out", voice_out_volume))
		voice_input_device = str(cfg.get_value("voice", "input", ""))
		voice_output_device = str(cfg.get_value("voice", "output", ""))
	if sanitize(nickname) == "":
		nickname = "Player%d" % randi_range(100, 999)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "nickname", nickname)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("ui", "tips", show_tips)
	cfg.set_value("voice", "mode", voice_mode)
	cfg.set_value("voice", "proximity", voice_proximity)
	cfg.set_value("voice", "mic", mic_volume)
	cfg.set_value("voice", "out", voice_out_volume)
	cfg.set_value("voice", "input", voice_input_device)
	cfg.set_value("voice", "output", voice_output_device)
	cfg.save(PATH)


func apply() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	changed.emit()


func set_nickname(n: String) -> void:
	nickname = sanitize(n)
	if nickname == "":
		nickname = "Player%d" % randi_range(100, 999)
	save_settings()
	changed.emit()


## Printable, trimmed, limited length: safe to show to everyone.
static func sanitize(n: String) -> String:
	var out := ""
	for ch in n.strip_edges():
		if ch.unicode_at(0) >= 32 and ch != "[" and ch != "]":
			out += ch
	return out.substr(0, NAME_MAX).strip_edges()
