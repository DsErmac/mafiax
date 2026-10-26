extends Modal


func _after_ready() -> void:
	%CloseButton.pressed.connect(close)
