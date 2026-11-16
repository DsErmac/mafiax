class_name MatchStateMachine
extends RefCounted
## Pure, server-side phase machine. No nodes, no networking: easy to unit test.

signal phase_changed(old_phase: Phase.Id, new_phase: Phase.Id)

var settings: MatchSettings
var phase: Phase.Id = Phase.Id.LOBBY
var time_left: float = 0.0
var day_number: int = 0
## Optional hook: returns true when the match is decided. Checked when
## EXECUTION or DEATH_RESOLUTION expires (real rules arrive in M10).
var win_check: Callable


func _init(p_settings: MatchSettings = null) -> void:
	settings = p_settings if p_settings else MatchSettings.new()


func can_transition(to: Phase.Id) -> bool:
	return Phase.is_legal(phase, to)


func transition(to: Phase.Id) -> bool:
	if not can_transition(to):
		return false
	var old := phase
	phase = to
	time_left = settings.duration_of(to)
	if to == Phase.Id.DAY:
		day_number += 1
	elif to == Phase.Id.LOBBY:
		day_number = 0
	phase_changed.emit(old, to)
	return true


func start() -> bool:
	return phase == Phase.Id.LOBBY and transition(Phase.Id.DAY)


func abort() -> bool:
	return transition(Phase.Id.GAME_OVER)


func tick(delta: float) -> void:
	if settings.duration_of(phase) <= 0.0:
		return
	time_left -= delta
	if time_left <= 0.0:
		_auto_advance()


func _auto_advance() -> void:
	var next: Phase.Id = Phase.next_of(phase, settings.doctor_count > 0)
	if (phase == Phase.Id.EXECUTION or phase == Phase.Id.DEATH_RESOLUTION) \
			and win_check.is_valid() and win_check.call():
		next = Phase.Id.GAME_OVER
	transition(next)
