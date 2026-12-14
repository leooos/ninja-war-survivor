extends Node2D
## Thin enemy entity. Swarm owns pooling / AI; animated role sprites (fodder/elite/boss_*).

const PlaceholderLook := preload("res://scripts/systems/placeholder_look.gd")

const RADIUS := 10.0

var enemy_id: String = ""
var role: String = "fodder"
var max_hp: float = 20.0
var hp: float = 20.0
var move_speed: float = 70.0
var contact_damage: float = 6.0
## Thin copy of enemies_config attacks[] (filtered by Swarm / EnemyAttacks).
var attack_defs: Array = []
var alive: bool = false
var _body: AnimatedSprite2D
var _accent: Polygon2D
var _crown: Polygon2D
var _outline: Line2D
var _shadow: Polygon2D
var _radius: float = RADIUS
var _facing: Vector2 = Vector2.RIGHT
var _move_pulse: float = 0.0
var _attack_left: float = 0.0
var _attack_special: bool = false
var _dying: bool = false
var _art_key: String = "fodder"


func _ready() -> void:
	_shadow = Polygon2D.new()
	_shadow.name = "Shadow"
	_shadow.polygon = PlaceholderLook.shadow_disc(RADIUS)
	_shadow.color = PlaceholderLook.SHADOW_COLOR
	_shadow.z_index = -2
	add_child(_shadow)
	_body = PlaceholderLook.make_animated_body("Body", "fodder", PlaceholderLook.FODDER_SPRITE_RADIUS)
	add_child(_body)
	_outline = Line2D.new()
	_outline.name = "Outline"
	_outline.width = 2.0
	_outline.default_color = Color(PlaceholderLook.role_outline("fodder"), 0.3)
	_outline.closed = true
	_outline.points = PlaceholderLook.fodder_silhouette(RADIUS * 1.1)
	_outline.z_index = -1
	add_child(_outline)
	_accent = Polygon2D.new()
	_accent.name = "Accent"
	_accent.visible = false
	add_child(_accent)
	_crown = Polygon2D.new()
	_crown.name = "Crown"
	_crown.visible = false
	add_child(_crown)
	visible = false
	set_process(false)


func activate(
	p_id: String,
	pos: Vector2,
	p_hp: float,
	p_speed: float,
	p_damage: float,
	p_role: String = "fodder",
	p_attacks: Array = []
) -> void:
	enemy_id = p_id
	role = p_role
	global_position = pos
	max_hp = p_hp
	hp = p_hp
	move_speed = p_speed
	contact_damage = p_damage
	attack_defs = p_attacks.duplicate()
	alive = true
	_dying = false
	_attack_left = 0.0
	_attack_special = false
	_move_pulse = 0.0
	visible = true
	modulate = Color.WHITE
	set_process(true)
	_apply_role_look()


func deactivate() -> void:
	alive = false
	_dying = false
	visible = false
	hp = 0.0
	enemy_id = ""
	role = "fodder"
	attack_defs.clear()
	_attack_left = 0.0
	set_process(false)


func set_move_facing(dir: Vector2) -> void:
	## Optional facing sync from Swarm chase direction.
	if dir.length_squared() < 0.0001:
		return
	_facing = dir.normalized()
	_move_pulse = 0.12
	PlaceholderLook.sync_flip_h(_body, _facing)
	var ang := _facing.angle() + PI * 0.5
	if _outline:
		_outline.rotation = ang


func play_attack_anim(is_special: bool = false, duration: float = 0.45) -> void:
	## EnemyAttacks hook during WINDUP / TELEGRAPH.
	if _dying or not alive:
		return
	_attack_special = is_special
	_attack_left = maxf(_attack_left, duration)
	var anim := &"special" if is_special else &"attack"
	PlaceholderLook.play_anim(_body, anim, &"walk")


func clear_attack_anim() -> void:
	_attack_left = 0.0
	_attack_special = false


func _process(delta: float) -> void:
	if _dying:
		return
	if not alive:
		return
	_attack_left = maxf(0.0, _attack_left - delta)
	_move_pulse = maxf(0.0, _move_pulse - delta)
	_sync_anim()


func _sync_anim() -> void:
	if _body == null:
		return
	if _attack_left > 0.0:
		var anim := &"special" if _attack_special else &"attack"
		PlaceholderLook.play_anim(_body, anim, &"walk")
	elif _move_pulse > 0.0:
		PlaceholderLook.play_anim(_body, &"walk", &"idle")
	else:
		PlaceholderLook.play_anim(_body, &"idle", &"idle")


func _apply_role_look() -> void:
	_radius = RADIUS * PlaceholderLook.role_scale(role)
	_art_key = PlaceholderLook.art_key_for_enemy(role, enemy_id)
	_apply_sprite_for_art(_art_key)
	if _shadow:
		_shadow.polygon = PlaceholderLook.shadow_disc(_radius)
	if _outline:
		_outline.default_color = Color(PlaceholderLook.role_outline(role), 0.28)
		_outline.width = 1.8 + (0.6 if role == "boss" else 0.0)
		_outline.points = PlaceholderLook.silhouette_for_role(role, _radius * 1.05)
	# Accent/crown polygons kept as optional markers; baked into sprites so hidden.
	_accent.visible = false
	_crown.visible = false


func _apply_sprite_for_art(art_key: String) -> void:
	if _body == null:
		return
	var display_r := PlaceholderLook.role_sprite_radius(role)
	var frames := PlaceholderLook.build_sprite_frames(art_key)
	var size := PlaceholderLook.frame_size_for_art(art_key)
	PlaceholderLook.apply_animated_sprite(_body, frames, size, display_r, &"idle")
	_body.modulate = Color.WHITE


func current_art_key() -> String:
	return _art_key


func apply_boss_phase_look(phase_id: String) -> void:
	## Madara divina → Six-Paths frames; no-op for other bosses/phases.
	if role != "boss":
		return
	var key := PlaceholderLook.boss_phase_art_key(enemy_id, phase_id)
	if key == _art_key:
		return
	_art_key = key
	_apply_sprite_for_art(_art_key)


func take_damage(amount: float) -> bool:
	if not alive or _dying:
		return false
	hp -= amount
	modulate = Color(1.0, 0.7, 0.7, 1.0)
	if hp <= 0.0:
		_begin_death()
		return true
	get_tree().create_timer(0.12).timeout.connect(func() -> void:
		if is_instance_valid(self) and alive and not _dying:
			modulate = Color.WHITE
	)
	return false


func _begin_death() -> void:
	alive = false
	_dying = true
	_attack_left = 0.0
	PlaceholderLook.play_anim(_body, &"death", &"idle")
	# Keep death frames visible briefly; Swarm already recycles via notify_enemy_killed.
	var death_sec := 0.35
	if _body and _body.sprite_frames and _body.sprite_frames.has_animation(&"death"):
		var sf := _body.sprite_frames
		var n := sf.get_frame_count(&"death")
		var fps := sf.get_animation_speed(&"death")
		if fps > 0.0 and n > 0:
			death_sec = maxf(0.28, float(n) / fps)
	get_tree().create_timer(death_sec).timeout.connect(func() -> void:
		if is_instance_valid(self) and _dying:
			visible = false
			_dying = false
			set_process(false)
	)


func apply_knockback(offset: Vector2) -> void:
	## Instant displacement (barreira / projétil grande). Swarm rehashes next tick.
	if not alive or offset == Vector2.ZERO:
		return
	global_position += offset
