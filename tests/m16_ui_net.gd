extends SceneTree
## Five connected Town scenes: one of each role, every phase, and a Jester result.

const TITLES := {
	Phase.Id.DAY: "Day", Phase.Id.VOTING: "Voting", Phase.Id.EXECUTION: "The Gallows",
	Phase.Id.DOCTOR: "Night - Doctor", Phase.Id.MAFIA: "Night - Mafia",
	Phase.Id.DETECTIVE: "Night - Detective", Phase.Id.DEATH_RESOLUTION: "Before Dawn",
	Phase.Id.MORNING: "Morning", Phase.Id.GAME_OVER: "Game Over",
}
const PHASES := [Phase.Id.DAY, Phase.Id.VOTING, Phase.Id.EXECUTION, Phase.Id.DOCTOR,
	Phase.Id.MAFIA, Phase.Id.DETECTIVE, Phase.Id.DEATH_RESOLUTION, Phase.Id.MORNING,
	Phase.Id.DAY, Phase.Id.GAME_OVER]

var failed := false
var _role := Roles.Id.UNKNOWN
var _phase_seen := {}
var _role_card_seen := false
var _vote_seen := false
var _vote_clicked := false
var _vote_acked := false
var _chat_seen := false
var _detective_seen := false
var _mafia_seen := false
var _room_seen := false
var _objective_seen := false
var _game_over_seen := false
var _captured := {}


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", label])
	failed = failed or not ok


func _wait(condition: Callable, seconds: float = 25.0) -> bool:
	var elapsed := 0.0
	while elapsed < seconds:
		if condition.call():
			return true
		await create_timer(0.1).timeout
		elapsed += 0.1
	return false


func _scene(name: String) -> Node:
	return current_scene.get_node_or_null(name) if current_scene else null


func _run() -> void:
	root.get_node("GameSettings").touch_controls = true
	var net := root.get_node("Net")
	if OS.get_cmdline_user_args()[0] == "server":
		await _server(net)
		quit(1 if failed else 0)
	else:
		await _client(net)


