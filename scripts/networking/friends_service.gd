extends Node
## Autoload "FriendsService": Epic friends (list, requests, online status, join their game)
## and a local "recent players" list. Everything online needs an Epic sign-in whose scopes
## include Friends (AuthService.can_use_friends()); otherwise the lists simply stay empty.
##
## Presence: we publish "MafiaX - <activity>" and the EOS lobby id in the presence record
## "mxlobby", so friends can press Join without any extra server.

signal friends_changed
signal request_received(name: String)
signal recent_changed

const PRESENCE_LOBBY_KEY := "mxlobby"
const RECENT_PATH := "user://recent_players.cfg"
const MAX_RECENT := 30
const REFRESH_SECONDS := 30.0

var friends: Array[Dictionary] = []   # {epic_id, name, status, online, activity, lobby_id}
var recent: Array[Dictionary] = []    # {epic_id, name, seen}
var refreshing := false
var last_error := ""

var _names: Dictionary = {}           # epic id -> display name cache
var _timer := 0.0
var _activity := ""
var _activity_lobby := ""
var _presence_serial := 0


func _ready() -> void:
	_load_recent()
	var auth := get_node_or_null("/root/AuthService")
	if auth:
		auth.state_changed.connect(_on_auth_changed)
	var net := get_node_or_null("/root/Net")
	if net:
		net.roster_changed.connect(_remember_roster)
	IEOS.friends_interface_friends_update_callback.connect(func(_d: Dictionary) -> void: refresh_async.call_deferred())
	IEOS.presence_interface_presence_changed_callback.connect(func(_d: Dictionary) -> void: _timer = REFRESH_SECONDS - 2.0)


func available() -> bool:
	var auth := get_node_or_null("/root/AuthService")
	return auth != null and auth.can_use_friends()


## Why friends are unavailable, as text for the UI ("" when available).
func unavailable_reason() -> String:
	var auth := get_node_or_null("/root/AuthService")
	if auth == null or not auth.signed_in:
		return "Sign in to see your friends."
	if auth.method != 2:  # Method.EPIC
		return "Friends need an Epic Games account. Sign out and choose \"Sign in with Epic\"."
	if not auth.can_use_friends():
		return "Epic did not grant the Friends permission to this game. In the Epic Developer Portal enable the Friends permission under Epic Account Services."
	return ""


func _on_auth_changed() -> void:
	friends.clear()
	_names.clear()
	friends_changed.emit()
	if available():
		refresh_async.call_deferred()
		set_activity("In the main menu")


func _process(delta: float) -> void:
	if not available():
		return
	_timer += delta
	if _timer >= REFRESH_SECONDS:
		_timer = 0.0
		refresh_async()


#region Friends list

func pending_requests() -> Array[Dictionary]:
	return friends.filter(func(f: Dictionary) -> bool: return f.status == EOS.Friends.FriendsStatus.InviteReceived)


func accepted() -> Array[Dictionary]:
	return friends.filter(func(f: Dictionary) -> bool: return f.status == EOS.Friends.FriendsStatus.Friends)


func online_count() -> int:
	return accepted().filter(func(f: Dictionary) -> bool: return f.online).size()


func is_friend(epic_id: String) -> bool:
	for f in friends:
		if f.epic_id == epic_id and f.status != EOS.Friends.FriendsStatus.NotFriends:
			return true
	return false


func refresh_async() -> void:
	if refreshing or not available():
		return
	refreshing = true
	last_error = ""
	var q := EOS.Friends.QueryFriendsOptions.new()
	EOS.Friends.FriendsInterface.query_friends(q)
	var ret = await IEOS.friends_interface_query_friends_callback
	if not EOS.is_success(ret):
		last_error = "Could not load friends (%s)." % EOS.result_str(ret)
		refreshing = false
		friends_changed.emit()
		return
	var before := pending_requests().size()
	var count: int = EOS.Friends.FriendsInterface.get_friends_count(EOS.Friends.GetFriendsCountOptions.new())
	var fresh: Array[Dictionary] = []
	for i in count:
		var go := EOS.Friends.GetFriendAtIndexOptions.new()
		go.index = i
		var epic_id: String = EOS.Friends.FriendsInterface.get_friend_at_index(go)
		if epic_id == "":
			continue
		var so := EOS.Friends.GetStatusOptions.new()
		so.target_user_id = epic_id
		var status: int = EOS.Friends.FriendsInterface.get_status(so)
		var entry := {"epic_id": epic_id, "name": await _name_of(epic_id), "status": status, "online": false, "activity": "", "lobby_id": ""}
		if status == EOS.Friends.FriendsStatus.Friends:
			await _fill_presence(entry)
		fresh.append(entry)
	fresh.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.online != b.online:
			return a.online
		return str(a.name).to_lower() < str(b.name).to_lower())
	friends = fresh
	refreshing = false
	friends_changed.emit()
	var after := pending_requests().size()
	if after > before:
		var who: String = pending_requests()[0].name
		request_received.emit(who)
		Services.notify("Friend request", "%s wants to be your friend." % who, "people", "good")


func _name_of(epic_id: String) -> String:
	if _names.has(epic_id):
		return _names[epic_id]
	var info: Dictionary = await HAuth.get_user_info_async(epic_id)
	var n: String = str(info.get("display_name", "")) if not info.is_empty() else ""
	if n == "":
		n = "Epic player"
	_names[epic_id] = n
	return n


