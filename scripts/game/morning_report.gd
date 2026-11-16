class_name MorningReport
extends Node
## Server-authoritative death resolution announcement. Everyone who was attacked during
## the night is listed (name + last words if any) at the start of the Morning. Roles of
## night victims are NOT revealed. Afterwards the dead become ghosts.

signal report_received(entries: Array)

@export var match_controller: MatchController
@export var life: LifeTracker
@export var last_words: LastWords
@export var presence: PresenceManager

var reports: Array = []  # client: every report so far (each an Array of {id, sentence})
var _victims: Array[int] = []


func _ready() -> void:
	if multiplayer.is_server():
		life.dying_started.connect(_on_dying)
		match_controller.phase_changed.connect(_on_phase)


func _on_dying(peer_id: int, _secs: float) -> void:
	if VisibilityRules.is_night(match_controller.phase) and not _victims.has(peer_id):
		_victims.append(peer_id)


func _on_phase(new_phase: Phase.Id) -> void:
	if new_phase == Phase.Id.MORNING or (new_phase == Phase.Id.GAME_OVER and not _victims.is_empty()):
		_publish()
	elif new_phase == Phase.Id.LOBBY:
		_victims.clear()


func _publish() -> void:
	var entries: Array = []
	for id in _victims:
		entries.append({"id": id, "sentence": last_words.take(id)})
	_victims.clear()
	for peer in match_controller.get_player_ids():
		if peer == multiplayer.get_unique_id():
			_receive(entries)
		elif not BotPeers.is_bot(peer):
			_receive.rpc_id(peer, entries)
	# The night's dead are now ghosts.
	for id in life.ghostify_dead():
		presence.release_ghost(id)


func remap_peer(old_peer: int, new_peer: int) -> void:
	var i := _victims.find(old_peer)
	if i >= 0:
		_victims[i] = new_peer
	for report in reports:
		for entry in report:
			if int(entry.get("id", 0)) == old_peer:
				entry["id"] = new_peer


func sync_to(peer_id: int) -> void:
	_reports_sync.rpc_id(peer_id, reports)


@rpc("authority", "call_remote", "reliable")
func _reports_sync(history: Array) -> void:
	reports = history.duplicate(true)


@rpc("authority", "call_remote", "reliable")
func _receive(entries: Array) -> void:
	reports.append(entries)
	report_received.emit(entries)
