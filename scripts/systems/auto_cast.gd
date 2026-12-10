extends Node
## Auto-cast timers + type interpreter: projétil(+multi/grande), aura, área, linha,
## barreira, cura, orbital/impacto, alvo aleatório, invocação.

const ProjectileScript := preload("res://scripts/entities/projectile.gd")
const AuraFieldScript := preload("res://scripts/entities/aura_field.gd")
const AreaBlastScript := preload("res://scripts/entities/area_blast.gd")
const LineSlashScript := preload("res://scripts/entities/line_slash.gd")
const BarrierWallScript := preload("res://scripts/entities/barrier_wall.gd")
const HealPulseScript := preload("res://scripts/entities/heal_pulse.gd")
const SummonCompanionScript := preload("res://scripts/entities/summon_companion.gd")

const PROJECTILE_POOL := 72
const AURA_POOL := 16
const AREA_POOL := 20
const LINE_POOL := 12
const BARRIER_POOL := 10
const HEAL_POOL := 8
const SUMMON_POOL := 16
const KUNAI_SPEED := 420.0
const KUNAI_LIFE := 1.1
const SHURIKEN_LIFE := 1.6
const HIT_RADIUS := 16.0
const MULTI_COUNT := 4
const MULTI_SPREAD_DEG := 28.0
const LARGE_SPEED := 300.0
const LARGE_LIFE := 1.35
const LARGE_HIT_RADIUS := 34.0
const LARGE_SCALE := 2.2
const LARGE_KNOCKBACK := 22.0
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
const BARRIER_LENGTH := 150.0
const BARRIER_HALF_THICKNESS := 20.0
const BARRIER_OFFSET := 46.0
const BARRIER_LIFE := 2.6
const BARRIER_PUSH := 18.0
const HEAL_PULSE_LIFE := 0.42
const ORBITAL_SPEED := 360.0
const ORBITAL_LIFE := 1.4
const ORBITAL_HIT_RADIUS := 24.0
const ORBITAL_BLAST_RADIUS := 48.0
const ORBITAL_BLAST_LIFE := 0.35
const RANDOM_AIM_RANGE := 640.0
const RANDOM_BLAST_RADIUS := 42.0
const RANDOM_BLAST_LIFE := 0.4
const SUMMON_LIFE := 4.2
const SUMMON_SPEED := 175.0
const SUMMON_HIT_RADIUS := 18.0
const SUMMON_SEEK_RANGE := 520.0
const SUMMON_SPAWN_RADIUS := 36.0
const FROG_SLAM_RADIUS := 70.0
const FROG_SLAM_LIFE := 0.45

var player: Node2D
var swarm: Node
var damage_system: Node
var audio_bus: Node
var _world: Node2D
var _projectiles: Array = []
var _inactive_projectiles: Array = []
var _auras: Array = []
var _inactive_auras: Array = []
var _areas: Array = []
var _inactive_areas: Array = []
var _lines: Array = []
var _inactive_lines: Array = []
var _barriers: Array = []
var _inactive_barriers: Array = []
var _heals: Array = []
var _inactive_heals: Array = []
var _summons: Array = []
var _inactive_summons: Array = []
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


func set_audio_bus(bus: Node) -> void:
	audio_bus = bus


func cast_count(id: String) -> int:
	return int(cast_counts.get(id, 0))


func force_ready(id: String) -> void:
	## Smoke/debug: next tick will fire this jutsu immediately.
	_timers[id] = 0.0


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
	for i in BARRIER_POOL:
		var wall: Node2D = BarrierWallScript.new()
		_world.add_child(wall)
		wall.deactivate()
		_barriers.append(wall)
		_inactive_barriers.append(wall)
	for i in HEAL_POOL:
		var pulse: Node2D = HealPulseScript.new()
		_world.add_child(pulse)
		pulse.deactivate()
		_heals.append(pulse)
		_inactive_heals.append(pulse)
	for i in SUMMON_POOL:
		var ally: Node2D = SummonCompanionScript.new()
		_world.add_child(ally)
		ally.deactivate()
		_summons.append(ally)
		_inactive_summons.append(ally)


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
	_tick_barriers(delta)
	_tick_heals(delta)
	_tick_summons(delta)


