extends Node
## Enemy attack AI from enemies_config: kind R/C, pattern shapes, telegraph.
## Swarm owns movement + contact pressure; this owns timed attacks only.
## Bosses: phases (hp_threshold) + extras on a slower cadence (every EXTRA_CADENCE).

const TelegraphScript := preload("res://scripts/entities/attack_telegraph.gd")
const HazardScript := preload("res://scripts/entities/attack_hazard.gd")
const PlaceholderLook := preload("res://scripts/systems/placeholder_look.gd")

const TELEGRAPH_POOL := 64
const HAZARD_POOL := 24
const BASE_DAMAGE := 6.0
const R_WINDUP := 0.12
const RECOVERY := 0.35
const COOLDOWN_R := 1.1
const COOLDOWN_C := 2.2
## Every Nth resolved pick prefers an extra (if any in range). Main attacks otherwise.
const EXTRA_CADENCE := 3
const PULL_SPEED := 110.0

const SUPPORTED_PATTERNS := {
	"melee": true,
	"circle": true,
	"cone": true,
	"arc": true,
	"line": true,
	"teleport": true,
	"fan": true,
	"pull": true,
	"meteor": true,
	"arena_half": true,
	"trap": true,
	"arena_shrink": true,
	"clone_shadow": true,
}

const MELEE_RADIUS := 28.0
const CIRCLE_RADIUS := 72.0
const CONE_LENGTH := 110.0
const CONE_HALF_ANGLE := 0.55
const ARC_RADIUS := 78.0
const ARC_HALF_ANGLE := 1.05
const LINE_LENGTH := 140.0
const LINE_HALF_WIDTH := 16.0
const FAN_RADIUS := 100.0
const FAN_HALF_ANGLE := 1.35
const PULL_RADIUS := 96.0
const METEOR_RADIUS := 120.0
const ARENA_HALF_REACH := 420.0
const ARENA_HALF_WIDTH := 280.0
const TELEPORT_MELEE := 34.0
const TELEPORT_OFFSET := 42.0
const TRAP_RADIUS := 58.0
const TRAP_DURATION := 2.4
const TRAP_TICK := 0.4
const TRAP_SLOW_MULT := 0.45
const TRAP_SLOW_SEC := 0.35
const ARENA_SAFE_RADIUS := 130.0
const ARENA_OUTER_RADIUS := 270.0
const ARENA_SHRINK_DURATION := 3.0
const ARENA_SHRINK_TICK := 0.35
const CLONE_OFFSET := 48.0
const CLONE_RADIUS := 42.0

## Pattern → max start range (must be near enough to commit).
const START_RANGE := {
	"melee": 36.0,
	"circle": 88.0,
	"cone": 150.0,
	"arc": 120.0,
	"line": 170.0,
	"teleport": 220.0,
	"fan": 150.0,
	"pull": 180.0,
	"meteor": 9999.0,
	"arena_half": 9999.0,
	"trap": 260.0,
	"arena_shrink": 9999.0,
	"clone_shadow": 220.0,
}

enum Phase { IDLE, WINDUP, TELEGRAPH, RECOVERY }

var player: Node2D
var damage_system: Node
var _world: Node2D
var _telegraphs: Array = []
var _inactive_telegraphs: Array = []
var _hazards: Array = []
var _inactive_hazards: Array = []
## enemy instance_id -> runtime attack state
var _states: Dictionary = {}

# Smoke / debug counters
var telegraphs_started: int = 0
var attacks_resolved: int = 0
var hits_landed: int = 0
var hits_dodged: int = 0
var attacks_skipped: int = 0
var phase_switches: int = 0
var extras_used: int = 0
var exotic_resolved: int = 0
var hazards_spawned: int = 0
var hazard_ticks: int = 0


func setup(p_player: Node2D, p_world: Node2D, p_damage: Node) -> void:
	player = p_player
	_world = p_world
	damage_system = p_damage
	_build_pools()
	_states.clear()
	telegraphs_started = 0
	attacks_resolved = 0
	hits_landed = 0
	hits_dodged = 0
	attacks_skipped = 0
	phase_switches = 0
	extras_used = 0
	exotic_resolved = 0
	hazards_spawned = 0
	hazard_ticks = 0


