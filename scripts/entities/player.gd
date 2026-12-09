extends Node2D
## Player: move, dash (Shunshin) with i-frames. MVP sprite with clear facing.

const PlaceholderLook := preload("res://scripts/systems/placeholder_look.gd")

signal died
signal dashed
signal hp_changed(current: float, maximum: float)
signal took_hit(amount: float)

const MOVE_SPEED := 220.0
const DASH_SPEED := 620.0
const DASH_DURATION := 0.14
const RADIUS := 14.0
const TOUCH_DAMAGE_COOLDOWN := 0.35

var velocity: Vector2 = Vector2.ZERO
var facing: Vector2 = Vector2.RIGHT
var invulnerable: bool = false
var _dash_time_left: float = 0.0
var _dash_cooldown_left: float = 0.0
var _touch_cd: float = 0.0
var _dash_cooldown: float = 1.5
var _dash_gives_iframe: bool = true
var _body: Sprite2D
var _visor: Polygon2D
var _sash: Polygon2D
var _outline: Line2D
var _shadow: Polygon2D
var _iframe_flash: float = 0.0
var _slow_left: float = 0.0
var _slow_mult: float = 1.0


func setup_from_config() -> void:
	var dash: Dictionary = ConfigLoader.jutsus.get("dash", {})
	_dash_cooldown = float(dash.get("cooldown", 1.5))
	_dash_gives_iframe = bool(dash.get("invulnerable", true))


func _ready() -> void:
	setup_from_config()
	_shadow = Polygon2D.new()
	_shadow.name = "Shadow"
	_shadow.polygon = PlaceholderLook.shadow_disc(RADIUS)
	_shadow.color = PlaceholderLook.SHADOW_COLOR
	_shadow.z_index = -2
	add_child(_shadow)

	var tex := PlaceholderLook.player_texture()
	_body = Sprite2D.new()
	_body.name = "Body"
	if tex != null:
		PlaceholderLook.apply_sprite(_body, tex, PlaceholderLook.PLAYER_SPRITE_RADIUS)
	else:
		# Fallback silhouette if asset missing (keeps smoke/dev playable).
		var poly := Polygon2D.new()
		poly.name = "BodyPoly"
		poly.polygon = PlaceholderLook.player_silhouette(RADIUS)
		poly.color = PlaceholderLook.PLAYER_COLOR
		add_child(poly)
	add_child(_body)

	_outline = Line2D.new()
	_outline.name = "Outline"
	_outline.width = 2.0
	_outline.default_color = Color(PlaceholderLook.PLAYER_OUTLINE, 0.35)
	_outline.closed = true
	_outline.points = PlaceholderLook.player_silhouette(RADIUS * 1.15)
	_outline.z_index = -1
	add_child(_outline)

	# Thin accent layers kept for smoke node checks + facing readability at tiny scales.
	_sash = Polygon2D.new()
	_sash.name = "Sash"
	_sash.polygon = PlaceholderLook.player_sash(RADIUS * 0.85)
	_sash.color = Color(PlaceholderLook.PLAYER_SASH, 0.0)  # baked into sprite; node retained
	add_child(_sash)
	_visor = Polygon2D.new()
	_visor.name = "Visor"
	_visor.polygon = PlaceholderLook.player_visor(RADIUS * 0.85)
	_visor.color = Color(PlaceholderLook.PLAYER_ACCENT, 0.0)
	add_child(_visor)
	z_index = 10


func _process(delta: float) -> void:
	if RunState.phase != RunState.Phase.PLAYING and RunState.phase != RunState.Phase.BOSS:
		return
	_dash_cooldown_left = maxf(0.0, _dash_cooldown_left - delta)
	_touch_cd = maxf(0.0, _touch_cd - delta)
	if _slow_left > 0.0:
		_slow_left = maxf(0.0, _slow_left - delta)
		if _slow_left <= 0.0:
			_slow_mult = 1.0
	if _iframe_flash > 0.0:
		_iframe_flash = maxf(0.0, _iframe_flash - delta)
		modulate.a = 0.45 + 0.55 * absf(sin(_iframe_flash * 28.0))
		if _iframe_flash <= 0.0:
			modulate.a = 1.0
			if _dash_time_left <= 0.0:
				invulnerable = false

	var input_dir := _read_move_input()
	if input_dir != Vector2.ZERO:
		facing = input_dir

	_sync_facing_visual()

	if _dash_time_left > 0.0:
		_dash_time_left -= delta
		global_position += velocity * delta
		if _dash_time_left <= 0.0:
			velocity = Vector2.ZERO
			if _iframe_flash <= 0.0:
				invulnerable = false
		return

	velocity = input_dir * MOVE_SPEED * _slow_mult
	global_position += velocity * delta


