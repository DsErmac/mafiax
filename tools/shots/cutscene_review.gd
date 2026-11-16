extends RefCounted
## SHOT_CUTSCENE=nightfall|dawn|attack|investigation|shot|doctor|ballot|verdict|game_over|morning_report|tie|hideout|gathering|ghost|failed_strike|doctor_save
static func setup(inst: Node, _tree: SceneTree) -> void:
	var kind := OS.get_environment("SHOT_CUTSCENE")
	if kind == "":
		kind = "nightfall"
	var titles := {
		"nightfall": "NIGHT FALLS", "dawn": "DAYBREAK", "attack": "THE STRIKE",
		"investigation": "CASE FILE OPENED", "shot": "SHOT FIRED",
		"doctor": "PROTECTION SET", "ballot": "THE BALLOT OPENS",
		"verdict": "THE TOWN HAS SPOKEN", "game_over": "CASE CLOSED",
		"morning_report": "MORNING REPORT", "tie": "NO VERDICT",
		"hideout": "SECRET HIDEOUT",
		"gathering": "TOWN GATHERING", "ghost": "BEYOND THE VEIL",
		"failed_strike": "THE STRIKE FAILED", "doctor_save": "A LIFE WAS SAVED",
	}
	inst._cutscenes.show_event(kind, titles.get(kind, "CASE FILE OPENED"), "The city keeps its secrets.")
