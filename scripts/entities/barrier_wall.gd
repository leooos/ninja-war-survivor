extends Node2D
## Pooled earth wall (barreira). Thin entity; AutoCast owns hit / push logic.

const PlaceholderLook := preload("res://scripts/systems/placeholder_look.gd")

var active: bool = false
var damage: float = 0.0
var length: float = 140.0
var half_thickness: float = 18.0
var direction: Vector2 = Vector2.RIGHT
var lifetime: float = 0.0
var jutsu_id: String = ""
var tick_interval: float = 0.28
var hit_ids: Dictionary = {}
var _tick_timer: float = 0.0
var _body: Polygon2D
var _rim: Polygon2D
var _sprite: Sprite2D
var _initial_life: float = 2.0


func _ready() -> void:
	_body = Polygon2D.new()
	_body.color = Color(0.55, 0.4, 0.22, 0.72)
	add_child(_body)
	_rim = Polygon2D.new()
	_rim.color = Color(0.72, 0.55, 0.28, 0.9)
	add_child(_rim)
	_sprite = Sprite2D.new()
	_sprite.name = "BarrierSprite"
	var tex := PlaceholderLook.load_texture(PlaceholderLook.TEX_FX_BARRIER)
	if tex != null:
		_sprite.texture = tex
		_sprite.centered = true
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.z_index = 1
	add_child(_sprite)
	_rebuild_visual()
	visible = false
	set_process(false)


func fire(
	from: Vector2,
	dir: Vector2,
	p_damage: float,
	p_length: float,
	p_half_thickness: float,
	life: float,
	p_jutsu_id: String
) -> void:
	direction = dir.normalized() if dir != Vector2.ZERO else Vector2.RIGHT
	global_position = from
	damage = p_damage
	length = maxf(p_length, 1.0)
	half_thickness = maxf(p_half_thickness, 1.0)
	lifetime = life
	_initial_life = maxf(life, 0.001)
	jutsu_id = p_jutsu_id
	tick_interval = 0.28
	_tick_timer = 0.0  # first tick on spawn via AutoCast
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
	_tick_timer -= delta
	var fade := clampf(lifetime / _initial_life, 0.2, 1.0)
	_body.color = Color(0.5, 0.36, 0.18, 0.35 + 0.4 * fade)
	_rim.color = Color(0.7, 0.52, 0.26, 0.45 + 0.45 * fade)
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


func midpoint() -> Vector2:
	return global_position + direction * (length * 0.5)


func query_radius() -> float:
	return length * 0.5 + half_thickness + 8.0


func contains_point(world_pos: Vector2) -> bool:
	var local := (world_pos - global_position).rotated(-direction.angle())
	if local.x < -4.0 or local.x > length:
		return false
	return absf(local.y) <= half_thickness


func _rebuild_visual() -> void:
	var hw := half_thickness
	var tip := length
	_body.polygon = PackedVector2Array([
		Vector2(0.0, -hw),
		Vector2(tip, -hw),
		Vector2(tip, hw),
		Vector2(0.0, hw),
	])
	_rim.polygon = PackedVector2Array([
		Vector2(2.0, -hw * 0.55),
		Vector2(tip - 2.0, -hw * 0.55),
		Vector2(tip - 2.0, hw * 0.55),
		Vector2(2.0, hw * 0.55),
	])
	if _sprite and _sprite.texture != null:
		# Stretch barrier art along the wall segment; polygons stay as hit-readability fallback.
		_sprite.position = Vector2(tip * 0.5, 0.0)
		var tw := float(_sprite.texture.get_width())
		var th := float(_sprite.texture.get_height())
		if tw > 0.0 and th > 0.0:
			_sprite.scale = Vector2(tip / tw, (hw * 2.0) / th)
		_sprite.modulate = Color(1, 1, 1, 0.92)
		_body.color.a = 0.2
		_rim.color.a = 0.15
