extends Node
## Autoload "GameSettings": player nickname and options, saved in user://settings.cfg.

signal changed

const PATH := "user://settings.cfg"
const NAME_MAX := 14
## id -> [label, theme path]; ids match STYLES in tools/gen_theme.py.
const STYLES := {
	"classic": ["Speakeasy Noir", "res://resources/ui/mafiax_theme.tres"],
	"noir": ["Slate Noir", "res://resources/ui/theme_noir.tres"],
	"bloodmoon": ["Blood Moon", "res://resources/ui/theme_bloodmoon.tres"],
	"ocean": ["Deep Ocean", "res://resources/ui/theme_ocean.tres"],
	"emerald": ["Emerald Casino", "res://resources/ui/theme_emerald.tres"],
	"sunset": ["Neon Sunset", "res://resources/ui/theme_sunset.tres"],
}

var nickname := ""
var music_volume := 0.7
var sfx_volume := 0.9
var fullscreen := false
var ui_style := "classic"
var look_index := -1  # -1 keeps the roster-assigned default until a look is chosen
var title_index := 0
var accent_index := 0
var reduced_motion := false
var text_scale := 1.0
var sound_captions := false
var chat_filter := true
var touch_controls := false  # force the on-screen joystick (it also shows on touch devices)
var saved_keys: Dictionary = {}
var show_tips := true
var voice_mode := 0  # VoiceService.Mode: 0 open mic, 1 push-to-talk
var voice_proximity := true
var mic_volume := 1.0
var voice_out_volume := 1.0
var voice_input_device := ""
var voice_output_device := ""
var _applied_style := ""
var _applied_text_scale := -1.0


func _ready() -> void:
	load_settings()
	InputBindings.add_gamepad_defaults()
	InputBindings.import_keys(saved_keys)
	get_tree().node_added.connect(_on_node_added)
	if DisplayServer.get_name() != "headless":
		get_tree().root.size_changed.connect(_update_canvas_size)
		_update_canvas_size()
	apply()


## Keep the UI's logical width readable across supported landscape windows.
static func logical_canvas_size(window_size: Vector2i) -> Vector2i:
	if window_size.x <= 0 or window_size.y <= 0:
		return Vector2i(1280, 720)
	var width := mini(window_size.x, 1280)
	return Vector2i(width, maxi(1, roundi(float(width) * window_size.y / window_size.x)))


func _update_canvas_size() -> void:
	var window := get_tree().root
	var wanted := logical_canvas_size(window.size)
	if window.content_scale_size != wanted:
		window.content_scale_size = wanted


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		nickname = str(cfg.get_value("player", "nickname", ""))
		music_volume = float(cfg.get_value("audio", "music", music_volume))
		sfx_volume = float(cfg.get_value("audio", "sfx", sfx_volume))
		fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
		ui_style = str(cfg.get_value("ui", "style", ui_style))
		var saved_look := clampi(int(cfg.get_value("player", "look", look_index)), -1, 9)
		look_index = saved_look % 5 if saved_look >= 0 else -1
		title_index = ProfileCosmetics.title_id(int(cfg.get_value("player", "title", title_index)))
		accent_index = ProfileCosmetics.accent_id(int(cfg.get_value("player", "accent", accent_index)))
		reduced_motion = bool(cfg.get_value("ui", "reduced_motion", reduced_motion))
		text_scale = clampf(float(cfg.get_value("ui", "text_scale", text_scale)), 1.0, 1.2)
		sound_captions = bool(cfg.get_value("audio", "captions", sound_captions))
		chat_filter = bool(cfg.get_value("ui", "chat_filter", chat_filter))
		touch_controls = bool(cfg.get_value("ui", "touch", touch_controls))
		var keys = cfg.get_value("controls", "keys", {})
		saved_keys = keys if keys is Dictionary else {}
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
	cfg.set_value("player", "look", look_index)
	cfg.set_value("player", "title", ProfileCosmetics.title_id(title_index))
	cfg.set_value("player", "accent", ProfileCosmetics.accent_id(accent_index))
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("audio", "captions", sound_captions)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("ui", "tips", show_tips)
	cfg.set_value("ui", "style", ui_style)
	cfg.set_value("ui", "reduced_motion", reduced_motion)
	cfg.set_value("ui", "text_scale", text_scale)
	cfg.set_value("ui", "chat_filter", chat_filter)
	cfg.set_value("ui", "touch", touch_controls)
	cfg.set_value("controls", "keys", InputBindings.export_keys())
	cfg.set_value("voice", "mode", voice_mode)
	cfg.set_value("voice", "proximity", voice_proximity)
	cfg.set_value("voice", "mic", mic_volume)
	cfg.set_value("voice", "out", voice_out_volume)
	cfg.set_value("voice", "input", voice_input_device)
	cfg.set_value("voice", "output", voice_output_device)
	cfg.save(PATH)