func _fill_presence(entry: Dictionary) -> void:
	var qo := EOS.Presence.QueryPresenceOptions.new()
	qo.target_user_id = entry.epic_id
	EOS.Presence.PresenceInterface.query_presence(qo)
	var qret = await IEOS.presence_interface_query_presence_callback
	if not EOS.is_success(qret):
		return
	var co := EOS.Presence.CopyPresenceOptions.new()
	co.target_user_id = entry.epic_id
	var raw: Dictionary = EOS.Presence.PresenceInterface.copy_presence(co)
	var p: Dictionary = raw
	for k in raw:
		if raw[k] is Dictionary:
			p = raw[k]
	var st: int = int(p.get("status", EOS.Presence.Status.Offline))
	entry.online = st != EOS.Presence.Status.Offline
	entry.activity = str(p.get("rich_text", ""))
	for rec in p.get("records", []):
		if rec is Dictionary and str(rec.get("key", "")).to_lower() == PRESENCE_LOBBY_KEY:
			entry.lobby_id = str(rec.get("value", ""))
	if not entry.online:
		entry.activity = ""
		entry.lobby_id = ""

#endregion

#region Requests

func send_request_async(epic_id: String) -> bool:
	if not available() or epic_id == "":
		return false
	var o := EOS.Friends.SendInviteOptions.new()
	o.target_user_id = epic_id
	EOS.Friends.FriendsInterface.send_invite(o)
	var ret = await IEOS.friends_interface_send_invite_callback
	var ok := EOS.is_success(ret)
	if ok:
		Services.achieve("friends_added")
		Services.notify("Friend request sent", "", "check", "good")
		refresh_async()
	else:
		Services.notify("Could not send the request", EOS.result_str(ret), "cross", "bad")
	return ok


func accept_async(epic_id: String) -> bool:
	if not available():
		return false
	var o := EOS.Friends.AcceptInviteOptions.new()
	o.target_user_id = epic_id
	EOS.Friends.FriendsInterface.accept_invite(o)
	var ret = await IEOS.friends_interface_accept_invite_callback
	if EOS.is_success(ret):
		await refresh_async()
		return true
	return false


func reject_async(epic_id: String) -> bool:
	if not available():
		return false
	var o := EOS.Friends.RejectInviteOptions.new()
	o.target_user_id = epic_id
	EOS.Friends.FriendsInterface.reject_invite(o)
	var ret = await IEOS.friends_interface_reject_invite_callback
	if EOS.is_success(ret):
		await refresh_async()
		return true
	return false

#endregion

#region Presence (what our friends see)

## Tell friends what we are doing and which lobby they can join.
func set_activity(text: String, lobby_id: String = "") -> void:
	_activity = text
	_activity_lobby = lobby_id
	_publish_presence.call_deferred()


func _publish_presence() -> void:
	if not available():
		return
	_presence_serial += 1
	var mine := _presence_serial
	await get_tree().create_timer(1.0).timeout  # coalesce bursts of changes
	if mine != _presence_serial or not available():
		return
	var made: Dictionary = EOS.Presence.PresenceInterface.create_presence_modification(EOS.Presence.CreatePresenceModificationOptions.new())
	var mod = made.get("presence_modification")
	if mod == null:
		return
	var st := EOS.Presence.PresenceModificationSetStatusOptions.new()
	st.status = EOS.Presence.Status.Online
	mod.set_status(st)
	var rt := EOS.Presence.PresenceModificationSetRawRichTextOptions.new()
	rt.rich_text = "MafiaX - " + _activity
	mod.set_raw_rich_text(rt)
	if _activity_lobby != "":
		var d := EOS.Presence.PresenceModificationSetDataOptions.new()
		d.records = [{"key": PRESENCE_LOBBY_KEY, "value": _activity_lobby}]
		mod.set_data(d)
	else:
		var dd := EOS.Presence.PresenceModificationDeleteDataOptions.new()
		dd.records = [PRESENCE_LOBBY_KEY]
		mod.delete_data(dd)
	var sp := EOS.Presence.SetPresenceOptions.new()
	sp.presence_modification = mod
	EOS.Presence.PresenceInterface.set_presence(sp)
	await IEOS.presence_interface_set_presence_callback

#endregion

#region Joining a friend

## Joins the friend's EOS lobby. Returns {"addr","port"} of the ENet host or {} on failure.
func join_friend_async(friend: Dictionary) -> Dictionary:
	if str(friend.get("lobby_id", "")) == "":
		return {}
	var eos := get_node("/root/EosService")
	return await eos.join_by_id_async(friend.lobby_id)

#endregion

#region Recent players

func _load_recent() -> void:
	recent.clear()
	var cfg := ConfigFile.new()
	if cfg.load(RECENT_PATH) != OK:
		return
	for k in cfg.get_sections():
		recent.append({"epic_id": k, "name": str(cfg.get_value(k, "name", "Player")), "seen": int(cfg.get_value(k, "seen", 0))})
	recent.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.seen > b.seen)


func _save_recent() -> void:
	var cfg := ConfigFile.new()
	for r in recent:
		cfg.set_value(r.epic_id, "name", r.name)
		cfg.set_value(r.epic_id, "seen", r.seen)
	cfg.save(RECENT_PATH)


## People we shared a room with (only players who signed in with Epic have an id to add).
func _remember_roster() -> void:
	var net := get_node_or_null("/root/Net")
	var auth := get_node_or_null("/root/AuthService")
	if net == null or auth == null:
		return
	var changed := false
	for peer in net.roster:
		var epic: String = net.epic_of(peer)
		if epic == "" or epic == auth.epic_account_id:
			continue
		var found := false
		for r in recent:
			if r.epic_id == epic:
				r.name = net.roster[peer]
				r.seen = int(Time.get_unix_time_from_system())
				found = true
		if not found:
			recent.append({"epic_id": epic, "name": net.roster[peer], "seen": int(Time.get_unix_time_from_system())})
		changed = true
	if changed:
		recent.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.seen > b.seen)
		while recent.size() > MAX_RECENT:
			recent.pop_back()
		_save_recent()
		recent_changed.emit()

#endregion
