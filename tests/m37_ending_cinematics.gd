extends SceneTree
## Final credits and four local cutscene events. No hidden role data is transmitted.

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	_failed = _failed or not ok


func _run() -> void:
	var town := (load("res://scenes/town/Town.tscn") as PackedScene).instantiate()
	root.add_child(town)
	current_scene = town
	await process_frame
	var cinema: CutsceneDirector = town._cutscenes
	for kind in ["credits", "gathering", "ghost", "failed_strike", "doctor_save"]:
		_check(load(cinema.VIDEOS[kind]) is VideoStream, "%s video imports" % kind)
	var ops: MafiaOps = town.get_node("MafiaOps")
	ops.attack_result.emit(false, "Move closer to your target's door.")
	_check(cinema.current_event == "", "invalid Mafia inputs keep their instructions visible")
	ops.attack_result.emit(false, "The team has already attacked tonight.")
	_check(cinema.current_event == "", "repeat input does not replay a failed strike")
	ops.attack_result.emit(false, "Marlowe was protected - the attack failed! Slip away.")
	_check(cinema.current_event == "failed_strike" and cinema._detail.text.contains("protected"), "resolved failed strike uses the actual result")
	var doctor: DoctorOps = town.get_node("DoctorOps")
	doctor.saved.emit()
	_check(cinema.current_event == "doctor_save", "Doctor save has its own scene")
	var life: LifeTracker = town.get_node("LifeTracker")
	life.my_state_changed.emit(LifeState.Id.GHOST, 0.0)
	_check(cinema.current_event == "ghost", "local ghost transition plays")
	town._gather_announcement(1)
	_check(cinema.current_event == "gathering", "public gathering has a video and live callout")
	cinema.show_credits(WinRules.Winner.MAFIA, {1: Roles.Id.MAFIA, 2: Roles.Id.CITIZEN}, 2, 1, 1)
	_check(cinema.current_event == "credits" and cinema._video.visible, "credits video replaces the last event")
	_check(cinema._credits_summary.text.contains("2 DAYS") and cinema._credit_name_labels[0].text.contains("MAFIA"), "credits use final match data")
	cinema.show_event("gathering", "TOWN GATHERING", "A call", true)
	_check(cinema.current_event == "credits", "late events cannot cover the final credits")
	cinema._skip.pressed.emit()
	_check(cinema.current_event == "", "credits skip remains available")
	var settings = Services.settings()
	var old_reduced: bool = settings.reduced_motion
	settings.reduced_motion = true
	cinema.show_credits(WinRules.Winner.TOWN, {1: Roles.Id.CITIZEN}, 1, 0, 0)
	_check(cinema._still.visible and not cinema._video.visible, "reduced motion credits use the office still")
	cinema._skip.pressed.emit()
	settings.reduced_motion = old_reduced
	current_scene = null
	town.queue_free()
	await process_frame
	quit(1 if _failed else 0)
