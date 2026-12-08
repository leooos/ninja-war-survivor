extends Node2D
## Pooled linger zone for enemy trap / arena_shrink. Owned by EnemyAttacks.
## Cool cyan trap vs forest arena ring — both with dark rim for mobile contrast.

const PlaceholderLook := preload("res://scripts/systems/placeholder_look.gd")

enum Kind { TRAP, ARENA_RING }

var active: bool = false
var kind: int = Kind.TRAP
var damage: float = 0.0
var lifetime: float = 0.0
var tick_interval: float = 0.4
var slow_mult: float = 1.0
var slow_sec: float = 0.0
var trap_radius: float = 56.0
var safe_radius: float = 140.0
var outer_radius: float = 280.0
var _tick_timer: float = 0.0
var _initial_life: float = 1.0
var _body: Polygon2D
var _inner: Line2D
var _rim: Line2D
var _edge: Line2D
var _safe_outline: Line2D


func _ready() -> void:
	_body = Polygon2D.new()
	# Cool hazard cyan — readable against amber telegraphs.
	_body.color = PlaceholderLook.HAZARD_TRAP_FILL
	add_child(_body)
	_inner = Line2D.new()
	_inner.width = 2.0
	_inner.default_color = Color(0.75, 0.95, 1.0, 0.7)
	_inner.closed = true
	add_child(_inner)
	_rim = Line2D.new()
	_rim.width = 5.2
	_rim.default_color = Color(0.02, 0.06, 0.12, 0.85)
	_rim.closed = true
	add_child(_rim)
	_edge = Line2D.new()
	_edge.width = 3.2
	_edge.default_color = PlaceholderLook.HAZARD_TRAP_EDGE
	_edge.closed = true
	add_child(_edge)
	_safe_outline = Line2D.new()
	_safe_outline.width = 4.2
	_safe_outline.default_color = PlaceholderLook.HAZARD_SAFE_EDGE
	_safe_outline.closed = true
	_safe_outline.visible = false
	add_child(_safe_outline)
	visible = false
	z_index = 4


func activate_trap(
	at: Vector2,
	p_damage: float,
	p_radius: float,
	life: float,
	p_tick: float,
	p_slow_mult: float,
	p_slow_sec: float
) -> void:
	global_position = at
	kind = Kind.TRAP
	damage = p_damage
	trap_radius = p_radius
	lifetime = life
	_initial_life = maxf(life, 0.001)
	tick_interval = p_tick
	_tick_timer = 0.0  # first tick on spawn if player inside
	slow_mult = p_slow_mult
	slow_sec = p_slow_sec
	var poly := _circle_poly(trap_radius)
	_body.polygon = poly
	_rim.points = poly
	_edge.points = poly
	_inner.points = _circle_poly(trap_radius * 0.55)
	_inner.visible = true
	_inner.default_color = Color(0.75, 0.95, 1.0, 0.75)
	_body.color = PlaceholderLook.HAZARD_TRAP_FILL
	_edge.default_color = PlaceholderLook.HAZARD_TRAP_EDGE
	_rim.default_color = Color(0.02, 0.08, 0.18, 0.85)
	_safe_outline.visible = false
	active = true
	visible = true


func activate_arena_ring(
	at: Vector2,
	p_damage: float,
	p_safe: float,
	p_outer: float,
	life: float,
	p_tick: float
) -> void:
	global_position = at
	kind = Kind.ARENA_RING
	damage = p_damage
	safe_radius = p_safe
	outer_radius = p_outer
	lifetime = life
	_initial_life = maxf(life, 0.001)
	tick_interval = p_tick
	_tick_timer = 0.0
	slow_mult = 1.0
	slow_sec = 0.0
	# Dangerous outer ring tint + bright safe-boundary ring.
	var outer := _circle_poly(outer_radius)
	_body.polygon = outer
	_rim.points = outer
	_edge.points = outer
	_inner.points = _circle_poly((safe_radius + outer_radius) * 0.5)
	_inner.visible = true
	_inner.default_color = Color(0.35, 0.7, 0.2, 0.45)
	_body.color = PlaceholderLook.HAZARD_FOREST_FILL
	_edge.default_color = PlaceholderLook.HAZARD_FOREST_EDGE
	_rim.default_color = Color(0.04, 0.1, 0.02, 0.8)
	_safe_outline.points = _circle_poly(safe_radius)
	_safe_outline.default_color = PlaceholderLook.HAZARD_SAFE_EDGE
	_safe_outline.visible = true
	active = true
	visible = true


func deactivate() -> void:
	active = false
	visible = false
	_tick_timer = 0.0
	_safe_outline.visible = false


func tick(delta: float) -> bool:
	if not active:
		return false
	lifetime -= delta
	if lifetime <= 0.0:
		deactivate()
		return false
	_tick_timer -= delta
	var fade := clampf(lifetime / _initial_life, 0.25, 1.0)
	var pulse := 0.85 + 0.15 * absf(sin(Time.get_ticks_msec() * 0.008))
	if kind == Kind.TRAP:
		_body.color = PlaceholderLook.hazard_trap_fill(fade, pulse)
		_edge.default_color.a = (0.7 + 0.28 * fade) * pulse
		_rim.default_color.a = 0.55 + 0.3 * fade
		if _inner:
			_inner.default_color.a = (0.45 + 0.35 * fade) * pulse
	else:
		_body.color = PlaceholderLook.hazard_forest_fill(fade)
		_edge.default_color.a = 0.45 + 0.3 * fade
		_safe_outline.default_color.a = (0.65 + 0.35 * fade) * pulse
		_rim.default_color.a = 0.5 + 0.3 * fade
		if _inner:
			_inner.default_color.a = 0.25 + 0.3 * fade
	return true


func should_apply_tick() -> bool:
	if not active:
		return false
	if _tick_timer <= 0.0:
		_tick_timer = tick_interval
		return true
	return false


func arm_next_tick(seconds: float = -1.0) -> void:
	## After an immediate spawn tick, wait a full interval before the next.
	_tick_timer = tick_interval if seconds < 0.0 else seconds


func player_in_hazard(ppos: Vector2) -> bool:
	var dist := ppos.distance_to(global_position)
	if kind == Kind.TRAP:
		return dist <= trap_radius + 10.0
	# Damaging forest: outside safe core, inside outer wall.
	return dist >= safe_radius - 6.0 and dist <= outer_radius + 14.0


func _circle_poly(r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var steps := 32
	for i in steps:
		var ang := TAU * float(i) / float(steps)
		out.append(Vector2(cos(ang), sin(ang)) * r)
	return out
