extends Node2D
## Thin enemy entity. Swarm owns pooling / AI; this holds state + visual.

const RADIUS := 10.0

var enemy_id: String = ""
var role: String = "fodder"
var max_hp: float = 20.0
var hp: float = 20.0
var move_speed: float = 70.0
var contact_damage: float = 6.0
## Thin copy of enemies_config attacks[] (filtered by Swarm / EnemyAttacks).
var attack_defs: Array = []
var alive: bool = false
var _body: Polygon2D
var _radius: float = RADIUS


func _ready() -> void:
	_body = Polygon2D.new()
	_set_body_shape(RADIUS)
	_body.color = Color(0.55, 0.82, 0.45, 1.0)
	add_child(_body)
	visible = false
	set_process(false)


func activate(
	p_id: String,
	pos: Vector2,
	p_hp: float,
	p_speed: float,
	p_damage: float,
	p_role: String = "fodder",
	p_attacks: Array = []
) -> void:
	enemy_id = p_id
	role = p_role
	global_position = pos
	max_hp = p_hp
	hp = p_hp
	move_speed = p_speed
	contact_damage = p_damage
	attack_defs = p_attacks.duplicate()
	alive = true
	visible = true
	modulate = Color.WHITE
	_apply_role_look()


func deactivate() -> void:
	alive = false
	visible = false
	hp = 0.0
	enemy_id = ""
	role = "fodder"
	attack_defs.clear()


func _apply_role_look() -> void:
	match role:
		"elite":
			_radius = RADIUS * 1.6
			_body.color = Color(0.95, 0.72, 0.28, 1.0)
		"boss":
			_radius = RADIUS * 2.4
			_body.color = Color(0.85, 0.35, 0.45, 1.0)
		_:
			_radius = RADIUS
			_body.color = Color(0.55, 0.82, 0.45, 1.0)
	_set_body_shape(_radius)


func _set_body_shape(r: float) -> void:
	if _body == null:
		return
	_body.polygon = PackedVector2Array([
		Vector2(-r, -r),
		Vector2(r, -r),
		Vector2(r, r),
		Vector2(-r, r),
	])


func take_damage(amount: float) -> bool:
	if not alive:
		return false
	hp -= amount
	modulate = Color(1.0, 0.7, 0.7, 1.0)
	if hp <= 0.0:
		deactivate()
		return true
	return false
