extends Control

func _ready() -> void:
	var screen: Control = preload("res://mika_motion_comic/scripts/comic_completion_screen.gd").new()
	screen.call("setup", null, false)
	screen.connect("continue_pressed", func(): get_tree().quit())
	add_child(screen)
