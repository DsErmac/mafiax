class_name InputBindings
extends RefCounted
## Rebindable keyboard controls plus built-in gamepad defaults. Gameplay only reads InputMap
## actions, so rebinding = replacing the key event of an action. Saved by GameSettings.

## action -> label shown in Settings
const ACTIONS := {
	"move_up": "Move up",
	"move_down": "Move down",
	"move_left": "Move left",
	"move_right": "Move right",
	"interact": "Interact",
	"voice_ptt": "Push to talk",
	"voice_mute": "Mute microphone",
	"players_list": "Player list",
	"casebook": "Casebook",
	"spectate_next": "Cycle ghost camera",
}


## Adds left stick / A / shoulder / Back bindings once (skipped if the project already has them).
static func add_gamepad_defaults() -> void:
	var axes := {"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0]}
	for a in axes:
		if InputMap.has_action(a) and not _has_joy(a):
			var e := InputEventJoypadMotion.new()
			e.axis = axes[a][0]
			e.axis_value = axes[a][1]
			InputMap.action_add_event(a, e)
	var buttons := {"interact": JOY_BUTTON_A, "voice_ptt": JOY_BUTTON_RIGHT_SHOULDER,
		"voice_mute": JOY_BUTTON_Y, "players_list": JOY_BUTTON_BACK,
		"casebook": JOY_BUTTON_X, "spectate_next": JOY_BUTTON_RIGHT_STICK}
	for a in buttons:
		if InputMap.has_action(a) and not _has_joy(a):
			var b := InputEventJoypadButton.new()
			b.button_index = buttons[a]
			InputMap.action_add_event(a, b)


static func _has_joy(action: String) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadMotion or e is InputEventJoypadButton:
			return true
	return false


## The keyboard event (first key) bound to an action, or null.
static func key_event(action: String) -> InputEventKey:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			return e
	return null


static func key_label(action: String) -> String:
	var e := key_event(action)
	if e == null:
		return "-"
	var code: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
	return OS.get_keycode_string(code)


## Replaces the first keyboard binding of `action` with `keycode` (physical key).
## Returns the action that already used the key ("" if free); in that case nothing changes.
static func rebind(action: String, keycode: int) -> String:
	for other in ACTIONS:
		if other == action:
			continue
		var oe := key_event(other)
		if oe and oe.physical_keycode == keycode:
			return other
	var old := key_event(action)
	if old:
		InputMap.action_erase_event(action, old)
	var e := InputEventKey.new()
	e.physical_keycode = keycode as Key
	InputMap.action_add_event(action, e)
	return ""


## {action: physical keycode} of every rebindable action (for saving).
static func export_keys() -> Dictionary:
	var out := {}
	for a in ACTIONS:
		var e := key_event(a)
		if e:
			out[a] = e.physical_keycode
	return out


static func import_keys(keys: Dictionary) -> void:
	for a in keys:
		if ACTIONS.has(a) and InputMap.has_action(a) and int(keys[a]) != 0:
			var old := key_event(a)
			if old:
				InputMap.action_erase_event(a, old)
			var e := InputEventKey.new()
			e.physical_keycode = int(keys[a]) as Key
			InputMap.action_add_event(a, e)