## Whole-backdrop tint for each interface style (menu_backdrop.gd).
const TINTS := {
	"classic": Color.WHITE,
	"noir": Color.WHITE,
	"bloodmoon": Color.WHITE,
	"ocean": Color.WHITE,
	"emerald": Color.WHITE,
	"sunset": Color.WHITE,
}


func tint() -> Color:
	return TINTS.get(ui_style, Color.WHITE)


func apply() -> void:
	if not STYLES.has(ui_style):
		ui_style = "classic"
	text_scale = clampf(text_scale, 1.0, 1.2)
	if is_inside_tree() and (ui_style != _applied_style or not is_equal_approx(text_scale, _applied_text_scale)):
		var theme_res := load(STYLES[ui_style][1]) as Theme
		if text_scale > 1.001:
			var scaled := theme_res.duplicate(true) as Theme
			for kind in theme_res.get_font_size_type_list():
				for font_name in theme_res.get_font_size_list(kind):
					scaled.set_font_size(font_name, kind, roundi(theme_res.get_font_size(font_name, kind) * text_scale))
			theme_res = scaled
		get_tree().root.theme = theme_res
		_applied_style = ui_style
		_applied_text_scale = text_scale
		_scale_subtree(get_tree().root)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	changed.emit()


## Scene font overrides need scaling as well as the shared Theme. Preserve their
## original sizes so repeated settings changes never compound rounding.
func _scale_subtree(node: Node) -> void:
	_scale_node(node)
	for child in node.get_children():
		_scale_subtree(child)


func _on_node_added(node: Node) -> void:
	_scale_node.call_deferred(node)


func _scale_node(node: Variant) -> void:
	if not is_instance_valid(node) or not node is Control:
		return
	var control := node as Control
	if text_scale <= 1.001 and not control.has_meta("mafiax_font_size_baselines"):
		return
	var original: Dictionary = control.get_meta("mafiax_font_size_baselines", {})
	for property in control.get_property_list():
		var key := str(property.name)
		if not key.begins_with("theme_override_font_sizes/"):
			continue
		if not control.has_theme_font_size_override(key.trim_prefix("theme_override_font_sizes/")):
			continue
		if not original.has(key):
			original[key] = int(control.get(key))
		control.set(key, roundi(int(original[key]) * text_scale))
	if not original.is_empty():
		control.set_meta("mafiax_font_size_baselines", original)


## Use this for controls whose font override changes after the scene loads.
func set_base_font_size(control: Control, font_name: String, base_size: int) -> void:
	var key := "theme_override_font_sizes/" + font_name
	var original: Dictionary = control.get_meta("mafiax_font_size_baselines", {})
	original[key] = base_size
	control.set_meta("mafiax_font_size_baselines", original)
	control.add_theme_font_size_override(font_name, roundi(base_size * text_scale))


func set_nickname(n: String) -> void:
	nickname = sanitize(n)
	if nickname == "":
		nickname = "Player%d" % randi_range(100, 999)
	save_settings()
	changed.emit()


func set_sound_captions(on: bool) -> void:
	sound_captions = on
	save_settings()
	changed.emit()


## Printable, trimmed, limited length: safe to show to everyone.
static func sanitize(n: String) -> String:
	var out := ""
	for ch in n.strip_edges():
		if ch.unicode_at(0) >= 32 and ch != "[" and ch != "]":
			out += ch
	return out.substr(0, NAME_MAX).strip_edges()