func _build_pools() -> void:
	for i in TELEGRAPH_POOL:
		var t: Node2D = TelegraphScript.new()
		_world.add_child(t)
		t.deactivate()
		_telegraphs.append(t)
		_inactive_telegraphs.append(t)
	for i in HAZARD_POOL:
		var h: Node2D = HazardScript.new()
		_world.add_child(h)
		h.deactivate()
		_hazards.append(h)
		_inactive_hazards.append(h)


func register_enemy(enemy: Node2D, attack_defs: Array, enemy_def: Dictionary = {}) -> void:
	if enemy == null:
		return
	var phases: Array = []
	if enemy_def.has("phases") and enemy_def.get("phases") is Array:
		phases = (enemy_def.get("phases") as Array).duplicate(true)
	var filtered_main: Array = _filter_attack_list(attack_defs)
	var filtered_extras: Array = []
	if enemy_def.has("extras"):
		filtered_extras = _filter_attack_list(enemy_def.get("extras", []))
	elif not phases.is_empty():
		# Phase bosses: seed from first applicable phase (HP full at spawn).
		pass
	var id := enemy.get_instance_id()
	_states[id] = {
		"enemy": enemy,
		"enemy_def": enemy_def,
		"phases": phases,
		"phase_index": -1,
		"phase_id": "",
		"attacks": filtered_main,
		"extras": filtered_extras,
		"phase": Phase.IDLE,
		"timer": randf_range(0.4, 1.2),
		"cooldown": 0.0,
		"current": {},
		"aim": Vector2.RIGHT,
		"origin": Vector2.ZERO,
		"telegraph": null,
		"next_index": 0,
		"extra_next_index": 0,
		"picks_since_extra": 0,
		"from_extra": false,
	}
	if not phases.is_empty():
		_apply_boss_phase( _states[id], enemy, true)


func unregister_enemy(enemy: Node2D) -> void:
	if enemy == null:
		return
	var id := enemy.get_instance_id()
	if not _states.has(id):
		return
	var st: Dictionary = _states[id]
	_release_telegraph(st)
	_states.erase(id)


func tick(delta: float) -> void:
	if player == null or (RunState.phase != RunState.Phase.PLAYING and RunState.phase != RunState.Phase.BOSS):
		return
	var dead_ids: Array = []
	for id in _states.keys():
		var st: Dictionary = _states[id]
		var enemy: Node2D = st.get("enemy")
		if enemy == null or not is_instance_valid(enemy) or not enemy.alive:
			_release_telegraph(st)
			dead_ids.append(id)
			continue
		if not (st.get("phases", []) as Array).is_empty():
			_apply_boss_phase(st, enemy, false)
		_tick_enemy(st, enemy, delta)
	for id in dead_ids:
		_states.erase(id)
	_tick_orphan_telegraphs(delta)
	_tick_hazards(delta)


func force_begin_attack(enemy: Node2D, attack_id: String) -> bool:
	## Test helper: start a specific attack immediately (ignores cooldown/range).
	if enemy == null or not _states.has(enemy.get_instance_id()):
		return false
	var st: Dictionary = _states[enemy.get_instance_id()]
	var chosen: Dictionary = {}
	for entry in st.get("attacks", []):
		if str(entry.get("id", "")) == attack_id:
			chosen = entry
			break
	if chosen.is_empty():
		for entry in st.get("extras", []):
			if str(entry.get("id", "")) == attack_id:
				chosen = entry
				st["from_extra"] = true
				break
	if chosen.is_empty():
		return false
	_release_telegraph(st)
	st["current"] = chosen
	st["cooldown"] = 0.0
	_commit_attack(st, enemy, chosen)
	return true


