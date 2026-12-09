extends Node
## Spawn, mass movement, spatial hash, object pooling for enemies + pickups.

const EnemyScript := preload("res://scripts/entities/enemy.gd")
const PickupScript := preload("res://scripts/entities/pickup.gd")

const ENEMY_POOL := 256
const PICKUP_POOL := 128
const CELL_SIZE := 64.0
const SPAWN_MARGIN := 40.0
const DESPAWN_DIST := 920.0
const CONTACT_RANGE := 22.0

var player: Node2D
var damage_system: Node
var enemy_attacks: Node
var _enemies: Array = []
var _inactive_enemies: Array = []
var _pickups: Array = []
var _inactive_pickups: Array = []
var _hash: Dictionary = {}
var _world: Node2D
var _alive_count: int = 0


func setup(p_player: Node2D, p_world: Node2D, p_damage: Node, p_enemy_attacks: Node = null) -> void:
	player = p_player
	_world = p_world
	damage_system = p_damage
	enemy_attacks = p_enemy_attacks
	_build_pools()


func _build_pools() -> void:
	for i in ENEMY_POOL:
		var e: Node2D = EnemyScript.new()
		_world.add_child(e)
		e.deactivate()
		_enemies.append(e)
		_inactive_enemies.append(e)
	for i in PICKUP_POOL:
		var p: Node2D = PickupScript.new()
		_world.add_child(p)
		p.deactivate()
		_pickups.append(p)
		_inactive_pickups.append(p)


func alive_count() -> int:
	return _alive_count


func spawn_enemy(enemy_def: Dictionary, around: Vector2, viewport_size: Vector2) -> bool:
	if _inactive_enemies.is_empty():
		return false
	var e: Node2D = _inactive_enemies.pop_back()
	var pos := _spawn_point_outside(around, viewport_size)
	var scale_map: Dictionary = ConfigLoader.enemies.get("damage_scale", {})
	var combat: Dictionary = ConfigLoader.enemies.get("combat", {})
	var hp_key := str(enemy_def.get("hp", "baixo"))
	var role := str(enemy_def.get("role", "fodder"))
	var hp_mult := float(scale_map.get(hp_key, 1))
	# Relative label "boss" lives in damage_scale (default 9 if omitted).
	if hp_key == "boss":
		hp_mult = float(scale_map.get("boss", 9.0))
	var base_hp := float(combat.get("fodder_base_hp", 16.0))
	var speed := 55.0 + randf() * 35.0
	var dmg := float(combat.get("fodder_contact", 4.0)) * float(scale_map.get("baixo", 1))
	match role:
		"elite":
			base_hp = float(combat.get("elite_base_hp", 44.0))
			speed = 48.0 + randf() * 20.0
			dmg = float(combat.get("elite_contact", 8.0))
		"boss":
			base_hp = float(combat.get("boss_base_hp", 200.0))
			speed = 42.0 + randf() * 12.0
			dmg = float(combat.get("boss_contact", 12.0))
		_:
			pass
	var hp := base_hp * hp_mult
	var attacks: Array = _attacks_for_spawn(enemy_def)
	e.activate(str(enemy_def.get("id", "fodder")), pos, hp, speed, dmg, role, attacks)
	if enemy_attacks and enemy_attacks.has_method("register_enemy"):
		enemy_attacks.register_enemy(e, attacks, enemy_def)
	_alive_count += 1
	return true


func alive_with_id(enemy_id: String) -> int:
	var n := 0
	for e in _enemies:
		if e.alive and str(e.enemy_id) == enemy_id:
			n += 1
	return n


func first_alive(enemy_id: String = "") -> Node2D:
	for e in _enemies:
		if not e.alive:
			continue
		if enemy_id != "" and str(e.enemy_id) != enemy_id:
			continue
		return e
	return null


func spawn_pickup(pos: Vector2, xp: float = 1.0) -> void:
	if _inactive_pickups.is_empty():
		return
	var p: Node2D = _inactive_pickups.pop_back()
	p.activate(pos, xp)


func tick(delta: float) -> void:
	if player == null or (RunState.phase != RunState.Phase.PLAYING and RunState.phase != RunState.Phase.BOSS):
		return
	_rebuild_hash()
	var ppos := player.global_position
	for e in _enemies:
		if not e.alive:
			continue
		var to_player: Vector2 = ppos - e.global_position
		var dist := to_player.length()
		if dist > DESPAWN_DIST:
			_recycle_enemy(e)
			continue
		if dist > 0.001:
			var step_dir := to_player.normalized()
			e.global_position += step_dir * e.move_speed * delta
			if e.has_method("set_move_facing"):
				e.set_move_facing(step_dir)
		if dist <= CONTACT_RANGE and damage_system:
			damage_system.apply_player_contact(e.contact_damage)

	for p in _pickups:
		if not p.active:
			continue
		var gained: float = p.tick_toward(ppos, delta)
		if gained > 0.0:
			_inactive_pickups.append(p)
			if damage_system:
				damage_system.on_chakra_collected(gained)