func _unhandled_input(event: InputEvent) -> void:
	## Dash via InputMap ("dash") — keyboard Space/Shift and virtual Button A (parse_input_event).
	if RunState.phase != RunState.Phase.PLAYING and RunState.phase != RunState.Phase.BOSS:
		return
	if event.is_action_pressed("dash"):
		if try_dash():
			get_viewport().set_input_as_handled()


func try_dash() -> bool:
	if _dash_cooldown_left > 0.0 or _dash_time_left > 0.0:
		return false
	var dir := facing if facing != Vector2.ZERO else Vector2.RIGHT
	velocity = dir.normalized() * DASH_SPEED
	_dash_time_left = DASH_DURATION
	_dash_cooldown_left = _dash_cooldown
	if _dash_gives_iframe:
		invulnerable = true
		_iframe_flash = DASH_DURATION + 0.12
	dashed.emit()
	return true


func apply_contact_damage(amount: float) -> void:
	if invulnerable or _touch_cd > 0.0:
		return
	_apply_damage(amount, true)


func apply_attack_damage(amount: float) -> void:
	## Pattern / telegraph hits: respect dash i-frames, ignore contact touch CD.
	if invulnerable:
		return
	_apply_damage(amount, false)


func heal(amount: float) -> float:
	## Restore HP from AutoCast cura. Returns actual amount applied.
	if amount <= 0.0:
		return 0.0
	if RunState.phase != RunState.Phase.PLAYING and RunState.phase != RunState.Phase.BOSS:
		return 0.0
	var before := RunState.hp
	RunState.hp = minf(RunState.max_hp, RunState.hp + amount)
	var gained := RunState.hp - before
	if gained > 0.0:
		hp_changed.emit(RunState.hp, RunState.max_hp)
		modulate = Color(0.65, 1.0, 0.75, 1.0)
		get_tree().create_timer(0.18).timeout.connect(func() -> void:
			if is_instance_valid(self) and _dash_time_left <= 0.0 and _iframe_flash <= 0.0:
				modulate = Color(1, 1, 1, 1)
		)
	return gained


func apply_slow(mult: float, duration: float) -> void:
	## Brief move slow from traps (Suirō). Does not stack upward — keeps the stronger slow.
	if duration <= 0.0:
		return
	var m := clampf(mult, 0.15, 1.0)
	if _slow_left <= 0.0 or m < _slow_mult:
		_slow_mult = m
	_slow_left = maxf(_slow_left, duration)


func _apply_damage(amount: float, from_contact: bool) -> void:
	if RunState.phase != RunState.Phase.PLAYING and RunState.phase != RunState.Phase.BOSS:
		return
	if from_contact:
		_touch_cd = TOUCH_DAMAGE_COOLDOWN
	RunState.hp = maxf(0.0, RunState.hp - amount)
	hp_changed.emit(RunState.hp, RunState.max_hp)
	took_hit.emit(amount)
	_iframe_flash = 0.25
	invulnerable = true
	modulate = Color(1.0, 0.45, 0.45, 1.0)
	get_tree().create_timer(0.25).timeout.connect(func() -> void:
		if is_instance_valid(self):
			modulate = Color(1, 1, 1, 1)
			if _dash_time_left <= 0.0:
				invulnerable = false
	)
	if RunState.hp <= 0.0:
		died.emit()


func dash_cooldown_ratio() -> float:
	if _dash_cooldown <= 0.0:
		return 1.0
	return 1.0 - clampf(_dash_cooldown_left / _dash_cooldown, 0.0, 1.0)


func _sync_facing_visual() -> void:
	var ang := facing.angle() + PI * 0.5
	if _body:
		_body.rotation = ang
	if _outline:
		_outline.rotation = ang
	if _sash:
		_sash.rotation = ang
	if _visor:
		_visor.rotation = ang


func _read_move_input() -> Vector2:
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if v == Vector2.ZERO:
		# Fallback for environments without InputMap remap yet
		v = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	# Merge virtual stick (touch) without Input.action_release clobbering WASD.
	var virtual_v := _virtual_move_vector()
	if virtual_v != Vector2.ZERO:
		v += virtual_v
	if v.length_squared() > 1.0:
		v = v.normalized()
	return v.normalized() if v.length_squared() > 0.0 else Vector2.ZERO


func _virtual_move_vector() -> Vector2:
	var nodes := get_tree().get_nodes_in_group(&"virtual_controls")
	for n in nodes:
		if n != null and n.has_method("get_move_vector"):
			var vv: Vector2 = n.get_move_vector()
			if vv != Vector2.ZERO:
				return vv
	return Vector2.ZERO