func force_short_windup(enemy: Node2D, seconds: float = 0.2) -> bool:
	## Test helper: clamp current WINDUP/TELEGRAPH timer (long boss telegraphs in headless).
	if enemy == null or not _states.has(enemy.get_instance_id()):
		return false
	var st: Dictionary = _states[enemy.get_instance_id()]
	var phase: int = int(st.get("phase", Phase.IDLE))
	if phase != Phase.WINDUP and phase != Phase.TELEGRAPH:
		return false
	st["timer"] = maxf(0.05, seconds)
	return true


func enemy_attack_phase(enemy: Node2D) -> int:
	if enemy == null or not _states.has(enemy.get_instance_id()):
		return Phase.IDLE
	return int(_states[enemy.get_instance_id()].get("phase", Phase.IDLE))


func supported_attack_count(enemy: Node2D) -> int:
	if enemy == null or not _states.has(enemy.get_instance_id()):
		return 0
	var st: Dictionary = _states[enemy.get_instance_id()]
	return (st.get("attacks", []) as Array).size() + (st.get("extras", []) as Array).size()


func boss_phase_id(enemy: Node2D) -> String:
	if enemy == null or not _states.has(enemy.get_instance_id()):
		return ""
	return str(_states[enemy.get_instance_id()].get("phase_id", ""))


func clear_hazards() -> void:
	## Test helper: drop all linger zones (avoid killing the player mid-smoke).
	for h in _hazards:
		if h.active:
			h.deactivate()
		if h not in _inactive_hazards:
			_inactive_hazards.append(h)


func attack_ids_for(enemy: Node2D) -> Array:
	if enemy == null or not _states.has(enemy.get_instance_id()):
		return []
	var out: Array = []
	var st: Dictionary = _states[enemy.get_instance_id()]
	for entry in st.get("attacks", []):
		out.append(str(entry.get("id", "")))
	for entry in st.get("extras", []):
		out.append(str(entry.get("id", "")))
	return out


func _tick_enemy(st: Dictionary, enemy: Node2D, delta: float) -> void:
	var phase: int = int(st.get("phase", Phase.IDLE))
	match phase:
		Phase.IDLE:
			var cd: float = float(st.get("cooldown", 0.0)) - delta
			st["cooldown"] = cd
			if cd > 0.0:
				return
			var attack := _pick_attack(st, enemy)
			if attack.is_empty():
				st["cooldown"] = 0.35
				return
			_commit_attack(st, enemy, attack)
		Phase.WINDUP:
			st["timer"] = float(st.get("timer", 0.0)) - delta
			_update_live_aim(st, enemy)
			_tick_pull_effect(st, delta)
			if float(st.get("timer", 0.0)) <= 0.0:
				_resolve_hit(st, enemy)
				_enter_recovery(st)
		Phase.TELEGRAPH:
			st["timer"] = float(st.get("timer", 0.0)) - delta
			_update_live_aim(st, enemy)
			_tick_pull_effect(st, delta)
			var tel: Node2D = st.get("telegraph")
			if tel and is_instance_valid(tel):
				var pulse := 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.012))
				tel.refresh_pose(st.get("origin", enemy.global_position), st.get("aim", Vector2.RIGHT))
				tel.tick(delta, pulse)
			if float(st.get("timer", 0.0)) <= 0.0:
				_resolve_hit(st, enemy)
				if tel and is_instance_valid(tel):
					tel.flash_hit()
				_enter_recovery(st)
		Phase.RECOVERY:
			st["timer"] = float(st.get("timer", 0.0)) - delta
			var tel_r: Node2D = st.get("telegraph")
			if tel_r and is_instance_valid(tel_r):
				if not tel_r.tick(delta):
					_release_telegraph(st)
			if float(st.get("timer", 0.0)) <= 0.0:
				_release_telegraph(st)
				st["phase"] = Phase.IDLE
				st["current"] = {}
				st["from_extra"] = false


