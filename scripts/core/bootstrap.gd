extends Node
## Entry point. Hands off to the main menu once the tree is ready.

const FIRST_SCREEN := "res://scenes/menu/AuthScreen.tscn"


func _ready() -> void:
	# Deferred so the root viewport finishes initialising first.
	Services.go.call_deferred(FIRST_SCREEN)