func _cast(slot: Dictionary) -> void:
	var id := str(slot.get("id", ""))
	var level := int(slot.get("level", 1))
	var def := ConfigLoader.jutsu_by_id(id)
	if def.is_empty():
		return
	# Arch C: never fire ⚠️ / canon:false even if smoke/debug injects them into slots.
	if bool(def.get("canon", true)) == false:
		return
	var stats := ConfigLoader.jutsu_level_stats(def, level)
	var damage := float(stats.get("damage", 8)) * maxf(0.01, RunState.damage_multiplier)
	var type_name := str(def.get("type", ""))
	cast_counts[id] = int(cast_counts.get(id, 0)) + 1
	var is_summon := id in ["kage_bunshin", "tajuu_kage_bunshin", "kuchiyose_sapo"] \
			or ConfigLoader.is_summon_type(type_name)
	if is_summon:
		if audio_bus and audio_bus.has_method("play_summon"):
			audio_bus.play_summon()
	elif audio_bus and audio_bus.has_method("play_cast"):
		audio_bus.play_cast()
	if player and player.has_method("notify_cast"):
		player.notify_cast(0.28)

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
		"doton_doryuuheki":
			_cast_barrier(damage, id)
			return
		"byakugou_cura":
			_cast_heal(stats, id)
			return
		"katon_housenka":
			_cast_multi_projectile(damage)
			return
		"suiton_suiryuudan":
			_cast_large_projectile(damage, id)
			return
		"rasengan":
			_cast_orbital_impact(damage, id)
			return
		"kage_bunshin", "tajuu_kage_bunshin", "kuchiyose_sapo":
			_cast_summon(damage, id, level)
			return
		_:
			pass

	# Type fallbacks stay available; playable pool is canon-filtered upstream.
	if ConfigLoader.is_heal_type(type_name):
		_cast_heal(stats, id)
	elif ConfigLoader.is_barrier_type(type_name):
		_cast_barrier(damage, id)
	elif ConfigLoader.is_summon_type(type_name):
		_cast_summon(damage, id, level)
	elif ConfigLoader.is_orbital_type(type_name):
		_cast_orbital_impact(damage, id)
	elif ConfigLoader.is_random_target_type(type_name):
		_cast_random_target(damage, id)
	elif ConfigLoader.is_projectile_type(type_name):
		if ConfigLoader.is_multi_projectile_type(type_name):
			_cast_multi_projectile(damage)
		elif ConfigLoader.is_large_projectile_type(type_name):
			_cast_large_projectile(damage, id)
		else:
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


func _cast_multi_projectile(damage: float) -> void:
	## Fan of small fireballs (projétil múltiplo) toward nearest foe / facing.
	var target: Node2D = swarm.nearest_enemy(player.global_position, 560.0)
	var base: Vector2 = player.facing if target == null else (target.global_position - player.global_position)
	if base == Vector2.ZERO:
		base = Vector2.RIGHT
	base = base.normalized()
	var half := float(MULTI_COUNT - 1) * 0.5
	for i in MULTI_COUNT:
		var proj := _acquire_projectile()
		if proj == null:
			return
		var offset_deg := (float(i) - half) * (MULTI_SPREAD_DEG / maxf(half, 1.0))
		var dir := base.rotated(deg_to_rad(offset_deg))
		proj.fire(
			player.global_position,
			dir,
			damage,
			KUNAI_SPEED * 0.92,
			KUNAI_LIFE,
			"katon_housenka",
			false,
			HIT_RADIUS * 0.9,
			0.0,
			0.85
		)
		proj.set_tint(Color(1.0, 0.45, 0.12, 1.0))


func _cast_large_projectile(damage: float, jutsu_id: String) -> void:
	var target: Node2D = swarm.nearest_enemy(player.global_position, 600.0)
	var dir: Vector2 = player.facing if target == null else (target.global_position - player.global_position)
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var proj := _acquire_projectile()
	if proj == null:
		return
	proj.fire(
		player.global_position,
		dir,
		damage,
		LARGE_SPEED,
		LARGE_LIFE,
		jutsu_id,
		true,
		LARGE_HIT_RADIUS,
		LARGE_KNOCKBACK,
		LARGE_SCALE
	)


func _cast_orbit_shuriken(damage: float) -> void:
	var proj := _acquire_projectile()
	if proj == null:
		return
	proj.fire_orbit(player, damage, SHURIKEN_LIFE, "shuriken_kage_bunshin", 54.0)


