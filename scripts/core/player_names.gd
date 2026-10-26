class_name PlayerNames
extends RefCounted
## Display names for peers. Falls back to "Host" / "P<id>" when no nickname is known
## (e.g. headless tests).


static func of(id: int) -> String:
	var net := Services.node("Net")
	if net and net.roster.has(id):
		return net.roster[id]
	var gs := Services.settings()
	if id == 1 and gs and (net == null or not net.is_online()):
		return gs.nickname  # practising alone
	return "Host" if id == 1 else "P%d" % id


## Stable 0-9 colour/avatar index for a peer (their position in the sorted roster).
static func color_index(id: int) -> int:
	var net := Services.node("Net")
	var ids: Array = net.roster.keys() if net and not net.roster.is_empty() else [id]
	ids.sort()
	var i := ids.find(id)
	return (i if i >= 0 else absi(id)) % 10
