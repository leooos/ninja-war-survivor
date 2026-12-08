extends Node
## WaveDirector: agendas waves from phases_config + enemies_config (MVP playable only).
## Spawns via Swarm; no campaign ifs in the gameplay loop — rules come from data.

signal phase_changed(phase_id: String, phase_name: String)
signal wave_changed(wave: int, phase_id: String)
signal boss_spawned(boss_id: String)
signal victory

## Fodder pressure defaults — overridden by phases_config.spawn when present.
const TARGET_ALIVE_BASE := 48
const TARGET_ALIVE_PER_WAVE := 5
const SPAWN_BURST := 5
const SPAWN_INTERVAL := 0.55
const BOSS_FODDER_CAP := 28
const MAX_ALIVE_HARD := 200
## Default seconds per wave; smoke / tools may override via set_wave_duration.
const DEFAULT_WAVE_DURATION := 20.0
## Fallback fodder when a phase has empty enemy_pool (schema notes for raizes_arvore).
const FALLBACK_FODDER_IDS := ["zetsu_branco", "shinobi_reanimado_nevoa"]

var swarm: Node
var player: Node2D
var _viewport_size: Vector2 = Vector2(1280, 720)

var _phases: Array = []
var _enemy_by_id: Dictionary = {}
var _phase_index: int = 0
var _wave_elapsed: float = 0.0
var _spawn_cd: float = 0.0
var _wave_duration: float = DEFAULT_WAVE_DURATION
var _target_alive_base: int = TARGET_ALIVE_BASE
var _target_alive_per_wave: int = TARGET_ALIVE_PER_WAVE
var _spawn_burst: int = SPAWN_BURST
var _spawn_interval: float = SPAWN_INTERVAL
var _boss_fodder_cap: int = BOSS_FODDER_CAP
var _elite_spawned_for_wave: int = -1
var _bosses_spawned: Dictionary = {} ## boss_id → true once spawned this run
var _active_boss_id: String = ""
var _victory_emitted: bool = false


func setup(p_swarm: Node, p_player: Node2D) -> void:
	swarm = p_swarm
	player = p_player
	_enemy_by_id = _build_enemy_index()
	_phases = _sorted_mvp_phases()
	_phase_index = 0
	_wave_elapsed = 0.0
	_spawn_cd = 0.15
	_elite_spawned_for_wave = -1
	_bosses_spawned.clear()
	_active_boss_id = ""
	_victory_emitted = false
	_apply_spawn_config()

	if _phases.is_empty():
		push_warning("WaveDirector: no mvp_playable phases — using spike fallback wave 1")
		RunState.current_phase_id = "spike_arena"
		RunState.current_wave = 1
		return

	var first: Dictionary = _phases[0]
	RunState.current_wave = int(first.get("wave_start", 1))
	_apply_phase(0, false)
	wave_changed.emit(RunState.current_wave, RunState.current_phase_id)


func set_viewport_size(size: Vector2) -> void:
	_viewport_size = size


func set_wave_duration(seconds: float) -> void:
	_wave_duration = maxf(0.05, seconds)


func current_phase() -> Dictionary:
	if _phase_index < 0 or _phase_index >= _phases.size():
		return {}
	return _phases[_phase_index]


func current_phase_name() -> String:
	var p := current_phase()
	return str(p.get("name", RunState.current_phase_id))


func tick(delta: float) -> void:
	if swarm == null or player == null:
		return
	if RunState.phase != RunState.Phase.PLAYING and RunState.phase != RunState.Phase.BOSS:
		return

	_wave_elapsed += delta
	if _wave_elapsed >= _wave_duration:
		_advance_wave()

	_check_boss_cleared()
	_maybe_spawn_elite()
	_maybe_spawn_boss()

	_spawn_cd -= delta
	if _spawn_cd > 0.0:
		return
	_spawn_cd = _spawn_interval
	_spawn_fodder_burst()


func _apply_spawn_config() -> void:
	## Optional phases_config.spawn block — keeps MVP balance data-driven.
	var cfg: Dictionary = ConfigLoader.phases.get("spawn", {})
	_target_alive_base = int(cfg.get("target_alive_base", TARGET_ALIVE_BASE))
	_target_alive_per_wave = int(cfg.get("target_alive_per_wave", TARGET_ALIVE_PER_WAVE))
	_spawn_burst = int(cfg.get("spawn_burst", SPAWN_BURST))
	_spawn_interval = maxf(0.05, float(cfg.get("spawn_interval", SPAWN_INTERVAL)))
	_boss_fodder_cap = int(cfg.get("boss_fodder_cap", BOSS_FODDER_CAP))
	_wave_duration = maxf(0.05, float(cfg.get("wave_duration_sec", DEFAULT_WAVE_DURATION)))


func _advance_wave() -> void:
	_wave_elapsed = 0.0
	RunState.current_wave += 1
	_elite_spawned_for_wave = -1
	_sync_phase_for_wave()
	wave_changed.emit(RunState.current_wave, RunState.current_phase_id)


func _sync_phase_for_wave() -> void:
	if _phases.is_empty():
		return
	var wave := RunState.current_wave
	var matched := _phase_index
	for i in _phases.size():
		var p: Dictionary = _phases[i]
		var start := int(p.get("wave_start", 1))
		var end_v: Variant = p.get("wave_end", null)
		var in_range := wave >= start
		if end_v != null:
			in_range = in_range and wave <= int(end_v)
		if in_range:
			matched = i
			break
		# Past a finite phase — keep scanning; last open-ended phase wins later.
		if end_v == null and wave >= start:
			matched = i
	if matched != _phase_index:
		_apply_phase(matched, true)


