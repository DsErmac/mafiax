extends RefCounted
## Ghost camera layout capture for tools/shot.gd.


static func setup(inst: Node, tree: SceneTree) -> void:
	var controller := inst.get_node("MatchController") as MatchController
	controller.phase = Phase.Id.DAY
	inst.get_node("PhaseHud")._on_phase(Phase.Id.DAY, true)
	var players := inst.get_node("Players") as Node2D
	var target := load("res://scenes/player/Player.tscn").instantiate() as Player
	target.name = "2"
	target.position = Vector2(160, 90)
	target.display_name = "P2"
	players.add_child(target)
	target.visibility_known = true
	target.seen = true
	target.apply_presence(PresenceRules.State.OUTSIDE, target.position)
	inst.get_node("LifeTracker")._set_my_state(LifeState.Id.GHOST, 0.0)
	await tree.create_timer(0.2).timeout
	inst.get_node("SpectatorPanel")._cycle(1)
