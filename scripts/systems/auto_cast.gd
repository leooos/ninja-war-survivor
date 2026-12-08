extends Node
## Auto-cast timers + type interpreter: projétil, aura, área, linha.

const ProjectileScript := preload("res://scripts/entities/projectile.gd")
const AuraFieldScript := preload("res://scripts/entities/aura_field.gd")
const AreaBlastScript := preload("res://scripts/entities/area_blast.gd")
const LineSlashScript := preload("res://scripts/entities/line_slash.gd")

const PROJECTILE_POOL := 64
const AURA_POOL := 16
const AREA_POOL := 16
const LINE_POOL := 12
const KUNAI_SPEED := 420.0
const KUNAI_LIFE := 1.1
const SHURIKEN_LIFE := 1.6
const HIT_RADIUS := 16.0
const AURA_RADIUS := 54.0
const AURA_TICK_LIFE := 0.28
const PULSE_RADIUS := 88.0
const PULSE_LIFE := 0.4
const AREA_RADIUS := 62.0
const AREA_OFFSET := 78.0
const AREA_LIFE := 1.15
const AREA_LINGER_DAMAGE_SCALE := 0.35
const LINE_LENGTH := 230.0
const LINE_HALF_WIDTH := 16.0
const LINE_LIFE := 0.22
const LINE_AIM_RANGE := 560.0

var player: Node2D
var swarm: Node
var damage_system: Node
var _world: Node2D
var _projectiles: Array = []
var _inactive_projectiles: Array = []
var _auras: Array = []
var _inactive_auras: Array = []
var _areas: Array = []
var _inactive_areas: Array = []
var _lines: Array = []
var _inactive_lines: Array = []
var _timers: Dictionary = {}  # jutsu_id -> remaining cooldown
var cast_counts: Dictionary = {}  # jutsu_id -> times fired (smoke / debug)
var enabled: bool = true


func setup(p_player: Node2D, p_swarm: Node, p_damage: Node, p_world: Node2D) -> void:
	player = p_player
	swarm = p_swarm
	damage_system = p_damage
	_world = p_world
	_build_pools()
	_timers.clear()
	cast_counts.clear()
	for slot in RunState.active_jutsus:
		var id := str(slot.get("id", ""))
		_timers[id] = 0.15  # slight stagger at run start


func cast_count(id: String) -> int:
	return int(cast_counts.get(id, 0))


func _build_pools() -> void:
	for i in PROJECTILE_POOL:
		var p: Node2D = ProjectileScript.new()
		_world.add_child(p)
		p.deactivate()
		_projectiles.append(p)
		_inactive_projectiles.append(p)
	for i in AURA_POOL:
		var a: Node2D = AuraFieldScript.new()
		_world.add_child(a)
		a.deactivate()
		_auras.append(a)
		_inactive_auras.append(a)
	for i in AREA_POOL:
		var z: Node2D = AreaBlastScript.new()
		_world.add_child(z)
		z.deactivate()
		_areas.append(z)
		_inactive_areas.append(z)
	for i in LINE_POOL:
		var slash: Node2D = LineSlashScript.new()
		_world.add_child(slash)
		slash.deactivate()
		_lines.append(slash)
		_inactive_lines.append(slash)


func tick(delta: float) -> void:
	if not enabled:
		return
	if player == null or (RunState.phase != RunState.Phase.PLAYING and RunState.phase != RunState.Phase.BOSS):
		return
	for slot in RunState.active_jutsus:
		var id := str(slot.get("id", ""))
		if not _timers.has(id):
			_timers[id] = 0.05
		var remaining: float = float(_timers.get(id, 0.0)) - delta
		if remaining <= 0.0:
			_cast(slot)
			remaining = _cooldown_for(slot)
		_timers[id] = remaining
	_tick_projectiles(delta)
	_tick_auras(delta)
	_tick_areas(delta)
	_tick_lines(delta)


