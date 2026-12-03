extends Control
## Menu UI stub: start a run. No hub narrative / vignettes in MVP.


func _ready() -> void:
	print("Menu: ready (stub)")


func _on_start_pressed() -> void:
	Game.start_run()