func _cast_orbital_impact(damage: float, jutsu_id: String) -> void:
	## Seek nearest foe; on contact AutoCast also spawns a small impact blast.
	var target: Node2D = swarm.nearest_enemy(player.global_position, 520.0)
	var proj := _acquire_projectile()
	if proj == null:
		return
	if target == null:
		var dir: Vector2 = player.facing if player.facing != Vector2.ZERO else Vector2.RIGHT
		proj.fire(
			player.global_position,
			dir,
			damage,
			ORBITAL_SPEED,
			ORBITAL_LIFE,
			jutsu_id,
			false,
			ORBITAL_HIT_RADIUS,
			0.0,
			1.6
		)
		proj.explode_on_hit = true
		proj.set_tint(Color(0.55, 0.95, 0.85, 1.0))
	else:
		proj.fire_seek(
			player.global_position,
			target,
			damage,
			ORBITAL_SPEED,
			ORBITAL_LIFE,
			jutsu_id,
			ORBITAL_HIT_RADIUS,
			true
		)


func _cast_random_target(damage: float, jutsu_id: String) -> void:
	## Lightning strike on a random living enemy (runtime for alvo aleatório).
	var target: Node2D = swarm.random_enemy(player.global_position, RANDOM_AIM_RANGE)
	if target == null:
		target = swarm.nearest_enemy(player.global_position, RANDOM_AIM_RANGE)
	if target == null:
		return
	var blast := _acquire_area()
	if blast == null:
		return
	blast.fire(target.global_position, damage, RANDOM_BLAST_RADIUS, RANDOM_BLAST_LIFE, jutsu_id, false)
	blast.set_tint(Color(0.55, 0.75, 1.0, 0.45), Color(0.85, 0.95, 1.0, 0.9))
	_apply_area_hits(blast, damage, true)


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


func _cast_barrier(damage: float, jutsu_id: String) -> void:
	## Earth wall ahead of facing; damages + light push on contact ticks.
	var dir: Vector2 = player.facing
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	var origin: Vector2 = player.global_position + dir * BARRIER_OFFSET
	var wall := _acquire_barrier()
	if wall == null:
		return
	wall.fire(origin, dir, damage, BARRIER_LENGTH, BARRIER_HALF_THICKNESS, BARRIER_LIFE, jutsu_id)
	_apply_barrier_hits(wall, true)


func _cast_heal(stats: Dictionary, jutsu_id: String) -> void:
	## Periodic self-heal. Prefers JSON `heal`; falls back to level-scaled amount.
	var amount := float(stats.get("heal", 0))
	if amount <= 0.0:
		var level := int(stats.get("level", 1))
		amount = 10.0 + float(level) * 2.0
	var pulse := _acquire_heal()
	if pulse:
		pulse.activate(player, amount, HEAL_PULSE_LIFE, jutsu_id)
	if player and player.has_method("heal"):
		player.heal(amount)


func _cast_summon(damage: float, jutsu_id: String, level: int) -> void:
	## Temporary allies from JSON invocação — clones chase; sapo slams then lingers.
	var count := _summon_count(jutsu_id, level)
	var slam := jutsu_id == "kuchiyose_sapo"
	var life := SUMMON_LIFE
	var speed := SUMMON_SPEED
	var radius := SUMMON_HIT_RADIUS
	var tint := Color(0.55, 0.72, 0.95, 0.72)
	var scale_mul := 1.0
	if slam:
		life = 2.4
		speed = 95.0
		radius = 28.0
		tint = Color(0.35, 0.62, 0.32, 0.85)
		scale_mul = 1.85
	elif jutsu_id == "tajuu_kage_bunshin":
		tint = Color(0.45, 0.65, 0.95, 0.55)
		scale_mul = 0.9
	for i in count:
		var ally := _acquire_summon()
		if ally == null:
			return
		var ang := TAU * float(i) / float(maxi(count, 1)) + float(i) * 0.35
		var offset := Vector2(cos(ang), sin(ang)) * SUMMON_SPAWN_RADIUS
		if slam:
			offset = player.facing.normalized() * 48.0 if player.facing != Vector2.ZERO else Vector2(48.0, 0.0)
		var at: Vector2 = player.global_position + offset
		ally.activate(at, damage, life, jutsu_id, radius, speed, slam, tint, scale_mul)
		if slam:
			_spawn_summon_slam(at, damage, jutsu_id)
		_apply_summon_hits(ally, true)


func _summon_count(jutsu_id: String, level: int) -> int:
	## Matches existing JSON copy (no new schema): +1 clone at Lv4/Lv8 for Kage Bunshin.
	match jutsu_id:
		"kage_bunshin":
			var n := 1
			if level >= 4:
				n += 1
			if level >= 8:
				n += 1
			return n
		"tajuu_kage_bunshin":
			return clampi(3 + int(floor(float(level - 1) / 3.0)), 3, 6)
		"kuchiyose_sapo":
			return 1
		_:
			return 1


