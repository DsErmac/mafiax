class_name Gallows
extends Node2D
## The town gallows near the fountain. Purely presentational; DayOps runs the rules.


func victim_position() -> Vector2:
	return $VictimSpot.global_position


func play_drop() -> void:
	Services.sfx("drop")
	$AnimationPlayer.play("drop")
