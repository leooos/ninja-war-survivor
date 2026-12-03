extends Node2D
## Chakra XP pickup. Attracts when near player; Swarm/Damage recycle via pool.

const RADIUS := 5.0
const MAGNET_RADIUS := 90.0
const PICKUP_RADIUS := 18.0
const MAGNET_SPEED := 280.0

var active: bool = false
var xp_value: float = 1.0
var _body: Polygon2D


func _ready() -> void:
	_body = Polygon2D.new()
	_body.polygon = PackedVector2Array([
		Vector2(0, -RADIUS),
		Vector2(RADIUS * 0.7, 0),
		Vector2(0, RADIUS),
		Vector2(-RADIUS * 0.7, 0),
	])
	_body.color = Color(0.35, 0.85, 1.0, 1.0)
	add_child(_body)
	visible = false


func activate(pos: Vector2, value: float) -> void:
	global_position = pos
	xp_value = value
	active = true
	visible = true


func deactivate() -> void:
	active = false
	visible = false


## Returns xp collected, or 0 if still active / not close enough.
func tick_toward(player_pos: Vector2, delta: float) -> float:
	if not active:
		return 0.0
	var to_player := player_pos - global_position
	var dist := to_player.length()
	if dist <= PICKUP_RADIUS:
		var v := xp_value
		deactivate()
		return v
	if dist <= MAGNET_RADIUS:
		global_position += to_player.normalized() * MAGNET_SPEED * delta
	return 0.0
