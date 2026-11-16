extends RefCounted


static func setup(inst: Node, _tree: SceneTree) -> void:
	inst._tabs.current_tab = 1
	inst._room_name.text = "The Black Rose"
	inst._list.add_item("The Black Rose  (2/10)")
	inst._list.select(0)
	inst._eos_create.disabled = false
	inst._eos_join.disabled = false
