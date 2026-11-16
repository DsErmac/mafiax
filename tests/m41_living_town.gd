extends SceneTree

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", label])
	failed = failed or not ok


func _run() -> void:
	var town := (load("res://scenes/town/Town.tscn") as PackedScene).instantiate()
	root.add_child(town)
	current_scene = town
	await process_frame
	var mood := town.get_node("DayNight")
	var rain := town.get_node_or_null("RainVeil") as ColorRect
	_check("smooth rain layer covers the town", rain != null and rain.material is ShaderMaterial and rain.size.x >= 1800.0)
	_check("later days carry stronger rain", mood.weather_for_day(4, false) > mood.weather_for_day(1, false))
	_check("night rain stays restrained", mood.weather_for_day(4, true) <= 0.52)
	var settings := root.get_node("GameSettings")
	var original_motion: bool = settings.reduced_motion
	settings.reduced_motion = true
	mood._weather_amount = 0.4
	mood._apply_weather()
	_check("reduced motion removes moving rain", is_zero_approx(float(mood._rain_material.get_shader_parameter("rain_amount"))))
	settings.reduced_motion = false
	mood._apply_weather()
	_check("standard motion restores the weather", is_equal_approx(float(mood._rain_material.get_shader_parameter("rain_amount")), 0.4))
	settings.reduced_motion = original_motion
	current_scene = null
	town.queue_free()
	await process_frame
	quit(1 if failed else 0)
