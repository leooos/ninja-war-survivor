extends Node2D
## Pooled projectile / piercing hitbox spawned by AutoCast.

const RADIUS := 6.0

var active: bool = false
var velocity: Vector2 = Vector2.ZERO
var damage: float = 0.0
var lifetime: float = 0.0
var pierce: bool = false
var jutsu_id: String = ""
var hit_ids: Dictionary = {}
var _body: Polygon2D
var _orbit_mode: bool = false
var _orbit_center: Node2D
var _orbit_angle: float = 0.0
var _orbit_radius: float = 48.0
var _orbit_speed: float = 6.0


func _ready() -> void:
	_body = Polygon2D.new()
	_body.polygon = PackedVector2Array([
		Vector2(0, -RADIUS),
		Vector2(RADIUS, 0),
		Vector2(0, RADIUS),
		Vector2(-RADIUS, 0),
	])
	_body.color = Color(0.95, 0.85, 0.25, 1.0)
	add_child(_body)
	visible = false
	set_process(false)


func fire(from: Vector2, direction: Vector2, p_damage: float, speed: float, life: float, p_jutsu_id: String, p_pierce: bool = false) -> void:
	_orbit_mode = false
	_orbit_center = null
	global_position = from
	velocity = direction.normalized() * speed
	damage = p_damage
	lifetime = life
	pierce = p_pierce
	jutsu_id = p_jutsu_id
	hit_ids.clear()
	active = true
	visible = true
	rotation = velocity.angle()
	_body.color = Color(0.95, 0.85, 0.25, 1.0) if not p_pierce else Color(0.7, 0.9, 1.0, 1.0)


func fire_orbit(center: Node2D, p_damage: float, life: float, p_jutsu_id: String, radius: float = 52.0) -> void:
	_orbit_mode = true
	_orbit_center = center
	_orbit_radius = radius
	_orbit_angle = randf() * TAU
	damage = p_damage
	lifetime = life
	pierce = true
	jutsu_id = p_jutsu_id
	hit_ids.clear()
	active = true
	visible = true
	velocity = Vector2.ZERO
	_body.color = Color(0.55, 0.85, 1.0, 1.0)
	if center:
		global_position = center.global_position + Vector2.RIGHT.rotated(_orbit_angle) * _orbit_radius


func deactivate() -> void:
	active = false
	visible = false
	_orbit_mode = false
	_orbit_center = null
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
	else:
		global_position += velocity * delta
	return true


func already_hit(enemy: Object) -> bool:
	return hit_ids.has(enemy.get_instance_id())


func mark_hit(enemy: Object) -> void:
	hit_ids[enemy.get_instance_id()] = true