func _commit_attack(st: Dictionary, enemy: Node2D, attack: Dictionary) -> void:
	st["current"] = attack
	var pattern := str(attack.get("pattern", "melee"))
	var aim := _aim_at_player(enemy)
	st["aim"] = aim
	st["origin"] = _origin_for_pattern(pattern, enemy, aim)
	var kind := str(attack.get("kind", "R")).to_upper()
	# Boss extras use "special" sheets; main kit + fodder/elite use "attack".
	var use_special := bool(st.get("from_extra", false)) and str(enemy.role) == "boss"
	if enemy.has_method("play_attack_anim"):
		var anim_dur := 0.45
		if kind == "C":
			anim_dur = maxf(0.35, float(attack.get("telegraph_sec", 1.0)))
		enemy.play_attack_anim(use_special, anim_dur)
	if kind == "C":
		var telegraph_sec := float(attack.get("telegraph_sec", 1.0))
		st["phase"] = Phase.TELEGRAPH
		st["timer"] = maxf(0.15, telegraph_sec)
		st["cooldown"] = COOLDOWN_C + telegraph_sec
		_spawn_telegraph(st, pattern, aim)
		telegraphs_started += 1
	else:
		st["phase"] = Phase.WINDUP
		st["timer"] = R_WINDUP
		st["cooldown"] = COOLDOWN_R
		# Brief telegraph flash for R so shape is readable.
		_spawn_telegraph(st, pattern, aim)
		var tel: Node2D = st.get("telegraph")
		if tel:
			tel.set_telegraph_pulse(0.7)
	if bool(st.get("from_extra", false)):
		extras_used += 1


func _origin_for_pattern(pattern: String, enemy: Node2D, aim: Vector2) -> Vector2:
	match pattern:
		"meteor", "trap":
			# Bubble / meteor locks on the player at commit (fair C telegraph).
			if player:
				return player.global_position
			return enemy.global_position
		"teleport":
			return _teleport_destination(enemy)
		"clone_shadow":
			return _clone_shadow_origin(enemy)
		"arena_half", "arena_shrink":
			return enemy.global_position
		_:
			return enemy.global_position


func _clone_shadow_origin(enemy: Node2D) -> Vector2:
	if player == null:
		return enemy.global_position
	var side := Vector2.RIGHT
	var away: Vector2 = player.global_position - enemy.global_position
	if away.length_squared() > 0.0001:
		side = Vector2(-away.y, away.x).normalized()
	elif "facing" in player:
		var f: Vector2 = player.facing
		if f.length_squared() > 0.0001:
			side = Vector2(-f.y, f.x).normalized()
	return player.global_position + side * CLONE_OFFSET


func _teleport_destination(enemy: Node2D) -> Vector2:
	if player == null:
		return enemy.global_position
	var behind := Vector2.LEFT
	if "facing" in player:
		var f: Vector2 = player.facing
		if f.length_squared() > 0.0001:
			behind = -f.normalized()
		else:
			behind = -(player.global_position - enemy.global_position).normalized()
	else:
		var away: Vector2 = player.global_position - enemy.global_position
		if away.length_squared() > 0.0001:
			behind = -away.normalized()
	return player.global_position + behind * TELEPORT_OFFSET


func _pick_attack(st: Dictionary, enemy: Node2D) -> Dictionary:
	if player == null:
		return {}
	var dist := enemy.global_position.distance_to(player.global_position)
	var picks := int(st.get("picks_since_extra", 0))
	var try_extra := picks >= EXTRA_CADENCE - 1
	if try_extra:
		var extra := _pick_from_list(st, st.get("extras", []), dist, "extra_next_index")
		if not extra.is_empty():
			st["picks_since_extra"] = 0
			st["from_extra"] = true
			return extra
	var main := _pick_from_list(st, st.get("attacks", []), dist, "next_index")
	if not main.is_empty():
		st["picks_since_extra"] = picks + 1
		st["from_extra"] = false
		return main
	# Fallback: try extras even off-cadence if main pool out of range.
	var fallback := _pick_from_list(st, st.get("extras", []), dist, "extra_next_index")
	if not fallback.is_empty():
		st["picks_since_extra"] = 0
		st["from_extra"] = true
	return fallback


