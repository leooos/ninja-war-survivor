extends Node2D
## Thin enemy entity. Swarm owns pooling / AI; MVP role sprites (fodder/elite/boss).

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
var _body: Sprite2D
var _accent: Polygon2D
var _crown: Polygon2D
var _outline: Line2D
var _shadow: Polygon2D
var _radius: float = RADIUS
var _facing: Vector2 = Vector2.RIGHT


func _ready() -> void:
	_shadow = Polygon2D.new()
	_shadow.name = "Shadow"
	_shadow.polygon = PlaceholderLook.shadow_disc(RADIUS)
	_shadow.color = PlaceholderLook.SHADOW_COLOR
	_shadow.z_index = -2
	add_child(_shadow)
	_body = Sprite2D.new()
	_body.name = "Body"
	_apply_sprite_for_role("fodder")
	add_child(_body)
	_outline = Line2D.new()
	_outline.name = "Outline"
	_outline.width = 2.0
	_outline.default_color = Color(PlaceholderLook.role_outline("fodder"), 0.3)
	_outline.closed = true
	_outline.points = PlaceholderLook.fodder_silhouette(RADIUS * 1.1)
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


func set_move_facing(dir: Vector2) -> void:
	## Optional facing sync from Swarm chase direction.
	if dir.length_squared() < 0.0001:
		return
	_facing = dir.normalized()
	var ang := _facing.angle() + PI * 0.5
	if _body:
		_body.rotation = ang
	if _outline:
		_outline.rotation = ang


func _apply_role_look() -> void:
	_radius = RADIUS * PlaceholderLook.role_scale(role)
	_apply_sprite_for_role(role)
	if _shadow:
		_shadow.polygon = PlaceholderLook.shadow_disc(_radius)
	if _outline:
		_outline.default_color = Color(PlaceholderLook.role_outline(role), 0.28)
		_outline.width = 1.8 + (0.6 if role == "boss" else 0.0)
		_outline.points = PlaceholderLook.silhouette_for_role(role, _radius * 1.05)
	# Accent/crown polygons kept as optional markers; baked into sprites so hidden.
	_accent.visible = false
	_crown.visible = false


func _apply_sprite_for_role(p_role: String) -> void:
	if _body == null:
		return
	var tex := PlaceholderLook.enemy_texture(p_role)
	var display_r := PlaceholderLook.role_sprite_radius(p_role)
	if tex != null:
		PlaceholderLook.apply_sprite(_body, tex, display_r)
		_body.modulate = Color.WHITE
	else:
		_body.texture = null
		_body.modulate = PlaceholderLook.role_color(p_role)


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
