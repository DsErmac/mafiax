extends Node2D
## Town level. The server decides who exists; clients mirror it via RPC.
## Movement is client-authoritative (the server snaps back contradictions; see PresenceManager).

const PLAYER_SCENE := preload("res://scenes/player/Player.tscn")
const BOT_DIRECTOR := preload("res://scripts/game/bot_director.gd")
const CUTSCENE_DIRECTOR := preload("res://scripts/ui/cutscene_director.gd")
const TRAINING_GUIDE := preload("res://scripts/ui/training_guide.gd")

@onready var _players: Node2D = $Players
@onready var _hud := $InteractionPrompt
@onready var _match: MatchController = $MatchController
@onready var _roles: RoleDirector = $RoleDirector
@onready var _presence: PresenceManager = $PresenceManager
@onready var _chat: MafiaChat = $MafiaChat
@onready var _relay: PositionRelay = $PositionRelay
@onready var _ops: MafiaOps = $MafiaOps
@onready var _life: LifeTracker = $LifeTracker
@onready var _detective: DetectiveOps = $DetectiveOps
@onready var _detective_panel := $DetectivePanel
@onready var _doctor: DoctorOps = $DoctorOps
@onready var _day: DayOps = $DayOps
@onready var _key_hint := $KeyHint
@onready var _judge: WinJudge = $WinJudge
@onready var _game_over_panel := $GameOverPanel
@onready var _words: LastWords = $LastWords
@onready var _report: MorningReport = $MorningReport
@onready var _sentence_panel := $LastSentencePanel
@onready var _report_panel := $MorningReportPanel
@onready var _casebook_panel := $CasebookPanel
@onready var _spectator_panel := $SpectatorPanel
@onready var _public_chat: PublicChat = $PublicChat
@onready var _voting_panel := $VotingPanel
@onready var _day_chat_panel := $DayChatPanel
@onready var _hideout: Hideout = $Hideout
@onready var _phase_hud := $PhaseHud
@onready var _chat_panel := $MafiaChatPanel
@onready var _fountain := $Fountain

var _cutscenes
var _last_cutscene_phase: Phase.Id = Phase.Id.LOBBY
var _last_gather_msec := 0

var _spawn_points: Array[Vector2] = [
	Vector2(0, 90), Vector2(-70, 90), Vector2(70, 90), Vector2(-140, 90), Vector2(140, 90),
	Vector2(-70, -90), Vector2(70, -90), Vector2(-140, -90), Vector2(140, -90), Vector2(0, -90),
]
var _next_spawn := 0
var _peer_ready: Array[int] = []
var _reconnect_positions: Dictionary = {}  # retained/new peer -> last authoritative position
var _recovering_peers: Dictionary = {}  # new peer -> true until its Town reports ready


func _ready() -> void:
	if TouchControls.wanted() and DisplayServer.get_name() != "headless":
		add_child(TouchControls.new())
	_hud.set_text("")
	_phase_hud.bind(_match, _roles)
	_phase_hud.bind_world(_players)
	_phase_hud.bind_interior(_presence, _life)
	_phase_hud.bind_objectives(_ops, _doctor, _detective)
	_chat_panel.bind(_chat, _presence, _ops)
	_detective_panel.bind(_detective, _presence, _roles, _match, _life)
	_voting_panel.bind(_day, _match, _life)
	_day_chat_panel.bind(_public_chat, _match, _life)
	_sentence_panel.bind(_words, _life)
	_report_panel.bind(_report, _match)
	_casebook_panel.bind(_match, _day, _report)
	var cached_casebook: Dictionary = Services.node("Net").take_reconnect_client_cache()
	if not cached_casebook.is_empty():
		_casebook_panel.restore_reconnect_snapshot(cached_casebook)
	_spectator_panel.bind(_match, _life, _players)
	_report_panel.bind_casebook(_casebook_panel)
	_phase_hud.bind_casebook(_casebook_panel)
	_cutscenes = CUTSCENE_DIRECTOR.new()
	add_child(_cutscenes)
	_game_over_panel.bind(_judge, _match, _roles, _day, _report, _cutscenes)
	_wire_voice()
	Services.node("FriendsService").set_activity("In a match", Services.node("EosService").lobby_id())
	_wire_audio()
	$AchievementHooks.bind(_roles, _life, _day, _judge, _ops, _detective, _words)
	_wire_messages()
	_fountain.gathering_requested.connect(_request_gathering)
	_wire_cutscenes()
	if Services.node("Net").training_role != Roles.Id.UNKNOWN:
		var guide := TRAINING_GUIDE.new()
		guide.name = "TrainingGuide"
		$PhaseHud/Root.add_child(guide)
		guide.bind(_match, _roles, _presence, _life, _day, _ops, _doctor, _detective)
	_roles.role_received.connect(func() -> void: _hideout.set_discovered(_roles.my_role == Roles.Id.MAFIA))
	var net := Services.node("Net")
	net.roster_changed.connect(_refresh_looks)
	net.match_peer_dropped.connect(_on_match_peer_dropped)
	net.match_peer_reconnected.connect(_on_match_peer_reconnected)
	net.match_peer_expired.connect(_on_match_peer_expired)
	if multiplayer.is_server():
		_match.player_ids_provider = func() -> Array: return _peer_ready.duplicate()
		_server_add_player(multiplayer.get_unique_id())
		if net.singleplayer_active:
			for bot_id in net.bot_ids:
				_server_add_player(bot_id)
			var director := BOT_DIRECTOR.new()
			add_child(director)
			director.bind(self)
			_match.start_match.call_deferred()
	else:
		_announce_ready()


