extends Node2D
## Pooled telegraph / hit flash for enemy pattern attacks. Owned by EnemyAttacks.
## Pack telegraph_* PNGs overlay procedural polygons (fair hit shapes stay polygon-driven).

const PlaceholderLook := preload("res://scripts/systems/placeholder_look.gd")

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
var _hatch: Line2D
var _outline: Line2D
var _rim: Line2D
var _sprite: Sprite2D


func _ready() -> void:
	_body = Polygon2D.new()
	# Warning amber fill — distinct from cool trap hazards and red hit flash.
	_body.color = PlaceholderLook.TELEGRAPH_FILL
	add_child(_body)
	_sprite = Sprite2D.new()
	_sprite.name = "TelegraphSprite"
	_sprite.centered = true
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.z_index = 1
	_sprite.visible = false
	add_child(_sprite)
	# Direction / density hatch so shapes read even when fill alpha is low.
	_hatch = Line2D.new()
	_hatch.width = 2.0
	_hatch.default_color = Color(1.0, 0.85, 0.25, 0.55)
	_hatch.closed = false
	add_child(_hatch)
	# Dark rim behind the bright outline so shapes read on bright arena patches.
	_rim = Line2D.new()
	_rim.width = 5.8
	_rim.default_color = PlaceholderLook.TELEGRAPH_RIM
	_rim.closed = true
	add_child(_rim)
	_outline = Line2D.new()
	_outline.width = 3.4
	_outline.default_color = PlaceholderLook.TELEGRAPH_EDGE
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
	_body.color.a = 0.55 * fade
	_outline.default_color.a = 1.0 * fade
	_rim.default_color.a = 0.7 * fade
	if _hatch:
		_hatch.default_color.a = 0.65 * fade
	if _sprite and _sprite.visible:
		_sprite.modulate.a = 0.85 * fade
	return true


func deactivate() -> void:
	active = false
	visible = false
	telegraphing = true
	_life = 0.0
	if _sprite:
		_sprite.visible = false


func _apply_telegraph_colors(pulse: float) -> void:
	# arena_shrink telegraph marks the SAFE core — lime, not amber danger.
	if pattern == Pattern.ARENA_SHRINK:
		_body.color = PlaceholderLook.telegraph_fill(pulse, true)
		_outline.default_color = PlaceholderLook.TELEGRAPH_SAFE_EDGE
		_outline.default_color.a = 0.7 + 0.3 * pulse
		_rim.default_color = Color(0.02, 0.12, 0.04, 0.55 + 0.25 * pulse)
		if _hatch:
			_hatch.default_color = Color(0.7, 1.0, 0.55, 0.35 + 0.4 * pulse)
		if _sprite and _sprite.visible:
			_sprite.modulate = Color(0.55, 1.0, 0.45, 0.55 + 0.35 * pulse)
		return
	_body.color = PlaceholderLook.telegraph_fill(pulse, false)
	# Soften procedural fill when a pack PNG is covering the same shape.
	if _sprite and _sprite.visible:
		_body.color.a *= 0.35
	_outline.default_color = PlaceholderLook.TELEGRAPH_EDGE
	_outline.default_color.a = 0.75 + 0.25 * pulse
	_rim.default_color = PlaceholderLook.TELEGRAPH_RIM
	_rim.default_color.a = 0.55 + 0.3 * pulse
	if _hatch:
		_hatch.default_color = Color(1.0, 0.82, 0.2, 0.4 + 0.45 * pulse)
	if _sprite and _sprite.visible:
		_sprite.modulate = Color(1.0, 0.85, 0.35, 0.55 + 0.4 * pulse)


func _apply_hit_colors() -> void:
	_body.color = PlaceholderLook.HIT_FLASH_FILL
	_outline.default_color = Color(1.0, 0.55, 0.35, 1.0)
	_rim.default_color = Color(0.2, 0.0, 0.0, 0.85)
	if _hatch:
		_hatch.default_color = Color(1.0, 0.4, 0.2, 0.85)
	if _sprite and _sprite.visible:
		_sprite.modulate = Color(1.0, 0.35, 0.2, 0.9)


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
			poly = _line_poly(length, 20.0)
		Pattern.ARENA_HALF:
			poly = _half_plane_poly(length, radius)
		Pattern.ARENA_SHRINK:
			# Safe core disc — forest fills outside after resolve.
			poly = _circle_poly(radius)
		_:
			poly = _circle_poly(radius)
	_body.polygon = poly
	_outline.points = poly
	_rim.points = poly
	_rebuild_hatch()
	_rebuild_sprite()


