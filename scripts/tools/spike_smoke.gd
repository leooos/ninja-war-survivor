extends SceneTree
## Headless smoke: load configs, enter Run, tick briefly, exit.
## Usage: godot --headless --path . -s res://scripts/tools/spike_smoke.gd


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var config := root.get_node("ConfigLoader")
	var run_state := root.get_node("RunState")
	if not config.load_all():
		push_error("spike_smoke: ConfigLoader failed")
		quit(1)
		return
	run_state.begin_run()
	if run_state.active_jutsus.size() < 2:
		push_error("spike_smoke: expected 2 starting jutsus, got %s" % [run_state.active_jutsus])
		quit(1)
		return
	var err := change_scene_to_file("res://scenes/run.tscn")
	if err != OK:
		push_error("spike_smoke: failed to load run.tscn (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	var run := root.get_child(root.get_child_count() - 1)
	if run == null:
		push_error("spike_smoke: Run root missing")
		quit(1)
		return
	for i in 120:
		await process_frame
	var swarm: Node = run.get_node_or_null("Systems/Swarm")
	if swarm == null:
		push_error("spike_smoke: Swarm missing")
		quit(1)
		return
	var alive: int = swarm.alive_count()
	print("spike_smoke: OK jutsus=%s enemies_alive=%d level=%d hp=%.1f" % [
		run_state.active_jutsus, alive, run_state.level, run_state.hp
	])
	if alive <= 0:
		push_error("spike_smoke: expected enemies to spawn")
		quit(1)
		return
	quit(0)
