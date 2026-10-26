extends RefCounted
static func setup(inst, tree) -> void:
	var g = inst.get_node("GameOverPanel")
	g.get_node("Root").visible = true
	g.get_node("Root/Dim").color = Color(1, 0, 1, 1)
	g.layer = 50
	inst.get_node("PhaseHud").layer = 1
	print("hud class ", inst.get_node("PhaseHud").get_class(), " script ", inst.get_node("PhaseHud").get_script().resource_path)