## The host may still be loading this scene when the first request is sent (the RPC is
## then dropped), so keep asking until our own player exists. The server ignores repeats.
func _announce_ready() -> void:
	while not _players.has_node(str(multiplayer.get_unique_id())):
		_client_ready.rpc_id(1)
		await get_tree().create_timer(0.5).timeout
		if not is_inside_tree():
			return


func _server_add_player(id: int) -> void:
	var pos := _spawn_points[_next_spawn % _spawn_points.size()]
	_next_spawn += 1
	# Tell the newcomer about everyone already here, then everyone about the newcomer.
	if id != multiplayer.get_unique_id() and not BotPeers.is_bot(id):
		for p in _players.get_children():
			var other := p.name.to_int()
			# Never tell a newcomer where someone they may not see is standing.
			var pos_seen: Vector2 = p.global_position if _relay.can_observer_see(id, other) else Vector2.ZERO
			_spawn_player.rpc_id(id, other, pos_seen)
	_peer_ready.append(id)
	for peer in _peer_ready:
		if peer != multiplayer.get_unique_id() and not BotPeers.is_bot(peer):
			_spawn_player.rpc_id(peer, id, pos)
	_spawn_player(id, pos)
	if id != multiplayer.get_unique_id() and not BotPeers.is_bot(id):
		_match.sync_to(id)
		_roles.sync_to(id)
		_presence.sync_to(id)
		_judge.sync_to(id)
		_relay.refresh_visibility(id)
		if _match.phase != Phase.Id.LOBBY:
			_life.register_spectator(id)  # joined a match in progress: watch only


@rpc("any_peer", "call_remote", "reliable")
func _client_ready() -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if _recovering_peers.has(id):
		_server_restore_player(id)
	elif not _peer_ready.has(id):
		_server_add_player(id)


@rpc("authority", "call_remote", "reliable")
func _spawn_player(id: int, pos: Vector2) -> void:
	if _players.has_node(str(id)):
		return
	var p: Player = PLAYER_SCENE.instantiate()
	p.name = str(id)  # authority is derived from the name in Player._enter_tree
	p.position = pos
	p.display_name = PlayerNames.of(id)
	p.color_index = PlayerNames.color_index(id)
	_players.add_child(p)
	var profile := PlayerNames.profile_of(id)
	p.set_profile(int(profile.title), int(profile.accent))
	if id == multiplayer.get_unique_id():
		if _life.my_state == LifeState.Id.GHOST:
			p.set_ghost(true)
		p.prompt_changed.connect(_hud.set_text)
		p.target_changed.connect(func(t: Interactable) -> void: _key_hint.point_at(t))
		p.exit_requested.connect(_presence.request_exit)
	if id == multiplayer.get_unique_id():
		p.moved.connect(_relay.submit_local)


func _refresh_looks() -> void:
	for node in _players.get_children():
		var p := node as Player
		if p:
			p.set_color(PlayerNames.color_index(p.name.to_int()))
			var profile := PlayerNames.profile_of(p.name.to_int())
			p.set_profile(int(profile.title), int(profile.accent))


