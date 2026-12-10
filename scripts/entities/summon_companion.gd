extends Node2D
## Pooled temporary ally (invocação). Thin entity; AutoCast owns hit logic.

const PlaceholderLook := preload("res://scripts/systems/placeholder_look.gd")

var active: bool = false
var damage: float = 0.0
var hit_radius: float = 18.0
var move_speed: float = 160.0
var lifetime: float = 0.0
var jutsu_id: String = ""
var slam_on_spawn: bool = false
var tick_interval: float = 0.22
var hit_ids: Dictionary = {}
var _tick_timer: float = 0.0
var _initial_life: float = 4.0
var _body: AnimatedSprite2D
var _visor: Polygon2D
var _outline: Line2D
var _poof: AnimatedSprite2D
var _tint: Color = Color(0.55, 0.72, 0.95, 0.72)
var _scale_mul: float = 1.0
var _facing: Vector2 = Vector2.RIGHT


func _ready() -> void:
	_body = PlaceholderLook.make_animated_body("Body", "clone", PlaceholderLook.PLAYER_SPRITE_RADIUS * 0.85)
	add_child(_body)
	_outline = Line2D.new()
	_outline.name = "Outline"
	_outline.width = 1.8
	_outline.closed = true
	_outline.default_color = Color(0.08, 0.15, 0.28, 0.7)
	add_child(_outline)
	_visor = Polygon2D.new()
	_visor.name = "Visor"
	add_child(_visor)
	_poof = AnimatedSprite2D.new()
	_poof.name = "SummonPoof"
	_poof.sprite_frames = PlaceholderLook.build_fx_frames("summon_poof")
	_poof.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_poof.centered = true
	_poof.z_index = 2
	_poof.visible = false
	add_child(_poof)
	_rebuild_visual()
	visible = false
	set_process(false)


func activate(
	at: Vector2,
	p_damage: float,
	life: float,
	p_jutsu_id: String,
	p_hit_radius: float = 18.0,
	p_speed: float = 160.0,
	p_slam: bool = false,
	p_tint: Color = Color(0.55, 0.72, 0.95, 0.72),
	p_scale: float = 1.0
) -> void:
	global_position = at
	damage = p_damage
	lifetime = life
	_initial_life = maxf(life, 0.001)
	jutsu_id = p_jutsu_id
	hit_radius = maxf(p_hit_radius, 4.0)
	move_speed = maxf(p_speed, 0.0)
	slam_on_spawn = p_slam
	_tint = p_tint
	_scale_mul = maxf(p_scale, 0.4)
	tick_interval = 0.22
	_tick_timer = 0.0  # first contact tick via AutoCast on spawn
	hit_ids.clear()
	_rebuild_visual()
	active = true
	visible = true
	_play_poof()


func deactivate() -> void:
	active = false
	visible = false
	hit_ids.clear()
	slam_on_spawn = false
	if _poof:
		_poof.visible = false


func tick(delta: float, toward: Vector2) -> bool:
	if not active:
		return false
	lifetime -= delta
	if lifetime <= 0.0:
		deactivate()
		return false
	var moving := toward != Vector2.ZERO and move_speed > 0.0
	if moving:
		var step := toward.normalized() * move_speed * delta
		global_position += step
		_facing = toward.normalized()
		PlaceholderLook.sync_flip_h(_body, _facing)
		PlaceholderLook.play_anim(_body, &"walk", &"idle")
	else:
		PlaceholderLook.play_anim(_body, &"idle", &"idle")
	_tick_timer -= delta
	var fade := clampf(lifetime / _initial_life, 0.25, 1.0)
	_body.modulate = Color(_tint.r, _tint.g, _tint.b, 0.35 + 0.45 * fade)
	_visor.color = Color(0.95, 0.98, 1.0, 0.0)
	if _outline:
		_outline.default_color.a = 0.25 + 0.35 * fade
	return true


func should_apply_tick() -> bool:
	if _tick_timer <= 0.0:
		_tick_timer = tick_interval
		return true
	return false


func already_hit(enemy: Object) -> bool:
	return hit_ids.has(enemy.get_instance_id())


func mark_hit(enemy: Object) -> void:
	hit_ids[enemy.get_instance_id()] = true


func clear_hits() -> void:
	hit_ids.clear()


func _play_poof() -> void:
	if _poof == null or _poof.sprite_frames == null:
		return
	if not _poof.sprite_frames.has_animation(&"play"):
		return
	_poof.visible = true
	_poof.scale = Vector2(_scale_mul, _scale_mul)
	_poof.play(&"play")
	_poof.animation_finished.connect(func() -> void:
		if is_instance_valid(_poof):
			_poof.visible = false
	, CONNECT_ONE_SHOT)


func _rebuild_visual() -> void:
	var r := 11.0 * _scale_mul
	var frames := PlaceholderLook.build_sprite_frames("clone")
	var size := PlaceholderLook.frame_size_for_art("clone")
	PlaceholderLook.apply_animated_sprite(
		_body, frames, size, PlaceholderLook.PLAYER_SPRITE_RADIUS * 0.85 * _scale_mul, &"idle"
	)
	_body.modulate = _tint
	if _outline:
		_outline.points = PlaceholderLook.player_silhouette(r)
		_outline.default_color = Color(_tint.r * 0.2, _tint.g * 0.25, _tint.b * 0.35, 0.55)
	_visor.polygon = PlaceholderLook.player_visor(r)
	_visor.color = Color(0.95, 0.98, 1.0, 0.0)