func _pick_from_list(st: Dictionary, attacks: Array, dist: float, index_key: String) -> Dictionary:
	if attacks.is_empty():
		return {}
	var n := attacks.size()
	var start := int(st.get(index_key, 0)) % n
	for offset in n:
		var idx := (start + offset) % n
		var attack: Dictionary = attacks[idx]
		var pattern := str(attack.get("pattern", ""))
		var need := float(START_RANGE.get(pattern, 80.0))
		if dist <= need:
			st[index_key] = (idx + 1) % n
			return attack
	return {}


func _enter_recovery(st: Dictionary) -> void:
	st["phase"] = Phase.RECOVERY
	st["timer"] = RECOVERY
	attacks_resolved += 1
	var enemy_node: Node2D = st.get("enemy")
	if enemy_node and is_instance_valid(enemy_node) and enemy_node.has_method("clear_attack_anim"):
		enemy_node.clear_attack_anim()
	var attack: Dictionary = st.get("current", {})
	var pattern := str(attack.get("pattern", ""))
	if pattern in ["teleport", "fan", "pull", "meteor", "arena_half", "trap", "arena_shrink", "clone_shadow"]:
		exotic_resolved += 1


func _resolve_hit(st: Dictionary, enemy: Node2D) -> void:
	if player == null or damage_system == null:
		return
	var attack: Dictionary = st.get("current", {})
	if attack.is_empty():
		return
	var pattern := str(attack.get("pattern", "melee"))
	var origin: Vector2 = st.get("origin", enemy.global_position)
	var aim: Vector2 = st.get("aim", _aim_at_player(enemy))
	if pattern == "teleport":
		var dest := origin
		enemy.global_position = dest
		st["origin"] = dest
		# Melee check from new position after blink.
		origin = dest
	# Trap / arena_shrink: telegraph ends → lingering hazard (continuous ticks).
	if pattern == "trap":
		_spawn_trap_hazard(origin, attack)
		return
	if pattern == "arena_shrink":
		_spawn_arena_hazard(origin, attack)
		return
	# Pack slash_arc on directed melee swings (visual only — hit test stays polygon-fair).
	if pattern in ["melee", "arc", "fan", "line", "cone"]:
		_spawn_slash_visual(origin, aim, pattern)
	if not _player_in_pattern(pattern, origin, aim):
		return
	_apply_pattern_damage(_damage_for(attack))


func _apply_pattern_damage(amount: float, apply_slow_mult: float = 1.0, apply_slow_sec: float = 0.0) -> void:
	if player == null or damage_system == null:
		return
	var before_hp := RunState.hp
	var was_invuln := false
	if "invulnerable" in player:
		was_invuln = bool(player.invulnerable)
	if damage_system.has_method("apply_attack_damage"):
		damage_system.apply_attack_damage(amount)
	else:
		damage_system.apply_player_contact(amount)
	if was_invuln or is_equal_approx(RunState.hp, before_hp):
		hits_dodged += 1
	elif RunState.hp < before_hp:
		hits_landed += 1
		if apply_slow_sec > 0.0 and player.has_method("apply_slow"):
			player.apply_slow(apply_slow_mult, apply_slow_sec)


func _damage_for(attack: Dictionary) -> float:
	var scale_map: Dictionary = ConfigLoader.enemies.get("damage_scale", {})
	var label := str(attack.get("damage", "baixo"))
	var mult := float(scale_map.get(label, 1.0))
	return BASE_DAMAGE * mult


