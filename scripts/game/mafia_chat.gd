class_name MafiaChat
extends Node
## Mafia-only chat. The server relays a message only if the sender is Mafia, is inside
## the hideout, and it is the Mafia phase; recipients are Mafia only.

signal message_received(sender_id: int, text: String)

const MAX_LEN := 120

@export var match_controller: MatchController
@export var role_director: RoleDirector
@export var presence: PresenceManager


func send(text: String) -> void:
	if text.strip_edges() != "":
		Services.achieve("chat_sent")
	if multiplayer.is_server():
		_server_submit(multiplayer.get_unique_id(), text)
	else:
		_submit.rpc_id(1, text)


@rpc("any_peer", "call_remote", "reliable")
func _submit(text: String) -> void:
	if multiplayer.is_server():
		_server_submit(multiplayer.get_remote_sender_id(), text)


## Returns true if the message was relayed.
func _server_submit(sender: int, text: String) -> bool:
	text = text.strip_edges().substr(0, MAX_LEN)
	if text == "":
		return false
	if role_director.role_of(sender) != Roles.Id.MAFIA \
			or match_controller.phase != Phase.Id.MAFIA \
			or presence.state_of(sender) != PresenceRules.State.HIDEOUT:
		return false
	for id in match_controller.get_player_ids():
		if role_director.role_of(id) != Roles.Id.MAFIA:
			continue
		if id == multiplayer.get_unique_id():
			_deliver(sender, text)
		elif not BotPeers.is_bot(id):
			_deliver.rpc_id(id, sender, text)
	return true


@rpc("authority", "call_remote", "reliable")
func _deliver(sender: int, text: String) -> void:
	var gs := Services.settings()
	if gs and gs.chat_filter:
		text = ChatFilter.clean(text)
	message_received.emit(sender, text)
