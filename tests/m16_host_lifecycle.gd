extends SceneTree
## The host's UPnP worker belongs to the connection, not the lobby scene.

const LOBBY := "res://scenes/lobby/Lobby.tscn"
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, description: String) -> void:
	print(("PASS " if ok else "FAIL ") + description)
	if not ok:
		_fails += 1


func _run() -> void:
	var net := root.get_node("Net")
	var auth := root.get_node("AuthService")
	auth.remember = false
	var lobby := (load(LOBBY) as PackedScene).instantiate()
	root.add_child(lobby)
	current_scene = lobby
	lobby._on_host()
	_check(net.is_online() and net.port_mapper != null, "hosting owns a port mapper")
	lobby.queue_free()  # starting a match removes the lobby scene
	await process_frame
	current_scene = null
	_check(is_instance_valid(net.port_mapper) and net.port_mapper.is_inside_tree(), "port mapper survives lobby exit")
	net.close()
	await process_frame
	_check(net.port_mapper == null, "closing the host releases the mapper")

	lobby = (load(LOBBY) as PackedScene).instantiate()
	root.add_child(lobby)
	current_scene = lobby
	lobby._on_host()
	lobby._on_back()  # can happen before UPnP discovery finishes
	await process_frame
	_check(not net.is_online() and net.port_mapper == null, "back during UPnP setup closes the host")
	quit(0 if _fails == 0 else 1)