func _player_in_pattern(pattern: String, origin: Vector2, aim: Vector2) -> bool:
	var ppos := player.global_position
	var to_p := ppos - origin
	var dist := to_p.length()
	match pattern:
		"melee", "teleport":
			return dist <= MELEE_RADIUS + 14.0 if pattern == "melee" else dist <= TELEPORT_MELEE + 14.0
		"circle", "pull":
			var r := CIRCLE_RADIUS if pattern == "circle" else PULL_RADIUS
			return dist <= r + 10.0
		"cone":
			return _in_wedge(to_p, aim, CONE_LENGTH + 10.0, CONE_HALF_ANGLE)
		"arc":
			return _in_wedge(to_p, aim, ARC_RADIUS + 10.0, ARC_HALF_ANGLE)
		"fan":
			return _in_wedge(to_p, aim, FAN_RADIUS + 10.0, FAN_HALF_ANGLE)
		"line":
			return _in_line(to_p, aim, LINE_LENGTH + 10.0, LINE_HALF_WIDTH + 8.0)
		"meteor", "trap":
			var r := METEOR_RADIUS if pattern == "meteor" else TRAP_RADIUS
			return dist <= r + 10.0
		"clone_shadow":
			return dist <= CLONE_RADIUS + 10.0
		"arena_half":
			if dist > ARENA_HALF_REACH + 40.0:
				return false
			var a := aim.normalized()
			return to_p.dot(a) >= -8.0
		"arena_shrink":
			return dist >= ARENA_SAFE_RADIUS - 6.0 and dist <= ARENA_OUTER_RADIUS + 14.0
		_:
			return false


func _in_wedge(to_p: Vector2, aim: Vector2, reach: float, half_ang: float) -> bool:
	var dist := to_p.length()
	if dist > reach or dist < 0.001:
		return dist <= 12.0
	var a := aim.normalized()
	var dir := to_p / dist
	return dir.dot(a) >= cos(half_ang)


func _in_line(to_p: Vector2, aim: Vector2, reach: float, half_width: float) -> bool:
	var a := aim.normalized()
	var along := to_p.dot(a)
	if along < -8.0 or along > reach:
		return false
	var lateral := absf(to_p.cross(a))
	return lateral <= half_width


func _aim_at_player(enemy: Node2D) -> Vector2:
	if player == null:
		return Vector2.RIGHT
	var v: Vector2 = player.global_position - enemy.global_position
	if v.length_squared() < 0.0001:
		return Vector2.RIGHT
	return v.normalized()


func _update_live_aim(st: Dictionary, enemy: Node2D) -> void:
	## C: aim + origin locked at commit (fair telegraph). R: track the player.
	var attack: Dictionary = st.get("current", {})
	var kind := str(attack.get("kind", "R")).to_upper()
	if kind == "C":
		return
	var pattern := str(attack.get("pattern", "melee"))
	st["aim"] = _aim_at_player(enemy)
	# R exotic origins that track during windup.
	if pattern in ["teleport", "meteor", "trap", "clone_shadow"]:
		st["origin"] = _origin_for_pattern(pattern, enemy, st.get("aim", Vector2.RIGHT))
	elif pattern == "arena_shrink" or pattern == "arena_half":
		st["origin"] = enemy.global_position
	else:
		st["origin"] = enemy.global_position


func _tick_pull_effect(st: Dictionary, delta: float) -> void:
	var attack: Dictionary = st.get("current", {})
	if str(attack.get("pattern", "")) != "pull":
		return
	if player == null:
		return
	if "invulnerable" in player and bool(player.invulnerable):
		return
	var origin: Vector2 = st.get("origin", Vector2.ZERO)
	var to_o: Vector2 = origin - player.global_position
	var d := to_o.length()
	if d < 4.0 or d > PULL_RADIUS * 1.35:
		return
	player.global_position += to_o.normalized() * PULL_SPEED * delta


func _spawn_telegraph(st: Dictionary, pattern: String, aim: Vector2) -> void:
	_release_telegraph(st)
	if _inactive_telegraphs.is_empty():
		return
	var tel: Node2D = _inactive_telegraphs.pop_back()
	var p_enum := _pattern_enum(pattern)
	var radius := CIRCLE_RADIUS
	var length := CONE_LENGTH
	var half := CONE_HALF_ANGLE
	match pattern:
		"melee":
			radius = MELEE_RADIUS
		"circle":
			radius = CIRCLE_RADIUS
		"cone":
			length = CONE_LENGTH
			half = CONE_HALF_ANGLE
			radius = CONE_LENGTH
		"arc":
			radius = ARC_RADIUS
			half = ARC_HALF_ANGLE
			length = ARC_RADIUS
		"line":
			length = LINE_LENGTH
			radius = LINE_HALF_WIDTH
		"fan":
			radius = FAN_RADIUS
			half = FAN_HALF_ANGLE
			length = FAN_RADIUS
		"pull":
			radius = PULL_RADIUS
		"meteor":
			radius = METEOR_RADIUS
		"teleport":
			radius = TELEPORT_MELEE + 8.0
		"arena_half":
			length = ARENA_HALF_REACH
			radius = ARENA_HALF_WIDTH
		"trap":
			radius = TRAP_RADIUS
		"arena_shrink":
			# Telegraph shows the safe core that will remain after forest shrink.
			radius = ARENA_SAFE_RADIUS
		"clone_shadow":
			radius = CLONE_RADIUS
	tel.show_telegraph(st.get("origin", Vector2.ZERO), p_enum, aim, radius, length, half)
	st["telegraph"] = tel


