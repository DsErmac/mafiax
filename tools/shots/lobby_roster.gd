extends RefCounted
static func setup(inst, tree) -> void:
	var net = tree.root.get_node("Net")
	net.host()
	net.roster = {1: "Sardor", 2: "Alice", 3: "Bram", 4: "Cora"}
	net.roster_changed.emit()
