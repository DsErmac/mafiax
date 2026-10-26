extends Node
## Autoload "VoiceService": voice chat over an EOS RTC room.
## The host's EOS lobby carries the room and its id is shared through the game connection, so
## everyone signed in (Epic or guest) can talk no matter how they found the game.
## What each player may hear / say comes from the server (VoicePolicy + VoiceRules); this
## script applies it with per-participant mute and volume (proximity by day).

signal state_changed
signal speaking_changed(peer_id: int, speaking: bool)

enum State { OFF, IDLE, CONNECTING, ACTIVE, ERROR }
enum Mode { OPEN, PUSH_TO_TALK }

const APPLY_INTERVAL := 0.3
const BASE_VOLUME := 50.0  # EOS default; 0..100

var state: State = State.OFF
var status_text := "Voice chat is off"
var muted := false
var mode: Mode = Mode.OPEN
var ptt_down := false
var proximity := true
var mic_volume := 1.0   # 0..1
var out_volume := 1.0   # 0..1
var speaking: Dictionary = {}  # peer id -> bool (only peers we may hear, and ourselves)
## Set by the town: returns {peer id: Vector2} for the players we can currently see.
var positions: Callable

## Players this listener silenced personally (this session only).
var muted_peers: Dictionary = {}

var _hear: Array = []
var _speak := true
var _policy_set := false
var _applied_recv: Dictionary = {}  # puid -> {"on": bool, "vol": float}
var _applied_send := -1
var _applied_send_vol := -1.0
var _applied_out := -1.0
var _timer := 0.0
var _joining := false
var _room := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var gs := get_node_or_null("/root/GameSettings")
	if gs:
		mode = gs.voice_mode
		proximity = gs.voice_proximity
		mic_volume = gs.mic_volume
		out_volume = gs.voice_out_volume
	var net := get_node_or_null("/root/Net")
	if net:
		net.voice_room_changed.connect(_on_voice_room)
	var eos := get_node_or_null("/root/EosService")
	if eos:
		eos.lobby_changed.connect(_refresh_state)
	var auth := get_node_or_null("/root/AuthService")
	if auth:
		auth.state_changed.connect(_refresh_state)
	IEOS.rtc_audio_participant_updated.connect(_on_participant_updated)
	_refresh_state()


#region Policy (from the server)

## hear: peer ids whose voice we may listen to. speak: may our microphone transmit?
func set_policy(hear: Array, speak: bool) -> void:
	_hear = hear.duplicate()
	_speak = speak
	_policy_set = true
	_timer = APPLY_INTERVAL  # apply right away
	state_changed.emit()


func clear_policy() -> void:
	_hear.clear()
	_speak = true
	_policy_set = false
	speaking.clear()


## True when our own microphone is currently allowed to transmit.
func transmitting_allowed() -> bool:
	return state == State.ACTIVE and _speak and not muted and (mode == Mode.OPEN or ptt_down)


func hear_list() -> Array:
	return _hear.duplicate()


func policy_set() -> bool:
	return _policy_set


func policy_allows_speaking() -> bool:
	return _speak

#endregion

#region Joining the room

## Host: called once the host's EOS lobby (with voice) exists.
func announce_room(lobby_id: String) -> void:
	var net := get_node("/root/Net")
	net.publish_voice_room(lobby_id)


func _on_voice_room(lobby_id: String) -> void:
	if lobby_id == "":
		_leave_local()
		return
	_join(lobby_id)


func _join(lobby_id: String) -> void:
	var auth := get_node("/root/AuthService")
	var eos := get_node("/root/EosService")
	if not auth.is_online() or _joining:
		return
	if eos.in_lobby() and eos.lobby_id() == lobby_id:
		_refresh_state()
		return
	_joining = true
	state = State.CONNECTING
	status_text = "Joining the voice room..."
	state_changed.emit()
	var info: Dictionary = await eos.join_by_id_async(lobby_id)
	_joining = false
	if info.is_empty() and not eos.in_lobby():
		state = State.ERROR
		status_text = "Could not join the voice room."
		state_changed.emit()
	_refresh_state()


func _leave_local() -> void:
	_applied_recv.clear()
	_applied_send = -1
	speaking.clear()
	clear_policy()
	_refresh_state()


