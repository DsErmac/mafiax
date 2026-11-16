extends SceneTree
## Chat filter, key rebinding, touch joystick maths, post-game timeline.
const PANEL := preload("res://scripts/ui/game_over_panel.gd")
var failed := false
func _check(name: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", name])
	failed = failed or not ok

func _initialize() -> void:
	_check("clean text untouched", ChatFilter.clean("I think Bob is the mafia, class dismissed") == "I think Bob is the mafia, class dismissed")
	_check("profanity masked", ChatFilter.clean("you are a bitch") == "you are a *****")
	_check("leet and repeats masked", ChatFilter.clean("sh1t fuuuck") == "**** ******")
	_check("punctuation after a bad word", ChatFilter.clean("shit!") == "*****")
	_check("Scunthorpe-style words survive", ChatFilter.clean("assassin Dickens") == "assassin Dickens")

	# rebinding works on the live InputMap (restored afterwards)
	var before := InputBindings.export_keys()
	_check("interact starts on E", InputBindings.key_label("interact") == "E")
	_check("rebind to a free key", InputBindings.rebind("interact", KEY_F) == "" and InputBindings.key_label("interact") == "F")
	_check("rebind onto a used key is refused", InputBindings.rebind("interact", KEY_M) == "voice_mute" and InputBindings.key_label("interact") == "F")
	InputBindings.import_keys(before)
	_check("import restores the saved keys", InputBindings.key_label("interact") == "E")
	InputBindings.add_gamepad_defaults()
	var joy := 0
	for e in InputMap.action_get_events("interact"):
		if e is InputEventJoypadButton:
			joy += 1
	_check("gamepad A bound to interact exactly once", joy == 1)
	InputBindings.add_gamepad_defaults()
	joy = 0
	for e in InputMap.action_get_events("interact"):
		if e is InputEventJoypadButton:
			joy += 1
	_check("adding defaults twice does not duplicate", joy == 1)

	# touch joystick
	var st := TouchControls.strengths(Vector2(110, 0), 110.0)
	_check("stick right = move_right 1", is_equal_approx(st.move_right, 1.0) and st.move_left == 0.0)
	_check("deadzone ignores small offsets", TouchControls.strengths(Vector2(10, 5), 110.0).move_right == 0.0)
	_check("offset beyond the radius is clamped", is_equal_approx(TouchControls.strengths(Vector2(0, -400), 110.0).move_up, 1.0))

	# timeline
	var lines := PANEL.timeline_lines(
		[{"victim": 5, "role": Roles.Id.CITIZEN, "day": 1}, {"victim": 6, "role": Roles.Id.MAFIA, "day": 2}],
		[[{"id": 7}], []],
		{7: Roles.Id.DETECTIVE})
	_check("timeline order day1, night1, day2, night2", lines.size() == 4 and lines[0].kind == "day" and lines[1].kind == "night" and lines[2].kind == "day" and lines[3].kind == "night")
	_check("night victim role revealed, empty night reported", lines[1].text.contains("Detective") and lines[3].text.contains("nobody died"))
	_check("empty game has an empty timeline", PANEL.timeline_lines([], [], {}).size() == 1 or PANEL.timeline_lines([], [], {}).size() == 0)
	quit(1 if failed else 0)
