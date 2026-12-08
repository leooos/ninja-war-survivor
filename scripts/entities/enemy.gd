extends Node2D
## Thin enemy entity. Swarm owns pooling / AI; this holds state + placeholder silhouette.

const PlaceholderLook := preload("res://scripts/systems/placeholder_look.gd")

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
var _accent: Polygon2D
var _radius: float = RADIUS


func _ready() -> void:
	_body = Polygon2D.new()
	_body.name = "Body"
	_set_body_shape(RADIUS, "fodder")
	_body.color = PlaceholderLook.FODDER_COLOR
	add_child(_body)
	_accent = Polygon2D.new()
	_accent.name = "Accent"
	_accent.visible = false
	add_child(_accent)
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
	_radius = RADIUS * PlaceholderLook.role_scale(role)
	_body.color = PlaceholderLook.role_color(role)
	_set_body_shape(_radius, role)
	if role == "boss":
		_accent.visible = true
		_accent.polygon = PlaceholderLook.boss_cape(_radius)
		_accent.color = PlaceholderLook.BOSS_ACCENT
		_accent.z_index = -1
	elif role == "elite":
		_accent.visible = true
		# Small shoulder flare — keeps elite readable vs fodder without new art.
		var r := _radius
		_accent.polygon = PackedVector2Array([
			Vector2(-r * 0.85, -r * 0.15),
			Vector2(r * 0.85, -r * 0.15),
			Vector2(r * 0.55, r * 0.35),
			Vector2(-r * 0.55, r * 0.35),
		])
		_accent.color = Color(0.75, 0.42, 0.1, 0.85)
		_accent.z_index = -1
	else:
		_accent.visible = false


func _set_body_shape(r: float, p_role: String) -> void:
	if _body == null:
		return
	_body.polygon = PlaceholderLook.silhouette_for_role(p_role, r)


func take_damage(amount: float) -> bool:
	if not alive:
		return false
	hp -= amount
	modulate = Color(1.0, 0.7, 0.7, 1.0)
	if hp <= 0.0:
		deactivate()
		return true
	return false


func apply_knockback(offset: Vector2) -> void:
	## Instant displacement (barreira / projétil grande). Swarm rehashes next tick.
	if not alive or offset == Vector2.ZERO:
		return
	global_position += offset
