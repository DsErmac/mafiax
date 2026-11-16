extends Node
## Autoload "AuthService": who you are online.
##   EPIC    - Epic Games account through the browser (friends, presence, synced profile)
##   GUEST   - anonymous device login (voice chat, online lobbies, achievements - no friends)
##   OFFLINE - no network services at all (practice, local achievements)
## The choice is remembered in user://auth.cfg; Epic accounts also use EOS "persistent auth"
## so the next start signs in without a browser.

signal state_changed
signal status(text: String)

enum Method { NONE, GUEST, EPIC, OFFLINE }

const PATH := "user://auth.cfg"
const LABELS := {Method.NONE: "Signed out", Method.GUEST: "Guest", Method.EPIC: "Epic Games", Method.OFFLINE: "Offline"}

var method: Method = Method.NONE
var signed_in := false
var display_name := ""
var epic_account_id := ""
var product_user_id := ""
var busy := false
var last_error := ""
var remember := true

## EOS.Auth.ScopeFlags that Epic actually granted (BasicProfile / Presence / FriendsList).
var granted_scopes := 0
var last_result_code := -1

var _platform_ready := false
var _attempt := 0


var _quitting := false


func _ready() -> void:
	get_tree().auto_accept_quit = false  # we close the online room first (see quit_game)
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		remember = bool(cfg.get_value("auth", "remember", true))


func saved_method() -> Method:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK or not remember:
		return Method.NONE
	return int(cfg.get_value("auth", "method", Method.NONE)) as Method


func _save(m: Method) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("auth", "method", int(m) if remember else int(Method.NONE))
	cfg.set_value("auth", "remember", remember)
	cfg.save(PATH)


func has_credentials() -> bool:
	return EosConfig.load_credentials().creds != null


## True when the EOS services (lobbies, voice, stats) are usable.
func is_online() -> bool:
	return signed_in and method != Method.OFFLINE


func can_use_friends() -> bool:
	return signed_in and method == Method.EPIC and epic_account_id != "" \
		and (granted_scopes & EOS.Auth.ScopeFlags.FriendsList) != 0


func can_use_presence() -> bool:
	return signed_in and method == Method.EPIC and (granted_scopes & EOS.Auth.ScopeFlags.Presence) != 0


func method_label() -> String:
	return LABELS[method]


## Initialises the EOS platform once. Returns false with last_error set on failure.
func ensure_platform_async() -> bool:
	if _platform_ready:
		return true
	var loaded := EosConfig.load_credentials()
	if loaded.creds == null:
		last_error = loaded.error
		return false
	status.emit("Connecting to Epic Online Services...")
	_platform_ready = await HPlatform.setup_eos_async(loaded.creds)
	if not _platform_ready:
		last_error = "Could not start Epic Online Services. Check your internet connection and credentials."
	return _platform_ready


func _nick() -> String:
	var gs := Services.settings()
	return gs.nickname if gs and gs.nickname != "" else "Player"


func login_guest_async() -> bool:
	if busy:
		return false
	busy = true
	_attempt += 1
	var mine := _attempt
	last_error = ""
	var ok := await ensure_platform_async()
	if ok and mine == _attempt:
		status.emit("Signing in as a guest...")
		ok = await HAuth.login_anonymous_async(_nick())
		if not ok:
			last_error = "Guest sign-in failed. Check your internet connection."
	busy = false
	if not ok or mine != _attempt:
		return false
	_finish(Method.GUEST, _nick(), "", HAuth.product_user_id)
	return true


## Scope sets tried in order: the full set first; if the Dev Portal has not enabled some of the
## permissions (AuthScopeNotFound) fall back to fewer so the player can still sign in.
func _scope_ladder() -> Array:
	var S := EOS.Auth.ScopeFlags
	return [S.BasicProfile | S.Presence | S.FriendsList, S.BasicProfile | S.Presence, S.BasicProfile]


func _login_with_scopes_async(persistent: bool) -> bool:
	var ladder := _scope_ladder()
	var captured := [-1]
	var on_err := func(code: int) -> void: captured[0] = code
	HAuth.login_auth_error.connect(on_err)
	var ok := false
	for flags in ladder:
		HAuth.auth_login_scope_flags = flags
		captured[0] = -1
		if persistent:
			ok = await HAuth.login_persistent_auth_async()
		else:
			ok = await HAuth.login_account_portal_async()
		if ok:
			granted_scopes = flags
			break
		last_result_code = captured[0]
		if captured[0] != EOS.Result.AuthScopeNotFound:
			break  # a different problem: fewer scopes will not help
		status.emit("Some Epic permissions are not enabled for this game - trying with fewer...")
	HAuth.login_auth_error.disconnect(on_err)
	return ok