func _cast(slot: Dictionary) -> void:
	var id := str(slot.get("id", ""))
	var level := int(slot.get("level", 1))
	var def := ConfigLoader.jutsu_by_id(id)
	if def.is_empty():
		return
	var stats := ConfigLoader.jutsu_level_stats(def, level)
	var damage := float(stats.get("damage", 8)) * maxf(0.01, RunState.damage_multiplier)
	var type_name := str(def.get("type", ""))
	cast_counts[id] = int(cast_counts.get(id, 0)) + 1

	match id:
		"kunai_barrage":
			_cast_kunai(damage)
			return
		"shuriken_kage_bunshin":
			_cast_orbit_shuriken(damage)
			return
		"raiton_chidori_nagashi":
			_cast_aura_pulse(damage, id)
			return
		"katon_goukakyuu":
			_cast_area_frontal(damage, id)
			return
		"fuuton_shinkuuha":
			_cast_line_slash(damage, id)
			return
		_:
			pass

	# Type fallbacks stay available; playable pool is canon-filtered upstream.
	if ConfigLoader.is_projectile_type(type_name):
		_cast_kunai(damage)
	elif ConfigLoader.is_aura_type(type_name):
		if type_name.find("puls") >= 0:
			_cast_aura_pulse(damage, id)
		else:
			_cast_aura_continuous(damage, id)
	elif ConfigLoader.is_area_type(type_name):
		_cast_area_frontal(damage, id)
	elif ConfigLoader.is_line_type(type_name):
		_cast_line_slash(damage, id)


func _cast_kunai(damage: float) -> void:
	var target: Node2D = swarm.nearest_enemy(player.global_position, 560.0)
	var dir: Vector2 = player.facing if target == null else (target.global_position - player.global_position)
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var proj := _acquire_projectile()
	if proj == null:
		return
	proj.fire(player.global_position, dir, damage, KUNAI_SPEED, KUNAI_LIFE, "kunai_barrage", false)


func _cast_orbit_shuriken(damage: float) -> void:
	var proj := _acquire_projectile()
	if proj == null:
		return
	proj.fire_orbit(player, damage, SHURIKEN_LIFE, "shuriken_kage_bunshin", 54.0)


func _cast_aura_continuous(damage: float, jutsu_id: String) -> void:
	var field := _acquire_aura()
	if field == null:
		return
	field.activate_continuous(player, damage, AURA_RADIUS, AURA_TICK_LIFE, jutsu_id)
	_apply_aura_hits(field)


func _cast_aura_pulse(damage: float, jutsu_id: String) -> void:
	var field := _acquire_aura()
	if field == null:
		return
	field.activate_pulse(player, damage, PULSE_RADIUS, PULSE_LIFE, jutsu_id)
	_apply_aura_hits(field)


func _cast_area_frontal(damage: float, jutsu_id: String) -> void:
	var dir: Vector2 = player.facing
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var at: Vector2 = player.global_position + dir.normalized() * AREA_OFFSET
	var blast := _acquire_area()
	if blast == null:
		return
	blast.fire(at, damage, AREA_RADIUS, AREA_LIFE, jutsu_id, true)
	# Immediate frontal impact, then linger ticks via _tick_areas.
	_apply_area_hits(blast, damage, true)


func _cast_line_slash(damage: float, jutsu_id: String) -> void:
	## Piercing wind blade toward nearest enemy (else facing), same aim policy as kunai.
	var target: Node2D = swarm.nearest_enemy(player.global_position, LINE_AIM_RANGE)
	var dir: Vector2 = player.facing if target == null else (target.global_position - player.global_position)
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var slash := _acquire_line()
	if slash == null:
		return
	slash.fire(player.global_position, dir, damage, LINE_LENGTH, LINE_HALF_WIDTH, LINE_LIFE, jutsu_id)
	_apply_line_hits(slash)


