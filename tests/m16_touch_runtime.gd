extends SceneTree
## Feed actual screen-touch events through the viewport, not just joystick math.

const SETTINGS := preload("res://scripts/core/game_settings.gd")

var failed := false


func _check(label: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", label])
	failed = failed or not ok


func _touch(index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	Input.parse_input_event(event)


func _drag(index: int, position: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	Input.parse_input_event(event)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check("mobile orientation is landscape only", int(ProjectSettings.get_setting("display/window/handheld/orientation")) == DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	_check("landscape mobile logical canvas keeps phone width", SETTINGS.logical_canvas_size(Vector2i(960, 540)) == Vector2i(960, 540))
	_check("desktop logical canvas keeps design size", SETTINGS.logical_canvas_size(Vector2i(1920, 1080)) == Vector2i(1280, 720))
	root.size = Vector2i(960, 540)
	root.get_node("GameSettings")._update_canvas_size()
	_check("landscape phone uses 960px UI layout", roundi(root.get_visible_rect().size.x) == 960)
	var controls := TouchControls.new()
	root.add_child(controls)
	await process_frame
	await process_frame
	var stick := controls._stick_center
	var button := controls._button_center
	_check("landscape controls are on screen", stick.x > 0.0 and button.x < 960.0 and stick.y < 540.0)
	_touch(0, stick, true)
	await process_frame
	_drag(0, stick + Vector2(controls._stick_r, 0))
	await process_frame
	_check("drag presses movement", Input.is_action_pressed("move_right"))
	_touch(1, button, true)
	await process_frame
	_check("second finger presses USE while moving", Input.is_action_pressed("interact") and Input.is_action_pressed("move_right"))
	_touch(1, button, false)
	await process_frame
	_check("USE release keeps movement held", not Input.is_action_pressed("interact") and Input.is_action_pressed("move_right"))
	_touch(0, stick, false)
	await process_frame
	_check("joystick release stops movement", not Input.is_action_pressed("move_right"))
	_touch(2, stick + Vector2(controls._stick_r * 2.0, 0), true)
	await process_frame
	_check("outside touch does not move", not Input.is_action_pressed("move_right"))
	_touch(2, stick + Vector2(controls._stick_r * 2.0, 0), false)
	await process_frame
	_touch(3, button, true)
	await process_frame
	controls.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_check("losing focus releases USE", not Input.is_action_pressed("interact"))
	_touch(4, button, true)
	await process_frame
	controls.queue_free()
	await process_frame
	_check("removing controls releases USE", not Input.is_action_pressed("interact"))
	quit(1 if failed else 0)
