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


## Chosen character/avatar index, or a stable roster-position fallback.
static func color_index(id: int) -> int:
	var net := Services.node("Net")
	var gs := Services.settings()
	if net and net.appearances.has(id) and int(net.appearances[id]) >= 0:
		return clampi(int(net.appearances[id]), 0, 9)
	if gs and net and id == net.multiplayer.get_unique_id() and gs.look_index >= 0:
		return clampi(gs.look_index, 0, 9)
	return automatic_index(id)


static func automatic_index(id: int) -> int:
	var net := Services.node("Net")
	var ids: Array = net.roster.keys() if net and not net.roster.is_empty() else [id]
	ids.sort()
	var i := ids.find(id)
	return (i if i >= 0 else absi(id)) % 5


static func profile_of(id: int) -> Dictionary:
	var net := Services.node("Net")
	if net and net.profiles.has(id):
		var value: Dictionary = net.profiles[id]
		return ProfileCosmetics.from_dictionary(value)
	var gs := Services.settings()
	if gs and net and id == net.multiplayer.get_unique_id():
		return ProfileCosmetics.sanitized(gs.title_index, gs.accent_index)
	return ProfileCosmetics.sanitized(0, 0)


static func title_of(id: int) -> String:
	return ProfileCosmetics.title(int(profile_of(id).title))


static func accent_of(id: int) -> Color:
	return ProfileCosmetics.accent_color(int(profile_of(id).accent))