func _rebuild_sprite() -> void:
	## Overlay pack telegraph PNGs where the shape matches; exotic polys stay procedural-only.
	if _sprite == null:
		return
	var tex: Texture2D = null
	var use := false
	var rot := 0.0
	var scl := Vector2.ONE
	var offset := Vector2.ZERO
	match pattern:
		Pattern.MELEE, Pattern.CIRCLE, Pattern.PULL, Pattern.METEOR, Pattern.TELEPORT, Pattern.TRAP, Pattern.CLONE_SHADOW, Pattern.ARENA_SHRINK:
			tex = PlaceholderLook.load_texture(PlaceholderLook.TEX_TELEGRAPH_CIRCLE)
			use = tex != null
			# Sheet is 96×96 centred circle.
			var d := maxf(radius * 2.0, 8.0)
			scl = Vector2(d / 96.0, d / 96.0)
			rot = 0.0
			offset = Vector2.ZERO
		Pattern.CONE, Pattern.ARC, Pattern.FAN:
			tex = PlaceholderLook.load_texture(PlaceholderLook.TEX_TELEGRAPH_CONE)
			use = tex != null
			# Cone origin at left edge, points +X (pack readme). Pivot via offset.
			var reach := length if pattern == Pattern.CONE else radius
			reach = maxf(reach, 8.0)
			scl = Vector2(reach / 96.0, reach / 96.0)
			rot = aim.angle()
			# Texture centre is mid-cell; shift so left-edge origin sits at node origin.
			offset = Vector2(48.0, 0.0) * scl.x
			offset = offset.rotated(rot)
		Pattern.LINE, Pattern.ARENA_HALF:
			tex = PlaceholderLook.load_texture(PlaceholderLook.TEX_TELEGRAPH_LINE)
			use = tex != null
			var reach2 := maxf(length, 8.0)
			var width := 40.0 if pattern == Pattern.LINE else maxf(radius * 2.0, 40.0)
			scl = Vector2(reach2 / 96.0, width / 96.0)
			rot = aim.angle()
			offset = Vector2(48.0, 0.0) * scl.x
			offset = offset.rotated(rot)
		_:
			use = false
	_sprite.visible = use
	if not use:
		return
	_sprite.texture = tex
	_sprite.rotation = rot
	_sprite.scale = scl
	_sprite.position = offset


func _rebuild_hatch() -> void:
	if _hatch == null:
		return
	# Aim chevron / cross so directed patterns telegraph facing at a glance.
	var pts := PackedVector2Array()
	match pattern:
		Pattern.CONE, Pattern.ARC, Pattern.FAN, Pattern.LINE, Pattern.ARENA_HALF, Pattern.PULL:
			var dir := aim.normalized()
			var reach := length if pattern == Pattern.CONE or pattern == Pattern.LINE or pattern == Pattern.ARENA_HALF else radius
			var tip := dir * (reach * 0.82)
			var side := Vector2(-dir.y, dir.x) * maxf(reach * 0.18, 10.0)
			pts = PackedVector2Array([tip - dir * reach * 0.28 - side, tip, tip - dir * reach * 0.28 + side])
		Pattern.MELEE, Pattern.CIRCLE, Pattern.METEOR, Pattern.TRAP, Pattern.TELEPORT, Pattern.CLONE_SHADOW, Pattern.ARENA_SHRINK:
			var r := radius * 0.42
			pts = PackedVector2Array([
				Vector2(0.0, -r),
				Vector2(r, 0.0),
				Vector2(0.0, r),
				Vector2(-r, 0.0),
				Vector2(0.0, -r),
			])
		_:
			pts = PackedVector2Array([Vector2.ZERO, aim.normalized() * radius * 0.6])
	_hatch.points = pts


func _circle_poly(r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var steps := 28
	for i in steps:
		var ang := TAU * float(i) / float(steps)
		out.append(Vector2(cos(ang), sin(ang)) * r)
	return out


func _wedge_poly(reach: float, half_ang: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.append(Vector2.ZERO)
	var steps := 16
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
