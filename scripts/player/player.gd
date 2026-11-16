class_name Player
extends CharacterBody2D
## Top-down player. Movement is only read when `is_local` is true so the same scene serves
## remote players too. Appearance ids map to five adult noir character looks.

signal prompt_changed(text: String)
signal target_changed(target: Interactable)
signal exit_requested
signal moved(pos: Vector2)

@export var speed: float = 160.0
@export var is_local: bool = true
@export var display_name: String = "Player"
@export var color_index: int = 0

@onready var _camera: Camera2D = $Camera2D
@onready var _interaction_area: Area2D = $InteractionArea
@onready var _name_label: Label = $NameLabel
@onready var _title_label: Label = $TitleLabel
@onready var _sprite: Sprite2D = $Sprite2D
@onready var _dust: CPUParticles2D = $Dust
@onready var _light: PointLight2D = $Light
@onready var _speak_icon: Sprite2D = $SpeakIcon

var presence: PresenceRules.State = PresenceRules.State.OUTSIDE
## Frozen by the server (e.g. while attacking).
var locked := false
var ui_blocked := false
## The local ghost stays in place while its camera follows another player.
var spectating := false
## Dead and watching: no collision, no interaction, seen only by other ghosts.
var is_ghost := false
## Server said this peer may currently see this player (remote players only).
var seen := true
## Set only after the server sends an explicit visibility decision for this peer.
var visibility_known := false
var _send_accum := 0.0
var _last_sent := Vector2.INF
var _nearby: Array[Interactable] = []
var _last_pos := Vector2.ZERO
var _anim_t := 0.0
var _step_t := 0.0
var _target: Interactable


func _enter_tree() -> void:
	# Node name is the owning peer id (set by Town before add_child).
	if name.is_valid_int():
		set_multiplayer_authority(name.to_int())
		is_local = is_multiplayer_authority()


func _ready() -> void:
	_name_label.text = display_name
	_camera.enabled = is_local
	_light.enabled = is_local
	if is_local:
		add_to_group("player_light")
	set_color(color_index)
	_last_pos = global_position
	_interaction_area.area_entered.connect(_on_area_entered)
	_interaction_area.area_exited.connect(_on_area_exited)


func set_color(i: int) -> void:
	color_index = i
	_sprite.texture = load("res://assets/sprites/char_%d.png" % (i % 5))


func set_profile(title_id: int, accent_id: int) -> void:
	var public_title := ProfileCosmetics.title(title_id)
	_title_label.text = public_title
	_title_label.visible = not public_title.is_empty() and _name_label.visible
	_title_label.add_theme_color_override("font_color", ProfileCosmetics.accent_color(accent_id))
	_name_label.add_theme_color_override("font_color", ProfileCosmetics.accent_color(accent_id).lightened(0.34))
	_speak_icon.position.y = -94.0 if _title_label.visible else -74.0


func _physics_process(delta: float) -> void:
	if is_local and presence == PresenceRules.State.OUTSIDE and not locked and not ui_blocked and not spectating:
		var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		velocity = dir * speed
		move_and_slide()
		_send_accum += delta
		if _send_accum >= 0.05 and global_position != _last_sent:
			_send_accum = 0.0
			_last_sent = global_position
			moved.emit(global_position)
	_animate(delta)


## Walk cycle derived from real movement, so remote players animate too.
func _animate(delta: float) -> void:
	var step := global_position - _last_pos
	_last_pos = global_position
	var moving := step.length() > 0.4 and presence == PresenceRules.State.OUTSIDE and not locked
	if moving:
		_anim_t += delta * 9.0
		_sprite.frame = 2 + int(_anim_t) % 4
		if absf(step.x) > 0.2:
			_sprite.flip_h = step.x < 0.0
	else:
		_anim_t += delta * 2.0
		_sprite.frame = int(_anim_t) % 2
	_dust.emitting = moving and not is_ghost
	if moving and is_local and not is_ghost:
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = 0.3
			Services.sfx("step", -10.0, 0.15)
	elif not moving:
		_step_t = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not is_local or locked or ui_blocked or spectating or is_ghost or not event.is_action_pressed("interact"):
		return
	if presence != PresenceRules.State.OUTSIDE:
		exit_requested.emit()
		return
	var target := _closest()
	if target:
		target.interact(self)