func nearest_enemy(from: Vector2, max_range: float = 500.0) -> Node2D:
	var best: Node2D = null
	var best_d2 := max_range * max_range
	var cell := _cell_of(from)
	var reach := int(ceil(max_range / CELL_SIZE))
	for dx in range(-reach, reach + 1):
		for dy in range(-reach, reach + 1):
			var key := Vector2i(cell.x + dx, cell.y + dy)
			if not _hash.has(key):
				continue
			for e in _hash[key]:
				if not e.alive:
					continue
				var d2 := from.distance_squared_to(e.global_position)
				if d2 < best_d2:
					best_d2 = d2
					best = e
	return best


func random_enemy(from: Vector2 = Vector2.ZERO, max_range: float = 0.0) -> Node2D:
	## Uniform pick among alive enemies (optionally range-limited). For alvo aleatório.
	var candidates: Array = []
	var max_r2 := max_range * max_range if max_range > 0.0 else -1.0
	for e in _enemies:
		if not e.alive:
			continue
		if max_r2 >= 0.0 and from.distance_squared_to(e.global_position) > max_r2:
			continue
		candidates.append(e)
	if candidates.is_empty():
		return null
	return candidates[randi() % candidates.size()]


func enemies_near(point: Vector2, radius: float) -> Array:
	var out: Array = []
	var r2 := radius * radius
	var cell := _cell_of(point)
	var reach := int(ceil(radius / CELL_SIZE))
	for dx in range(-reach, reach + 1):
		for dy in range(-reach, reach + 1):
			var key := Vector2i(cell.x + dx, cell.y + dy)
			if not _hash.has(key):
				continue
			for e in _hash[key]:
				if e.alive and point.distance_squared_to(e.global_position) <= r2:
					out.append(e)
	return out


func notify_enemy_killed(enemy: Node2D) -> void:
	if enemy == null:
		return
	if enemy in _inactive_enemies:
		return
	if enemy_attacks and enemy_attacks.has_method("unregister_enemy"):
		enemy_attacks.unregister_enemy(enemy)
	_alive_count = maxi(0, _alive_count - 1)
	_inactive_enemies.append(enemy)


func _recycle_enemy(e: Node2D) -> void:
	if not e.alive and e in _inactive_enemies:
		return
	if e.alive:
		_alive_count = maxi(0, _alive_count - 1)
	if enemy_attacks and enemy_attacks.has_method("unregister_enemy"):
		enemy_attacks.unregister_enemy(e)
	e.deactivate()
	if e not in _inactive_enemies:
		_inactive_enemies.append(e)


func _attacks_for_spawn(enemy_def: Dictionary) -> Array:
	## Prefer top-level attacks[]; multi-phase bosses use the opening phase kit.
	## Extras stay on the enemy def — EnemyAttacks merges them on a slower cadence.
	var raw: Array = enemy_def.get("attacks", [])
	if raw.is_empty() and enemy_def.has("phases"):
		var phases: Array = enemy_def.get("phases", [])
		if not phases.is_empty() and phases[0] is Dictionary:
			raw = phases[0].get("attacks", [])
	return raw


func _rebuild_hash() -> void:
	_hash.clear()
	for e in _enemies:
		if not e.alive:
			continue
		var key := _cell_of(e.global_position)
		if not _hash.has(key):
			_hash[key] = []
		_hash[key].append(e)


func _cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / CELL_SIZE), floori(pos.y / CELL_SIZE))


func _spawn_point_outside(center: Vector2, viewport_size: Vector2) -> Vector2:
	var half := viewport_size * 0.5 + Vector2(SPAWN_MARGIN, SPAWN_MARGIN)
	var side := randi() % 4
	var offset := Vector2.ZERO
	match side:
		0:
			offset = Vector2(randf_range(-half.x, half.x), -half.y)
		1:
			offset = Vector2(randf_range(-half.x, half.x), half.y)
		2:
			offset = Vector2(-half.x, randf_range(-half.y, half.y))
		_:
			offset = Vector2(half.x, randf_range(-half.y, half.y))
	return center + offset
