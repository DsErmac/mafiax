class_name House
extends Node2D
## A player's house. Ownership is assigned by the server (PresenceManager).

signal door_used(house: House)

@export var owner_name: String = ""
## 0-9: picks the wall / roof colours.
@export var variant: int = 0

@onready var _door: Interactable = $Entrance
@onready var _sign: Label = $SignLabel


func _ready() -> void:
	$Sprite2D.texture = load("res://assets/sprites/house_%d.png" % (variant % 10))
	add_to_group("glow_at_night")
	set_owner_name(owner_name)
	_door.interacted.connect(func(_by: Node) -> void: door_used.emit(self))


## Windows light up at night.
func set_night(amount: float) -> void:
	$Glow.modulate.a = amount


func set_owner_name(n: String) -> void:
	owner_name = n
	_sign.text = n
	_sign.visible = n != ""
	set_attack_prompt(false)


## Replace the door prompt (e.g. "Inspect ID: P2"); "" restores the default.
func set_custom_prompt(text: String) -> void:
	if text == "":
		set_attack_prompt(false)
	else:
		_door.prompt_text = text


## Shown to the Mafia on their chosen victim's door.
func set_attack_prompt(on: bool) -> void:
	if on:
		_door.prompt_text = "Attack %s" % owner_name
	else:
		_door.prompt_text = "Knock" if owner_name == "" else "Knock on %s's door" % owner_name


func inside_position() -> Vector2:
	return global_position


func exit_position() -> Vector2:
	return $Entrance.global_position + Vector2(0, 36)


func entrance_position() -> Vector2:
	return $Entrance.global_position