@rpc("authority", "call_remote", "reliable")
func _despawn_player(id: int) -> void:
	_relay.forget_peer(id)
	var p := _players.get_node_or_null(str(id))
	if p:
		p.queue_free()


func _on_match_peer_dropped(id: int, _puid: String) -> void:
	if not multiplayer.is_server() or not _peer_ready.has(id):
		return
	var player := _players.get_node_or_null(str(id)) as Node2D
	_reconnect_positions[id] = player.global_position if player else Vector2.ZERO
	_despawn_everywhere(id)


func _on_match_peer_reconnected(old_peer: int, new_peer: int) -> void:
	if not multiplayer.is_server() or not _peer_ready.has(old_peer):
		return
	var i := _peer_ready.find(old_peer)
	_peer_ready[i] = new_peer
	_reconnect_positions[new_peer] = _reconnect_positions.get(old_peer, Vector2.ZERO)
	_reconnect_positions.erase(old_peer)
	_recovering_peers[new_peer] = true
	_remap_match_state(old_peer, new_peer)
	# Existing clients must update public ids immediately, even before the returning
	# client's scene finishes loading.
	for peer in _peer_ready:
		if peer != multiplayer.get_unique_id() and peer != new_peer and multiplayer.get_peers().has(peer):
			_apply_peer_remap.rpc_id(peer, old_peer, new_peer)


func _on_match_peer_expired(id: int) -> void:
	if not multiplayer.is_server() or not _peer_ready.has(id):
		return
	_peer_ready.erase(id)
	_reconnect_positions.erase(id)
	_recovering_peers.erase(id)
	_despawn_everywhere(id)
	_day.player_left(id)
	_ops.player_left(id)
	_judge.player_left(id)


func _despawn_everywhere(id: int) -> void:
	_despawn_player(id)
	for peer in _peer_ready:
		if peer != multiplayer.get_unique_id() and multiplayer.get_peers().has(peer):
			_despawn_player.rpc_id(peer, id)


func _remap_match_state(old_peer: int, new_peer: int) -> void:
	_roles.remap_peer(old_peer, new_peer)
	_presence.remap_peer(old_peer, new_peer)
	_life.remap_peer(old_peer, new_peer)
	_day.remap_peer(old_peer, new_peer)
	_ops.remap_peer(old_peer, new_peer)
	_doctor.remap_peer(old_peer, new_peer)
	_detective.remap_peer(old_peer, new_peer)
	_words.remap_peer(old_peer, new_peer)
	_report.remap_peer(old_peer, new_peer)
	_public_chat.remap_peer(old_peer, new_peer)
	_relay.remap_peer(old_peer, new_peer)
	_judge.remap_peer(old_peer, new_peer)


@rpc("authority", "call_remote", "reliable")
func _apply_peer_remap(old_peer: int, new_peer: int) -> void:
	_remap_match_state(old_peer, new_peer)


func _server_restore_player(id: int) -> void:
	if not _recovering_peers.erase(id):
		return
	var pos: Vector2 = _reconnect_positions.get(id, Vector2.ZERO)
	# First reconstruct the returning client's permitted view of the Town.
	for p in _players.get_children():
		var other := p.name.to_int()
		var seen_pos: Vector2 = p.global_position if _relay.can_observer_see(id, other) else Vector2.ZERO
		_spawn_player.rpc_id(id, other, seen_pos)
	# Then restore its public avatar for every currently connected observer.
	for peer in _peer_ready:
		if peer != multiplayer.get_unique_id() and peer != id and multiplayer.get_peers().has(peer):
			_spawn_player.rpc_id(peer, id, pos)
	_spawn_player(id, pos)
	_match.sync_to(id)
	_roles.sync_to(id)
	_presence.sync_to(id)
	_life.sync_to(id)
	_day.sync_to(id)
	_ops.sync_to(id)
	_doctor.sync_to(id)
	_detective.sync_to(id)
	_words.sync_to(id)
	_report.sync_to(id)
	_judge.sync_to(id)
	_relay.refresh_visibility(id)


