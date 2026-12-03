extends Node2D
## Run scene root: hosts systems as children. Esc returns to Menu (stub).


func _ready() -> void:
	print("Run: systems hosted — combat not implemented yet")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Game.end_run_to_menu()
