extends Node
## Hit resolution, player contact, death → chakra pickup, XP / level-up signal.

const PlaceholderLook := preload("res://scripts/systems/placeholder_look.gd")

signal level_up(new_level: int)
signal player_defeated
signal chakra_gained(total_xp: float, level: int)

## Defaults — overridden by jutsus_config.progression when present.
const XP_PER_LEVEL_BASE := 10.0
const XP_PER_LEVEL_GROWTH := 3.5
const XP_PER_KILL := 1.25

var player: Node2D
var swarm: Node
var audio_bus: Node
var _xp_to_next: float = XP_PER_LEVEL_BASE
var _xp_per_kill: float = XP_PER_KILL
var _xp_level_base: float = XP_PER_LEVEL_BASE
var _xp_level_growth: float = XP_PER_LEVEL_GROWTH
var _hit_fx_frames: SpriteFrames


func setup(p_player: Node2D, p_swarm: Node) -> void:
	player = p_player
	swarm = p_swarm
	_apply_progression_config()
	_xp_to_next = _xp_needed_for(RunState.level)


func set_audio_bus(bus: Node) -> void:
	audio_bus = bus


func _apply_progression_config() -> void:
	var cfg: Dictionary = ConfigLoader.jutsus.get("progression", {})
	_xp_per_kill = float(cfg.get("xp_per_kill", XP_PER_KILL))
	_xp_level_base = float(cfg.get("xp_per_level_base", XP_PER_LEVEL_BASE))
	_xp_level_growth = float(cfg.get("xp_per_level_growth", XP_PER_LEVEL_GROWTH))


func apply_player_contact(amount: float) -> void:
	if player and player.has_method("apply_contact_damage"):
		player.apply_contact_damage(amount)


func apply_attack_damage(amount: float) -> void:
	## Enemy pattern attacks (R/C). Honors dash i-frames; separate from contact CD.
	if player and player.has_method("apply_attack_damage"):
		player.apply_attack_damage(amount)
	elif player and player.has_method("apply_contact_damage"):
		player.apply_contact_damage(amount)


func hit_enemy(enemy: Node2D, amount: float, from_pos: Vector2 = Vector2.ZERO) -> bool:
	if enemy == null or not enemy.alive:
		return false
	_spawn_hit_spark(enemy.global_position)
	var killed: bool = enemy.take_damage(amount)
	if audio_bus and audio_bus.has_method("play_hit_enemy"):
		audio_bus.play_hit_enemy(killed)
	if killed:
		var drop_pos: Vector2 = enemy.global_position if from_pos == Vector2.ZERO else enemy.global_position
		swarm.notify_enemy_killed(enemy)
		swarm.spawn_pickup(drop_pos, _xp_per_kill)
	return killed


func _spawn_hit_spark(at: Vector2) -> void:
	## Cheap one-shot FX; fails soft if pack frames are missing.
	if _hit_fx_frames == null:
		_hit_fx_frames = PlaceholderLook.build_fx_frames("hit_spark")
	if _hit_fx_frames == null or not _hit_fx_frames.has_animation(&"play"):
		return
	var parent: Node = player.get_parent() if player != null else null
	if parent == null:
		parent = get_parent()
	if parent == null:
		return
	var fx := AnimatedSprite2D.new()
	fx.sprite_frames = _hit_fx_frames
	fx.centered = true
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.z_index = 12
	parent.add_child(fx)
	fx.global_position = at
	fx.play(&"play")
	fx.animation_finished.connect(func() -> void:
		if is_instance_valid(fx):
			fx.queue_free()
	, CONNECT_ONE_SHOT)


func on_chakra_collected(amount: float) -> void:
	RunState.chakra_xp += amount
	RunState.special_charge = minf(1.0, RunState.special_charge + amount * 0.02)
	if audio_bus and audio_bus.has_method("play_pickup"):
		audio_bus.play_pickup()
	chakra_gained.emit(RunState.chakra_xp, RunState.level)
	while RunState.chakra_xp >= _xp_to_next:
		RunState.chakra_xp -= _xp_to_next
		RunState.level += 1
		_xp_to_next = _xp_needed_for(RunState.level)
		# Choice UI is owned by RunController / LevelUp — no auto-bump.
		level_up.emit(RunState.level)


func xp_progress() -> float:
	if _xp_to_next <= 0.0:
		return 1.0
	return clampf(RunState.chakra_xp / _xp_to_next, 0.0, 1.0)


func notify_player_died() -> void:
	RunState.phase = RunState.Phase.DEFEAT
	player_defeated.emit()


func _xp_needed_for(level: int) -> float:
	return _xp_level_base + float(maxi(0, level - 1)) * _xp_level_growth