## Private night events -> HUD messages (each peer only ever gets its own).
func _wire_audio() -> void:
	for h in get_tree().get_nodes_in_group("houses"):
		h.door_used.connect(func(house: House) -> void:
			if _presence.home_of(multiplayer.get_unique_id()) != house:
				Services.sfx("knock"))
	_presence.presence_changed.connect(func(id: int, _s: PresenceRules.State) -> void:
		if id == multiplayer.get_unique_id() and _match.phase != Phase.Id.LOBBY:
			Services.sfx("door", -4.0))
	_public_chat.message_received.connect(func(_s: int, _t: String) -> void: Services.sfx("message", -6.0))
	_chat.message_received.connect(func(_s: int, _t: String) -> void: Services.sfx("message", -6.0))
	_ops.noise_heard.connect(func(_t: String) -> void: Services.sfx("knock", 2.0))
	_ops.attack_result.connect(func(_ok: bool, _t: String) -> void: Services.sfx("attack"))
	_detective.shot_fired.connect(func(_t: int) -> void: Services.sfx("gunshot"))
	_detective.investigation_result.connect(func(_t: int, _r: Roles.Id) -> void: Services.sfx("confirm"))
	_day.executed.connect(func(_v: int, _r: Roles.Id) -> void: Services.sfx("reveal"))


func _wire_messages() -> void:
	_ops.noise_heard.connect(func(t: String) -> void: _phase_hud.show_message(t, 8.0, "ghost"))
	_ops.sighting.connect(func(t: String) -> void: _phase_hud.show_message(t, 5.0, "mask"))
	_ops.attack_result.connect(func(_ok: bool, t: String) -> void: _phase_hud.show_message(t, 8.0, "skull"))
	_life.my_state_changed.connect(func(state: LifeState.Id, secs: float) -> void:
		if state == LifeState.Id.DYING:
			_phase_hud.show_message("You were attacked! You are dying (%d s)." % int(secs), 10.0)
		elif state == LifeState.Id.DEAD:
			_phase_hud.show_message("You are dead.", 10.0)
		elif state == LifeState.Id.GHOST:
			_phase_hud.show_message("You are a ghost. You can watch, but the living cannot see or hear you.", 12.0)
			var me := _players.get_node_or_null(str(multiplayer.get_unique_id())) as Player
			if me:
				me.set_ghost(true))
	_ops.target_changed.connect(_on_target_changed)
	_ops.team_attack_completed.connect(func() -> void: _on_target_changed(0))
	_doctor.result.connect(func(t: String) -> void: _phase_hud.show_message(t, 7.0, "heart"))
	_doctor.saved.connect(func() -> void: Services.achieve("saves"))
	_day.executed.connect(func(v: int, r: Roles.Id) -> void:
		_phase_hud.show_message("%s was executed. They were %s." % [PlayerNames.of(v), Roles.label(r)], 12.0))
	_day.id_card.connect(func(_o: int, n: String, house: String, at_home: bool) -> void:
		_phase_hud.show_message("ID card - %s, %s (%s)" % [n, house.trim_prefix("House"), "answers the door" if at_home else "no answer"], 8.0))
	_day.id_locked.connect(func() -> void: _phase_hud.show_message("ID cards are locked until the day begins.", 6.0))
	_detective.investigation_result.connect(func(t: int, r: Roles.Id) -> void:
		_phase_hud.show_message("%s is %s." % [PlayerNames.of(t), Roles.label(r)], 10.0))
	_detective.shot_fired.connect(func(_t: int) -> void: _phase_hud.show_message("Bang. The pistol is spent.", 8.0))


