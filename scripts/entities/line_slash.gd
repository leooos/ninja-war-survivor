extends Node2D
## Pooled line slash (e.g. Fuuton: Shinkuuha). Thin entity; AutoCast owns hit logic.

var active: bool = false
var damage: float = 0.0
var length: float = 220.0
var half_width: float = 16.0
var direction: Vector2 = Vector2.RIGHT
var lifetime: float = 0.0
var jutsu_id: String = ""
var hit_ids: Dictionary = {}
var _body: Polygon2D
var _core: Polygon2D
var _initial_life: float = 0.2


func _ready() -> void:
	_body = Polygon2D.new()
	_body.color = Color(0.55, 0.95, 0.7, 0.35)
	add_child(_body)
	_core = Polygon2D.new()
	_core.color = Color(0.85, 1.0, 0.95, 0.8)
	add_child(_core)
	_rebuild_visual()
	visible = false
	set_process(false)


func fire(
	from: Vector2,
	dir: Vector2,
	p_damage: float,
	p_length: float,
	p_half_width: float,
	life: float,
	p_jutsu_id: String
) -> void:
	global_position = from
	direction = dir.normalized() if dir != Vector2.ZERO else Vector2.RIGHT
	damage = p_damage
	length = maxf(p_length, 1.0)
	half_width = maxf(p_half_width, 1.0)
	lifetime = life
	_initial_life = maxf(life, 0.001)
	jutsu_id = p_jutsu_id
	hit_ids.clear()
	rotation = direction.angle()
	_rebuild_visual()
	active = true
	visible = true


func deactivate() -> void:
	active = false
	visible = false
	hit_ids.clear()


func tick(delta: float) -> bool:
	if not active:
		return false
	lifetime -= delta
	if lifetime <= 0.0:
		deactivate()
		return false
	var fade := clampf(lifetime / _initial_life, 0.12, 1.0)
	_body.color = Color(0.45, 0.9, 0.65, 0.15 + 0.3 * fade)
	_core.color = Color(0.85, 1.0, 0.95, 0.35 + 0.5 * fade)
	return true


func already_hit(enemy: Object) -> bool:
	return hit_ids.has(enemy.get_instance_id())


func mark_hit(enemy: Object) -> void:
	hit_ids[enemy.get_instance_id()] = true


func _rebuild_visual() -> void:
	# Local +X is along the slash; half_width is lateral extent.
	var hw := half_width
	var tip := length
	_body.polygon = PackedVector2Array([
		Vector2(0.0, -hw),
		Vector2(tip, -hw * 0.55),
		Vector2(tip, hw * 0.55),
		Vector2(0.0, hw),
	])
	_core.polygon = PackedVector2Array([
		Vector2(0.0, -hw * 0.28),
		Vector2(tip, -hw * 0.12),
		Vector2(tip, hw * 0.12),
		Vector2(0.0, hw * 0.28),
	])
