class_name MatchController
extends Node
## Runs the state machine on the server and mirrors phase/time to clients.
## Clients never advance phases themselves; they only display the server's state.

signal phase_changed(new_phase: Phase.Id)
signal start_failed(reason: String)

@export var settings: MatchSettings

var phase: Phase.Id = Phase.Id.LOBBY
var time_left: float = 0.0
var day_number: int = 0

## Set by the town: returns the peer ids taking part in the match.
var player_ids_provider: Callable

var _machine: MatchStateMachine


func _ready() -> void:
	# Private copy: the host's lobby options (min players, speed) never touch the shared resource.
	settings = settings.duplicate()
	var net := Services.node("Net")
	if net:
		settings.min_players = int(net.match_options.get("min_players", settings.min_players))
		settings.time_scale = float(net.match_options.get("speed", settings.time_scale))
		settings.doctor_count = 1 if net.match_options.get("doctor", false) else 0
		settings.jester_count = 1 if net.match_options.get("jester", false) else 0
	if multiplayer.is_server():
		_machine = MatchStateMachine.new(settings)
		_machine.phase_changed.connect(_on_machine_phase_changed)


func _physics_process(delta: float) -> void:
	if _machine:
		_machine.tick(delta)
		time_left = _machine.time_left
	else:
		time_left = maxf(time_left - delta, 0.0)  # client-side display only


## Server only. Host UI calls this; validated by the machine.
func start_match() -> bool:
	if _machine == null:
		return false
	var err := RoleAssigner.validate(get_player_ids().size(), settings)
	if err != "":
		start_failed.emit(err)
		return false
	return _machine.start()


## Server only. Installs the victory test used when Execution / Death Resolution end.
func set_win_check(check: Callable) -> void:
	if _machine:
		_machine.win_check = check


## Server only. Ends the match immediately (host decision, too few players...).
func abort_match() -> bool:
	return _machine != null and _machine.abort()


func get_player_ids() -> Array:
	if player_ids_provider.is_valid():
		return player_ids_provider.call()
	return [multiplayer.get_unique_id()] + Array(multiplayer.get_peers())


## Server only. Send the current state to a freshly joined peer.
func sync_to(peer_id: int) -> void:
	if _machine:
		_apply_phase.rpc_id(peer_id, phase, _machine.time_left, day_number)


func _on_machine_phase_changed(_old: Phase.Id, new_phase: Phase.Id) -> void:
	phase = new_phase
	time_left = _machine.time_left
	day_number = _machine.day_number
	# Tell clients first: anything the server's listeners send in reaction to the new
	# phase (reports, ballots...) must arrive after the phase itself.
	if not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_apply_phase.rpc(new_phase, time_left, day_number)
	phase_changed.emit(new_phase)


@rpc("authority", "call_remote", "reliable")
func _apply_phase(p: int, t: float, day: int) -> void:
	phase = p as Phase.Id
	time_left = t
	day_number = day
	phase_changed.emit(phase)
