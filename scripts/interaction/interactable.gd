class_name Interactable
extends Area2D
## Marks a spot the player can interact with. Lives on collision layer 3.

signal interacted(by: Node)

@export var prompt_text: String = "Interact"


func interact(by: Node) -> void:
	interacted.emit(by)
