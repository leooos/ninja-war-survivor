extends Node2D
## Pooled telegraph / hit flash for enemy pattern attacks. Owned by EnemyAttacks.

enum Pattern {
	MELEE, CIRCLE, CONE, ARC, LINE, FAN, PULL, METEOR, ARENA_HALF, TELEPORT,
	TRAP, ARENA_SHRINK, CLONE_SHADOW,
}

var active: bool = false
var pattern: int = Pattern.CIRCLE
var radius: float = 48.0
var length: float = 120.0
var half_angle: float = 0.55
var aim: Vector2 = Vector2.RIGHT
var telegraphing: bool = true
var _life: float = 0.0
var _body: Polygon2D
var _outline: Line2D


func _ready() -> void:
	_body = Polygon2D.new()
	# Warning amber fill — distinct from cool trap hazards and red hit flash.
	_body.color = Color(1.0, 0.62, 0.08, 0.32)
	add_child(_body)
	_outline = Line2D.new()
	_outline.width = 2.5
	_outline.default_color = Color(1.0, 0.88, 0.35, 0.95)
	_outline.closed = true
	add_child(_outline)
	visible = false
	z_index = 5


func show_telegraph(
	at: Vector2,
	p_pattern: int,
	p_aim: Vector2,
	p_radius: float,
	p_length: float,
	p_half_angle: float
) -> void:
	global_position = at
	pattern = p_pattern
	aim = p_aim if p_aim.length_squared() > 0.0001 else Vector2.RIGHT
	radius = p_radius
	length = p_length
	half_angle = p_half_angle
	telegraphing = true
	_life = 0.0
	active = true
	visible = true
	_rebuild()
	_apply_telegraph_colors(1.0)


func flash_hit(duration: float = 0.18) -> void:
	telegraphing = false
	_life = duration
	_apply_hit_colors()


func refresh_pose(at: Vector2, p_aim: Vector2) -> void:
	global_position = at
	aim = p_aim if p_aim.length_squared() > 0.0001 else Vector2.RIGHT
	_rebuild()


func set_telegraph_pulse(pulse: float) -> void:
	_apply_telegraph_colors(pulse)


func tick(delta: float, pulse: float = 1.0) -> bool:
	if not active:
		return false
	if telegraphing:
		_apply_telegraph_colors(pulse)
		return true
	_life -= delta
	if _life <= 0.0:
		deactivate()
		return false
	var fade := clampf(_life / 0.18, 0.0, 1.0)
	_body.color.a = 0.45 * fade
	_outline.default_color.a = 0.9 * fade
	return true


func deactivate() -> void:
	active = false
	visible = false
	telegraphing = true
	_life = 0.0


func _apply_telegraph_colors(pulse: float) -> void:
	var a := 0.22 + 0.28 * pulse
	_body.color = Color(1.0, 0.58, 0.06, a)
	_outline.default_color = Color(1.0, 0.9, 0.4, 0.65 + 0.35 * pulse)


func _apply_hit_colors() -> void:
	_body.color = Color(0.95, 0.18, 0.14, 0.58)
	_outline.default_color = Color(1.0, 0.4, 0.28, 1.0)


func _rebuild() -> void:
	var poly := PackedVector2Array()
	match pattern:
		Pattern.MELEE, Pattern.CIRCLE, Pattern.PULL, Pattern.METEOR, Pattern.TELEPORT, Pattern.TRAP, Pattern.CLONE_SHADOW:
			poly = _circle_poly(radius)
		Pattern.CONE:
			poly = _wedge_poly(length, half_angle)
		Pattern.ARC, Pattern.FAN:
			poly = _wedge_poly(radius, half_angle)
		Pattern.LINE:
			poly = _line_poly(length, 18.0)
		Pattern.ARENA_HALF:
			poly = _half_plane_poly(length, radius)
		Pattern.ARENA_SHRINK:
			# Safe core disc — forest fills outside after resolve.
			poly = _circle_poly(radius)
		_:
			poly = _circle_poly(radius)
	_body.polygon = poly
	_outline.points = poly


func _circle_poly(r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var steps := 20
	for i in steps:
		var ang := TAU * float(i) / float(steps)
		out.append(Vector2(cos(ang), sin(ang)) * r)
	return out


func _wedge_poly(reach: float, half_ang: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.append(Vector2.ZERO)
	var steps := 12
	var base := aim.angle()
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var ang := base - half_ang + t * (half_ang * 2.0)
		out.append(Vector2(cos(ang), sin(ang)) * reach)
	return out


func _line_poly(reach: float, width: float) -> PackedVector2Array:
	var dir := aim.normalized()
	var side := Vector2(-dir.y, dir.x) * (width * 0.5)
	var tip := dir * reach
	return PackedVector2Array([
		-side,
		side,
		tip + side,
		tip - side,
	])


func _half_plane_poly(reach: float, half_width: float) -> PackedVector2Array:
	## Rectangle covering the aimed half-plane (telegraph for arena_half).
	var dir := aim.normalized()
	var side := Vector2(-dir.y, dir.x) * half_width
	var tip := dir * reach
	return PackedVector2Array([
		-side * 0.15,
		side * 0.15,
		tip + side,
		tip - side,
	])
