extends Node
## Especial bar: chakra charge → transform stub (canon only, arch C).

signal activated(transform_id: String, transform_name: String)
signal ended(transform_id: String)

const DEFAULT_DURATION := 4.0
const SAGE_DAMAGE_MULT := 1.55
const KURAMA_PULSE_RADIUS := 72.0
const KURAMA_PULSE_INTERVAL := 0.45
const KURAMA_PULSE_DAMAGE := 14.0

var player: Node2D
var swarm: Node
var damage_system: Node
var _active: bool = false
var _time_left: float = 0.0
var _transform: Dictionary = {}
var _kurama_timer: float = 0.0
var _visual: Polygon2D
var activations: int = 0


func setup(p_player: Node2D, p_swarm: Node, p_damage: Node) -> void:
	player = p_player
	swarm = p_swarm
	damage_system = p_damage
	_active = false
	_time_left = 0.0
	_transform.clear()
	activations = 0
	RunState.damage_multiplier = 1.0
	_ensure_visual()


func is_active() -> bool:
	return _active


func active_transform_id() -> String:
	return str(_transform.get("id", ""))


func try_activate() -> bool:
	if _active:
		return false
	# Keep PLAYING/BOSS as the run phase so WaveDirector/Swarm keep ticking;
	# transform is tracked via is_active() (arch SpecialActive stub).
	if RunState.phase != RunState.Phase.PLAYING and RunState.phase != RunState.Phase.BOSS:
		return false
	if RunState.special_charge < 1.0:
		return false
	var pool: Array = ConfigLoader.mvp_transformations(true)
	if pool.is_empty():
		push_warning("Special: no canon transformations available")
		return false
	var pick: Dictionary = pool[randi() % pool.size()]
	_transform = pick
	_active = true
	_time_left = DEFAULT_DURATION
	_kurama_timer = 0.15
	RunState.special_charge = 0.0
	_apply_stub_start()
	activations += 1
	activated.emit(str(pick.get("id", "")), str(pick.get("name", "")))
	return true


func tick(delta: float) -> void:
	if not _active:
		_sync_visual_idle()
		return
	_time_left -= delta
	_tick_stub(delta)
	_sync_visual_active()
	if _time_left <= 0.0:
		_end()


func force_charge(amount: float = 1.0) -> void:
	## Smoke / debug helper.
	RunState.special_charge = clampf(amount, 0.0, 1.0)


func force_end() -> void:
	## Smoke / debug: end transform immediately (LEVEL_UP pauses tick).
	if _active:
		_end()


func _apply_stub_start() -> void:
	var id := str(_transform.get("id", ""))
	match id:
		"modo_sabio":
			RunState.damage_multiplier = SAGE_DAMAGE_MULT
		"modo_kurama":
			RunState.damage_multiplier = 1.25
		_:
			# Generic canon stub: modest damage buff.
			RunState.damage_multiplier = 1.35


func _tick_stub(delta: float) -> void:
	var id := str(_transform.get("id", ""))
	if id != "modo_kurama":
		return
	if player == null or swarm == null or damage_system == null:
		return
	_kurama_timer -= delta
	if _kurama_timer > 0.0:
		return
	_kurama_timer = KURAMA_PULSE_INTERVAL
	var hits: Array = swarm.enemies_near(player.global_position, KURAMA_PULSE_RADIUS)
	for enemy in hits:
		damage_system.hit_enemy(enemy, KURAMA_PULSE_DAMAGE * RunState.damage_multiplier, player.global_position)


func _end() -> void:
	var ended_id := str(_transform.get("id", ""))
	_active = false
	_time_left = 0.0
	_transform.clear()
	RunState.damage_multiplier = 1.0
	_sync_visual_idle()
	ended.emit(ended_id)


func _ensure_visual() -> void:
	if player == null or not is_instance_valid(player):
		return
	if _visual != null and is_instance_valid(_visual):
		return
	_visual = Polygon2D.new()
	_visual.name = "SpecialAura"
	_visual.z_index = -1
	_visual.visible = false
	var pts := PackedVector2Array()
	for i in 18:
		var ang := TAU * float(i) / 18.0
		pts.append(Vector2(cos(ang), sin(ang)) * 28.0)
	_visual.polygon = pts
	_visual.color = Color(0.95, 0.75, 0.2, 0.28)
	player.add_child(_visual)


func _sync_visual_active() -> void:
	_ensure_visual()
	if _visual == null:
		return
	_visual.visible = true
	var breath := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.02)
	var id := str(_transform.get("id", ""))
	if id == "modo_kurama":
		_visual.color = Color(1.0, 0.45, 0.15, 0.22 * breath)
	else:
		_visual.color = Color(0.55, 0.95, 0.45, 0.25 * breath)


func _sync_visual_idle() -> void:
	if _visual != null and is_instance_valid(_visual):
		_visual.visible = false
