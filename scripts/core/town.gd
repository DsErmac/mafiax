extends Node2D
## Town level. The server decides who exists; clients mirror it via RPC.
## Movement is client-authoritative (the server snaps back contradictions; see PresenceManager).

const PLAYER_SCENE := preload("res://scenes/player/Player.tscn")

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
@onready var _day: DayOps = $DayOps
@onready var _key_hint := $KeyHint
@onready var _judge: WinJudge = $WinJudge
@onready var _game_over_panel := $GameOverPanel
@onready var _words: LastWords = $LastWords
@onready var _report: MorningReport = $MorningReport
@onready var _sentence_panel := $LastSentencePanel
@onready var _report_panel := $MorningReportPanel
@onready var _public_chat: PublicChat = $PublicChat
@onready var _voting_panel := $VotingPanel
@onready var _day_chat_panel := $DayChatPanel
@onready var _hideout: Hideout = $Hideout
@onready var _phase_hud := $PhaseHud
@onready var _chat_panel := $MafiaChatPanel

var _spawn_points: Array[Vector2] = [
	Vector2(0, 90), Vector2(-70, 90), Vector2(70, 90), Vector2(-140, 90), Vector2(140, 90),
	Vector2(-70, -90), Vector2(70, -90), Vector2(-140, -90), Vector2(140, -90), Vector2(0, -90),
]
var _next_spawn := 0
var _peer_ready: Array[int] = []


func _ready() -> void:
	_hud.set_text("")
	_phase_hud.bind(_match, _roles)
	_phase_hud.bind_world(_players)
	_chat_panel.bind(_chat, _presence, _ops)
	_detective_panel.bind(_detective, _presence, _roles, _match, _life)
	_voting_panel.bind(_day, _match, _life)
	_day_chat_panel.bind(_public_chat, _match)
	_sentence_panel.bind(_words, _life)
	_report_panel.bind(_report, _match)
	_game_over_panel.bind(_judge, _match, _roles)
	_wire_voice()
	Services.node("FriendsService").set_activity("In a match", Services.node("EosService").lobby_id())
	_wire_audio()
	$AchievementHooks.bind(_roles, _life, _day, _judge, _ops, _detective, _words)
	_wire_messages()
	_roles.role_received.connect(func() -> void: _hideout.set_discovered(_roles.my_role == Roles.Id.MAFIA))
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if multiplayer.is_server():
		_match.player_ids_provider = func() -> Array: return _peer_ready.duplicate()
		_server_add_player(multiplayer.get_unique_id())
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
	if id != multiplayer.get_unique_id():
		for p in _players.get_children():
			_spawn_player.rpc_id(id, p.name.to_int(), p.global_position)
	_peer_ready.append(id)
	for peer in _peer_ready:
		if peer != multiplayer.get_unique_id():
			_spawn_player.rpc_id(peer, id, pos)
	_spawn_player(id, pos)
	if id != multiplayer.get_unique_id():
		_match.sync_to(id)
		_roles.sync_to(id)
		_presence.sync_to(id)
		_relay.refresh_visibility(id)
		if _match.phase != Phase.Id.LOBBY:
			_life.register_spectator(id)  # joined a match in progress: watch only


@rpc("any_peer", "call_remote", "reliable")
func _client_ready() -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if not _peer_ready.has(id):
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
	if id == multiplayer.get_unique_id():
		p.prompt_changed.connect(_hud.set_text)
		p.target_changed.connect(func(t: Interactable) -> void: _key_hint.point_at(t))
		p.exit_requested.connect(_presence.request_exit)
	if id == multiplayer.get_unique_id():
		p.moved.connect(_relay.submit_local)


@rpc("authority", "call_remote", "reliable")
func _despawn_player(id: int) -> void:
	var p := _players.get_node_or_null(str(id))
	if p:
		p.queue_free()


func _on_peer_disconnected(id: int) -> void:
	if multiplayer.is_server():
		_peer_ready.erase(id)
		_despawn_player(id)
		for peer in _peer_ready:
			if peer != multiplayer.get_unique_id():
				_despawn_player.rpc_id(peer, id)
		_day.player_left(id)
		_ops.player_left(id)
		_judge.player_left(id)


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
	_day.executed.connect(func(v: int, r: Roles.Id) -> void:
		_phase_hud.show_message("%s was executed. They were %s." % [PlayerNames.of(v), Roles.label(r)], 12.0))
	_day.id_card.connect(func(_o: int, n: String, house: String, at_home: bool) -> void:
		_phase_hud.show_message("ID card - %s, %s (%s)" % [n, house.trim_prefix("House"), "answers the door" if at_home else "no answer"], 8.0))
	_day.id_locked.connect(func() -> void: _phase_hud.show_message("ID cards are locked until the day begins.", 6.0))
	_detective.investigation_result.connect(func(t: int, r: Roles.Id) -> void:
		_phase_hud.show_message("%s is %s." % [PlayerNames.of(t), Roles.label(r)], 10.0))
	_detective.shot_fired.connect(func(_t: int) -> void: _phase_hud.show_message("Bang. The pistol is spent.", 8.0))


func _on_target_changed(id: int) -> void:
	for h in get_tree().get_nodes_in_group("houses"):
		h.set_attack_prompt(false)
	var home := _presence.home_of(id)
	if home:
		home.set_attack_prompt(true)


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