func _apply_phase(index: int, emit_signal: bool) -> void:
	_phase_index = clampi(index, 0, maxi(0, _phases.size() - 1))
	if _phases.is_empty():
		return
	var p: Dictionary = _phases[_phase_index]
	RunState.current_phase_id = str(p.get("id", ""))
	# Leaving a boss encounter restores PLAYING unless victory already fired.
	if RunState.phase == RunState.Phase.BOSS and _active_boss_id.is_empty():
		RunState.phase = RunState.Phase.PLAYING
	if emit_signal:
		phase_changed.emit(RunState.current_phase_id, str(p.get("name", "")))


func _spawn_fodder_burst() -> void:
	var alive: int = swarm.alive_count()
	if alive >= MAX_ALIVE_HARD:
		return
	var want := _target_alive_base + (RunState.current_wave - 1) * _target_alive_per_wave
	want = mini(want, MAX_ALIVE_HARD)
	# Soften fodder during boss waves so the elite/boss stays readable.
	if not _active_boss_id.is_empty():
		want = mini(want, _boss_fodder_cap)
	if alive >= want:
		return
	var pool := _fodder_defs_for_current_phase()
	if pool.is_empty():
		return
	var to_spawn := mini(_spawn_burst, want - alive)
	for i in to_spawn:
		var def: Dictionary = pool[randi() % pool.size()]
		swarm.spawn_enemy(def, player.global_position, _viewport_size)


func _maybe_spawn_elite() -> void:
	if _elite_spawned_for_wave == RunState.current_wave:
		return
	var p := current_phase()
	if p.is_empty():
		return
	var elite_ids: Array = p.get("elite_ids", [])
	var spawned_any := false
	for eid in elite_ids:
		var id := str(eid)
		var def: Dictionary = _enemy_by_id.get(id, {})
		if def.is_empty():
			continue
		if not bool(def.get("mvp_playable", false)):
			continue
		# Elites appear on their catalog min_wave only (once per that wave).
		var min_wave := int(def.get("min_wave", RunState.current_wave))
		if RunState.current_wave != min_wave:
			continue
		if swarm.spawn_enemy(def, player.global_position, _viewport_size):
			spawned_any = true
	if spawned_any:
		_elite_spawned_for_wave = RunState.current_wave


func _maybe_spawn_boss() -> void:
	var p := current_phase()
	if p.is_empty():
		return
	var boss_id_v: Variant = p.get("boss_id", null)
	if boss_id_v == null:
		return
	var boss_id := str(boss_id_v)
	if boss_id.is_empty() or boss_id == "null":
		return
	if _bosses_spawned.get(boss_id, false):
		return
	var def: Dictionary = _enemy_by_id.get(boss_id, {})
	if def.is_empty() or not bool(def.get("mvp_playable", false)):
		return
	var min_wave := int(def.get("min_wave", 0))
	# Prefer the enemy's min_wave; also allow phase wave_end when it matches a boss beat.
	if RunState.current_wave < min_wave:
		return
	if not swarm.spawn_enemy(def, player.global_position, _viewport_size):
		return
	_bosses_spawned[boss_id] = true
	_active_boss_id = boss_id
	RunState.phase = RunState.Phase.BOSS
	boss_spawned.emit(boss_id)


func _check_boss_cleared() -> void:
	if _active_boss_id.is_empty() or swarm == null:
		return
	if swarm.has_method("alive_with_id") and swarm.alive_with_id(_active_boss_id) > 0:
		return
	var cleared_id := _active_boss_id
	_active_boss_id = ""
	if cleared_id == "madara":
		if not _victory_emitted:
			_victory_emitted = true
			RunState.phase = RunState.Phase.VICTORY
			victory.emit()
		return
	if RunState.phase == RunState.Phase.BOSS:
		RunState.phase = RunState.Phase.PLAYING


func _fodder_defs_for_current_phase() -> Array:
	var p := current_phase()
	var pool_ids: Array = []
	var using_fallback := false
	if not p.is_empty():
		pool_ids = p.get("enemy_pool", []).duplicate()
	# Schema note: raizes_arvore / madara_final may ship empty pools — reuse prior fodder.
	if pool_ids.is_empty():
		pool_ids = FALLBACK_FODDER_IDS.duplicate()
		using_fallback = true
	var out: Array = []
	for id in pool_ids:
		var def: Dictionary = _enemy_by_id.get(str(id), {})
		if def.is_empty():
			continue
		if not bool(def.get("mvp_playable", false)):
			continue
		if str(def.get("role", "")) != "fodder":
			continue
		if not using_fallback and RunState.current_wave < int(def.get("min_wave", 1)):
			continue
		out.append(def)
	if out.is_empty():
		# Last resort: any mvp fodder.
		for def in _enemy_by_id.values():
			if not (def is Dictionary):
				continue
			if not bool(def.get("mvp_playable", false)):
				continue
			if str(def.get("role", "")) != "fodder":
				continue
			out.append(def)
	return out


func _sorted_mvp_phases() -> Array:
	var raw: Array = ConfigLoader.mvp_phases()
	var list: Array = []
	for entry in raw:
		if entry is Dictionary:
			list.append(entry)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("order", 0)) < int(b.get("order", 0))
	)
	return list


func _build_enemy_index() -> Dictionary:
	var index: Dictionary = {}
	for entry in ConfigLoader.mvp_enemies():
		if entry is Dictionary and entry.has("id"):
			index[str(entry["id"])] = entry
	return index