func _server(net: Node) -> void:
	_check("host starts", net.host() == OK)
	if not await _wait(func() -> bool: return root.multiplayer.get_peers().size() == 4, 45.0):
		_check("four clients joined", false)
		return
	net.start_match()
	if not await _wait(func() -> bool: return _scene("Players") != null and _scene("Players").get_child_count() == 5, 45.0):
		_check("five Town scenes loaded", false)
		return
	var mc: MatchController = _scene("MatchController")
	var rd: RoleDirector = _scene("RoleDirector")
	mc.settings.min_players = 5
	mc.settings.mafia_count = 1
	mc.settings.doctor_count = 1
	mc.settings.jester_count = 1
	rd._rng.seed = 163016
	_check("match starts with all five roles", mc.start_match())
	var roles := rd.roles_snapshot()
	_check("one peer per role", roles.size() == 5 and roles.values().count(Roles.Id.MAFIA) == 1
		and roles.values().count(Roles.Id.DETECTIVE) == 1 and roles.values().count(Roles.Id.DOCTOR) == 1
		and roles.values().count(Roles.Id.JESTER) == 1 and roles.values().count(Roles.Id.CITIZEN) == 1)
	await create_timer(1.0).timeout
	var hud := _scene("PhaseHud")
	_check("host sees assigned role card", hud.get_node("%RoleCard").visible
		and hud.get_node("%RoleName").text == Roles.label(rd.my_role))
	var casebook := _scene("CasebookPanel")
	_check("casebook button available during match", hud.get_node("%CasebookButton").visible)
	casebook.open()
	_check("casebook opens and blocks local movement", casebook.is_open()
		and (_scene("Players").get_node("1") as Player).ui_blocked)
	casebook.get("_edit").text = "Check the fountain"
	casebook.call("_add_manual")
	_check("manual note stays in local notes", casebook.get("_notes").size() == 1
		and casebook.get("_facts").is_empty())
	_scene("DayOps").id_card.emit(2, "Visitor", "House 2", true)
	_scene("MorningReport").report_received.emit([{"id": 3, "sentence": "I saw a mask"}])
	_check("private ID and morning death are facts", casebook.get("_facts").size() == 2
		and str(casebook.get("_facts")[0]).contains("Visitor")
		and str(casebook.get("_facts")[1]).contains("Role unknown"))
	_check("last words stay unverified claims", casebook.get("_claims").size() == 1
		and str(casebook.get("_claims")[0]).contains("I saw a mask"))
	var recap: Dictionary = casebook.get("_recap_events")
	_check("public recap excludes private ID and note", recap[1].size() == 2
		and not str(recap[1]).contains("Visitor") and not str(recap[1]).contains("fountain")
		and str(recap[1]).contains("unverified"))
	_scene("DayOps").tally_published.emit({2: 3, 3: 1}, 2, false)
	_check("vote tally enters day recap", recap[1].size() == 3
		and str(recap[1]).contains("VOTE"))
	var news := _scene("MorningReportPanel")
	news.get_node("%RecapButton").pressed.emit()
	_check("morning button opens public recap tab", casebook.is_open()
		and casebook.get("_tabs").current_tab == 3
		and not casebook.get("_entry").visible and not news.get_node("Panel").visible)
	casebook.close()
	_check("closing casebook restores movement", not (_scene("Players").get_node("1") as Player).ui_blocked)
	_observe(mc, rd)
	for phase in PHASES.slice(1, PHASES.size() - 1):
		_check("advance to %s" % Phase.label(phase), mc._machine.transition(phase))
		await create_timer(0.15).timeout
		_observe(mc, rd)
		await create_timer(1.35 if phase == Phase.Id.VOTING else 0.65).timeout
		_check("host phase title %s" % Phase.label(phase), hud.get_node("%PhaseName").text == TITLES[phase])
		_observe(mc, rd)
		if phase == Phase.Id.DOCTOR or phase == Phase.Id.MAFIA or phase == Phase.Id.DETECTIVE:
			_check("vote result closed before %s" % Phase.label(phase), not _scene("VotingPanel/Panel").visible)
		if phase == Phase.Id.VOTING:
			var citizen_id := int(roles.find_key(Roles.Id.CITIZEN))
			_check("UI test vote is cleared before execution", _scene("DayOps").server_cast(citizen_id, 0))
		if phase == Phase.Id.MAFIA:
			var mafia_id := int(roles.find_key(Roles.Id.MAFIA))
			var presence: PresenceManager = _scene("PresenceManager")
			var mafia_player: Player = _scene("Players").get_node(str(mafia_id))
			_check("Mafia teleports into hideout", presence.state_of(mafia_id) == PresenceRules.State.HIDEOUT and mafia_player.global_position == _scene("Hideout").inside_position())
			await create_timer(0.5).timeout
			if mafia_id == 1:
				_check("host sees Mafia hideout panel", _scene("MafiaChatPanel").visible)
				_observe(mc, rd)
	var jester_id := int(roles.find_key(Roles.Id.JESTER))
	_check("host saw the role-specific night room", _room_seen)
	_scene("DayOps").executed.emit(jester_id, Roles.Id.JESTER)
	var reveal_in_facts := false
	for fact in casebook.get("_facts"):
		reveal_in_facts = reveal_in_facts or str(fact).contains("Jester")
	_check("public role reveal enters confirmed facts", reveal_in_facts)
	_check("recap keeps separate day cards", recap.has(1) and recap.has(2)
		and str(recap[2]).contains("EXECUTION") and not str(recap[1]).contains("Jester"))
	_check("end match", mc.abort_match())
	await create_timer(2.6).timeout
	_check("Jester result reached host", _scene("WinJudge").winner == WinRules.Winner.JESTER
		and _scene("GameOverPanel/Root").visible)
	_check("host end screen lists all roles", _scene("GameOverPanel").get_node("%Rows").get_child_count() == 5)
	_observe(mc, rd)
	await create_timer(0.5).timeout


func _client(net: Node) -> void:
	var address := OS.get_environment("TEST_JOIN_ADDRESS")
	_check("client joins", net.join("127.0.0.1" if address == "" else address) == OK)
	net.server_disconnected.connect(_finish)
	while true:
		var mc: MatchController = _scene("MatchController")
		var rd: RoleDirector = _scene("RoleDirector")
		if mc and rd:
			_observe(mc, rd)
		await create_timer(0.05).timeout


