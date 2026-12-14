extends Node
## Especial bar: chakra charge → transform stub (canon only, arch C).
## Visuals: player cast pose + pack aura_ring (modulated); Kurama pulses spawn heal_pulse FX.
## Dedicated costume/transform SpriteFrames are missing from the pack — see sprite-pack-readme.

signal activated(transform_id: String, transform_name: String)
signal ended(transform_id: String)

const DEFAULT_DURATION := 4.0
const SAGE_DAMAGE_MULT := 1.55
const KURAMA_PULSE_RADIUS := 72.0
const KURAMA_PULSE_INTERVAL := 0.45
const KURAMA_PULSE_DAMAGE := 14.0
const AURA_BASE_RADIUS := 48.0

const PlaceholderLook := preload("res://scripts/systems/placeholder_look.gd")

var player: Node2D
var swarm: Node
var damage_system: Node
var _active: bool = false
var _time_left: float = 0.0
var _transform: Dictionary = {}
var _kurama_timer: float = 0.0
var _aura: AnimatedSprite2D
var _pulse_fx_frames: SpriteFrames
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
	_play_activate_fx()
	_sync_visual_active()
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


func _play_activate_fx() -> void:
	## Cast pose + brief heal_pulse bloom; aura_ring loops for the duration.
	if player != null and player.has_method("notify_cast"):
		player.notify_cast(0.45)
	_spawn_pulse_fx(Color(1, 1, 1, 1), 1.15)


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
	_spawn_pulse_fx(Color(1.0, 0.55, 0.2, 1.0), KURAMA_PULSE_RADIUS / 48.0)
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
	if _aura != null and is_instance_valid(_aura):
		return
	_aura = AnimatedSprite2D.new()
	_aura.name = "SpecialAura"
	_aura.z_index = -1
	_aura.centered = true
	_aura.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_aura.sprite_frames = PlaceholderLook.build_fx_frames("aura_ring")
	_aura.visible = false
	player.add_child(_aura)
	if _aura.sprite_frames and _aura.sprite_frames.has_animation(&"play"):
		_aura.play(&"play")
		_aura.pause()


func _sync_visual_active() -> void:
	_ensure_visual()
	if _aura == null:
		return
	_aura.visible = true
	var breath := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.02)
	var id := str(_transform.get("id", ""))
	var scale_r := AURA_BASE_RADIUS
	if id == "modo_kurama":
		_aura.modulate = Color(1.0, 0.45, 0.12, 0.78 * breath)
		scale_r = KURAMA_PULSE_RADIUS * 0.85
	else:
		# modo_sabio (and generic): sage green ring.
		_aura.modulate = Color(0.45, 0.95, 0.4, 0.82 * breath)
		scale_r = AURA_BASE_RADIUS
	# aura_ring sheet is 96×96 ground ellipse.
	var s := (scale_r * 2.0) / 96.0
	_aura.scale = Vector2(s, s)
	if _aura.sprite_frames and _aura.sprite_frames.has_animation(&"play"):
		if not _aura.is_playing():
			_aura.play(&"play")


func _sync_visual_idle() -> void:
	if _aura != null and is_instance_valid(_aura):
		_aura.visible = false
		_aura.pause()


func _spawn_pulse_fx(modulate: Color, scale_mul: float) -> void:
	## Reuses heal_pulse sheet as a visible Kurama/activate bloom (no dedicated transform FX).
	if player == null or not is_instance_valid(player):
		return
	if _pulse_fx_frames == null:
		_pulse_fx_frames = PlaceholderLook.build_fx_frames("heal_pulse")
	if _pulse_fx_frames == null or not _pulse_fx_frames.has_animation(&"play"):
		return
	var parent: Node = player.get_parent()
	if parent == null:
		return
	var fx := AnimatedSprite2D.new()
	fx.sprite_frames = _pulse_fx_frames
	fx.centered = true
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.z_index = 8
	fx.modulate = modulate
	fx.scale = Vector2(scale_mul, scale_mul)
	parent.add_child(fx)
	fx.global_position = player.global_position
	fx.play(&"play")
	fx.animation_finished.connect(func() -> void:
		if is_instance_valid(fx):
			fx.queue_free()
	, CONNECT_ONE_SHOT)
