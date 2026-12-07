extends Node
## Hit resolution, player contact, death → chakra pickup, XP / level-up signal.

signal level_up(new_level: int)
signal player_defeated
signal chakra_gained(total_xp: float, level: int)

const XP_PER_LEVEL_BASE := 12.0
const XP_PER_LEVEL_GROWTH := 4.0
const XP_PER_KILL := 1.0

var player: Node2D
var swarm: Node
var _xp_to_next: float = XP_PER_LEVEL_BASE


func setup(p_player: Node2D, p_swarm: Node) -> void:
	player = p_player
	swarm = p_swarm
	_xp_to_next = _xp_needed_for(RunState.level)


func apply_player_contact(amount: float) -> void:
	if player and player.has_method("apply_contact_damage"):
		player.apply_contact_damage(amount)


func apply_attack_damage(amount: float) -> void:
	## Enemy pattern attacks (R/C). Honors dash i-frames; separate from contact CD.
	if player and player.has_method("apply_attack_damage"):
		player.apply_attack_damage(amount)
	elif player and player.has_method("apply_contact_damage"):
		player.apply_contact_damage(amount)


func hit_enemy(enemy: Node2D, amount: float, from_pos: Vector2 = Vector2.ZERO) -> bool:
	if enemy == null or not enemy.alive:
		return false
	var killed: bool = enemy.take_damage(amount)
	if killed:
		var drop_pos: Vector2 = enemy.global_position if from_pos == Vector2.ZERO else enemy.global_position
		swarm.notify_enemy_killed(enemy)
		swarm.spawn_pickup(drop_pos, XP_PER_KILL)
	return killed


func on_chakra_collected(amount: float) -> void:
	RunState.chakra_xp += amount
	RunState.special_charge = minf(1.0, RunState.special_charge + amount * 0.02)
	chakra_gained.emit(RunState.chakra_xp, RunState.level)
	while RunState.chakra_xp >= _xp_to_next:
		RunState.chakra_xp -= _xp_to_next
		RunState.level += 1
		_xp_to_next = _xp_needed_for(RunState.level)
		# Choice UI is owned by RunController / LevelUp — no auto-bump.
		level_up.emit(RunState.level)


func xp_progress() -> float:
	if _xp_to_next <= 0.0:
		return 1.0
	return clampf(RunState.chakra_xp / _xp_to_next, 0.0, 1.0)


func notify_player_died() -> void:
	RunState.phase = RunState.Phase.DEFEAT
	player_defeated.emit()


func _xp_needed_for(level: int) -> float:
	return XP_PER_LEVEL_BASE + float(maxi(0, level - 1)) * XP_PER_LEVEL_GROWTH
