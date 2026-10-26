extends RefCounted
static func setup(inst, tree) -> void:
	inst._open(preload("res://scenes/ui/SettingsPanel.tscn"))