func _pattern_enum(pattern: String) -> int:
	match pattern:
		"melee":
			return TelegraphScript.Pattern.MELEE
		"circle":
			return TelegraphScript.Pattern.CIRCLE
		"cone":
			return TelegraphScript.Pattern.CONE
		"arc":
			return TelegraphScript.Pattern.ARC
		"line":
			return TelegraphScript.Pattern.LINE
		"fan":
			return TelegraphScript.Pattern.FAN
		"pull":
			return TelegraphScript.Pattern.PULL
		"meteor":
			return TelegraphScript.Pattern.METEOR
		"arena_half":
			return TelegraphScript.Pattern.ARENA_HALF
		"teleport":
			return TelegraphScript.Pattern.TELEPORT
		"trap":
			return TelegraphScript.Pattern.TRAP
		"arena_shrink":
			return TelegraphScript.Pattern.ARENA_SHRINK
		"clone_shadow":
			return TelegraphScript.Pattern.CLONE_SHADOW
		_:
			return TelegraphScript.Pattern.CIRCLE


func _spawn_trap_hazard(origin: Vector2, attack: Dictionary) -> void:
	if _inactive_hazards.is_empty():
		return
	var h: Node2D = _inactive_hazards.pop_back()
	var amount := _damage_for(attack) * 0.55
	h.activate_trap(
		origin,
		amount,
		TRAP_RADIUS,
		TRAP_DURATION,
		TRAP_TICK,
		TRAP_SLOW_MULT,
		TRAP_SLOW_SEC
	)
	hazards_spawned += 1
	# Immediate tick if the player is already inside the bubble.
	if player and h.player_in_hazard(player.global_position):
		_apply_pattern_damage(amount, TRAP_SLOW_MULT, TRAP_SLOW_SEC)
		hazard_ticks += 1
		h.arm_next_tick(TRAP_TICK)


func _spawn_arena_hazard(origin: Vector2, attack: Dictionary) -> void:
	if _inactive_hazards.is_empty():
		return
	var h: Node2D = _inactive_hazards.pop_back()
	var amount := _damage_for(attack) * 0.6
	h.activate_arena_ring(
		origin,
		amount,
		ARENA_SAFE_RADIUS,
		ARENA_OUTER_RADIUS,
		ARENA_SHRINK_DURATION,
		ARENA_SHRINK_TICK
	)
	hazards_spawned += 1
	if player and h.player_in_hazard(player.global_position):
		_apply_pattern_damage(amount)
		hazard_ticks += 1
		h.arm_next_tick(ARENA_SHRINK_TICK)


func _tick_hazards(delta: float) -> void:
	for h in _hazards:
		if not h.active:
			continue
		if not h.tick(delta):
			if h not in _inactive_hazards:
				_inactive_hazards.append(h)
			continue
		if not h.should_apply_tick():
			continue
		if player == null:
			continue
		if not h.player_in_hazard(player.global_position):
			continue
		var slow_m := float(h.slow_mult)
		var slow_s := float(h.slow_sec)
		_apply_pattern_damage(float(h.damage), slow_m, slow_s)
		hazard_ticks += 1


