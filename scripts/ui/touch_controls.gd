class_name TouchControls
extends CanvasLayer
## On-screen virtual joystick and interact button for phones / tablets. Feeds the same
## InputMap actions as the keyboard, so nothing else in the game needs to know.
## Shown on touch devices, or when "On-screen touch controls" is on in Settings.

const ACTIONS := ["move_left", "move_right", "move_up", "move_down"]

var _canvas: Control
var _stick_center := Vector2(190, 0)
var _stick_r := 95.0
var _knob_r := 40.0
var _stick_touch := -1
var _knob := Vector2.ZERO
var _button_touch := -1
var _button_center := Vector2.ZERO
var _button_r := 62.0
var _suppressed := false


static func wanted() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree and not tree.get_nodes_in_group("touch_controls").is_empty():
		return true
	var gs := Services.settings()
	return DisplayServer.is_touchscreen_available() or (gs != null and gs.touch_controls)


func _ready() -> void:
	layer = 60
	add_to_group("touch_controls")
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_controls)
	_canvas.resized.connect(_layout)
	add_child(_canvas)
	_layout.call_deferred()


func _exit_tree() -> void:
	_release_all()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_release_all()


func _release_all() -> void:
	_stick_touch = -1
	_button_touch = -1
	_knob = Vector2.ZERO
	for action in ACTIONS:
		Input.action_release(action)
	Input.action_release("interact")
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func set_suppressed(value: bool) -> void:
	_suppressed = value
	if value:
		_release_all()
	if is_instance_valid(_canvas):
		_canvas.visible = not value


func _layout() -> void:
	var s := _canvas.size
	_stick_r = stick_radius_for_width(s.x)
	_knob_r = _stick_r * 0.42
	_button_r = _stick_r * 0.66
	_stick_center = Vector2(_stick_r + 24.0, s.y - _stick_r - 24.0)
	_button_center = Vector2(s.x - _button_r - 24.0, s.y - _button_r - 24.0)
	_canvas.queue_redraw()


static func stick_radius_for_width(width: float) -> float:
	return 95.0 * clampf(width / 800.0, 0.72, 1.0)


## A clear central area for role panels, away from the bottom corner controls.
static func role_panel_rect(view: Vector2) -> Rect2:
	var side_reserved := stick_radius_for_width(view.x) * 2.0 + 30.0
	var width := minf(500.0, view.x - side_reserved * 2.0)
	return Rect2((view.x - width) / 2.0, 180.0, width, minf(view.y - 100.0, 520.0) - 180.0)


## Pure: joystick offset (pixels from centre) -> per-action strengths in 0..1.
static func strengths(stick_offset: Vector2, radius: float, deadzone: float = 0.25) -> Dictionary:
	var v := (stick_offset / radius).limit_length(1.0)
	var out := {"move_left": 0.0, "move_right": 0.0, "move_up": 0.0, "move_down": 0.0}
	if v.length() < deadzone:
		return out
	out.move_left = maxf(-v.x, 0.0)
	out.move_right = maxf(v.x, 0.0)
	out.move_up = maxf(-v.y, 0.0)
	out.move_down = maxf(v.y, 0.0)
	return out


func _input(event: InputEvent) -> void:
	if _suppressed:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _stick_touch == -1 and event.position.distance_to(_stick_center) <= _stick_r * 1.5:
				_stick_touch = event.index
				_move_knob(event.position)
			elif _button_touch == -1 and event.position.distance_to(_button_center) <= _button_r * 1.3:
				_button_touch = event.index
				_press("interact", true)
		elif event.index == _stick_touch:
			_stick_touch = -1
			_move_knob(_stick_center)
		elif event.index == _button_touch:
			_button_touch = -1
			_press("interact", false)
	elif event is InputEventScreenDrag and event.index == _stick_touch:
		_move_knob(event.position)


func _move_knob(pos: Vector2) -> void:
	var off := (pos - _stick_center).limit_length(_stick_r)
	_knob = off
	var st := strengths(off, _stick_r)
	for a in ACTIONS:
		if st[a] > 0.0:
			Input.action_press(a, st[a])
		else:
			Input.action_release(a)
	_canvas.queue_redraw()


func _press(action: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = down
	Input.parse_input_event(e)
	_canvas.queue_redraw()


func _draw_controls() -> void:
	_canvas.draw_circle(_stick_center, _stick_r, Color(0.08, 0.08, 0.1, 0.42))
	_canvas.draw_arc(_stick_center, _stick_r, 0.0, TAU, 48, Color(0.84, 0.66, 0.31, 0.72), 3.0, true)
	_canvas.draw_circle(_stick_center + _knob, _knob_r, Color(0.89, 0.78, 0.56, 0.6))
	var down := _button_touch != -1
	_canvas.draw_circle(_button_center, _button_r, Color(0.49, 0.16, 0.2, 0.78 if down else 0.58))
	_canvas.draw_arc(_button_center, _button_r, 0.0, TAU, 48, Color(0.84, 0.66, 0.31, 0.84), 3.0, true)
	var f := ThemeDB.fallback_font
	_canvas.draw_string(f, _button_center + Vector2(-_button_r, 10), "USE", HORIZONTAL_ALIGNMENT_CENTER, _button_r * 2.0, roundi(_button_r * 0.48), Color(1, 0.94, 0.82, 0.96))