func _tick_projectiles(delta: float) -> void:
	for proj in _projectiles:
		if not proj.active:
			continue
		if not proj.tick(delta):
			_inactive_projectiles.append(proj)
			continue
		var hits: Array = swarm.enemies_near(proj.global_position, HIT_RADIUS)
		for enemy in hits:
			if proj.already_hit(enemy):
				continue
			proj.mark_hit(enemy)
			damage_system.hit_enemy(enemy, proj.damage, proj.global_position)
			if not proj.pierce:
				proj.deactivate()
				_inactive_projectiles.append(proj)
				break


func _tick_auras(delta: float) -> void:
	for field in _auras:
		if not field.active:
			continue
		if not field.tick(delta):
			_inactive_auras.append(field)


func _tick_areas(delta: float) -> void:
	for blast in _areas:
		if not blast.active:
			continue
		if not blast.tick(delta):
			_inactive_areas.append(blast)
			continue
		if blast.should_apply_tick():
			blast.clear_hits()
			_apply_area_hits(blast, blast.damage * AREA_LINGER_DAMAGE_SCALE, false)


func _tick_lines(delta: float) -> void:
	for slash in _lines:
		if not slash.active:
			continue
		if not slash.tick(delta):
			_inactive_lines.append(slash)


func _apply_aura_hits(field: Node2D) -> void:
	var hits: Array = swarm.enemies_near(field.global_position, field.current_radius())
	for enemy in hits:
		if field.already_hit(enemy):
			continue
		field.mark_hit(enemy)
		damage_system.hit_enemy(enemy, field.damage, field.global_position)


func _apply_area_hits(blast: Node2D, amount: float, mark_once: bool) -> void:
	var hits: Array = swarm.enemies_near(blast.global_position, blast.radius)
	for enemy in hits:
		if mark_once and blast.already_hit(enemy):
			continue
		if mark_once:
			blast.mark_hit(enemy)
		damage_system.hit_enemy(enemy, amount, blast.global_position)


func _apply_line_hits(slash: Node2D) -> void:
	var origin: Vector2 = slash.global_position
	var dir: Vector2 = slash.direction
	var reach: float = slash.length
	var half_w: float = slash.half_width
	# Broad-phase: circle covering the segment, then segment/width filter.
	var mid: Vector2 = origin + dir * (reach * 0.5)
	var query_r: float = reach * 0.5 + half_w + 8.0
	var candidates: Array = swarm.enemies_near(mid, query_r)
	for enemy in candidates:
		if slash.already_hit(enemy):
			continue
		if not _in_line_segment(enemy.global_position - origin, dir, reach, half_w):
			continue
		slash.mark_hit(enemy)
		damage_system.hit_enemy(enemy, slash.damage, enemy.global_position)


func _in_line_segment(to_p: Vector2, aim: Vector2, reach: float, half_width: float) -> bool:
	var a := aim.normalized()
	var along := to_p.dot(a)
	if along < -6.0 or along > reach:
		return false
	var lateral := absf(to_p.cross(a))
	return lateral <= half_width


func _cooldown_for(slot: Dictionary) -> float:
	var id := str(slot.get("id", ""))
	var level := int(slot.get("level", 1))
	var def := ConfigLoader.jutsu_by_id(id)
	var stats := ConfigLoader.jutsu_level_stats(def, level)
	return float(stats.get("cooldown", 1.5))


func _acquire_projectile() -> Node2D:
	if _inactive_projectiles.is_empty():
		return null
	return _inactive_projectiles.pop_back()


func _acquire_aura() -> Node2D:
	if _inactive_auras.is_empty():
		return null
	return _inactive_auras.pop_back()


func _acquire_area() -> Node2D:
	if _inactive_areas.is_empty():
		return null
	return _inactive_areas.pop_back()


func _acquire_line() -> Node2D:
	if _inactive_lines.is_empty():
		return null
	return _inactive_lines.pop_back()