func _on_area_entered(area: Area2D) -> void:
	if presence == PresenceRules.State.OUTSIDE and area is Interactable:
		_nearby.append(area)
		_emit_prompt()


func _on_area_exited(area: Area2D) -> void:
	_nearby.erase(area)
	if presence == PresenceRules.State.OUTSIDE:
		_emit_prompt()


func _closest() -> Interactable:
	var best: Interactable = null
	var best_d := INF
	for i in _nearby:
		var d := global_position.distance_squared_to(i.global_position)
		if d < best_d:
			best_d = d
			best = i
	return best


func _emit_prompt() -> void:
	var t := _closest()
	if t != _target:
		_target = t
		target_changed.emit(t)
	prompt_changed.emit("" if t == null else "[E] " + t.prompt_text)


func refresh_prompt() -> void:
	if is_local and presence == PresenceRules.State.OUTSIDE:
		_emit_prompt()


## Called on every peer when the server moves a player in or out of a building.
func apply_presence(state: PresenceRules.State, pos: Vector2) -> void:
	presence = state
	global_position = pos
	_last_pos = pos
	velocity = Vector2.ZERO
	var inside := state != PresenceRules.State.OUTSIDE
	$CollisionShape2D.set_deferred("disabled", inside or is_ghost)
	refresh_visibility()
	_apply_tint()
	if inside:
		_nearby.clear()
		_target = null
		target_changed.emit(null)
		prompt_changed.emit("[E] Go outside")
	else:
		prompt_changed.emit("")


func _apply_tint() -> void:
	if is_ghost:
		modulate = Color(0.75, 0.92, 1.0, 0.55)
	elif presence != PresenceRules.State.OUTSIDE and is_local:
		modulate = Color(1, 1, 1, 0.4)
	else:
		modulate = Color.WHITE


## Others cannot see someone who is indoors or whom the server hid from us.
func refresh_visibility() -> void:
	visible = is_local or (seen and presence == PresenceRules.State.OUTSIDE)


## Attack presentation. The silhouette hides identity: black body, no name.
func set_attack_fx(silhouette: bool, animating: bool, freeze: bool) -> void:
	_sprite.modulate = Color.BLACK if silhouette else Color.WHITE
	_name_label.visible = not silhouette
	_title_label.visible = not silhouette and not _title_label.text.is_empty()
	locked = freeze
	if animating:
		$AnimationPlayer.play("attack")
	else:
		$AnimationPlayer.stop()
		_sprite.position = Vector2.ZERO


func set_ghost(on: bool) -> void:
	is_ghost = on
	$CollisionShape2D.set_deferred("disabled", on or presence != PresenceRules.State.OUTSIDE)
	_interaction_area.set_deferred("monitoring", not on)
	_light.enabled = is_local and not on
	if on:
		_nearby.clear()
		prompt_changed.emit("")
		target_changed.emit(null)
		Services.sfx("ghost", -6.0)
	_apply_tint()


## Voice chat indicator above the head.
func set_speaking(on: bool) -> void:
	_speak_icon.visible = on
	if on:
		var t := create_tween().set_loops()
		t.tween_property(_speak_icon, "scale", Vector2(0.5, 0.5), 0.25)
		t.tween_property(_speak_icon, "scale", Vector2(0.38, 0.38), 0.25)
		_speak_icon.set_meta("tween", t)
	elif _speak_icon.has_meta("tween"):
		(_speak_icon.get_meta("tween") as Tween).kill()
