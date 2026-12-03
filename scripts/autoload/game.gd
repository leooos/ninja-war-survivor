extends Node
## Autoload: boot/scene flow and light settings. Not combat logic.

const BOOT_SCENE := "res://scenes/boot.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"
const RUN_SCENE := "res://scenes/run.tscn"


func boot() -> void:
	if not ConfigLoader.load_all():
		push_error("Game: boot aborted — configs failed to load")
		return
	print(
		"Game: configs OK (jutsus %s, enemies %s, phases %s) → Menu"
		% [
			ConfigLoader.jutsus.get("version", "?"),
			ConfigLoader.enemies.get("version", "?"),
			ConfigLoader.phases.get("version", "?"),
		]
	)
	# Boot._ready cannot change_scene synchronously (parent busy).
	go_to_menu()


func go_to_menu() -> void:
	get_tree().call_deferred("change_scene_to_file", MENU_SCENE)


func start_run() -> void:
	RunState.begin_run()
	get_tree().call_deferred("change_scene_to_file", RUN_SCENE)


func end_run_to_menu() -> void:
	RunState.reset()
	go_to_menu()
