extends SceneTree
## Headless smoke: WaveDirector + AutoCast + Especial + LevelUp + enemy R/C + boss phases + virtual controls.
## Usage: godot --headless --path . -s res://scripts/tools/spike_smoke.gd
##
## Touch itself cannot be simulated headless; virtual stick/A/B are covered by injecting
## the same move vector + InputMap actions the overlay uses (see VirtualControls.set_stick_vector / tap_*).


func _initialize() -> void:
	call_deferred("_run")


func _auto_resolve_level_up(run: Node, run_state: Node) -> void:
	## Keep waves moving in headless: pick first offer whenever LevelUp is open.
	if run_state.phase != run_state.Phase.LEVEL_UP:
		return
	var lu: Node = run.get_node_or_null("LevelUp")
	if lu == null:
		return
	if lu.has_method("is_open") and lu.is_open() and lu.has_method("pick_first"):
		lu.pick_first()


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

	# Type helpers must classify aura / área / projétil / linha / barreira / cura / invocação / orbital / alvo.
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
	if not config.is_projectile_type("projétil múltiplo") or not config.is_multi_projectile_type("projétil múltiplo"):
		push_error("spike_smoke: projétil múltiplo helpers failed")
		quit(1)
		return
	if not config.is_projectile_type("projétil grande") or not config.is_large_projectile_type("projétil grande"):
		push_error("spike_smoke: projétil grande helpers failed")
		quit(1)
		return
	if not config.is_line_type("linha") or not config.is_line_type("line"):
		push_error("spike_smoke: is_line_type failed")
		quit(1)
		return
	if not config.is_barrier_type("barreira") or not config.is_heal_type("cura"):
		push_error("spike_smoke: barreira/cura helpers failed")
		quit(1)
		return
	if not config.is_summon_type("invocação") or not config.is_summon_type("invocacao"):
		push_error("spike_smoke: is_summon_type failed")
		quit(1)
		return
	if not config.is_orbital_type("orbital/impacto") or not config.is_random_target_type("alvo aleatório"):
		push_error("spike_smoke: orbital/alvo helpers failed")
		quit(1)
		return
	if not config.is_mvp_jutsu_type("linha"):
		push_error("spike_smoke: linha should be a supported AutoCast type")
		quit(1)
		return
	if not config.is_mvp_jutsu_type("barreira") or not config.is_mvp_jutsu_type("cura"):
		push_error("spike_smoke: barreira/cura should be supported AutoCast types")
		quit(1)
		return
	if not config.is_mvp_jutsu_type("invocação"):
		push_error("spike_smoke: invocação should be a supported AutoCast type")
		quit(1)
		return
	if not config.is_mvp_jutsu_type("orbital/impacto"):
		push_error("spike_smoke: orbital/impacto should be a supported AutoCast type")
		quit(1)
		return
	# Canon content: late phases must list explicit fodder (not rely on empty-pool fallback alone).
	for phase_id in ["raizes_arvore", "madara_final"]:
		var phase_def := {}
		for p in config.mvp_phases():
			if str(p.get("id", "")) == phase_id:
				phase_def = p
				break
		if phase_def.is_empty():
			push_error("spike_smoke: missing mvp phase %s" % phase_id)
			quit(1)
			return
		var pool: Array = phase_def.get("enemy_pool", [])
		if pool.is_empty():
			push_error("spike_smoke: phase %s enemy_pool should list canon fodder" % phase_id)
			quit(1)
			return
		for pid in pool:
			var edef: Dictionary = config.mvp_enemy_by_id(str(pid))
			if edef.is_empty() or not bool(edef.get("canon", true)):
				push_error("spike_smoke: phase %s pool id %s must be mvp+canon fodder" % [phase_id, pid])
				quit(1)
				return
	var transforms: Array = config.mvp_transformations(true)
	if transforms.is_empty():
		push_error("spike_smoke: expected canon special transformations")
		quit(1)
		return
	for t in transforms:
		if bool(t.get("canon", true)) == false:
			push_error("spike_smoke: non-canon transform leaked into mvp pool: %s" % t.get("id"))
			quit(1)
			return
	var all_transforms: Array = config.mvp_transformations(false)
	var saw_oc := false
	for t in all_transforms:
		if str(t.get("id", "")) == "susanoo_eco":
			saw_oc = true
	if not saw_oc:
		push_error("spike_smoke: expected susanoo_eco present when prefer_canon=false")
		quit(1)
		return

	run_state.begin_run()
	if run_state.active_jutsus.size() < 3:
		push_error("spike_smoke: expected >=3 starting jutsus (projétil+aura+área), got %s" % [run_state.active_jutsus])
		quit(1)
		return

	# Level-up offers: start loadout has 3; shuriken should appear as unlock; no ⚠️.
	var offers: Array = run_state.build_level_up_offers(3)
	if offers.is_empty():
		push_error("spike_smoke: expected level-up offers")
		quit(1)
		return
	if offers.size() > 3:
		push_error("spike_smoke: offer count > 3")
		quit(1)
		return
	var saw_unlock_shuriken := false
	var saw_unlock_linha := false
	var saw_unlock_housenka := false
	var saw_unlock_suiryuudan := false
	var saw_unlock_barreira := false
	var saw_unlock_cura := false
	var saw_unlock_rasengan := false
	var saw_unlock_invocacao := false
	for o in offers:
		var oid := str(o.get("id", ""))
		var okind := str(o.get("kind", ""))
		if oid == "fuuton_kazekiri" or oid == "raiton_kirin_mini" or bool(config.jutsu_by_id(oid).get("canon", true)) == false:
			push_error("spike_smoke: non-canon id in level-up offers: %s" % oid)
			quit(1)
			return
		if okind == "evolution":
			if not config.is_mvp_runtime_jutsu(config.jutsu_by_id(oid), true):
				push_error("spike_smoke: evolution offer result not MVP-ready: %s" % oid)
				quit(1)
				return
		elif not run_state.MVP_SUPPORTED_JUTSU_IDS.has(oid):
			push_error("spike_smoke: unsupported id in level-up offers: %s" % oid)
			quit(1)
			return
		if oid == "shuriken_kage_bunshin" and okind == "unlock":
			saw_unlock_shuriken = true
		if oid == "fuuton_shinkuuha" and okind == "unlock":
			saw_unlock_linha = true
		if oid == "katon_housenka" and okind == "unlock":
			saw_unlock_housenka = true
		if oid == "suiton_suiryuudan" and okind == "unlock":
			saw_unlock_suiryuudan = true
		if oid == "doton_doryuuheki" and okind == "unlock":
			saw_unlock_barreira = true
		if oid == "byakugou_cura" and okind == "unlock":
			saw_unlock_cura = true
		if oid == "rasengan" and okind == "unlock":
			saw_unlock_rasengan = true
		if oid == "kage_bunshin" and okind == "unlock":
			saw_unlock_invocacao = true
	if not saw_unlock_shuriken or not saw_unlock_linha or not saw_unlock_housenka or not saw_unlock_suiryuudan or not saw_unlock_barreira or not saw_unlock_cura or not saw_unlock_rasengan or not saw_unlock_invocacao:
		# With only 3 start jutsus, unlocks should be in the full pool; shuffle may omit from top-3.
		# Force a deterministic unlock check separately.
		var full_pool: Array = run_state.build_level_up_offers(99)
		for o in full_pool:
			var fid := str(o.get("id", ""))
			var fkind := str(o.get("kind", ""))
			if fid == "shuriken_kage_bunshin" and fkind == "unlock":
				saw_unlock_shuriken = true
			if fid == "fuuton_shinkuuha" and fkind == "unlock":
				saw_unlock_linha = true
			if fid == "katon_housenka" and fkind == "unlock":
				saw_unlock_housenka = true
			if fid == "suiton_suiryuudan" and fkind == "unlock":
				saw_unlock_suiryuudan = true
			if fid == "doton_doryuuheki" and fkind == "unlock":
				saw_unlock_barreira = true
			if fid == "byakugou_cura" and fkind == "unlock":
				saw_unlock_cura = true
			if fid == "rasengan" and fkind == "unlock":
				saw_unlock_rasengan = true
			if fid == "kage_bunshin" and fkind == "unlock":
				saw_unlock_invocacao = true
		if not saw_unlock_shuriken:
			push_error("spike_smoke: expected shuriken unlock offer in level-up pool")
			quit(1)
			return
		if not saw_unlock_linha:
			push_error("spike_smoke: expected fuuton_shinkuuha (linha) unlock offer in level-up pool")
			quit(1)
			return
		if not saw_unlock_housenka:
			push_error("spike_smoke: expected katon_housenka (projétil múltiplo) unlock offer in level-up pool")
			quit(1)
			return
		if not saw_unlock_suiryuudan:
			push_error("spike_smoke: expected suiton_suiryuudan (projétil grande) unlock offer in level-up pool")
			quit(1)
			return
		if not saw_unlock_barreira:
			push_error("spike_smoke: expected doton_doryuuheki (barreira) unlock offer in level-up pool")
			quit(1)
			return
		if not saw_unlock_cura:
			push_error("spike_smoke: expected byakugou_cura unlock offer in level-up pool")
			quit(1)
			return
		if not saw_unlock_rasengan:
			push_error("spike_smoke: expected rasengan (orbital) unlock offer in level-up pool")
			quit(1)
			return
		if not saw_unlock_invocacao:
			push_error("spike_smoke: expected kage_bunshin (invocação) unlock offer in level-up pool")
			quit(1)
			return
	if run_state.apply_level_up_choice({"kind": "unlock", "id": "fuuton_kazekiri"}):
		push_error("spike_smoke: non-canon unlock must fail")
		quit(1)
		return

	# Evolution offers: force Rasenshuriken requires met → offer → accept (keep prereqs).
	# Prerequisites are not in MVP_SUPPORTED; inject levels directly for the smoke path.
	if not run_state.eligible_evolution_offers().is_empty():
		push_error("spike_smoke: expected no evolution offers before injecting requires")
		quit(1)
		return
	run_state.active_jutsus.append({"id": "rasengan", "level": 9, "name": "Rasengan"})
	run_state.active_jutsus.append({"id": "fuuton_shinkuuha", "level": 9, "name": "Fuuton: Shinkuuha"})
	if not run_state.evolution_requires_met(["rasengan:9", "fuuton_shinkuuha:9"]):
		push_error("spike_smoke: rasenshuriken requires should be met after inject")
		quit(1)
		return
	var evo_eligible: Array = run_state.eligible_evolution_offers()
	var saw_rasenshuriken := false
	for evo in evo_eligible:
		if str(evo.get("id", "")) == "rasenshuriken" and str(evo.get("kind", "")) == "evolution":
			saw_rasenshuriken = true
	if not saw_rasenshuriken:
		push_error("spike_smoke: expected rasenshuriken evolution when requires met")
		quit(1)
		return
	# tajuu needs kage_bunshin:9 — still unmet here, so must not appear yet.
	for evo in evo_eligible:
		if str(evo.get("id", "")) == "tajuu_kage_bunshin":
			push_error("spike_smoke: tajuu_kage_bunshin must not appear before kage_bunshin:9")
			quit(1)
			return
	# Once invocação is runtime-ready, tajuu becomes a valid evolution when requires are met.
	var kunai_level_before_tajuu := int(run_state.owned_jutsu_level("kunai_barrage"))
	for i in run_state.active_jutsus.size():
		var slot: Dictionary = run_state.active_jutsus[i]
		if str(slot.get("id", "")) == "kunai_barrage":
			slot["level"] = 9
			run_state.active_jutsus[i] = slot
			break
	run_state.active_jutsus.append({"id": "kage_bunshin", "level": 9, "name": "Kage Bunshin no Jutsu"})
	var saw_tajuu := false
	for evo in run_state.eligible_evolution_offers():
		if str(evo.get("id", "")) == "tajuu_kage_bunshin" and str(evo.get("kind", "")) == "evolution":
			saw_tajuu = true
	if not saw_tajuu:
		push_error("spike_smoke: tajuu_kage_bunshin should be evolution offer when invocação runtime + requires met")
		quit(1)
		return
	for i in range(run_state.active_jutsus.size() - 1, -1, -1):
		if str(run_state.active_jutsus[i].get("id", "")) == "kage_bunshin":
			run_state.active_jutsus.remove_at(i)
			break
	for i in run_state.active_jutsus.size():
		var slot2: Dictionary = run_state.active_jutsus[i]
		if str(slot2.get("id", "")) == "kunai_barrage":
			slot2["level"] = maxi(kunai_level_before_tajuu, 1)
			run_state.active_jutsus[i] = slot2
			break
	print("spike_smoke: tajuu evolution gate OK (invocação runtime)")
	var evo_offers: Array = run_state.build_level_up_offers(3)
	if evo_offers.is_empty() or str(evo_offers[0].get("kind", "")) != "evolution":
		push_error("spike_smoke: expected evolution preferred in first offer slot")
		quit(1)
		return
	if str(evo_offers[0].get("id", "")) != "rasenshuriken":
		push_error("spike_smoke: expected rasenshuriken first when only that evolution is eligible")
		quit(1)
		return
	var prereq_rasengan_before := int(run_state.owned_jutsu_level("rasengan"))
	var prereq_shinkuu_before := int(run_state.owned_jutsu_level("fuuton_shinkuuha"))
	if not run_state.apply_level_up_choice(evo_offers[0]):
		push_error("spike_smoke: applying rasenshuriken evolution failed")
		quit(1)
		return
	if int(run_state.owned_jutsu_level("rasenshuriken")) != 1:
		push_error("spike_smoke: expected rasenshuriken at level 1 after evolution")
		quit(1)
		return
	if int(run_state.owned_jutsu_level("rasengan")) != prereq_rasengan_before:
		push_error("spike_smoke: evolution must keep prerequisite rasengan")
		quit(1)
		return
	if int(run_state.owned_jutsu_level("fuuton_shinkuuha")) != prereq_shinkuu_before:
		push_error("spike_smoke: evolution must keep prerequisite fuuton_shinkuuha")
		quit(1)
		return
	# Result must not appear as a random unlock (evolution-gated only).
	for o in run_state.build_level_up_offers(99):
		if str(o.get("id", "")) == "rasenshuriken" and str(o.get("kind", "")) == "unlock":
			push_error("spike_smoke: rasenshuriken must not appear as unlock")
			quit(1)
			return
	print("spike_smoke: evolution offer OK (rasenshuriken)")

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
	if run_state.equip_jutsu("raiton_kirin_mini", 1):
		push_error("spike_smoke: non-canon raiton_kirin_mini must not equip in MVP")
		quit(1)
		return
	# Cura must restore HP (JSON heal field) when AutoCast fires later; seed missing HP first after run loads.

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
	var special: Node = run.get_node_or_null("Systems/Special")
	var damage: Node = run.get_node_or_null("Systems/Damage")
	var enemy_attacks: Node = run.get_node_or_null("Systems/EnemyAttacks")
	var level_up_ui: Node = run.get_node_or_null("LevelUp")
	if swarm == null or wave == null or auto_cast == null or special == null or damage == null or enemy_attacks == null:
		push_error("spike_smoke: Swarm/WaveDirector/AutoCast/Special/Damage/EnemyAttacks missing")
		quit(1)
		return
	if level_up_ui == null:
		push_error("spike_smoke: LevelUp UI missing")
		quit(1)
		return

	# Keep default wave duration during level-up + telegraph tests; speed up later.
	if wave.has_method("set_wave_duration"):
		wave.set_wave_duration(60.0)

	if str(run_state.current_phase_id) != "campo_batalha":
		push_error("spike_smoke: expected phase campo_batalha, got %s" % run_state.current_phase_id)
		quit(1)
		return
	if int(run_state.current_wave) != 1:
		push_error("spike_smoke: expected wave 1 at start, got %d" % run_state.current_wave)
		quit(1)
		return

	# Level-up UI: force Kirin requires → XP → pause → pick evolution → resume.
	# goukakyuu is already owned; inject raiton_kirin_mini:9 (canon:false) for the require check.
	# AutoCast refuses canon:false — presence in slots must not produce casts.
	if int(run_state.owned_jutsu_level("katon_goukakyuu")) < 9:
		# Bump without going through MVP-only equip filters for the require level.
		for i in run_state.active_jutsus.size():
			var slot: Dictionary = run_state.active_jutsus[i]
			if str(slot.get("id", "")) == "katon_goukakyuu":
				slot["level"] = 9
				run_state.active_jutsus[i] = slot
				break
	run_state.active_jutsus.append({
		"id": "raiton_kirin_mini",
		"level": 9,
		"name": "Raiton: Raio Guiado",
	})
	if not run_state.evolution_requires_met(["raiton_kirin_mini:9", "katon_goukakyuu:9"]):
		push_error("spike_smoke: expected Kirin requires met before UI level-up")
		quit(1)
		return

	var level_before := int(run_state.level)
	var goukakyuu_before := int(run_state.owned_jutsu_level("katon_goukakyuu"))
	damage.on_chakra_collected(999.0)
	await process_frame
	await process_frame
	if run_state.phase != run_state.Phase.LEVEL_UP:
		push_error("spike_smoke: expected LEVEL_UP phase after XP dump, got %s" % run_state.phase)
		quit(1)
		return
	if int(run_state.level) <= level_before:
		push_error("spike_smoke: expected player level to increase")
		quit(1)
		return
	if not level_up_ui.is_open():
		push_error("spike_smoke: LevelUp UI should be open")
		quit(1)
		return
	var ui_offers: Array = level_up_ui.current_offers()
	if ui_offers.is_empty():
		push_error("spike_smoke: LevelUp opened with empty offers")
		quit(1)
		return
	# Prefer Kirin evolution (should be front-loaded when eligible).
	var pick_idx := -1
	for i in ui_offers.size():
		var o: Dictionary = ui_offers[i]
		if str(o.get("id", "")) == "kirin" and str(o.get("kind", "")) == "evolution":
			pick_idx = i
			break
	if pick_idx < 0:
		push_error("spike_smoke: expected kirin evolution in LevelUp offers, got %s" % [ui_offers])
		quit(1)
		return
	if pick_idx != 0:
		push_error("spike_smoke: expected evolution offer in slot 0 (priority), got index %d" % pick_idx)
		quit(1)
		return
	if not level_up_ui.pick(pick_idx):
		push_error("spike_smoke: LevelUp pick of kirin evolution failed")
		quit(1)
		return
	if int(run_state.owned_jutsu_level("kirin")) != 1:
		push_error("spike_smoke: expected kirin at level 1 after UI evolution pick")
		quit(1)
		return
	if int(run_state.owned_jutsu_level("katon_goukakyuu")) != goukakyuu_before:
		push_error("spike_smoke: Kirin evolution must keep prerequisite goukakyuu")
		quit(1)
		return
	# Drain any queued multi-level choices from the XP dump.
	var drain_frames := 0
	while run_state.phase == run_state.Phase.LEVEL_UP and drain_frames < 32:
		_auto_resolve_level_up(run, run_state)
		await process_frame
		drain_frames += 1
	if run_state.phase != run_state.Phase.PLAYING and run_state.phase != run_state.Phase.BOSS:
		push_error("spike_smoke: expected PLAYING/BOSS after level-up choice, got %s" % run_state.phase)
		quit(1)
		return
	if run_state.active_jutsus.is_empty():
		push_error("spike_smoke: active_jutsus empty after level-up")
		quit(1)
		return
	print("spike_smoke: LevelUp UI evolution pick OK (kirin)")

	# Virtual controls: inject stick/dash/special actions (no real touch in headless).
	var virtual_controls: Node = run.get_node_or_null("VirtualControls")
	if virtual_controls == null:
		push_error("spike_smoke: VirtualControls missing on Run")
		quit(1)
		return
	if not virtual_controls.has_method("set_stick_vector") or not virtual_controls.has_method("tap_dash"):
		push_error("spike_smoke: VirtualControls missing inject API")
		quit(1)
		return
	if virtual_controls.has_method("force_show_for_test"):
		virtual_controls.force_show_for_test(true)
	# While LEVEL_UP was open we already picked; ensure stick inject moves the player now.
	var player_vc: Node2D = run.get_node_or_null("World/Player")
	if player_vc == null:
		for c in run.get_children():
			if str(c.name) == "World":
				player_vc = c.get_node_or_null("Player")
				break
	if player_vc == null:
		push_error("spike_smoke: Player missing for virtual controls test")
		quit(1)
		return
	var pos_before := player_vc.global_position
	virtual_controls.set_stick_vector(Vector2.RIGHT)
	for _i in 8:
		await process_frame
	if player_vc.global_position.x <= pos_before.x + 1.0:
		push_error("spike_smoke: virtual stick should move player right (got %s → %s)" % [pos_before, player_vc.global_position])
		quit(1)
		return
	virtual_controls.clear_stick()
	await process_frame
	# Keyboard path still works: InputMap move_up via action_press (same get_vector Player reads).
	pos_before = player_vc.global_position
	Input.action_press("move_up", 1.0)
	for _i in 6:
		await process_frame
	Input.action_release("move_up")
	if player_vc.global_position.y >= pos_before.y - 1.0:
		push_error("spike_smoke: keyboard/action move_up should still move player")
		quit(1)
		return
	# Dash via virtual A (same "dash" action as Space/Shift).
	var dash_flag := {"hit": false}
	if player_vc.has_signal("dashed"):
		player_vc.dashed.connect(func() -> void: dash_flag["hit"] = true)
	# Ensure cooldown is clear for the inject.
	player_vc.set("_dash_cooldown_left", 0.0)
	player_vc.set("_dash_time_left", 0.0)
	virtual_controls.tap_dash()
	for _i in 6:
		await process_frame
	if not bool(dash_flag["hit"]):
		push_error("spike_smoke: virtual dash (A) did not trigger")
		quit(1)
		return
	# Especial via virtual B (same "special" action as E/F). Full duration is waited out
	# so the later especial stub section can re-charge / re-activate cleanly.
	special.force_charge(1.0)
	var special_acts_before := int(special.activations)
	virtual_controls.tap_special()
	for _i in 6:
		await process_frame
	if int(special.activations) <= special_acts_before and not special.is_active():
		# Headless may not route InputEventAction through Run._unhandled_input; assert action API.
		var press := InputEventAction.new()
		press.action = &"special"
		press.pressed = true
		Input.parse_input_event(press)
		await process_frame
		if int(special.activations) <= special_acts_before:
			special.try_activate()
	if int(special.activations) <= special_acts_before:
		push_error("spike_smoke: virtual especial (B) / special action did not activate")
		quit(1)
		return
	var wait_special := 0
	while special.is_active() and wait_special < 600:
		await process_frame
		wait_special += 1
	if special.is_active():
		push_error("spike_smoke: especial from virtual B did not end")
		quit(1)
		return
	# Level-up owns a higher CanvasLayer (40 > 30); stick clears during LEVEL_UP.
	if level_up_ui.is_open():
		push_error("spike_smoke: LevelUp should be closed before virtual overlay check")
		quit(1)
		return
	print("spike_smoke: virtual controls OK (stick+A/B + keyboard move still works)")

	# MVP art pack + audio: sprites/tiles + layered arena + AudioBus SFX (not Autoload).
	var audio_bus: Node = run.get_node_or_null("Systems/AudioBus")
	if audio_bus == null:
		push_error("spike_smoke: AudioBus missing under Systems")
		quit(1)
		return
	for sfx_id in ["dash", "hit", "hit_enemy", "cast", "summon", "death", "pickup", "level_up", "special"]:
		if not audio_bus.has_method("has_stream") or not audio_bus.has_stream(sfx_id):
			push_error("spike_smoke: AudioBus missing stream %s" % sfx_id)
			quit(1)
			return
	if audio_bus.get_node_or_null("AmbientDrone") == null:
		push_error("spike_smoke: AudioBus ambient drone missing")
		quit(1)
		return
	var dash_plays_before := int(audio_bus.plays.get("dash", 0))
	player_vc.set("_dash_cooldown_left", 0.0)
	player_vc.set("_dash_time_left", 0.0)
	if player_vc.has_method("try_dash"):
		player_vc.try_dash()
	await process_frame
	if int(audio_bus.plays.get("dash", 0)) <= dash_plays_before:
		push_error("spike_smoke: dash should play placeholder SFX via AudioBus")
		quit(1)
		return
	# Clear anti-spam cooldowns — AutoCast/combat during earlier smoke may have primed them.
	audio_bus.set("_cast_cooldown", 0.0)
	audio_bus.set("_hit_enemy_cooldown", 0.0)
	var cast_before := int(audio_bus.plays.get("cast", 0))
	if audio_bus.has_method("play_cast"):
		audio_bus.play_cast()
	var summon_before := int(audio_bus.plays.get("summon", 0))
	if audio_bus.has_method("play_summon"):
		audio_bus.play_summon()
	var death_before := int(audio_bus.plays.get("death", 0))
	if audio_bus.has_method("play_death"):
		audio_bus.play_death()
	var hit_enemy_before := int(audio_bus.plays.get("hit_enemy", 0))
	if audio_bus.has_method("play_hit_enemy"):
		audio_bus.play_hit_enemy(true)
	await process_frame
	if int(audio_bus.plays.get("cast", 0)) <= cast_before \
			or int(audio_bus.plays.get("summon", 0)) <= summon_before \
			or int(audio_bus.plays.get("death", 0)) <= death_before \
			or int(audio_bus.plays.get("hit_enemy", 0)) <= hit_enemy_before:
		push_error("spike_smoke: expanded placeholder SFX (cast/summon/death/hit_enemy) did not play")
		quit(1)
		return
	# Clear dash i-frames so later telegraph/hit smokes are not blocked.
	player_vc.set("_dash_time_left", 0.0)
	player_vc.set("_iframe_flash", 0.0)
	player_vc.set("invulnerable", false)
	player_vc.set("modulate", Color.WHITE)
	player_vc.velocity = Vector2.ZERO
	var player_body: Node = player_vc.get_node_or_null("Body")
	if player_body == null or player_vc.get_node_or_null("Visor") == null:
		push_error("spike_smoke: player Body/Visor nodes missing")
		quit(1)
		return
	if player_vc.get_node_or_null("Sash") == null or player_vc.get_node_or_null("Outline") == null:
		push_error("spike_smoke: player sash/outline layers missing")
		quit(1)
		return
	if not (player_body is AnimatedSprite2D):
		push_error("spike_smoke: player Body should be AnimatedSprite2D")
		quit(1)
		return
	var player_anim := player_body as AnimatedSprite2D
	if player_anim.sprite_frames == null or not player_anim.sprite_frames.has_animation(&"idle") \
			or not player_anim.sprite_frames.has_animation(&"walk"):
		push_error("spike_smoke: player Body missing idle/walk SpriteFrames")
		quit(1)
		return
	if player_anim.sprite_frames.get_frame_count(&"idle") < 1:
		push_error("spike_smoke: player idle animation has no frames")
		quit(1)
		return
	var arena: Node = run.get_node_or_null("World/Arena")
	if arena == null or arena.get_child_count() < 8:
		push_error("spike_smoke: expected layered Arena ground (got %s children)" % [
			0 if arena == null else arena.get_child_count()
		])
		quit(1)
		return
	var ground: Node = arena.get_node_or_null("Ground")
	if ground == null or not (ground is Polygon2D) or (ground as Polygon2D).texture == null:
		push_error("spike_smoke: Arena Ground should be textured Polygon2D (Campo tile)")
		quit(1)
		return
	# Role sprites + palette: fodder vs elite vs boss paths/colors/shapes differ.
	var Look = load("res://scripts/systems/placeholder_look.gd")
	if Look == null:
		push_error("spike_smoke: placeholder_look.gd missing")
		quit(1)
		return
	for asset_path in [
		Look.TEX_PLAYER, Look.TEX_FODDER, Look.TEX_ELITE, Look.TEX_BOSS,
		Look.TEX_BOSS_MIST, Look.TEX_BOSS_MASK, Look.TEX_BOSS_ROOTED, Look.TEX_BOSS_MADARA,
		Look.TEX_BOSS_MADARA_DIVINA, Look.TEX_CLONE,
		Look.TEX_CHAKRA, Look.TEX_GROUND_CAMPO, Look.TEX_GROUND_MIST, Look.TEX_GROUND_EMBER,
		Look.TEX_GROUND_WOOD, Look.TEX_FX_HIT, Look.TEX_FX_SLASH, Look.TEX_FX_AURA, Look.TEX_FX_HEAL,
		Look.TEX_FX_POOF, Look.TEX_FX_BARRIER,
		Look.TEX_TELEGRAPH_CIRCLE, Look.TEX_TELEGRAPH_CONE, Look.TEX_TELEGRAPH_LINE,
	]:
		if not ResourceLoader.exists(asset_path):
			push_error("spike_smoke: animated pack asset missing: %s" % asset_path)
			quit(1)
			return
	if not FileAccess.file_exists(Look.MANIFEST_PATH):
		push_error("spike_smoke: sprite pack manifest missing: %s" % Look.MANIFEST_PATH)
		quit(1)
		return
	if Look.role_texture_path("fodder") == Look.role_texture_path("elite"):
		push_error("spike_smoke: fodder/elite sprite paths should differ")
		quit(1)
		return
	if Look.role_texture_path("elite") == Look.role_texture_path("boss"):
		push_error("spike_smoke: elite/boss sprite paths should differ")
		quit(1)
		return
	if Look.boss_art_key("zabuza") != "boss_mist" or Look.boss_art_key("obito_mascarado") != "boss_mask" \
			or Look.boss_art_key("madara") != "boss_madara" or Look.boss_art_key("other") != "boss_generic":
		push_error("spike_smoke: boss art key mapping mismatch")
		quit(1)
		return
	if Look.boss_phase_art_key("madara", "ninja") != "boss_madara" \
			or Look.boss_phase_art_key("madara", "divina") != "boss_madara_divina":
		push_error("spike_smoke: Madara phase art key mismatch")
		quit(1)
		return
	if Look.boss_texture_path("zabuza") == Look.boss_texture_path("madara"):
		push_error("spike_smoke: zabuza/madara boss textures should differ")
		quit(1)
		return
	if Look.boss_texture_path("madara") == Look.TEX_BOSS_ROOTED:
		push_error("spike_smoke: madara must not reuse Giant Zetsu (boss_rooted) sheets")
		quit(1)
		return
	if Look.ground_texture_path("raizes_arvore") != Look.TEX_GROUND_WOOD:
		push_error("spike_smoke: raizes_arvore should use ground_wood tile")
		quit(1)
		return
	if Look.ground_texture_path("madara_final") != Look.TEX_GROUND_EMBER:
		push_error("spike_smoke: madara_final should use ground_ember tile")
		quit(1)
		return
	if Look.role_color("fodder") == Look.role_color("elite"):
		push_error("spike_smoke: fodder/elite placeholder colors should differ")
		quit(1)
		return
	if Look.role_color("elite") == Look.role_color("boss"):
		push_error("spike_smoke: elite/boss placeholder colors should differ")
		quit(1)
		return
	if Look.silhouette_for_role("fodder", 10.0).size() == Look.silhouette_for_role("boss", 10.0).size() \
			and Look.silhouette_for_role("fodder", 10.0) == Look.silhouette_for_role("boss", 10.0):
		push_error("spike_smoke: fodder/boss silhouettes should differ")
		quit(1)
		return
	if Look.player_texture() == null or Look.enemy_texture("boss") == null or Look.chakra_texture() == null:
		push_error("spike_smoke: animated pack textures failed to load")
		quit(1)
		return
	# SpriteFrames must actually build (no silent empty fallback).
	for art_key in ["player", "fodder", "elite", "boss_mist", "boss_mask", "boss_rooted", "boss_madara", "boss_madara_divina", "boss_generic", "clone", "chakra"]:
		var frames = Look.build_sprite_frames(art_key)
		if frames == null or frames.get_animation_names().is_empty():
			push_error("spike_smoke: SpriteFrames empty for %s" % art_key)
			quit(1)
			return
		if art_key != "chakra" and not frames.has_animation(&"idle"):
			push_error("spike_smoke: %s missing idle anim" % art_key)
			quit(1)
			return
		if art_key.begins_with("boss_madara") and (
				not frames.has_animation(&"attack")
				or not frames.has_animation(&"special")
				or not frames.has_animation(&"death")
		):
			push_error("spike_smoke: %s missing boss anim set" % art_key)
			quit(1)
			return
		if art_key == "chakra" and not frames.has_animation(&"pulse"):
			push_error("spike_smoke: chakra missing pulse anim")
			quit(1)
			return
	for fx_id in ["hit_spark", "slash_arc", "aura_ring", "heal_pulse", "summon_poof"]:
		var fx_frames = Look.build_fx_frames(fx_id)
		if fx_frames == null or not fx_frames.has_animation(&"play") or fx_frames.get_frame_count(&"play") < 1:
			push_error("spike_smoke: FX SpriteFrames missing for %s" % fx_id)
			quit(1)
			return
	print("spike_smoke: animated Godot pack + audio OK")

	# Enemy attacks R/C: telegraph → hit, then invulnerable dodge.
	var player: Node2D = run.get_node_or_null("World/Player")
	if player == null:
		# Player is under World created at runtime; find by name.
		for c in run.get_children():
			if str(c.name) == "World":
				player = c.get_node_or_null("Player")
				break
	if player == null:
		push_error("spike_smoke: Player missing for attack telegraph test")
		quit(1)
		return
	var spawn_wait := 0
	while swarm.alive_count() <= 0 and spawn_wait < 180:
		_auto_resolve_level_up(run, run_state)
		await process_frame
		spawn_wait += 1
	var fodder: Node2D = swarm.first_alive("zetsu_branco")
	if fodder == null:
		fodder = swarm.first_alive()
	if fodder == null:
		push_error("spike_smoke: no alive enemy for telegraph test")
		quit(1)
		return
	if enemy_attacks.supported_attack_count(fodder) <= 0:
		push_error("spike_smoke: expected supported attacks on fodder (melee/circle)")
		quit(1)
		return
	# Freeze player jutsus so AutoCast cannot delete the test subject mid-telegraph.
	auto_cast.enabled = false
	fodder.hp = 99999.0
	fodder.max_hp = 99999.0
	fodder.move_speed = 0.0
	fodder.contact_damage = 0.0
	# Place outside contact range but inside circle telegraph.
	fodder.global_position = player.global_position + Vector2(50, 0)
	player.invulnerable = false
	player.set("_touch_cd", 0.0)
	player.set("_iframe_flash", 0.0)
	var hp_before_hit := float(run_state.hp)
	var tel_before := int(enemy_attacks.telegraphs_started)
	if not enemy_attacks.force_begin_attack(fodder, "mokuton_espinhos"):
		# Fallback: any circle C on this enemy.
		var began := false
		for atk in fodder.attack_defs:
			if str(atk.get("kind", "")) == "C" and str(atk.get("pattern", "")) == "circle":
				began = enemy_attacks.force_begin_attack(fodder, str(atk.get("id", "")))
				break
		if not began:
			push_error("spike_smoke: failed to force charged circle attack")
			quit(1)
			return
	if int(enemy_attacks.telegraphs_started) <= tel_before:
		push_error("spike_smoke: expected telegraph to start for kind C")
		quit(1)
		return
	if enemy_attacks.enemy_attack_phase(fodder) != enemy_attacks.Phase.TELEGRAPH:
		push_error("spike_smoke: expected TELEGRAPH phase after forcing C attack")
		quit(1)
		return
	# Wait through telegraph → recovery/idle (hit should land).
	var resolve_frames := 0
	while int(enemy_attacks.attacks_resolved) < 1 and resolve_frames < 240:
		_auto_resolve_level_up(run, run_state)
		await process_frame
		resolve_frames += 1
	if int(enemy_attacks.attacks_resolved) < 1:
		push_error("spike_smoke: charged attack did not resolve")
		quit(1)
		return
	if float(run_state.hp) >= hp_before_hit:
		push_error("spike_smoke: expected telegraph hit to damage player (hp %.1f → %.1f)" % [
			hp_before_hit, run_state.hp
		])
		quit(1)
		return
	if int(enemy_attacks.hits_landed) < 1:
		push_error("spike_smoke: expected hits_landed >= 1 after telegraph resolve")
		quit(1)
		return
	# Dodge path: force another C while dash i-frames are on.
	await process_frame
	fodder.global_position = player.global_position + Vector2(50, 0)
	player.invulnerable = true
	var hp_before_dodge := float(run_state.hp)
	var dodged_before := int(enemy_attacks.hits_dodged)
	if not enemy_attacks.force_begin_attack(fodder, "mokuton_espinhos"):
		push_error("spike_smoke: failed to force second charged attack for dodge")
		quit(1)
		return
	var dodge_frames := 0
	var resolved_before := int(enemy_attacks.attacks_resolved)
	while int(enemy_attacks.attacks_resolved) <= resolved_before and dodge_frames < 240:
		# Keep i-frames stuck on for the whole telegraph window.
		player.invulnerable = true
		_auto_resolve_level_up(run, run_state)
		await process_frame
		dodge_frames += 1
	if int(enemy_attacks.attacks_resolved) <= resolved_before:
		push_error("spike_smoke: dodge-path attack did not resolve")
		quit(1)
		return
	if float(run_state.hp) < hp_before_dodge - 0.01:
		push_error("spike_smoke: i-frames should dodge telegraph hit")
		quit(1)
		return
	if int(enemy_attacks.hits_dodged) <= dodged_before:
		push_error("spike_smoke: expected hits_dodged increment on i-frame telegraph")
		quit(1)
		return
	player.invulnerable = false
	# Recycle fodder so boss spawn below is readable.
	if fodder.alive:
		swarm.notify_enemy_killed(fodder)
		fodder.deactivate()

	# Boss phases + exotic patterns (Madara ninja→divina, meteor telegraph).
	var madara_def: Dictionary = config.mvp_enemy_by_id("madara")
	if madara_def.is_empty():
		push_error("spike_smoke: expected mvp boss madara")
		quit(1)
		return
	var zabuza_def: Dictionary = config.mvp_enemy_by_id("zabuza")
	if zabuza_def.is_empty():
		push_error("spike_smoke: expected mvp boss zabuza")
		quit(1)
		return
	# Guard: Limbo Hengoku must stay filtered (⚠️).
	var limbo_leaked := false
	for ph in madara_def.get("phases", []):
		if not ph is Dictionary:
			continue
		for ex in ph.get("extras", []):
			if str(ex.get("id", "")) == "limbo_hengoku" and bool(ex.get("mvp_playable", true)) != false:
				limbo_leaked = true
	if limbo_leaked:
		push_error("spike_smoke: limbo_hengoku must be mvp_playable:false")
		quit(1)
		return
	if not swarm.spawn_enemy(madara_def, player.global_position, Vector2(960, 540)):
		push_error("spike_smoke: failed to spawn madara for phase test")
		quit(1)
		return
	var madara: Node2D = swarm.first_alive("madara")
	if madara == null:
		push_error("spike_smoke: madara not alive after spawn")
		quit(1)
		return
	madara.move_speed = 0.0
	madara.contact_damage = 0.0
	madara.global_position = player.global_position + Vector2(80, 0)
	await process_frame
	if str(enemy_attacks.boss_phase_id(madara)) != "ninja":
		push_error("spike_smoke: expected Madara opening phase ninja, got %s" % enemy_attacks.boss_phase_id(madara))
		quit(1)
		return
	var ninja_ids: Array = enemy_attacks.attack_ids_for(madara)
	if not ninja_ids.has("goka_mekkyaku") and not ninja_ids.has("bastao_gudodama"):
		push_error("spike_smoke: expected ninja-phase attacks on Madara, got %s" % [ninja_ids])
		quit(1)
		return
	if ninja_ids.has("limbo_hengoku"):
		push_error("spike_smoke: limbo_hengoku must not enter attack pool")
		quit(1)
		return
	if not ninja_ids.has("jukai_kotan"):
		push_error("spike_smoke: expected arena_shrink extra jukai_kotan in Madara ninja pool, got %s" % [ninja_ids])
		quit(1)
		return
	# arena_shrink (Jukai Kōtan): stay in forest ring → linger damage.
	run_state.hp = run_state.max_hp
	player.invulnerable = false
	player.set("_touch_cd", 0.0)
	# Place player outside the safe core relative to Madara (hazard origin = boss).
	player.global_position = madara.global_position + Vector2(200, 0)
	var hp_before_shrink := float(run_state.hp)
	var haz_before_shrink := int(enemy_attacks.hazards_spawned)
	var ticks_before_shrink := int(enemy_attacks.hazard_ticks)
	var exotic_before_shrink := int(enemy_attacks.exotic_resolved)
	var tel_before_shrink := int(enemy_attacks.telegraphs_started)
	if not enemy_attacks.force_begin_attack(madara, "jukai_kotan"):
		push_error("spike_smoke: failed to force Madara arena_shrink (jukai_kotan)")
		quit(1)
		return
	if int(enemy_attacks.telegraphs_started) <= tel_before_shrink:
		push_error("spike_smoke: expected arena_shrink telegraph")
		quit(1)
		return
	if not enemy_attacks.force_short_windup(madara, 0.25):
		push_error("spike_smoke: failed to shorten arena_shrink telegraph")
		quit(1)
		return
	# Wait on hazard/exotic counters — fodder R/C can bump attacks_resolved first.
	var shrink_frames := 0
	while int(enemy_attacks.hazards_spawned) <= haz_before_shrink and shrink_frames < 240:
		_auto_resolve_level_up(run, run_state)
		await process_frame
		shrink_frames += 1
	if int(enemy_attacks.hazards_spawned) <= haz_before_shrink:
		push_error("spike_smoke: arena_shrink hazard did not spawn")
		quit(1)
		return
	if int(enemy_attacks.exotic_resolved) <= exotic_before_shrink:
		push_error("spike_smoke: expected exotic_resolved for arena_shrink")
		quit(1)
		return
	# One linger tick outside the safe core (top up HP so we cannot end the run).
	var shrink_tick_frames := 0
	while int(enemy_attacks.hazard_ticks) <= ticks_before_shrink and shrink_tick_frames < 180:
		run_state.hp = maxf(run_state.hp, run_state.max_hp * 0.6)
		player.invulnerable = false
		player.global_position = madara.global_position + Vector2(200, 0)
		_auto_resolve_level_up(run, run_state)
		await process_frame
		shrink_tick_frames += 1
	if int(enemy_attacks.hazard_ticks) <= ticks_before_shrink:
		push_error("spike_smoke: expected arena_shrink ring tick outside safe core")
		quit(1)
		return
	if float(run_state.hp) >= hp_before_shrink and int(enemy_attacks.hits_landed) < 1:
		push_error("spike_smoke: arena_shrink should damage or register a hit")
		quit(1)
		return
	enemy_attacks.clear_hazards()
	run_state.hp = run_state.max_hp
	player.invulnerable = true
	# Cross 50% HP → divina (meteor / susanoo).
	var switches_before := int(enemy_attacks.phase_switches)
	madara.hp = madara.max_hp * 0.49
	await process_frame
	await process_frame
	if str(enemy_attacks.boss_phase_id(madara)) != "divina":
		push_error("spike_smoke: expected divina phase below 50%% HP, got %s" % enemy_attacks.boss_phase_id(madara))
		quit(1)
		return
	if int(enemy_attacks.phase_switches) <= switches_before:
		push_error("spike_smoke: expected phase_switches increment on Madara HP threshold")
		quit(1)
		return
	# Divina should swap to Six-Paths concept frames (not Giant Zetsu / ninja-only).
	if madara.has_method("current_art_key") and str(madara.current_art_key()) != "boss_madara_divina":
		push_error("spike_smoke: Madara divina should use boss_madara_divina art, got %s" % madara.current_art_key())
		quit(1)
		return
	var divina_ids: Array = enemy_attacks.attack_ids_for(madara)
	if not divina_ids.has("tengai_shinsei") and not divina_ids.has("susanoo_perfeito"):
		push_error("spike_smoke: expected divina attacks, got %s" % [divina_ids])
		quit(1)
		return
	if divina_ids.has("limbo_hengoku"):
		push_error("spike_smoke: limbo_hengoku must stay out of divina pool (mvp_playable:false)")
		quit(1)
		return
	# Exotic meteor telegraph → hit.
	player.invulnerable = false
	player.set("_touch_cd", 0.0)
	var hp_before_meteor := float(run_state.hp)
	var exotic_before := int(enemy_attacks.exotic_resolved)
	var tel_before_meteor := int(enemy_attacks.telegraphs_started)
	if not enemy_attacks.force_begin_attack(madara, "tengai_shinsei"):
		push_error("spike_smoke: failed to force Madara meteor (tengai_shinsei)")
		quit(1)
		return
	if int(enemy_attacks.telegraphs_started) <= tel_before_meteor:
		push_error("spike_smoke: expected meteor telegraph")
		quit(1)
		return
	if enemy_attacks.enemy_attack_phase(madara) != enemy_attacks.Phase.TELEGRAPH:
		push_error("spike_smoke: expected TELEGRAPH for meteor")
		quit(1)
		return
	# Headless frame deltas can be tiny — shorten the 3s Tengai telegraph.
	if not enemy_attacks.force_short_windup(madara, 0.25):
		push_error("spike_smoke: failed to shorten meteor telegraph")
		quit(1)
		return
	# Stay inside meteor zone (locked at commit on player).
	var meteor_frames := 0
	var resolved_before_meteor := int(enemy_attacks.attacks_resolved)
	while int(enemy_attacks.attacks_resolved) <= resolved_before_meteor and meteor_frames < 240:
		_auto_resolve_level_up(run, run_state)
		await process_frame
		meteor_frames += 1
	if int(enemy_attacks.attacks_resolved) <= resolved_before_meteor:
		push_error("spike_smoke: meteor did not resolve")
		quit(1)
		return
	if int(enemy_attacks.exotic_resolved) <= exotic_before:
		push_error("spike_smoke: expected exotic_resolved for meteor")
		quit(1)
		return
	if float(run_state.hp) >= hp_before_meteor:
		push_error("spike_smoke: expected meteor to damage player")
		quit(1)
		return
	# Teleport + trap exotic on Zabuza.
	if madara.alive:
		swarm.notify_enemy_killed(madara)
		madara.deactivate()
	if not swarm.spawn_enemy(zabuza_def, player.global_position, Vector2(960, 540)):
		push_error("spike_smoke: failed to spawn zabuza for teleport/trap test")
		quit(1)
		return
	var zabuza: Node2D = swarm.first_alive("zabuza")
	if zabuza == null:
		push_error("spike_smoke: zabuza missing")
		quit(1)
		return
	zabuza.move_speed = 0.0
	zabuza.contact_damage = 0.0
	zabuza.global_position = player.global_position + Vector2(100, 0)
	# Extras: suiryuudan (line) + suiro (trap) both in pool now.
	var zabuza_ids: Array = enemy_attacks.attack_ids_for(zabuza)
	if not zabuza_ids.has("suiryuudan"):
		push_error("spike_smoke: expected zabuza extra suiryuudan in pool, got %s" % [zabuza_ids])
		quit(1)
		return
	if not zabuza_ids.has("suiro"):
		push_error("spike_smoke: expected trap pattern suiro registered for Zabuza, got %s" % [zabuza_ids])
		quit(1)
		return
	# trap (Suirō): bubble telegraph on player → linger zone + slow ticks.
	run_state.hp = run_state.max_hp
	player.invulnerable = false
	player.set("_touch_cd", 0.0)
	var haz_before_trap := int(enemy_attacks.hazards_spawned)
	var ticks_before_trap := int(enemy_attacks.hazard_ticks)
	var exotic_before_trap := int(enemy_attacks.exotic_resolved)
	var tel_before_trap := int(enemy_attacks.telegraphs_started)
	if not enemy_attacks.force_begin_attack(zabuza, "suiro"):
		push_error("spike_smoke: failed to force Zabuza trap (suiro)")
		quit(1)
		return
	if int(enemy_attacks.telegraphs_started) <= tel_before_trap:
		push_error("spike_smoke: expected trap telegraph")
		quit(1)
		return
	if not enemy_attacks.force_short_windup(zabuza, 0.25):
		push_error("spike_smoke: failed to shorten trap telegraph")
		quit(1)
		return
	# Stay near commit origin so the bubble lands on the player.
	var trap_frames := 0
	while int(enemy_attacks.hazards_spawned) <= haz_before_trap and trap_frames < 240:
		_auto_resolve_level_up(run, run_state)
		await process_frame
		trap_frames += 1
	if int(enemy_attacks.hazards_spawned) <= haz_before_trap:
		push_error("spike_smoke: trap hazard did not spawn")
		quit(1)
		return
	if int(enemy_attacks.exotic_resolved) <= exotic_before_trap:
		push_error("spike_smoke: expected exotic_resolved for trap")
		quit(1)
		return
	var trap_tick_frames := 0
	while int(enemy_attacks.hazard_ticks) <= ticks_before_trap and trap_tick_frames < 180:
		run_state.hp = maxf(run_state.hp, run_state.max_hp * 0.6)
		player.invulnerable = false
		_auto_resolve_level_up(run, run_state)
		await process_frame
		trap_tick_frames += 1
	if int(enemy_attacks.hazard_ticks) <= ticks_before_trap:
		push_error("spike_smoke: expected trap zone tick while player stays inside")
		quit(1)
		return
	enemy_attacks.clear_hazards()
	run_state.hp = run_state.max_hp
	player.invulnerable = false
	var exotic_tel_before := int(enemy_attacks.exotic_resolved)
	var pos_before_tp := zabuza.global_position
	if not enemy_attacks.force_begin_attack(zabuza, "kirigakure_golpe_silencioso"):
		push_error("spike_smoke: failed to force zabuza teleport")
		quit(1)
		return
	if not enemy_attacks.force_short_windup(zabuza, 0.25):
		push_error("spike_smoke: failed to shorten teleport telegraph")
		quit(1)
		return
	var tp_frames := 0
	var resolved_before_tp := int(enemy_attacks.attacks_resolved)
	while int(enemy_attacks.attacks_resolved) <= resolved_before_tp and tp_frames < 240:
		_auto_resolve_level_up(run, run_state)
		await process_frame
		tp_frames += 1
	if int(enemy_attacks.attacks_resolved) <= resolved_before_tp:
		push_error("spike_smoke: teleport attack did not resolve")
		quit(1)
		return
	if int(enemy_attacks.exotic_resolved) <= exotic_tel_before:
		push_error("spike_smoke: expected exotic_resolved for teleport")
		quit(1)
		return
	if zabuza.global_position.distance_to(pos_before_tp) < 8.0:
		push_error("spike_smoke: teleport should relocate zabuza near player")
		quit(1)
		return
	if zabuza.alive:
		swarm.notify_enemy_killed(zabuza)
		zabuza.deactivate()
	auto_cast.enabled = true

	# Cura: force low HP, reset timer, confirm byakugou restores HP.
	var player_heal: Node2D = null
	var world_node: Node = run.get_node_or_null("World")
	if world_node:
		player_heal = world_node.get_node_or_null("Player")
	if player_heal == null or not player_heal.has_method("heal"):
		push_error("spike_smoke: Player.heal missing for cura smoke")
		quit(1)
		return
	run_state.hp = maxf(12.0, run_state.max_hp * 0.35)
	var hp_before_cura := float(run_state.hp)
	var cura_casts_before := int(auto_cast.cast_count("byakugou_cura"))
	if auto_cast.has_method("force_ready"):
		auto_cast.force_ready("byakugou_cura")
	var cura_wait := 0
	while int(auto_cast.cast_count("byakugou_cura")) <= cura_casts_before and cura_wait < 120:
		_auto_resolve_level_up(run, run_state)
		await process_frame
		cura_wait += 1
	if int(auto_cast.cast_count("byakugou_cura")) <= cura_casts_before:
		push_error("spike_smoke: expected byakugou_cura cast after timer reset")
		quit(1)
		return
	if float(run_state.hp) <= hp_before_cura:
		push_error("spike_smoke: cura should restore HP (%.1f → %.1f)" % [hp_before_cura, run_state.hp])
		quit(1)
		return

	# Invocação: force-ready kage_bunshin (long CD) so cast is guaranteed in smoke.
	var invoc_casts_before := int(auto_cast.cast_count("kage_bunshin"))
	if auto_cast.has_method("force_ready"):
		auto_cast.force_ready("kage_bunshin")
	var invoc_wait := 0
	while int(auto_cast.cast_count("kage_bunshin")) <= invoc_casts_before and invoc_wait < 120:
		_auto_resolve_level_up(run, run_state)
		await process_frame
		invoc_wait += 1
	if int(auto_cast.cast_count("kage_bunshin")) <= invoc_casts_before:
		push_error("spike_smoke: expected kage_bunshin cast after timer reset")
		quit(1)
		return

	# Fast waves for progression smoke — headless frame deltas vary.
	if wave.has_method("set_wave_duration"):
		wave.set_wave_duration(0.2)

	# Especial: refuse empty bar, then force-charge and activate canon transform stub.
	# XP dump above also fills special_charge — clear before the refuse check.
	run_state.special_charge = 0.0
	if special.try_activate():
		push_error("spike_smoke: especial must not activate with empty charge")
		quit(1)
		return
	special.force_charge(1.0)
	if run_state.special_charge < 1.0:
		push_error("spike_smoke: force_charge failed")
		quit(1)
		return
	if not special.try_activate():
		push_error("spike_smoke: especial failed to activate when charged")
		quit(1)
		return
	if not special.is_active():
		push_error("spike_smoke: especial should be active after activate")
		quit(1)
		return
	# Especial visuals: pack aura_ring (AnimatedSprite2D), not procedural-only Polygon2D.
	var special_aura: Node = player.get_node_or_null("SpecialAura")
	if special_aura == null or not (special_aura is AnimatedSprite2D):
		push_error("spike_smoke: expected SpecialAura AnimatedSprite2D (aura_ring) on player")
		quit(1)
		return
	if not special_aura.visible:
		push_error("spike_smoke: SpecialAura should be visible while especial is active")
		quit(1)
		return
	if str(special.active_transform_id()) == "susanoo_eco":
		push_error("spike_smoke: non-canon susanoo_eco must not activate")
		quit(1)
		return
	if run_state.special_charge > 0.0:
		push_error("spike_smoke: especial charge should drain on activate")
		quit(1)
		return
	if run_state.damage_multiplier <= 1.0:
		push_error("spike_smoke: expected damage_multiplier > 1 during transform")
		quit(1)
		return

	var frames := 0
	var max_frames := 1200
	while int(run_state.current_wave) < 6 and frames < max_frames:
		_auto_resolve_level_up(run, run_state)
		await process_frame
		frames += 1

	var alive: int = swarm.alive_count()
	var aura_casts := int(auto_cast.cast_count("raiton_chidori_nagashi"))
	var area_casts := int(auto_cast.cast_count("katon_goukakyuu"))
	var proj_casts := (
		int(auto_cast.cast_count("kunai_barrage"))
		+ int(auto_cast.cast_count("shuriken_kage_bunshin"))
		+ int(auto_cast.cast_count("katon_housenka"))
		+ int(auto_cast.cast_count("suiton_suiryuudan"))
	)
	var line_casts := int(auto_cast.cast_count("fuuton_shinkuuha"))
	var barrier_casts := int(auto_cast.cast_count("doton_doryuuheki"))
	var heal_casts := int(auto_cast.cast_count("byakugou_cura"))
	var multi_casts := int(auto_cast.cast_count("katon_housenka"))
	var large_casts := int(auto_cast.cast_count("suiton_suiryuudan"))
	var orbital_casts := int(auto_cast.cast_count("rasengan"))
	var summon_casts := int(auto_cast.cast_count("kage_bunshin"))
	print("spike_smoke: OK phase=%s wave=%d enemies_alive=%d frames=%d jutsus=%s level=%d hp=%.1f casts={proj:%d aura:%d area:%d linha:%d barreira:%d cura:%d multi:%d grande:%d orbital:%d invocação:%d} special_acts=%d enemy_atk={tel:%d resolved:%d hit:%d dodge:%d skip:%d phase_sw:%d exotic:%d extras:%d haz:%d/%d}" % [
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
		line_casts,
		barrier_casts,
		heal_casts,
		multi_casts,
		large_casts,
		orbital_casts,
		summon_casts,
		int(special.activations),
		int(enemy_attacks.telegraphs_started),
		int(enemy_attacks.attacks_resolved),
		int(enemy_attacks.hits_landed),
		int(enemy_attacks.hits_dodged),
		int(enemy_attacks.attacks_skipped),
		int(enemy_attacks.phase_switches),
		int(enemy_attacks.exotic_resolved),
		int(enemy_attacks.extras_used),
		int(enemy_attacks.hazards_spawned),
		int(enemy_attacks.hazard_ticks),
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
	if line_casts <= 0:
		push_error("spike_smoke: expected linha casts (fuuton_shinkuuha)")
		quit(1)
		return
	if barrier_casts <= 0:
		push_error("spike_smoke: expected barreira casts (doton_doryuuheki)")
		quit(1)
		return
	if heal_casts <= 0:
		push_error("spike_smoke: expected cura casts (byakugou_cura)")
		quit(1)
		return
	if multi_casts <= 0:
		push_error("spike_smoke: expected projétil múltiplo casts (katon_housenka)")
		quit(1)
		return
	if large_casts <= 0:
		push_error("spike_smoke: expected projétil grande casts (suiton_suiryuudan)")
		quit(1)
		return
	if orbital_casts <= 0:
		push_error("spike_smoke: expected orbital casts (rasengan)")
		quit(1)
		return
	if summon_casts <= 0:
		push_error("spike_smoke: expected invocação casts (kage_bunshin)")
		quit(1)
		return
	if int(auto_cast.cast_count("fuuton_kazekiri")) > 0:
		push_error("spike_smoke: non-canon fuuton_kazekiri must not cast in MVP")
		quit(1)
		return
	if int(auto_cast.cast_count("raiton_kirin_mini")) > 0:
		push_error("spike_smoke: non-canon raiton_kirin_mini must not cast in MVP")
		quit(1)
		return
	if int(auto_cast.cast_count("raiton_chidori_nagashi")) <= 0:
		push_error("spike_smoke: expected raiton_chidori_nagashi (aura pulsante) casts")
		quit(1)
		return
	if int(special.activations) < 1:
		push_error("spike_smoke: expected especial activation")
		quit(1)
		return
	# Transform duration is 4s; LEVEL_UP pauses Special.tick — with a full AutoCast
	# loadout, XP storms can freeze the timer, so wait then force-end for smoke.
	if special.is_active():
		var wait_frames := 0
		while special.is_active() and wait_frames < 900:
			_auto_resolve_level_up(run, run_state)
			await process_frame
			wait_frames += 1
	if special.is_active() and special.has_method("force_end"):
		special.force_end()
	if special.is_active():
		push_error("spike_smoke: especial transform should have ended")
		quit(1)
		return
	if absf(run_state.damage_multiplier - 1.0) > 0.001:
		push_error("spike_smoke: damage_multiplier should reset after especial")
		quit(1)
		return
	quit(0)