func _spawn_summon_slam(at: Vector2, damage: float, jutsu_id: String) -> void:
	var blast := _acquire_area()
	if blast == null:
		return
	blast.fire(at, damage, FROG_SLAM_RADIUS, FROG_SLAM_LIFE, jutsu_id, false)
	blast.set_tint(Color(0.3, 0.55, 0.28, 0.4), Color(0.55, 0.85, 0.4, 0.85))
	_apply_area_hits(blast, damage, true)


func _tick_projectiles(delta: float) -> void:
	for proj in _projectiles:
		if not proj.active:
			continue
		if not proj.tick(delta):
			_inactive_projectiles.append(proj)
			continue
		var radius: float = maxf(float(proj.hit_radius), 4.0)
		var hits: Array = swarm.enemies_near(proj.global_position, radius)
		for enemy in hits:
			if proj.already_hit(enemy):
				continue
			proj.mark_hit(enemy)
			damage_system.hit_enemy(enemy, proj.damage, proj.global_position)
			if float(proj.knockback) > 0.0 and enemy.has_method("apply_knockback"):
				var push_dir: Vector2 = proj.velocity
				if push_dir == Vector2.ZERO:
					push_dir = enemy.global_position - player.global_position
				if push_dir != Vector2.ZERO:
					enemy.apply_knockback(push_dir.normalized() * float(proj.knockback))
			if proj.explode_on_hit:
				_spawn_impact_blast(proj.global_position, proj.damage * 0.55, proj.jutsu_id)
			if not proj.pierce:
				proj.deactivate()
				_inactive_projectiles.append(proj)
				break


func _spawn_impact_blast(at: Vector2, damage: float, jutsu_id: String) -> void:
	var blast := _acquire_area()
	if blast == null:
		return
	blast.fire(at, damage, ORBITAL_BLAST_RADIUS, ORBITAL_BLAST_LIFE, jutsu_id, false)
	blast.set_tint(Color(0.4, 0.95, 0.8, 0.4), Color(0.85, 1.0, 0.95, 0.85))
	_apply_area_hits(blast, damage, true)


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


func _tick_barriers(delta: float) -> void:
	for wall in _barriers:
		if not wall.active:
			continue
		if not wall.tick(delta):
			_inactive_barriers.append(wall)
			continue
		if wall.should_apply_tick():
			wall.clear_hits()
			_apply_barrier_hits(wall, false)


func _tick_heals(delta: float) -> void:
	for pulse in _heals:
		if not pulse.active:
			continue
		if not pulse.tick(delta):
			_inactive_heals.append(pulse)


func _tick_summons(delta: float) -> void:
	for ally in _summons:
		if not ally.active:
			continue
		var toward := Vector2.ZERO
		var foe: Node2D = swarm.nearest_enemy(ally.global_position, SUMMON_SEEK_RANGE)
		if foe:
			toward = foe.global_position - ally.global_position
		elif player:
			toward = player.global_position - ally.global_position
		if not ally.tick(delta, toward):
			_inactive_summons.append(ally)
			continue
		if ally.should_apply_tick():
			ally.clear_hits()
			_apply_summon_hits(ally, false)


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


func _apply_barrier_hits(wall: Node2D, mark_once: bool) -> void:
	var candidates: Array = swarm.enemies_near(wall.midpoint(), wall.query_radius())
	for enemy in candidates:
		if not wall.contains_point(enemy.global_position):
			continue
		if mark_once and wall.already_hit(enemy):
			continue
		if mark_once or not wall.already_hit(enemy):
			wall.mark_hit(enemy)
			damage_system.hit_enemy(enemy, wall.damage, enemy.global_position)
		if enemy.has_method("apply_knockback"):
			enemy.apply_knockback(wall.direction * BARRIER_PUSH)


func _apply_summon_hits(ally: Node2D, mark_once: bool) -> void:
	var hits: Array = swarm.enemies_near(ally.global_position, ally.hit_radius)
	for enemy in hits:
		if mark_once and ally.already_hit(enemy):
			continue
		if mark_once:
			ally.mark_hit(enemy)
		elif ally.already_hit(enemy):
			continue
		else:
			ally.mark_hit(enemy)
		damage_system.hit_enemy(enemy, ally.damage, ally.global_position)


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


func _acquire_barrier() -> Node2D:
	if _inactive_barriers.is_empty():
		return null
	return _inactive_barriers.pop_back()


func _acquire_heal() -> Node2D:
	if _inactive_heals.is_empty():
		return null
	return _inactive_heals.pop_back()


func _acquire_summon() -> Node2D:
	if _inactive_summons.is_empty():
		return null
	return _inactive_summons.pop_back()
