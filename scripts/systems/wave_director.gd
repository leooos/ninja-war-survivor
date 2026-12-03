extends Node
## Spawns fodder waves via Swarm from enemies_config (MVP playable only).

const TARGET_ALIVE := 120
const SPAWN_BURST := 8
const SPAWN_INTERVAL := 0.55
const MAX_ALIVE_HARD := 200

var swarm: Node
var player: Node2D
var _elapsed: float = 0.0
var _spawn_cd: float = 0.0
var _fodder: Dictionary = {}
var _viewport_size: Vector2 = Vector2(1280, 720)


func setup(p_swarm: Node, p_player: Node2D) -> void:
	swarm = p_swarm
	player = p_player
	_fodder = _pick_fodder()
	var phases := ConfigLoader.mvp_phases()
	if not phases.is_empty():
		RunState.current_phase_id = str(phases[0].get("id", "campo_batalha"))
	else:
		RunState.current_phase_id = "spike_arena"
	RunState.current_wave = 1
	_spawn_cd = 0.2


func set_viewport_size(size: Vector2) -> void:
	_viewport_size = size


func tick(delta: float) -> void:
	if swarm == null or player == null or RunState.phase != RunState.Phase.PLAYING:
		return
	_elapsed += delta
	_spawn_cd -= delta
	# Escalate pressure slowly.
	if _elapsed > 20.0 and RunState.current_wave < 2:
		RunState.current_wave = 2
	if _elapsed > 45.0 and RunState.current_wave < 3:
		RunState.current_wave = 3
	if _spawn_cd > 0.0:
		return
	_spawn_cd = SPAWN_INTERVAL
	var alive: int = swarm.alive_count()
	if alive >= MAX_ALIVE_HARD:
		return
	var want := TARGET_ALIVE + (RunState.current_wave - 1) * 25
	want = mini(want, MAX_ALIVE_HARD)
	if alive >= want:
		return
	var to_spawn := mini(SPAWN_BURST, want - alive)
	for i in to_spawn:
		swarm.spawn_enemy(_fodder, player.global_position, _viewport_size)


func _pick_fodder() -> Dictionary:
	for e in ConfigLoader.mvp_enemies():
		if str(e.get("role", "")) == "fodder":
			return e
	var list := ConfigLoader.mvp_enemies()
	if not list.is_empty():
		return list[0]
	return {"id": "zetsu_branco", "hp": "baixo", "role": "fodder"}