func _explain_failure(persistent: bool) -> String:
	match last_result_code:
		EOS.Result.AuthScopeNotFound:
			return "Epic sign-in is not enabled for this game yet: in the Epic Developer Portal open Epic Account Services and approve the Basic Profile (and Presence / Friends) permissions for this product."
		EOS.Result.AuthMFARequired:
			return "This Epic account needs two-factor authentication, which the game cannot handle. Use another account."
		EOS.Result.AuthExpired, EOS.Result.InvalidAuth:
			return "Your Epic session expired. Please sign in again." if persistent else "Epic rejected the sign-in. Try again."
		EOS.Result.Canceled:
			return "Sign-in cancelled."
	return "Epic sign-in failed (%s). Check your internet connection and try again." % EOS.result_str(last_result_code)


## Opens the browser for Epic's own login page. Cancel with cancel().
func login_epic_async() -> bool:
	if busy:
		return false
	busy = true
	_attempt += 1
	var mine := _attempt
	last_error = ""
	var ok := await ensure_platform_async()
	if ok and mine == _attempt:
		status.emit("Waiting for you to sign in in your browser...")
		ok = await _login_with_scopes_async(false)
		if not ok:
			last_error = _explain_failure(false)
	busy = false
	if not ok or mine != _attempt:
		if mine != _attempt:
			last_error = "Sign-in cancelled."
		return false
	return await _finish_epic()


## Silent sign-in with the token a previous Epic login left behind.
func login_persistent_async() -> bool:
	if busy:
		return false
	busy = true
	_attempt += 1
	var mine := _attempt
	last_error = ""
	var ok := await ensure_platform_async()
	if ok and mine == _attempt:
		status.emit("Signing you in...")
		ok = await _login_with_scopes_async(true)
		if not ok:
			last_error = _explain_failure(true)
	busy = false
	if not ok or mine != _attempt:
		return false
	return await _finish_epic()


func _finish_epic() -> bool:
	var info: Dictionary = await HAuth.get_user_info_async()
	var shown: String = str(info.get("display_name", "")) if not info.is_empty() else ""
	if shown == "":
		shown = _nick()
	_finish(Method.EPIC, shown, HAuth.epic_account_id, HAuth.product_user_id)
	return true


## Gives up waiting for an unfinished sign-in (the browser tab can simply be closed).
func cancel() -> void:
	_attempt += 1
	busy = false
	status.emit("")
	state_changed.emit()


func play_offline() -> void:
	_finish(Method.OFFLINE, _nick(), "", "")


func _finish(m: Method, nick: String, epic_id: String, puid: String) -> void:
	method = m
	signed_in = true
	display_name = nick
	epic_account_id = epic_id
	product_user_id = puid
	if m == Method.EPIC:
		var gs := Services.settings()
		if gs:
			gs.nickname = gs.sanitize(nick)  # Epic name is the in-game name
			gs.save_settings()
	_save(m)
	status.emit("Welcome, %s!" % nick)
	state_changed.emit()


func logout_async(forget_epic: bool = false) -> void:
	if method == Method.EPIC or method == Method.GUEST:
		var eos := Services.node("EosService")
		if eos:
			await eos.leave_async()
		await HAuth.logout_async()
		if forget_epic and method == Method.EPIC:
			await HAuth.delete_persistent_auth_async()
	method = Method.NONE
	signed_in = false
	epic_account_id = ""
	product_user_id = ""
	var cfg := ConfigFile.new()
	cfg.set_value("auth", "method", int(Method.NONE))
	cfg.set_value("auth", "remember", remember)
	cfg.save(PATH)
	state_changed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


## Close gameplay first so EOS P2P disconnects reach the host, then leave the
## discovery/voice lobby and release EOS. Never blocks longer than 3 s.
func quit_game() -> void:
	if _quitting:
		return
	_quitting = true
	get_tree().create_timer(3.0).timeout.connect(func() -> void: get_tree().quit())
	var net := get_node_or_null("/root/Net")
	if net:
		net.close()
	var eos := get_node_or_null("/root/EosService")
	if eos:
		await eos.leave_async()
	if _platform_ready:
		var runtime := get_node_or_null("/root/EOSGRuntime")
		if runtime:
			runtime.set_process(false)
		# A lobby callback can resume this function inside IEOS.tick(). Let that
		# frame finish before releasing the platform underneath the tick.
		await get_tree().process_frame
		EOS.Platform.PlatformInterface.release()
		EOS.Platform.PlatformInterface.shutdown()
		_platform_ready = false
	get_tree().quit()
