extends Node
## Auto-cast timers + projectile interpreter for spike jutsu subset.

const ProjectileScript := preload("res://scripts/entities/projectile.gd")

const PROJECTILE_POOL := 64
const KUNAI_SPEED := 420.0
const KUNAI_LIFE := 1.1
const SHURIKEN_LIFE := 1.6
const HIT_RADIUS := 16.0

var player: Node2D
var swarm: Node
var damage_system: Node
var _world: Node2D
var _projectiles: Array = []
var _inactive: Array = []
var _timers: Dictionary = {}  # jutsu_id -> remaining cooldown


func setup(p_player: Node2D, p_swarm: Node, p_damage: Node, p_world: Node2D) -> void:
	player = p_player
	swarm = p_swarm
	damage_system = p_damage
	_world = p_world
	_build_pool()
	_timers.clear()
	for slot in RunState.active_jutsus:
		var id := str(slot.get("id", ""))
		_timers[id] = 0.15  # slight stagger at run start


func _build_pool() -> void:
	for i in PROJECTILE_POOL:
		var p: Node2D = ProjectileScript.new()
		_world.add_child(p)
		p.deactivate()
		_projectiles.append(p)
		_inactive.append(p)


func tick(delta: float) -> void:
	if player == null or (RunState.phase != RunState.Phase.PLAYING and RunState.phase != RunState.Phase.BOSS):
		return
	for slot in RunState.active_jutsus:
		var id := str(slot.get("id", ""))
		var remaining: float = float(_timers.get(id, 0.0)) - delta
		if remaining <= 0.0:
			_cast(slot)
			remaining = _cooldown_for(slot)
		_timers[id] = remaining
	_tick_projectiles(delta)


func _cast(slot: Dictionary) -> void:
	var id := str(slot.get("id", ""))
	var level := int(slot.get("level", 1))
	var def := ConfigLoader.jutsu_by_id(id)
	if def.is_empty():
		return
	var stats := ConfigLoader.jutsu_level_stats(def, level)
	var damage := float(stats.get("damage", 8))
	var type_name := str(def.get("type", ""))
	match id:
		"kunai_barrage":
			_cast_kunai(damage)
		"shuriken_kage_bunshin":
			_cast_orbit_shuriken(damage)
		_:
			# Generic projectile fallback for other projétil* types.
			if type_name.begins_with("projétil") or type_name.begins_with("projetil"):
				_cast_kunai(damage)


func _cast_kunai(damage: float) -> void:
	var target: Node2D = swarm.nearest_enemy(player.global_position, 560.0)
	var dir: Vector2 = player.facing if target == null else (target.global_position - player.global_position)
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var proj := _acquire()
	if proj == null:
		return
	proj.fire(player.global_position, dir, damage, KUNAI_SPEED, KUNAI_LIFE, "kunai_barrage", false)


func _cast_orbit_shuriken(damage: float) -> void:
	var proj := _acquire()
	if proj == null:
		return
	proj.fire_orbit(player, damage, SHURIKEN_LIFE, "shuriken_kage_bunshin", 54.0)


func _tick_projectiles(delta: float) -> void:
	for proj in _projectiles:
		if not proj.active:
			continue
		if not proj.tick(delta):
			_inactive.append(proj)
			continue
		var hits: Array = swarm.enemies_near(proj.global_position, HIT_RADIUS)
		for enemy in hits:
			if proj.already_hit(enemy):
				continue
			proj.mark_hit(enemy)
			damage_system.hit_enemy(enemy, proj.damage, proj.global_position)
			if not proj.pierce:
				proj.deactivate()
				_inactive.append(proj)
				break


func _cooldown_for(slot: Dictionary) -> float:
	var id := str(slot.get("id", ""))
	var level := int(slot.get("level", 1))
	var def := ConfigLoader.jutsu_by_id(id)
	var stats := ConfigLoader.jutsu_level_stats(def, level)
	return float(stats.get("cooldown", 1.5))


func _acquire() -> Node2D:
	if _inactive.is_empty():
		return null
	return _inactive.pop_back()
