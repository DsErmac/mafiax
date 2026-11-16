extends Node
## Server-side singleplayer actors. Every decision calls the same validated actions
## used for real players; bots never create a network peer or receive hidden RPCs.

var _town: Node2D
var _net: Node
var _match: MatchController
var _roles: RoleDirector
var _life: LifeTracker
var _presence: PresenceManager
var _day: DayOps
var _mafia: MafiaOps
var _doctor: DoctorOps
var _detective: DetectiveOps
var _chat: PublicChat
var _mafia_chat: MafiaChat
var _players: Node2D
var _ids: Array[int] = []
var _epoch := 0
var _rng := RandomNumberGenerator.new()
var _waypoints: Dictionary = {}
var _known_roles: Dictionary = {}  # bot -> {inspected peer -> true role}
var _accused: Dictionary = {}      # bot -> public accusation this day


func bind(town: Node2D) -> void:
	_town = town
	_net = Services.node("Net")
	_ids.assign(_net.bot_ids)
	_match = town.get_node("MatchController")
	_roles = town.get_node("RoleDirector")
	_life = town.get_node("LifeTracker")
	_presence = town.get_node("PresenceManager")
	_day = town.get_node("DayOps")
	_mafia = town.get_node("MafiaOps")
	_doctor = town.get_node("DoctorOps")
	_detective = town.get_node("DetectiveOps")
	_chat = town.get_node("PublicChat")
	_mafia_chat = town.get_node("MafiaChat")
	_players = town.get_node("Players")
	_rng.randomize()
	_match.phase_changed.connect(_on_phase)
	_chat.message_received.connect(_hear_chat)


func _on_phase(phase: Phase.Id) -> void:
	_epoch += 1
	_waypoints.clear()
	match phase:
		Phase.Id.DAY: _play_day(_epoch)
		Phase.Id.VOTING: _play_vote(_epoch)
		Phase.Id.DOCTOR: _play_doctor(_epoch)
		Phase.Id.MAFIA: _play_mafia(_epoch)
		Phase.Id.DETECTIVE: _play_detective(_epoch)


func _active(epoch: int, phase: Phase.Id) -> bool:
	return is_inside_tree() and _net.singleplayer_active and _epoch == epoch and _match.phase == phase


func _pause(seconds: float, epoch: int, phase: Phase.Id) -> bool:
	await get_tree().create_timer(seconds).timeout
	return _active(epoch, phase)


func _living_bots(role: Roles.Id = Roles.Id.UNKNOWN) -> Array[int]:
	var out: Array[int] = []
	for id in _ids:
		if _life.is_alive(id) and (role == Roles.Id.UNKNOWN or _roles.role_of(id) == role):
			out.append(id)
	return out


func _living_targets(except_id: int, exclude_mafia: bool = false) -> Array[int]:
	var out: Array[int] = []
	for id in _match.get_player_ids():
		if id != except_id and _life.is_alive(id) and (not exclude_mafia or _roles.role_of(id) != Roles.Id.MAFIA):
			out.append(id)
	return out


func _pick(values: Array) -> int:
	return int(values[_rng.randi_range(0, values.size() - 1)]) if not values.is_empty() else 0


func _play_day(epoch: int) -> void:
	_accused.clear()
	if not await _pause(1.2, epoch, Phase.Id.DAY):
		return
	for id in _living_bots():
		_presence.server_request_exit(id)
		_choose_waypoint(id)
	if not await _pause(3.0, epoch, Phase.Id.DAY):
		return
	for id in _living_bots():
		var found := _known_mafia(id)
		if found != 0:
			_accused[id] = found
			_chat.server_submit(id, "I checked %s. They are Mafia. Vote carefully." % PlayerNames.of(found))
			continue
		var choices := _living_targets(id, _roles.role_of(id) == Roles.Id.MAFIA)
		var suspect := _pick(choices)
		if suspect == 0:
			continue
		_accused[id] = suspect
		var lines := ["I want to hear from %s.", "%s has been quiet. What did you see?", "Keep an eye on %s today."]
		_chat.server_submit(id, lines[_rng.randi_range(0, lines.size() - 1)] % PlayerNames.of(suspect))
		if not await _pause(2.0, epoch, Phase.Id.DAY):
			return


func _play_vote(epoch: int) -> void:
	for id in _living_bots():
		if not await _pause(_rng.randf_range(1.0, 2.0), epoch, Phase.Id.VOTING):
			return
		var target := _vote_target(id)
		if target != 0:
			_day.server_cast(id, target)


