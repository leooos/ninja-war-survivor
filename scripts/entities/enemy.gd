extends Node2D
## Thin enemy entity. Swarm owns pooling / AI; this holds state + visual.

const RADIUS := 10.0

var enemy_id: String = ""
var max_hp: float = 20.0
var hp: float = 20.0
var move_speed: float = 70.0
var contact_damage: float = 6.0
var alive: bool = false
var _body: Polygon2D


func _ready() -> void:
	_body = Polygon2D.new()
	_body.polygon = PackedVector2Array([
		Vector2(-RADIUS, -RADIUS),
		Vector2(RADIUS, -RADIUS),
		Vector2(RADIUS, RADIUS),
		Vector2(-RADIUS, RADIUS),
	])
	_body.color = Color(0.55, 0.82, 0.45, 1.0)
	add_child(_body)
	visible = false
	set_process(false)


func activate(p_id: String, pos: Vector2, p_hp: float, p_speed: float, p_damage: float) -> void:
	enemy_id = p_id
	global_position = pos
	max_hp = p_hp
	hp = p_hp
	move_speed = p_speed
	contact_damage = p_damage
	alive = true
	visible = true
	modulate = Color.WHITE


func deactivate() -> void:
	alive = false
	visible = false
	hp = 0.0
	enemy_id = ""


func take_damage(amount: float) -> bool:
	if not alive:
		return false
	hp -= amount
	modulate = Color(1.0, 0.7, 0.7, 1.0)
	if hp <= 0.0:
		deactivate()
		return true
	return false
