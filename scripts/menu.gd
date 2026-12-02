extends Control
## Menu stub: start a run. No hub narrative / vinhetas in MVP.


func _ready() -> void:
	print("Menu: ready (stub)")


func _on_start_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/run.tscn")
