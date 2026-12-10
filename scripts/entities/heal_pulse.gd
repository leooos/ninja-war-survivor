extends Node2D
## Pooled heal flash (cura). Visual only; AutoCast applies HP restore.

const PlaceholderLook := preload("res://scripts/systems/placeholder_look.gd")

var active: bool = false
var heal_amount: float = 0.0
var lifetime: float = 0.0
var jutsu_id: String = ""
var _follow: Node2D
var _ring: Line2D
var _glow: Polygon2D
var _fx: AnimatedSprite2D
var _initial_life: float = 0.4
var _radius: float = 28.0


func _ready() -> void:
	_glow = Polygon2D.new()
	_glow.color = Color(0.45, 0.95, 0.65, 0.28)
	add_child(_glow)
	_ring = Line2D.new()
	_ring.width = 3.0
	_ring.default_color = Color(0.7, 1.0, 0.85, 0.95)
	_ring.closed = true
	add_child(_ring)
	_fx = AnimatedSprite2D.new()
	_fx.name = "HealFX"
	_fx.sprite_frames = PlaceholderLook.build_fx_frames("heal_pulse")
	_fx.centered = true
	_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fx.z_index = 1
	add_child(_fx)
	_rebuild(28.0)
	visible = false
	set_process(false)


func activate(center: Node2D, amount: float, life: float, p_jutsu_id: String) -> void:
	_follow = center
	heal_amount = amount
	lifetime = life
	_initial_life = maxf(life, 0.001)
	jutsu_id = p_jutsu_id
	_radius = 22.0
	_rebuild(_radius)
	active = true
	visible = true
	if _fx and _fx.sprite_frames and _fx.sprite_frames.has_animation(&"play"):
		_fx.visible = true
		_fx.play(&"play")
	if center:
		global_position = center.global_position


func deactivate() -> void:
	active = false
	visible = false
	_follow = null
	if _fx:
		_fx.stop()
		_fx.visible = false


func tick(delta: float) -> bool:
	if not active:
		return false
	lifetime -= delta
	if lifetime <= 0.0:
		deactivate()
		return false
	if is_instance_valid(_follow):
		global_position = _follow.global_position
	var progress := 1.0 - clampf(lifetime / _initial_life, 0.0, 1.0)
	_radius = lerpf(18.0, 52.0, progress)
	var alpha := clampf(1.0 - progress, 0.0, 1.0)
	_glow.color = Color(0.4, 0.95, 0.6, 0.12 + 0.28 * alpha)
	_ring.default_color.a = 0.35 + 0.6 * alpha
	_rebuild(_radius)
	return true


func _rebuild(r: float) -> void:
	var pts := PackedVector2Array()
	var ring_pts := PackedVector2Array()
	var steps := 18
	for i in steps:
		var ang := TAU * float(i) / float(steps)
		var p := Vector2(cos(ang), sin(ang)) * r
		pts.append(p)
		ring_pts.append(p)
	_glow.polygon = pts
	_ring.points = ring_pts
	if _fx:
		var s := (r * 2.0) / 64.0
		_fx.scale = Vector2(s, s)
