class_name PublicChat
extends Node
## Town-wide daytime chat. Only living players may speak, only in daytime phases
## (Day, Voting, Morning). Everything is relayed by the server.

signal message_received(sender_id: int, text: String)

const MAX_LEN := 120
const MIN_INTERVAL_MSEC := 500

@export var match_controller: MatchController
@export var life: LifeTracker

var _last_sent: Dictionary = {}  # peer -> msec


func send(text: String) -> void:
	if text.strip_edges() != "":
		Services.achieve("chat_sent")
	if multiplayer.is_server():
		server_submit(multiplayer.get_unique_id(), text)
	else:
		_submit.rpc_id(1, text)


func can_speak(peer: int) -> bool:
	var p := match_controller.phase
	return life.is_alive(peer) and (p == Phase.Id.DAY or p == Phase.Id.VOTING or p == Phase.Id.MORNING)


@rpc("any_peer", "call_remote", "reliable")
func _submit(text: String) -> void:
	if multiplayer.is_server():
		server_submit(multiplayer.get_remote_sender_id(), text)


## Returns true if the message was relayed.
func server_submit(sender: int, text: String) -> bool:
	text = text.strip_edges().substr(0, MAX_LEN)
	if text == "" or not can_speak(sender):
		return false
	var now := Time.get_ticks_msec()
	if now - _last_sent.get(sender, -MIN_INTERVAL_MSEC) < MIN_INTERVAL_MSEC:
		return false
	_last_sent[sender] = now
	for id in match_controller.get_player_ids():
		if id == multiplayer.get_unique_id():
			_deliver(sender, text)
		else:
			_deliver.rpc_id(id, sender, text)
	return true


@rpc("authority", "call_remote", "reliable")
func _deliver(sender: int, text: String) -> void:
	message_received.emit(sender, text)
