extends Node2D
## Pooled aura / pulse hitbox spawned by AutoCast (follows player or expands once).

enum Mode { CONTINUOUS, PULSE }

var active: bool = false
var damage: float = 0.0
var radius: float = 48.0
var lifetime: float = 0.0
var jutsu_id: String = ""
var mode: Mode = Mode.CONTINUOUS
var hit_ids: Dictionary = {}
var _follow: Node2D
var _body: Polygon2D
var _ring: Line2D
var _pulse_radius: float = 0.0
var _max_radius: float = 48.0
var _initial_life: float = 0.35
var _base_color: Color = Color(0.55, 0.9, 0.75, 0.35)


func _ready() -> void:
	_body = Polygon2D.new()
	_body.color = _base_color
	add_child(_body)
	_ring = Line2D.new()
	_ring.width = 2.0
	_ring.default_color = Color(0.7, 1.0, 0.85, 0.85)
	_ring.closed = true
	add_child(_ring)
	_rebuild_visual(radius)
	visible = false
	set_process(false)


func activate_continuous(center: Node2D, p_damage: float, p_radius: float, life: float, p_jutsu_id: String) -> void:
	mode = Mode.CONTINUOUS
	_follow = center
	damage = p_damage
	radius = p_radius
	_max_radius = p_radius
	_pulse_radius = p_radius
	lifetime = life
	_initial_life = maxf(life, 0.001)
	jutsu_id = p_jutsu_id
	hit_ids.clear()
	_base_color = Color(0.45, 0.85, 0.7, 0.28)
	_ring.default_color = Color(0.65, 1.0, 0.8, 0.9)
	_rebuild_visual(radius)
	active = true
	visible = true
	if center:
		global_position = center.global_position


func activate_pulse(center: Node2D, p_damage: float, p_radius: float, life: float, p_jutsu_id: String) -> void:
	mode = Mode.PULSE
	_follow = center
	damage = p_damage
	radius = p_radius
	_max_radius = p_radius
	_pulse_radius = 8.0
	lifetime = life
	_initial_life = maxf(life, 0.001)
	jutsu_id = p_jutsu_id
	hit_ids.clear()
	_base_color = Color(0.45, 0.75, 1.0, 0.4)
	_ring.default_color = Color(0.7, 0.9, 1.0, 0.95)
	_rebuild_visual(_pulse_radius)
	active = true
	visible = true
	if center:
		global_position = center.global_position


func deactivate() -> void:
	active = false
	visible = false
	_follow = null
	hit_ids.clear()


func tick(delta: float) -> bool:
	if not active:
		return false
	lifetime -= delta
	if lifetime <= 0.0:
		deactivate()
		return false
	if is_instance_valid(_follow):
		global_position = _follow.global_position
	if mode == Mode.PULSE:
		var progress := 1.0 - clampf(lifetime / _initial_life, 0.0, 1.0)
		_pulse_radius = lerpf(8.0, _max_radius, progress)
		var alpha := clampf(1.0 - progress, 0.0, 1.0) * 0.55
		_body.color = Color(_base_color.r, _base_color.g, _base_color.b, alpha)
		_ring.default_color.a = clampf(1.0 - progress, 0.0, 1.0) * 0.95
		_rebuild_visual(_pulse_radius)
	else:
		var breath := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.012)
		_body.color = Color(_base_color.r, _base_color.g, _base_color.b, _base_color.a * breath)
		_rebuild_visual(radius)
	return true


func current_radius() -> float:
	return _max_radius if mode == Mode.PULSE else radius


func already_hit(enemy: Object) -> bool:
	return hit_ids.has(enemy.get_instance_id())


func mark_hit(enemy: Object) -> void:
	hit_ids[enemy.get_instance_id()] = true


func _rebuild_visual(r: float) -> void:
	var pts := PackedVector2Array()
	var ring_pts := PackedVector2Array()
	var steps := 20
	for i in steps:
		var ang := TAU * float(i) / float(steps)
		var p := Vector2(cos(ang), sin(ang)) * r
		pts.append(p)
		ring_pts.append(p)
	_body.polygon = pts
	_ring.points = ring_pts
