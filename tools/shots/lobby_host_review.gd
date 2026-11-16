extends RefCounted
## Review the connected host state without requesting router port mapping.

static func setup(inst: Node, tree: SceneTree) -> void:
	tree.root.get_node("Net").host()
	inst._refresh()