func _vote_target(bot: int) -> int:
	var mafia_bot := _roles.role_of(bot) == Roles.Id.MAFIA
	var choices := _living_targets(bot, mafia_bot)
	if _net.training_role != Roles.Id.UNKNOWN:
		choices.erase(1)  # A practice ballot cannot eliminate the learner.
	if choices.is_empty():
		return 0
	var verified := _known_mafia(bot)
	if verified != 0 and choices.has(verified):
		return verified
	var accused := int(_accused.get(bot, 0))
	if choices.has(accused) and _rng.randf() < 0.7:
		return accused
	return _pick(choices)


func _known_mafia(bot: int) -> int:
	var known: Dictionary = _known_roles.get(bot, {})
	for id in known:
		if known[id] == Roles.Id.MAFIA and _life.is_alive(id):
			return int(id)
	return 0


func _play_doctor(epoch: int) -> void:
	if not await _pause(3.0, epoch, Phase.Id.DOCTOR):
		return
	for id in _living_bots(Roles.Id.DOCTOR):
		var choices := _living_targets(id)
		choices.shuffle()
		for target in choices:
			if _presence.state_of(id) != PresenceRules.State.OUTSIDE and not _presence.server_request_exit(id):
				break
			if _visit_house(id, target) and _doctor.server_protect(id, target):
				_presence.send_home(id)
				break
			_presence.send_home(id)


func _play_mafia(epoch: int) -> void:
	var mafia_bots := _living_bots(Roles.Id.MAFIA)
	if mafia_bots.is_empty():
		return
	# Give a human Mafia time to choose and act before a partner takes over.
	var human_mafia := _roles.role_of(1) == Roles.Id.MAFIA and _life.is_alive(1)
	if human_mafia:
		_mafia_chat._server_submit(mafia_bots[0], "I'll cover the target if you need me.")
		if _net.training_role == Roles.Id.MAFIA:
			return  # The learner carries out the first strike; the partner stays in the hideout.
	if not await _pause(16.0 if human_mafia else 7.0, epoch, Phase.Id.MAFIA):
		return
	var attacker := mafia_bots[0]
	var target := _mafia.current_target()
	if target == 0 or not _life.is_alive(target):
		var choices := _living_targets(attacker, true)
		if _net.training_role != Roles.Id.UNKNOWN:
			choices.erase(1)
		target = _pick(choices)
		if target == 0 or not _mafia.server_set_target(attacker, target):
			return
	if not _presence.server_request_exit(attacker):
		return
	if not _visit_house(attacker, target) or not _mafia.server_attack(attacker):
		_presence.send_home(attacker)
		return
	if await _pause(_match.settings.scaled(_match.settings.attack_duration + _match.settings.sighting_duration) + 0.4, epoch, Phase.Id.MAFIA):
		_presence.send_home(attacker)


func _play_detective(epoch: int) -> void:
	if not await _pause(4.0, epoch, Phase.Id.DETECTIVE):
		return
	for id in _living_bots(Roles.Id.DETECTIVE):
		var choices := _living_targets(id)
		var known: Dictionary = _known_roles.get(id, {})
		choices = choices.filter(func(target: int) -> bool: return not known.has(target))
		var target := _pick(choices)
		if target == 0 or not _detective.server_choose(id, DetectiveTool.Id.BRIEFCASE):
			continue
		if not _presence.server_request_exit(id):
			continue
		if _visit_house(id, target) and _detective.server_act(id, target):
			known[target] = _roles.role_of(target)
			_known_roles[id] = known
		_presence.send_home(id)


func _visit_house(bot: int, target: int) -> bool:
	var home := _presence.home_of(target)
	if home == null:
		return false
	_presence.teleport_outside(bot, home.entrance_position())
	return true


func _hear_chat(sender: int, text: String) -> void:
	if BotPeers.is_bot(sender) or _match.phase != Phase.Id.DAY:
		return
	# Human accusations are a clue, not an order: each bot may follow one.
	var lower := text.to_lower()
	if not (lower.contains("suspect") or lower.contains("vote") or lower.contains("mafia")):
		return
	for target in _living_targets(sender):
		if lower.contains(PlayerNames.of(target).to_lower()):
			for bot in _living_bots():
				if _rng.randf() < 0.35:
					_accused[bot] = target
			return


func _choose_waypoint(bot: int) -> void:
	_waypoints[bot] = Vector2(_rng.randf_range(-200.0, 200.0), _rng.randf_range(-10.0, 155.0))


func _physics_process(delta: float) -> void:
	if _match == null or (_match.phase != Phase.Id.DAY and _match.phase != Phase.Id.VOTING):
		return
	for id in _living_bots():
		if _presence.state_of(id) != PresenceRules.State.OUTSIDE:
			continue
		var player := _players.get_node_or_null(str(id)) as Player
		if player == null:
			continue
		if not _waypoints.has(id) or player.global_position.distance_to(_waypoints[id]) < 18.0:
			_choose_waypoint(id)
		player.velocity = player.global_position.direction_to(_waypoints[id]) * 85.0
		player.move_and_slide()
