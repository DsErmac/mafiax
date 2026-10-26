extends RefCounted
static func setup(inst, tree) -> void:
	var net = tree.root.get_node("Net")
	net.roster = {1: "Sardor", 2: "Alice", 3: "Bram"}
	net.identities = {1: {"puid": "a", "epic": ""}, 2: {"puid": "b", "epic": ""}, 3: {"puid": "c", "epic": ""}}
	net.roster_changed.emit()
	inst.get_node("PlayersPanel")._box.visible = true
	inst.get_node("PlayersPanel")._rebuild()
