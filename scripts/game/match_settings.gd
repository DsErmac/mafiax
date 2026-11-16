class_name MatchSettings
extends Resource
## Phase durations in seconds (0 = no timer). `time_scale` speeds everything up for tests.

@export var day: float = 120.0
@export var voting: float = 30.0
@export var execution: float = 10.0
@export var mafia: float = 90.0
@export var detective: float = 90.0
@export var doctor: float = 45.0
@export var death_resolution: float = 5.0
@export var morning: float = 15.0
@export_group("Night actions")
## Time a victim stays Dying before becoming Dead.
@export var dying_duration: float = 15.0
## How long the attacker is frozen as a silhouette.
@export var attack_duration: float = 3.0
## How long neighbours can keep watching the (still silhouetted) attacker afterwards.
@export var sighting_duration: float = 6.0
@export_group("Day")
## Seconds into the Execution phase until the executed player's role is revealed.
@export var execution_reveal_delay: float = 4.0
@export_group("Players and roles")
@export var min_players: int = 6
@export var max_players: int = 10
## 0 = automatic (about one Mafia per 3.3 players).
@export var mafia_count: int = 0
@export var detective_count: int = 1
## 0 or 1 each; chosen by the host in the lobby.
@export var doctor_count: int = 0
@export var jester_count: int = 0
@export_group("")
@export var time_scale: float = 1.0


func duration_of(phase: Phase.Id) -> float:
	var d := 0.0
	match phase:
		Phase.Id.DAY: d = day
		Phase.Id.VOTING: d = voting
		Phase.Id.EXECUTION: d = execution
		Phase.Id.MAFIA: d = mafia
		Phase.Id.DETECTIVE: d = detective
		Phase.Id.DOCTOR: d = doctor
		Phase.Id.DEATH_RESOLUTION: d = death_resolution
		Phase.Id.MORNING: d = morning
	return d / maxf(time_scale, 0.001)


## Night-action durations follow time_scale too.
func scaled(seconds: float) -> float:
	return seconds / maxf(time_scale, 0.001)
