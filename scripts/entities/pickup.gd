extends Node2D
## Chakra XP pickup. Attracts when near player; Swarm/Damage recycle via pool.

const PlaceholderLook := preload("res://scripts/systems/placeholder_look.gd")

const RADIUS := 5.0
const MAGNET_RADIUS := 90.0
const PICKUP_RADIUS := 18.0
const MAGNET_SPEED := 280.0

var active: bool = false
var xp_value: float = 1.0
var _body: Polygon2D
var _core: Polygon2D
var _spin: float = 0.0


func _ready() -> void:
	_body = Polygon2D.new()
	_body.polygon = PlaceholderLook.chakra_pickup(RADIUS)
	_body.color = PlaceholderLook.CHAKRA_COLOR
	add_child(_body)
	_core = Polygon2D.new()
	_core.polygon = PlaceholderLook.chakra_core(RADIUS)
	_core.color = PlaceholderLook.CHAKRA_CORE
	add_child(_core)
	visible = false


func activate(pos: Vector2, value: float) -> void:
	global_position = pos
	xp_value = value
	active = true
	visible = true
	_spin = 0.0


func deactivate() -> void:
	active = false
	visible = false


## Returns xp collected, or 0 if still active / not close enough.
func tick_toward(player_pos: Vector2, delta: float) -> float:
	if not active:
		return 0.0
	_spin += delta * 4.5
	_body.rotation = _spin
	if _core:
		_core.rotation = -_spin * 1.4
		var pulse := 0.75 + 0.25 * absf(sin(_spin * 2.0))
		_core.modulate.a = pulse
	var to_player := player_pos - global_position
	var dist := to_player.length()
	if dist <= PICKUP_RADIUS:
		var v := xp_value
		deactivate()
		return v
	if dist <= MAGNET_RADIUS:
		global_position += to_player.normalized() * MAGNET_SPEED * delta
	return 0.0