func _observe(mc: MatchController, rd: RoleDirector) -> void:
	if rd.my_role != Roles.Id.UNKNOWN:
		_role = rd.my_role
	var hud := _scene("PhaseHud")
	if hud == null:
		return
	if _role != Roles.Id.UNKNOWN:
		_role_card_seen = _role_card_seen or (hud.get_node("%RoleCard").visible
			and hud.get_node("%RoleName").text == Roles.label(_role))
		if OS.get_environment("UI_CAPTURE_DIR") != "":
			var reveal := hud.get_node_or_null("RoleReveal")
			if reveal:
				reveal.close()
	if TITLES.has(mc.phase) and hud.get_node("%PhaseName").text == TITLES[mc.phase]:
		_phase_seen[mc.phase] = true
	var first_steps := {
		Roles.Id.MAFIA: {"phase": Phase.Id.MAFIA, "text": "1/4 Choose a team target"},
		Roles.Id.DOCTOR: {"phase": Phase.Id.DOCTOR, "text": "1/3 Go outside"},
		Roles.Id.DETECTIVE: {"phase": Phase.Id.DETECTIVE, "text": "1/4 Choose a tool at home"},
	}
	if first_steps.has(_role) and mc.phase == first_steps[_role].phase:
		_objective_seen = _objective_seen or (hud.get_node("%PhaseSub").visible
			and hud.get_node("%PhaseSub").text == first_steps[_role].text)
	if mc.phase == Phase.Id.DAY or mc.phase == Phase.Id.VOTING or mc.phase == Phase.Id.MORNING:
		_chat_seen = _chat_seen or _scene("DayChatPanel/Panel").visible
	if mc.phase == Phase.Id.VOTING:
		var vote := _scene("VotingPanel")
		var cards := vote.get_node("Panel/VBox/Scroll/Cards")
		_vote_seen = _vote_seen or (vote.get_node("Panel").visible and cards.get_child_count() == 4)
		if _role == Roles.Id.CITIZEN and _vote_seen and not _vote_clicked:
			var button := cards.get_child(0) as Button
			button.set_pressed_no_signal(true)
			button.pressed.emit()
			_vote_clicked = true
		_vote_acked = _vote_acked or _scene("DayOps").my_vote != 0
		if _role == Roles.Id.CITIZEN and _vote_seen:
			_capture_once("citizen-vote")
	if _role == Roles.Id.DETECTIVE and mc.phase == Phase.Id.DETECTIVE:
		var detective := _scene("DetectivePanel")
		_detective_seen = _detective_seen or (detective.get_node("Panel").visible
			and detective.get_node("Panel/VBox/Buttons/PistolButton").text == "PISTOL")
		if _detective_seen:
			_capture_once("detective")
	if _role == Roles.Id.MAFIA and mc.phase == Phase.Id.MAFIA:
		var panel := _scene("MafiaChatPanel")
		_mafia_seen = _mafia_seen or (panel.visible and panel.get_node("Panel/VBox/Instructions").text.contains("Set a target")
			and panel.get_node("Panel/VBox/LeaveButton").visible)
		if _mafia_seen:
			_capture_once("mafia-hideout")
	if mc.phase == Phase.Id.DEATH_RESOLUTION and _role != Roles.Id.UNKNOWN:
		var room := _scene("PhaseHud/Root/NightRoom")
		var titles := {
			Roles.Id.CITIZEN: "Inside your room",
			Roles.Id.MAFIA: "Your night is over",
			Roles.Id.DETECTIVE: "Investigation complete",
			Roles.Id.DOCTOR: "Your rounds are over",
			Roles.Id.JESTER: "The town sleeps",
		}
		_room_seen = _room_seen or (room.visible and room.get_node("Card/VBox/Header/Title").text == titles[_role]
			and not room.get_node("Card/VBox/LeaveRoom").visible)
	if _role == Roles.Id.DOCTOR and mc.phase == Phase.Id.DOCTOR:
		_capture_once("doctor")
	if mc.phase == Phase.Id.GAME_OVER:
		var over := _scene("GameOverPanel")
		_game_over_seen = _game_over_seen or (over.get_node("Root").visible
			and over.get_node("%Rows").get_child_count() == 5
			and over.get_node("%Title").text == ("VICTORY!" if _role == Roles.Id.JESTER else "DEFEAT"))
		if _role == Roles.Id.JESTER and _game_over_seen:
			_capture_once("jester-result")


func _capture_once(tag: String) -> void:
	var directory := OS.get_environment("UI_CAPTURE_DIR")
	if directory == "" or DisplayServer.get_name() == "headless" or _captured.has(tag):
		return
	_captured[tag] = true
	_save_capture.call_deferred(tag, directory)


func _save_capture(tag: String, directory: String) -> void:
	await create_timer(0.4 if tag == "jester-result" else 0.2).timeout
	await process_frame
	var path := directory.path_join("%s-%d.png" % [tag, root.multiplayer.get_unique_id()])
	var error := root.get_texture().get_image().save_png(path)
	print("%s saved %s" % ["PASS" if error == OK else "FAIL", path])


func _finish() -> void:
	_check("client has a unique game role", _role != Roles.Id.UNKNOWN)
	_check("assigned role appears on role card", _role_card_seen)
	_check("all nine phase labels appeared", _phase_seen.size() == TITLES.size())
	_check("public chat appeared", _chat_seen)
	_check("ballot listed four eligible targets", _vote_seen)
	if _role == Roles.Id.CITIZEN:
		_check("clicking a vote card reached the server", _vote_clicked and _vote_acked)
	if _role == Roles.Id.DETECTIVE:
		_check("Detective tool panel appeared", _detective_seen)
	if _role == Roles.Id.MAFIA:
		_check("Mafia hideout panel appeared", _mafia_seen)
	if _role == Roles.Id.MAFIA or _role == Roles.Id.DOCTOR or _role == Roles.Id.DETECTIVE:
		_check("role-specific night objective appeared", _objective_seen)
	_check("role-specific night room appeared after tasks", _room_seen)
	_check("Jester result and five role rows appeared", _game_over_seen)
	quit(1 if failed else 0)
