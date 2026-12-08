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
var _crown: Polygon2D
var _outline: Line2D
var _shadow: Polygon2D
var _radius: float = RADIUS


func _ready() -> void:
	_shadow = Polygon2D.new()
	_shadow.name = "Shadow"
	_shadow.polygon = PlaceholderLook.shadow_disc(RADIUS)
	_shadow.color = PlaceholderLook.SHADOW_COLOR
	_shadow.z_index = -2
	add_child(_shadow)
	_body = Polygon2D.new()
	_body.name = "Body"
	_set_body_shape(RADIUS, "fodder")
	_body.color = PlaceholderLook.FODDER_COLOR
	add_child(_body)
	_outline = Line2D.new()
	_outline.name = "Outline"
	_outline.width = 2.2
	_outline.default_color = PlaceholderLook.role_outline("fodder")
	_outline.closed = true
	_outline.points = PlaceholderLook.fodder_silhouette(RADIUS)
	_outline.z_index = -1
	add_child(_outline)
	_accent = Polygon2D.new()
	_accent.name = "Accent"
	_accent.visible = false
	add_child(_accent)
	_crown = Polygon2D.new()
	_crown.name = "Crown"
	_crown.visible = false
	add_child(_crown)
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
	if _shadow:
		_shadow.polygon = PlaceholderLook.shadow_disc(_radius)
	if _outline:
		_outline.default_color = PlaceholderLook.role_outline(role)
		_outline.width = 2.0 + (0.6 if role == "boss" else 0.0)
		_outline.points = PlaceholderLook.silhouette_for_role(role, _radius)
	if role == "boss":
		_accent.visible = true
		_accent.polygon = PlaceholderLook.boss_cape(_radius)
		_accent.color = PlaceholderLook.BOSS_ACCENT
		_accent.z_index = -1
		_crown.visible = true
		_crown.polygon = PlaceholderLook.boss_crown(_radius)
		_crown.color = PlaceholderLook.BOSS_CROWN
		_crown.z_index = 1
	elif role == "elite":
		_accent.visible = true
		_accent.polygon = PlaceholderLook.elite_crest(_radius)
		_accent.color = PlaceholderLook.ELITE_ACCENT
		_accent.z_index = -1
		_crown.visible = false
	else:
		_accent.visible = true
		_accent.polygon = PlaceholderLook.fodder_mask(_radius)
		_accent.color = PlaceholderLook.FODDER_ACCENT
		_accent.z_index = 1
		_crown.visible = false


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
