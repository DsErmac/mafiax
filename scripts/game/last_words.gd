class_name LastWords
extends Node
## A Dying player gets exactly one final sentence. The server accepts the first valid
## one and locks it; it is a statement, not evidence, and is only revealed in the
## morning announcement.

signal locked_in(text: String)

const MAX_LEN := 140

@export var life: LifeTracker

var submitted := false  # client: our sentence was accepted
var _sentences: Dictionary = {}  # server: peer -> String


func submit(text: String) -> void:
	if multiplayer.is_server():
		server_submit(multiplayer.get_unique_id(), text)
	else:
		_rpc_submit.rpc_id(1, text)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_submit(text: String) -> void:
	if multiplayer.is_server():
		server_submit(multiplayer.get_remote_sender_id(), text)


## Only while Dying, only once. Returns true if accepted.
func server_submit(peer: int, text: String) -> bool:
	if life.state_of(peer) != LifeState.Id.DYING or _sentences.has(peer):
		return false
	text = text.strip_edges().substr(0, MAX_LEN)
	if text == "":
		return false
	_sentences[peer] = text
	if peer == multiplayer.get_unique_id():
		_ack(text)
	else:
		_ack.rpc_id(peer, text)
	return true


func sentence_of(peer: int) -> String:
	return _sentences.get(peer, "")


## Server: hand over (and forget) a sentence for the morning report.
func take(peer: int) -> String:
	var s: String = _sentences.get(peer, "")
	_sentences.erase(peer)
	return s


func remap_peer(old_peer: int, new_peer: int) -> void:
	if _sentences.has(old_peer):
		_sentences[new_peer] = _sentences[old_peer]
		_sentences.erase(old_peer)


func sync_to(peer_id: int) -> void:
	if _sentences.has(peer_id):
		_ack.rpc_id(peer_id, _sentences[peer_id])


@rpc("authority", "call_remote", "reliable")
func _ack(text: String) -> void:
	submitted = true
	locked_in.emit(text)
