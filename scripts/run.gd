extends Node2D
## Run stub: combat loop placeholder (player, swarms, auto-jutsus TBD).
## MVP flow later: Playing ↔ LevelUp → RunEnd → Menu.


func _ready() -> void:
	print("Run: stub scene loaded — combat systems not implemented yet")


func _unhandled_input(event: InputEvent) -> void:
	# Escape returns to menu so the scene graph is testable without gameplay.
	if event.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
