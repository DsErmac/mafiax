extends RefCounted
## Capture enlarged Settings and a local sound caption using tools/shot.gd.


static func setup(inst: Node, _tree: SceneTree) -> void:
	var gs := Services.settings()
	gs.text_scale = 1.2
	gs.apply()
	if inst.scene_file_path.ends_with("Town.tscn"):
		gs.sound_captions = true
		var match_controller := inst.get_node("MatchController") as MatchController
		match_controller.phase = Phase.Id.DAY
		inst.get_node("PhaseHud")._on_phase(Phase.Id.DAY, true)
		Services.sfx("knock")
