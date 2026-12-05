extends SceneTree
## Headless smoke: load configs, enter Run, verify WaveDirector + AutoCast aura/área, exit.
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

	# Guard: mvp pool must exclude ⚠️ / mvp_playable:false entries.
	for e in config.mvp_enemies():
		if not bool(e.get("mvp_playable", false)):
			push_error("spike_smoke: mvp_enemies leaked non-playable %s" % e.get("id"))
			quit(1)
			return
		if bool(e.get("canon", true)) == false and str(e.get("id", "")).begins_with("zetsu_disfar"):
			push_error("spike_smoke: unexpected OC fodder in mvp pool")
			quit(1)
			return
	if config.mvp_enemy_by_id("zetsu_disfarçado").is_empty() == false:
		push_error("spike_smoke: OC enemy zetsu_disfarçado must not be mvp-playable")
		quit(1)
		return
	if config.mvp_enemy_by_id("zetsu_branco").is_empty():
		push_error("spike_smoke: expected mvp enemy zetsu_branco")
		quit(1)
		return
	if config.mvp_phases().is_empty():
		push_error("spike_smoke: expected mvp phases")
		quit(1)
		return

	# MVP type helpers must classify aura / área / projétil.
	if not config.is_aura_type("aura") or not config.is_aura_type("aura pulsante"):
		push_error("spike_smoke: is_aura_type failed")
		quit(1)
		return
	if not config.is_area_type("área frontal"):
		push_error("spike_smoke: is_area_type failed")
		quit(1)
		return
	if not config.is_projectile_type("projétil"):
		push_error("spike_smoke: is_projectile_type failed")
		quit(1)
		return

	run_state.begin_run()
	if run_state.active_jutsus.size() < 3:
		push_error("spike_smoke: expected >=3 starting jutsus (projétil+aura+área), got %s" % [run_state.active_jutsus])
		quit(1)
		return
	# Exercise every canon MVP-supported id (arch C: no ⚠️ / non-canon playable).
	for id in run_state.MVP_SUPPORTED_JUTSU_IDS:
		if not run_state.equip_jutsu(id, 1):
			push_error("spike_smoke: failed to equip %s" % id)
			quit(1)
			return
	if run_state.equip_jutsu("fuuton_kazekiri", 1):
		push_error("spike_smoke: non-canon fuuton_kazekiri must not equip in MVP")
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
	var swarm: Node = run.get_node_or_null("Systems/Swarm")
	var wave: Node = run.get_node_or_null("Systems/WaveDirector")
	var auto_cast: Node = run.get_node_or_null("Systems/AutoCast")
	if swarm == null or wave == null or auto_cast == null:
		push_error("spike_smoke: Swarm/WaveDirector/AutoCast missing")
		quit(1)
		return

	# Fast waves — headless frame deltas vary; drive by accumulated process time.
	if wave.has_method("set_wave_duration"):
		wave.set_wave_duration(0.2)

	if str(run_state.current_phase_id) != "campo_batalha":
		push_error("spike_smoke: expected phase campo_batalha, got %s" % run_state.current_phase_id)
		quit(1)
		return
	if int(run_state.current_wave) != 1:
		push_error("spike_smoke: expected wave 1 at start, got %d" % run_state.current_wave)
		quit(1)
		return

	var frames := 0
	var max_frames := 1200
	while int(run_state.current_wave) < 6 and frames < max_frames:
		await process_frame
		frames += 1

	var alive: int = swarm.alive_count()
	var aura_casts := int(auto_cast.cast_count("raiton_chidori_nagashi"))
	var area_casts := int(auto_cast.cast_count("katon_goukakyuu"))
	var proj_casts := int(auto_cast.cast_count("kunai_barrage")) + int(auto_cast.cast_count("shuriken_kage_bunshin"))
	print("spike_smoke: OK phase=%s wave=%d enemies_alive=%d frames=%d jutsus=%s level=%d hp=%.1f casts={proj:%d aura:%d area:%d}" % [
		run_state.current_phase_id,
		run_state.current_wave,
		alive,
		frames,
		run_state.active_jutsus,
		run_state.level,
		run_state.hp,
		proj_casts,
		aura_casts,
		area_casts,
	])
	if alive <= 0:
		push_error("spike_smoke: expected enemies to spawn")
		quit(1)
		return
	if int(run_state.current_wave) < 6:
		push_error("spike_smoke: expected wave progression into phase 2 (>=6), got %d after %d frames" % [
			run_state.current_wave, frames
		])
		quit(1)
		return
	if str(run_state.current_phase_id) != "ruinas_edo":
		push_error("spike_smoke: expected phase ruinas_edo after wave 6+, got %s" % run_state.current_phase_id)
		quit(1)
		return
	# Never spawn ⚠️ OC ids.
	var oc_alive := 0
	if swarm.has_method("alive_with_id"):
		oc_alive = swarm.alive_with_id("zetsu_disfarçado") + swarm.alive_with_id("zetsu_gigante")
		oc_alive += swarm.alive_with_id("casulo_desperto") + swarm.alive_with_id("guardiao_do_sonho")
	if oc_alive > 0:
		push_error("spike_smoke: OC enemies spawned")
		quit(1)
		return
	if proj_casts <= 0:
		push_error("spike_smoke: expected projétil casts")
		quit(1)
		return
	if aura_casts <= 0:
		push_error("spike_smoke: expected aura casts (raiton_chidori_nagashi)")
		quit(1)
		return
	if area_casts <= 0:
		push_error("spike_smoke: expected área casts (goukakyuu)")
		quit(1)
		return
	if int(auto_cast.cast_count("fuuton_kazekiri")) > 0:
		push_error("spike_smoke: non-canon fuuton_kazekiri must not cast in MVP")
		quit(1)
		return
	if int(auto_cast.cast_count("raiton_chidori_nagashi")) <= 0:
		push_error("spike_smoke: expected raiton_chidori_nagashi (aura pulsante) casts")
		quit(1)
		return
	quit(0)