func _refresh_state() -> void:
	var old := state
	var auth := get_node_or_null("/root/AuthService")
	var eos := get_node_or_null("/root/EosService")
	if auth == null or not auth.is_online():
		state = State.OFF
		status_text = "Voice chat needs an online account (Guest or Epic)."
	elif eos == null or not eos.in_lobby():
		state = State.IDLE if not _joining else State.CONNECTING
		status_text = "Voice starts when you host or join a game."
	else:
		var l: HLobby = eos.lobby
		if not l.rtc_room_enabled:
			state = State.ERROR
			status_text = "This game has no voice room."
		elif l.rtc_room_connected:
			state = State.ACTIVE
			status_text = "Voice connected"
			_room = l.rtc_room_name
		else:
			state = State.CONNECTING
			status_text = "Connecting voice..."
	if state != old:
		state_changed.emit()

#endregion

#region Applying audio settings

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("voice_mute") and not _typing():
		toggle_mute()
	var down := Input.is_action_pressed("voice_ptt") and not _typing()
	if down != ptt_down:
		ptt_down = down
		state_changed.emit()
		_timer = APPLY_INTERVAL
	if state != State.ACTIVE:
		return
	if speaking.get(multiplayer.get_unique_id(), false):
		var ach := get_node_or_null("/root/AchievementService")
		if ach:
			ach.report_voice(delta)
	_timer += delta
	if _timer >= APPLY_INTERVAL:
		_timer = 0.0
		_apply()


func _typing() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


func set_peer_muted(peer: int, on: bool) -> void:
	if on:
		muted_peers[peer] = true
	else:
		muted_peers.erase(peer)
	_timer = APPLY_INTERVAL
	state_changed.emit()


func is_peer_muted(peer: int) -> bool:
	return muted_peers.has(peer)


func toggle_mute() -> void:
	muted = not muted
	_timer = APPLY_INTERVAL
	state_changed.emit()


func set_mode(m: Mode) -> void:
	mode = m
	_timer = APPLY_INTERVAL
	state_changed.emit()


func _apply() -> void:
	var eos := get_node("/root/EosService")
	var lobby: HLobby = eos.lobby
	if lobby == null or lobby.rtc_room_name == "":
		return
	var room := lobby.rtc_room_name
	var net := get_node("/root/Net")
	var me: String = get_node("/root/AuthService").product_user_id
	# --- what we send
	var want_send := EOS.RTCAudio.AudioStatus.Enabled if transmitting_allowed() else EOS.RTCAudio.AudioStatus.Disabled
	if want_send != _applied_send:
		var so := EOS.RTCAudio.UpdateSendingOptions.new()
		so.room_name = room
		so.audio_status = want_send
		EOS.RTCAudio.RTCAudioInterface.update_sending(so)
		_applied_send = want_send
	var mv := snappedf(mic_volume * BASE_VOLUME * 2.0, 1.0)
	if mv != _applied_send_vol:
		var vo := EOS.RTCAudio.UpdateSendingVolumeOptions.new()
		vo.room_name = room
		vo.volume = mv
		EOS.RTCAudio.RTCAudioInterface.update_sending_volume(vo)
		_applied_send_vol = mv
	# --- what we hear
	var day_like := _policy_set and _is_day_like()
	var pos: Dictionary = positions.call() if positions.is_valid() else {}
	var my_pos: Vector2 = pos.get(multiplayer.get_unique_id(), Vector2.INF)
	for m in lobby.members:
		var puid: String = m.product_user_id
		if puid == me or puid == "":
			continue
		var peer: int = net.peer_of_puid(puid)
		var allowed := peer != 0 and (not _policy_set or _hear.has(peer)) and not muted_peers.has(peer)
		var gain := 1.0
		if allowed and proximity and day_like and my_pos != Vector2.INF and pos.has(peer):
			gain = VoiceRules.proximity_gain(my_pos.distance_to(pos[peer]))
		var vol := snappedf(clampf(out_volume * gain, 0.0, 1.0) * BASE_VOLUME * 2.0, 2.0)
		var prev: Dictionary = _applied_recv.get(puid, {})
		if prev.get("on", null) != allowed:
			var ro := EOS.RTCAudio.UpdateReceivingOptions.new()
			ro.room_name = room
			ro.participant_id = puid
			ro.audio_enabled = allowed
			EOS.RTCAudio.RTCAudioInterface.update_receiving(ro)
		if allowed and absf(float(prev.get("vol", -100.0)) - vol) >= 2.0:
			var pv := EOS.RTCAudio.UpdateParticipantVolumeOptions.new()
			pv.room_name = room
			pv.participant_id = puid
			pv.volume = vol
			EOS.RTCAudio.RTCAudioInterface.update_participant_volume(pv)
		_applied_recv[puid] = {"on": allowed, "vol": vol if allowed else prev.get("vol", -100.0)}