## Public transitions follow public phase/tally signals. Private actions use only the
## local recipient's signals; no cinematic asks the server for hidden information.
func _wire_cutscenes() -> void:
	_match.phase_changed.connect(func(phase: Phase.Id) -> void:
		if phase == Phase.Id.DOCTOR or (phase == Phase.Id.MAFIA and _last_cutscene_phase != Phase.Id.DOCTOR):
			_cutscenes.show_event("nightfall", "NIGHT FALLS", "The city closes its doors.")
		elif phase == Phase.Id.MORNING:
			_cutscenes.show_event("dawn", "DAYBREAK", "The city waits for news.")
		elif phase == Phase.Id.VOTING:
			_cutscenes.show_event("ballot", "THE BALLOT OPENS", "Choose carefully.")
		_last_cutscene_phase = phase)
	_day.tally_published.connect(func(_counts: Dictionary, executed: int, _tie: bool) -> void:
		if executed != 0:
			_cutscenes.show_event("verdict", "THE TOWN HAS SPOKEN", "%s faces the gallows." % PlayerNames.of(executed))
		elif _tie:
			_cutscenes.show_event("tie", "THE VOTE IS TIED", "No one will be executed."))
	_report.report_received.connect(func(entries: Array) -> void:
		if not entries.is_empty():
			_cutscenes.show_event("morning_report", "MORNING REPORT", "The town learns who did not survive.", true))
	_presence.presence_changed.connect(func(id: int, state: PresenceRules.State) -> void:
		if id == multiplayer.get_unique_id() and state == PresenceRules.State.HIDEOUT:
			_cutscenes.show_event("hideout", "THE HIDEOUT", "Choose a target with your team.", true))
	_ops.attack_result.connect(func(ok: bool, message: String) -> void:
		if ok:
			_cutscenes.show_event("attack", "THE STRIKE", "Leave before the city wakes.", true)
		elif message.contains("was protected - the attack failed!") or message == "The attack could not be completed.":
			_cutscenes.show_event("failed_strike", "THE STRIKE FAILED", message, true))
	_life.my_state_changed.connect(func(state: LifeState.Id, _seconds: float) -> void:
		if state == LifeState.Id.DYING:
			_cutscenes.show_event("attack", "YOU WERE HIT", "The attacker remains unknown.", true)
		elif state == LifeState.Id.GHOST:
			_cutscenes.show_event("ghost", "BEYOND THE VEIL", "Watch the town. The living cannot hear you.", true))
	_detective.investigation_result.connect(func(target: int, role: Roles.Id) -> void:
		_cutscenes.show_event("investigation", "CASE FILE OPENED", "%s is %s." % [PlayerNames.of(target), Roles.label(role)], true))
	_detective.shot_fired.connect(func(target: int) -> void:
		_cutscenes.show_event("shot", "SHOT FIRED", "The pistol is spent.", true))
	_doctor.patient_changed.connect(func(target: int) -> void:
		if target != 0:
			_cutscenes.show_event("doctor", "PROTECTION SET", "%s is under your care." % PlayerNames.of(target), true))
	_doctor.saved.connect(func() -> void:
		_cutscenes.show_event("doctor_save", "A LIFE WAS SAVED", "Your patient survived the attack.", true))


func _on_target_changed(id: int) -> void:
	for h in get_tree().get_nodes_in_group("houses"):
		h.set_attack_prompt(false)
	var home := _presence.home_of(id)
	if home and not _ops.team_attack_done:
		home.set_attack_prompt(true)
	var me := _players.get_node_or_null(str(multiplayer.get_unique_id())) as Player
	if me:
		me.refresh_prompt()


func _request_gathering() -> void:
	if multiplayer.is_server():
		_server_gather(multiplayer.get_unique_id())
	else:
		_gather_request.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _gather_request() -> void:
	if multiplayer.is_server():
		_server_gather(multiplayer.get_remote_sender_id())


func _server_gather(peer: int) -> void:
	if _match.phase != Phase.Id.DAY or not _life.is_alive(peer):
		return
	if not _presence.is_near(peer, _fountain.global_position):
		return
	var now := Time.get_ticks_msec()
	if _last_gather_msec > 0 and now - _last_gather_msec < 15000:
		return
	_last_gather_msec = now
	if BotPeers.is_online():
		_gather_announcement.rpc(peer)
	_gather_announcement(peer)


@rpc("authority", "call_remote", "reliable")
func _gather_announcement(peer: int) -> void:
	_phase_hud.show_gathering(PlayerNames.of(peer))
	_cutscenes.show_event("gathering", "TOWN GATHERING", "%s calls everyone to the fountain." % PlayerNames.of(peer), true)


func _wire_voice() -> void:
	var v := Services.node("VoiceService")
	if v == null:
		return
	v.positions = _voice_positions
	v.speaking_changed.connect(_on_speaking)


func _voice_positions() -> Dictionary:
	var out := {}
	for p in _players.get_children():
		if p.visible:
			out[p.name.to_int()] = (p as Node2D).global_position
	return out


func _on_speaking(peer: int, on: bool) -> void:
	var p := _players.get_node_or_null(str(peer)) as Player
	if p:
		p.set_speaking(on)


func _exit_tree() -> void:
	var v := Services.node("VoiceService")
	if v:
		v.positions = Callable()
		v.clear_policy()
