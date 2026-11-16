class_name BotPeers
extends RefCounted
## Singleplayer participants exist only on the local server. Never send them RPCs.


static func is_bot(peer_id: int) -> bool:
	var net := Services.node("Net")
	return net != null and net.is_bot(peer_id)


static func is_online() -> bool:
	var net := Services.node("Net")
	return net != null and net.is_online()
