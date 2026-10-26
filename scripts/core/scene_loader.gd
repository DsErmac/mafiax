extends CanvasLayer
## Autoload "SceneLoader": changes scenes behind a loading screen (fade, progress, tip).
## Headless runs (tests) change scenes immediately.

const SCREEN := preload("res://scenes/ui/LoadingScreen.tscn")
const MIN_SHOW := 0.9

var busy := false
var _target := ""
var _screen: Control


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_screen = SCREEN.instantiate()
	add_child(_screen)


func go(path: String) -> void:
	_target = path
	if DisplayServer.get_name() == "headless":
		get_tree().change_scene_to_file.call_deferred(path)
		return
	if not busy:
		_run()


func _run() -> void:
	busy = true
	Services.sfx("whoosh", -4.0)
	await _screen.fade_in()
	while true:
		var path := _target
		ResourceLoader.load_threaded_request(path)
		var t0 := Time.get_ticks_msec()
		var status := ResourceLoader.THREAD_LOAD_IN_PROGRESS
		while true:
			var prog: Array = []
			status = ResourceLoader.load_threaded_get_status(path, prog)
			var elapsed := (Time.get_ticks_msec() - t0) / 1000.0
			var real: float = prog[0] if not prog.is_empty() else 0.0
			_screen.set_progress(minf(real, elapsed / MIN_SHOW))
			if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS and elapsed >= MIN_SHOW:
				break
			await get_tree().process_frame
		var res := ResourceLoader.load_threaded_get(path) as PackedScene
		if path != _target:
			continue  # someone asked for another scene meanwhile
		_screen.set_progress(1.0)
		if res == null or status == ResourceLoader.THREAD_LOAD_FAILED:
			push_error("SceneLoader: could not load %s" % path)
			get_tree().change_scene_to_file(path)
		else:
			get_tree().change_scene_to_packed(res)
		break
	await get_tree().process_frame
	await get_tree().process_frame
	await _screen.fade_out()
	busy = false
