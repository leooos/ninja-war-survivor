extends Node2D
## Pooled projectile / piercing hitbox spawned by AutoCast.

const RADIUS := 6.0

var active: bool = false
var velocity: Vector2 = Vector2.ZERO
var damage: float = 0.0
var lifetime: float = 0.0
var pierce: bool = false
var jutsu_id: String = ""
var hit_radius: float = RADIUS * 2.2
var knockback: float = 0.0
var explode_on_hit: bool = false
var hit_ids: Dictionary = {}
var _body: Polygon2D
var _orbit_mode: bool = false
var _seek_mode: bool = false
var _orbit_center: Node2D
var _seek_target: Node2D
var _orbit_angle: float = 0.0
var _orbit_radius: float = 48.0
var _orbit_speed: float = 6.0
var _seek_speed: float = 380.0
var _visual_scale: float = 1.0


func _ready() -> void:
	_body = Polygon2D.new()
	_set_diamond(RADIUS)
	_body.color = Color(0.95, 0.85, 0.25, 1.0)
	add_child(_body)
	visible = false
	set_process(false)


func fire(
	from: Vector2,
	direction: Vector2,
	p_damage: float,
	speed: float,
	life: float,
	p_jutsu_id: String,
	p_pierce: bool = false,
	p_hit_radius: float = -1.0,
	p_knockback: float = 0.0,
	p_scale: float = 1.0
) -> void:
	_orbit_mode = false
	_seek_mode = false
	_orbit_center = null
	_seek_target = null
	explode_on_hit = false
	global_position = from
	velocity = direction.normalized() * speed
	damage = p_damage
	lifetime = life
	pierce = p_pierce
	jutsu_id = p_jutsu_id
	knockback = p_knockback
	_visual_scale = maxf(p_scale, 0.5)
	hit_radius = p_hit_radius if p_hit_radius > 0.0 else RADIUS * 2.2 * _visual_scale
	hit_ids.clear()
	active = true
	visible = true
	rotation = velocity.angle()
	_set_diamond(RADIUS * _visual_scale)
	if _visual_scale > 1.35:
		_body.color = Color(0.35, 0.7, 1.0, 0.95)
	elif p_pierce:
		_body.color = Color(0.7, 0.9, 1.0, 1.0)
	else:
		_body.color = Color(0.95, 0.85, 0.25, 1.0)


func fire_orbit(center: Node2D, p_damage: float, life: float, p_jutsu_id: String, radius: float = 52.0) -> void:
	_orbit_mode = true
	_seek_mode = false
	_orbit_center = center
	_seek_target = null
	explode_on_hit = false
	_orbit_radius = radius
	_orbit_angle = randf() * TAU
	damage = p_damage
	lifetime = life
	pierce = true
	jutsu_id = p_jutsu_id
	knockback = 0.0
	_visual_scale = 1.0
	hit_radius = RADIUS * 2.4
	hit_ids.clear()
	active = true
	visible = true
	velocity = Vector2.ZERO
	_set_diamond(RADIUS)
	_body.color = Color(0.55, 0.85, 1.0, 1.0)
	if center:
		global_position = center.global_position + Vector2.RIGHT.rotated(_orbit_angle) * _orbit_radius


func fire_seek(
	from: Vector2,
	target: Node2D,
	p_damage: float,
	speed: float,
	life: float,
	p_jutsu_id: String,
	p_hit_radius: float = 22.0,
	p_explode: bool = true
) -> void:
	## Orbital/impacto: seek nearest foe then impact (optional AOE via AutoCast).
	_orbit_mode = false
	_seek_mode = true
	_orbit_center = null
	_seek_target = target
	explode_on_hit = p_explode
	global_position = from
	_seek_speed = speed
	damage = p_damage
	lifetime = life
	pierce = false
	jutsu_id = p_jutsu_id
	knockback = 0.0
	_visual_scale = 1.6
	hit_radius = p_hit_radius
	hit_ids.clear()
	active = true
	visible = true
	velocity = Vector2.ZERO
	_set_diamond(RADIUS * _visual_scale)
	_body.color = Color(0.55, 0.95, 0.85, 1.0)
	if is_instance_valid(target):
		var dir := target.global_position - from
		if dir != Vector2.ZERO:
			rotation = dir.angle()


func deactivate() -> void:
	active = false
	visible = false
	_orbit_mode = false
	_seek_mode = false
	_orbit_center = null
	_seek_target = null
	explode_on_hit = false
	hit_ids.clear()


func tick(delta: float) -> bool:
	if not active:
		return false
	lifetime -= delta
	if lifetime <= 0.0:
		deactivate()
		return false
	if _orbit_mode and is_instance_valid(_orbit_center):
		_orbit_angle += _orbit_speed * delta
		global_position = _orbit_center.global_position + Vector2.RIGHT.rotated(_orbit_angle) * _orbit_radius
		rotation = _orbit_angle + PI * 0.5
	elif _seek_mode:
		var seek_alive := is_instance_valid(_seek_target)
		if seek_alive and _seek_target.get("alive") != null:
			seek_alive = bool(_seek_target.alive)
		if seek_alive:
			var to_t: Vector2 = _seek_target.global_position - global_position
			if to_t != Vector2.ZERO:
				velocity = to_t.normalized() * _seek_speed
				rotation = velocity.angle()
		global_position += velocity * delta
	else:
		global_position += velocity * delta
	return true


func set_tint(color: Color) -> void:
	if _body:
		_body.color = color


func already_hit(enemy: Object) -> bool:
	return hit_ids.has(enemy.get_instance_id())


func mark_hit(enemy: Object) -> void:
	hit_ids[enemy.get_instance_id()] = true


func _set_diamond(r: float) -> void:
	_body.polygon = PackedVector2Array([
		Vector2(0, -r),
		Vector2(r, 0),
		Vector2(0, r),
		Vector2(-r, 0),
	])
