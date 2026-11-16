class_name TownClock
extends RefCounted
## Fictional town time. Each phase maps onto a fixed span of minutes since midnight.
## Night: Mafia 12:00-1:30 AM, Detective 1:30-3:00 AM (matches the design spec).

const SPANS := {
	Phase.Id.MORNING: [360, 480],
	Phase.Id.DAY: [480, 1020],
	Phase.Id.VOTING: [1020, 1140],
	Phase.Id.EXECUTION: [1140, 1380],
	Phase.Id.DOCTOR: [1380, 1440],
	Phase.Id.MAFIA: [0, 90],
	Phase.Id.DETECTIVE: [90, 180],
	Phase.Id.DEATH_RESOLUTION: [180, 180],
}


## Minutes since midnight, or -1 when the phase has no clock (lobby / game over).
static func minutes(phase: Phase.Id, time_left: float, duration: float) -> int:
	if not SPANS.has(phase):
		return -1
	var span: Array = SPANS[phase]
	var done := 1.0 - clampf(time_left / duration, 0.0, 1.0) if duration > 0.0 else 0.0
	return int(lerpf(span[0], span[1], done))


static func format(mins: int) -> String:
	if mins < 0:
		return "--:--"
	var h := int(mins / 60.0) % 24
	var suffix := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, mins % 60, suffix]
