class_name Services
extends RefCounted
## Looks up the autoloads by path so ordinary scripts (and headless test scripts) never
## depend on the autoload identifiers existing at compile time.


static func node(autoload_name: String) -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null(autoload_name) if loop else null


## Play a sound effect: Services.sfx("click").
static func sfx(sound: String, volume_db: float = 0.0, pitch_variance: float = 0.0) -> void:
	var a := node("Audio")
	if a:
		a.play(sound, volume_db, pitch_variance)


static func music(track: String, fade: float = 1.2) -> void:
	var a := node("Audio")
	if a:
		a.play_music(track, fade)


## Change scene behind the loading screen.
static func go(path: String) -> void:
	var s := node("SceneLoader")
	if s:
		s.go(path)
	else:
		(Engine.get_main_loop() as SceneTree).change_scene_to_file(path)


static func settings() -> Node:
	return node("GameSettings")


## Count something for the achievements: Services.achieve("votes_cast").
static func achieve(stat: String, amount: float = 1.0) -> void:
	var a := node("AchievementService")
	if a:
		a.report(stat, amount)


## Banner over everything: Services.notify("Title", "text", "trophy", "gold").
static func notify(title: String, text: String = "", icon: String = "info", kind: String = "info") -> void:
	var n := node("Notifier")
	if n:
		n.show_toast(title, text, icon, kind)


## Quit the game cleanly (closes the online room first).
static func quit_game() -> void:
	var a := node("AuthService")
	if a:
		a.quit_game()
	else:
		(Engine.get_main_loop() as SceneTree).quit()