func _release_telegraph(st: Dictionary) -> void:
	var tel: Node2D = st.get("telegraph")
	if tel != null and is_instance_valid(tel):
		tel.deactivate()
		if tel not in _inactive_telegraphs:
			_inactive_telegraphs.append(tel)
	st["telegraph"] = null


func _tick_orphan_telegraphs(delta: float) -> void:
	for tel in _telegraphs:
		if not tel.active:
			continue
		# Active telegraphs owned by a state are ticked there; flash-only leftovers need drain.
		var owned := false
		for id in _states.keys():
			if _states[id].get("telegraph") == tel:
				owned = true
				break
		if owned:
			continue
		if not tel.tick(delta):
			if tel not in _inactive_telegraphs:
				_inactive_telegraphs.append(tel)


func _apply_boss_phase(st: Dictionary, enemy: Node2D, force: bool) -> void:
	var phases: Array = st.get("phases", [])
	if phases.is_empty():
		return
	var ratio := 1.0
	if float(enemy.max_hp) > 0.0:
		ratio = clampf(float(enemy.hp) / float(enemy.max_hp), 0.0, 1.0)
	var idx := _phase_index_for_hp(phases, ratio)
	if not force and idx == int(st.get("phase_index", -1)):
		return
	var prev := int(st.get("phase_index", -1))
	var phase_def: Dictionary = phases[idx]
	st["phase_index"] = idx
	st["phase_id"] = str(phase_def.get("id", ""))
	st["attacks"] = _filter_attack_list(phase_def.get("attacks", []))
	st["extras"] = _filter_attack_list(phase_def.get("extras", []))
	st["next_index"] = 0
	st["extra_next_index"] = 0
	if enemy.has_method("apply_boss_phase_look"):
		enemy.apply_boss_phase_look(str(st.get("phase_id", "")))
	# Drop in-flight attack on phase change so divina kit starts clean.
	if prev >= 0 and prev != idx:
		phase_switches += 1
		_release_telegraph(st)
		st["phase"] = Phase.IDLE
		st["current"] = {}
		st["cooldown"] = 0.4
		st["from_extra"] = false


func _phase_index_for_hp(phases: Array, hp_ratio: float) -> int:
	## Enter phase when hp_ratio <= threshold; among matches pick lowest threshold.
	var best_idx := 0
	var best_threshold := 999.0
	for i in phases.size():
		if not phases[i] is Dictionary:
			continue
		var th := float(phases[i].get("hp_threshold", 1.0))
		if hp_ratio <= th + 0.0001 and th <= best_threshold:
			best_threshold = th
			best_idx = i
	return best_idx


func _filter_attack_list(attack_defs: Array) -> Array:
	var filtered: Array = []
	for entry in attack_defs:
		if not entry is Dictionary:
			continue
		if not _attack_mvp_playable(entry):
			continue
		var pattern := str(entry.get("pattern", ""))
		if not SUPPORTED_PATTERNS.has(pattern):
			attacks_skipped += 1
			continue
		filtered.append(entry)
	return filtered


func _attack_mvp_playable(entry: Dictionary) -> bool:
	if entry.has("mvp_playable"):
		return bool(entry.get("mvp_playable"))
	return true


func _spawn_slash_visual(origin: Vector2, aim: Vector2, pattern: String) -> void:
	var parent: Node = player.get_parent() if player != null else null
	if parent == null:
		parent = get_parent()
	if parent == null:
		return
	var scale_mul := 1.35
	match pattern:
		"arc", "fan":
			scale_mul = 1.7
		"line", "cone":
			scale_mul = 1.5
		_:
			scale_mul = 1.25
	var at := origin + aim.normalized() * 18.0
	PlaceholderLook.spawn_slash_fx(parent, at, aim, scale_mul)


static func filter_supported_attacks(attack_defs: Array) -> Array:
	var out: Array = []
	for entry in attack_defs:
		if not entry is Dictionary:
			continue
		if entry.has("mvp_playable") and not bool(entry.get("mvp_playable")):
			continue
		var pattern := str(entry.get("pattern", ""))
		if SUPPORTED_PATTERNS.has(pattern):
			out.append(entry)
	return out