func _is_day_like() -> bool:
	var mc := get_tree().current_scene.get_node_or_null("MatchController") if get_tree().current_scene else null
	if mc == null:
		return false
	var p: Phase.Id = mc.phase
	return p == Phase.Id.DAY or p == Phase.Id.VOTING or p == Phase.Id.MORNING or p == Phase.Id.EXECUTION

#endregion

#region Speaking indicators

func _on_participant_updated(data: Dictionary) -> void:
	var eos := get_node_or_null("/root/EosService")
	if eos == null or eos.lobby == null or data.get("room_name", "") != eos.lobby.rtc_room_name:
		return
	var puid: String = data.get("participant_id", "")
	var net := get_node("/root/Net")
	var me: String = get_node("/root/AuthService").product_user_id
	var peer: int = multiplayer.get_unique_id() if puid == me else net.peer_of_puid(puid)
	if peer == 0:
		return
	var on: bool = bool(data.get("speaking", false))
	if peer != multiplayer.get_unique_id() and _policy_set and not _hear.has(peer):
		on = false  # never reveal a voice we are not allowed to hear
	if speaking.get(peer, false) != on:
		speaking[peer] = on
		speaking_changed.emit(peer, on)

#endregion

#region Devices

## {"inputs": [{id, name, default}], "outputs": [...]} of the audio devices EOS can use.
func list_devices_async() -> Dictionary:
	var out := {"inputs": [], "outputs": []}
	if state == State.OFF:
		return out
	EOS.RTCAudio.RTCAudioInterface.query_input_devices_information(EOS.RTCAudio.QueryInputDevicesInformationOptions.new())
	await IEOS.rtc_audio_interface_query_input_devices_information_callback
	var n_in: int = EOS.RTCAudio.RTCAudioInterface.get_input_devices_count(EOS.RTCAudio.GetInputDevicesCountOptions.new())
	for i in n_in:
		var co := EOS.RTCAudio.CopyInputDeviceInformationByIndexOptions.new()
		co.device_index = i
		out.inputs.append(_device(EOS.RTCAudio.RTCAudioInterface.copy_input_device_information_by_index(co)))
	EOS.RTCAudio.RTCAudioInterface.query_output_devices_information(EOS.RTCAudio.QueryOutputDevicesInformationOptions.new())
	await IEOS.rtc_audio_interface_query_output_devices_information_callback
	var n_out: int = EOS.RTCAudio.RTCAudioInterface.get_output_devices_count(EOS.RTCAudio.GetOutputDevicesCountOptions.new())
	for i in n_out:
		var co2 := EOS.RTCAudio.CopyOutputDeviceInformationByIndexOptions.new()
		co2.device_index = i
		out.outputs.append(_device(EOS.RTCAudio.RTCAudioInterface.copy_output_device_information_by_index(co2)))
	return out


func _device(raw: Dictionary) -> Dictionary:
	var info: Dictionary = raw
	for k in raw:
		if raw[k] is Dictionary:
			info = raw[k]
	return {"id": str(info.get("device_id", "")), "name": str(info.get("device_name", "Device")), "default": bool(info.get("default_device", false))}


func set_input_device(device_id: String) -> void:
	var o := EOS.RTCAudio.SetInputDeviceSettingsOptions.new()
	o.real_device_id = device_id
	o.platform_aec = true
	EOS.RTCAudio.RTCAudioInterface.set_input_device_settings(o)


func set_output_device(device_id: String) -> void:
	var o := EOS.RTCAudio.SetOutputDeviceSettingsOptions.new()
	o.real_device_id = device_id
	EOS.RTCAudio.RTCAudioInterface.set_output_device_settings(o)

#endregion
