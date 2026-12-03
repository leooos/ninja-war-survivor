extends Control
## Menu: start a run. No hub narrative / vignettes in MVP.


func _ready() -> void:
	print("Menu: ready — Start Run for web gameplay spike")


func _on_start_pressed() -> void:
	Game.start_run()
