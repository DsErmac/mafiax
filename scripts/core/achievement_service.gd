extends Node
## Autoload "AchievementService": counters -> unlocks, saved per profile, toasts, and (for
## Epic accounts) mirrored to the EOS Achievements / Stats services when the product defines them.

signal unlocked(def: Dictionary)
signal progress_changed

var stats: Dictionary = {}    # counter name -> float
var unlocked_at: Dictionary = {}  # achievement id -> unix time
var _profile := ""
var _dirty_stats: Dictionary = {}  # counters waiting to be sent to EOS
var _eos_ids: Array = []  # achievement ids the portal knows
var _eos_checked := false
var _voice_acc := 0.0


func _ready() -> void:
	_load_profile()
	var auth := get_node_or_null("/root/AuthService")
	if auth:
		auth.state_changed.connect(_on_auth_changed)


func _on_auth_changed() -> void:
	_load_profile()
	_eos_checked = false
	if _is_epic():
		_sync_with_eos.call_deferred()


func _is_epic() -> bool:
	var a := get_node_or_null("/root/AuthService")
	return a != null and a.method == 2 and a.signed_in  # Method.EPIC


func _profile_key() -> String:
	var a := get_node_or_null("/root/AuthService")
	if a and a.method == 2 and a.epic_account_id != "":
		return "epic_" + a.epic_account_id.left(16)
	return "local"


func _path() -> String:
	return "user://progress_%s.cfg" % _profile


## Tests only: keep the real profile untouched.
var _test_profile := ""


func use_test_profile(key: String) -> void:
	_test_profile = key
	_load_profile()


func drop_test_profile() -> void:
	DirAccess.remove_absolute(_path())
	_test_profile = ""
	_load_profile()


func _load_profile() -> void:
	_profile = _test_profile if _test_profile != "" else _profile_key()
	stats.clear()
	unlocked_at.clear()
	var cfg := ConfigFile.new()
	if cfg.load(_path()) == OK:
		for k in cfg.get_section_keys("stats"):
			stats[k] = float(cfg.get_value("stats", k))
		for k in cfg.get_section_keys("unlocked"):
			unlocked_at[k] = int(cfg.get_value("unlocked", k))
	progress_changed.emit()


func _save() -> void:
	var cfg := ConfigFile.new()
	for k in stats:
		cfg.set_value("stats", k, stats[k])
	for k in unlocked_at:
		cfg.set_value("unlocked", k, unlocked_at[k])
	cfg.save(_path())


func value(stat: String) -> float:
	return stats.get(stat, 0.0)


func is_unlocked(id: String) -> bool:
	return unlocked_at.has(id)


func unlocked_count() -> int:
	return unlocked_at.size()


func points() -> int:
	var sum := 0
	for d in AchievementDefs.ALL:
		if is_unlocked(d.id):
			sum += int(d.points)
	return sum


## Add `amount` to a counter and unlock whatever it completes.
func report(stat: String, amount: float = 1.0) -> void:
	if amount <= 0.0:
		return
	stats[stat] = value(stat) + amount
	_dirty_stats[stat] = float(_dirty_stats.get(stat, 0.0)) + amount
	var newly: Array = []
	for d in AchievementDefs.ALL:
		if d.stat == stat and not is_unlocked(d.id) and value(stat) >= float(d.goal):
			unlocked_at[d.id] = int(Time.get_unix_time_from_system())
			newly.append(d)
	_save()
	progress_changed.emit()
	for d in newly:
		unlocked.emit(d)
		var n := get_node_or_null("/root/Notifier")
		if n:
			n.show_toast("Achievement unlocked!", "%s - %s" % [d.title, d.desc], "trophy", "gold", 5.5)
	if _is_epic():
		_push_to_eos.call_deferred(newly)


## Voice time is reported in small steps; counts whole seconds.
func report_voice(delta: float) -> void:
	_voice_acc += delta
	if _voice_acc >= 1.0:
		var whole := floorf(_voice_acc)
		_voice_acc -= whole
		report("voice_seconds", whole)


#region EOS mirror (optional: needs the achievements / stats defined in the Dev Portal)

func _sync_with_eos() -> void:
	if _eos_checked or not _is_epic():
		return
	_eos_checked = true
	var defs = await HAchievements.get_all_achievements_async()
	_eos_ids = []
	for d in defs:
		_eos_ids.append(str(d.achievement_id) if "achievement_id" in d else "")
	# Push everything already unlocked locally.
	var mine: Array = []
	for id in unlocked_at:
		if _eos_ids.has(id):
			mine.append(id)
	if not mine.is_empty():
		await HAchievements.unlock_achievements_async(mine)


func _push_to_eos(newly: Array) -> void:
	if not _is_epic():
		return
	if not _eos_checked:
		await _sync_with_eos()
	var ids: Array = []
	for d in newly:
		if _eos_ids.has(d.id):
			ids.append(d.id)
	if not ids.is_empty():
		await HAchievements.unlock_achievements_async(ids)
	for stat in _dirty_stats.keys():
		await HStats.ingest_stat_async(stat, int(_dirty_stats[stat]))
	_dirty_stats.clear()

#endregion
