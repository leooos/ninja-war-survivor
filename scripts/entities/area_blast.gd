extends Node2D
## Pooled frontal area blast (e.g. Goukakyuu) with optional linger burn zone.

var active: bool = false
var damage: float = 0.0
var radius: float = 56.0
var lifetime: float = 0.0
var jutsu_id: String = ""
var linger: bool = false
var tick_interval: float = 0.35
var hit_ids: Dictionary = {}
var _tick_timer: float = 0.0
var _body: Polygon2D
var _core: Polygon2D
var _initial_life: float = 1.0


func _ready() -> void:
	_body = Polygon2D.new()
	_body.color = Color(1.0, 0.35, 0.08, 0.4)
	add_child(_body)
	_core = Polygon2D.new()
	_core.color = Color(1.0, 0.75, 0.2, 0.75)
	add_child(_core)
	_rebuild_visual(radius)
	visible = false
	set_process(false)


func fire(at: Vector2, p_damage: float, p_radius: float, life: float, p_jutsu_id: String, p_linger: bool = true) -> void:
	global_position = at
	damage = p_damage
	radius = p_radius
	lifetime = life
	_initial_life = maxf(life, 0.001)
	jutsu_id = p_jutsu_id
	linger = p_linger
	tick_interval = 0.35
	_tick_timer = tick_interval  # wait one interval after the instant hit
	hit_ids.clear()
	_rebuild_visual(radius)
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
	var fade := clampf(lifetime / _initial_life, 0.15, 1.0)
	_body.color = Color(1.0, 0.32 + 0.1 * fade, 0.05, 0.25 + 0.25 * fade)
	_core.color = Color(1.0, 0.7, 0.15, 0.45 + 0.35 * fade)
	if linger:
		_tick_timer -= delta
	return true


func should_apply_tick() -> bool:
	if not linger:
		# Instant frontal hit once on spawn — AutoCast applies immediately.
		return false
	if _tick_timer <= 0.0:
		_tick_timer = tick_interval
		return true
	return false


func set_tint(outer: Color, inner: Color = Color(-1, -1, -1, -1)) -> void:
	if _body:
		_body.color = outer
	if _core and inner.a >= 0.0:
		_core.color = inner


func already_hit(enemy: Object) -> bool:
	return hit_ids.has(enemy.get_instance_id())


func mark_hit(enemy: Object) -> void:
	hit_ids[enemy.get_instance_id()] = true


func clear_hits() -> void:
	hit_ids.clear()


func _rebuild_visual(r: float) -> void:
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var steps := 16
	for i in steps:
		var ang := TAU * float(i) / float(steps)
		outer.append(Vector2(cos(ang), sin(ang)) * r)
		inner.append(Vector2(cos(ang), sin(ang)) * r * 0.35)
	_body.polygon = outer
	_core.polygon = inner
