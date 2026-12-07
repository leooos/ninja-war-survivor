extends Node2D
## Run scene root: wires systems, player, HUD, level-up choice. Esc → Menu.

const PlayerScript := preload("res://scripts/entities/player.gd")
const HudScript := preload("res://scripts/ui/hud.gd")
const LevelUpScript := preload("res://scripts/ui/level_up.gd")
const VirtualControlsScript := preload("res://scripts/ui/virtual_controls.gd")

@onready var auto_cast: Node = $Systems/AutoCast
@onready var wave_director: Node = $Systems/WaveDirector
@onready var swarm: Node = $Systems/Swarm
@onready var damage: Node = $Systems/Damage
@onready var special: Node = $Systems/Special
@onready var enemy_attacks: Node = $Systems/EnemyAttacks
@onready var camera: Camera2D = $Camera2D

var player: Node2D
var hud: CanvasLayer
var level_up_ui: CanvasLayer
var virtual_controls: CanvasLayer
var _world: Node2D
var _arena: Node2D
var _ended: bool = false
var _pending_level_ups: int = 0
var _phase_before_level_up: int = RunState.Phase.PLAYING


func _ready() -> void:
	_world = Node2D.new()
	_world.name = "World"
	add_child(_world)
	move_child(_world, 0)

	_draw_arena()
	player = PlayerScript.new()
	player.name = "Player"
	_world.add_child(player)
	player.global_position = Vector2.ZERO
	player.died.connect(_on_player_died)
	player.hp_changed.connect(_on_hp_changed)

	camera.reparent(player)
	camera.position = Vector2.ZERO
	camera.make_current()

	enemy_attacks.setup(player, _world, damage)
	swarm.setup(player, _world, damage, enemy_attacks)
	damage.setup(player, swarm)
	auto_cast.setup(player, swarm, damage, _world)
	special.setup(player, swarm, damage)
	special.activated.connect(_on_special_activated)
	wave_director.setup(swarm, player)
	wave_director.set_viewport_size(get_viewport().get_visible_rect().size)
	if wave_director.has_signal("victory"):
		wave_director.victory.connect(_on_victory)

	hud = HudScript.new()
	add_child(hud)
	hud.bind(player, swarm, damage, wave_director, special)

	# Touch overlay (layer 30): below LevelUp (40), above HUD (20). Non-blocking when hidden.
	virtual_controls = VirtualControlsScript.new()
	virtual_controls.name = "VirtualControls"
	add_child(virtual_controls)

	level_up_ui = LevelUpScript.new()
	level_up_ui.name = "LevelUp"
	add_child(level_up_ui)
	level_up_ui.choice_applied.connect(_on_level_up_choice)

	damage.level_up.connect(_on_level_up)
	damage.player_defeated.connect(_on_player_died)

	print(
		"Run: WaveDirector + AutoCast + Especial + LevelUp + VirtualControls — phase=%s wave=%d | move WASD/Arrows/stick, Dash=Space/Shift/A, Especial=E/F/B | jutsus=%s"
		% [RunState.current_phase_id, RunState.current_wave, RunState.active_jutsus]
	)


func _process(delta: float) -> void:
	if _ended:
		return
	if RunState.phase != RunState.Phase.PLAYING and RunState.phase != RunState.Phase.BOSS:
		return
	wave_director.set_viewport_size(get_viewport().get_visible_rect().size)
	wave_director.tick(delta)
	swarm.tick(delta)
	enemy_attacks.tick(delta)
	auto_cast.tick(delta)
	special.tick(delta)
	if hud:
		hud.refresh()


func _unhandled_input(event: InputEvent) -> void:
	if RunState.phase == RunState.Phase.LEVEL_UP:
		# Choice keys handled by LevelUp UI; Esc still leaves the run.
		if event.is_action_pressed("ui_cancel"):
			Game.end_run_to_menu()
		return
	if event.is_action_pressed("ui_cancel"):
		Game.end_run_to_menu()
		return
	if event.is_action_pressed("special"):
		if special and special.try_activate():
			get_viewport().set_input_as_handled()


func _on_hp_changed(_current: float, _maximum: float) -> void:
	if hud:
		hud.refresh()


func _on_level_up(new_level: int) -> void:
	_pending_level_ups += 1
	if hud:
		hud.flash_level_up(new_level)
	if RunState.phase != RunState.Phase.LEVEL_UP:
		_begin_level_up_choice()


func _begin_level_up_choice() -> void:
	if _ended:
		return
	if _pending_level_ups <= 0:
		return
	if RunState.phase != RunState.Phase.LEVEL_UP:
		_phase_before_level_up = RunState.phase
	RunState.phase = RunState.Phase.LEVEL_UP
	var offers: Array = RunState.build_level_up_offers(3)
	if offers.is_empty():
		# All supported jutsus maxed — consume the pending level without a pick.
		_pending_level_ups = maxi(0, _pending_level_ups - 1)
		_resume_after_level_up()
		return
	level_up_ui.open_with_offers(offers)


func _on_level_up_choice(choice: Dictionary) -> void:
	_pending_level_ups = maxi(0, _pending_level_ups - 1)
	if hud:
		hud.refresh()
		var kind := str(choice.get("kind", ""))
		var label := str(choice.get("name", choice.get("id", "?")))
		if kind == "evolution":
			hud.flash_level_up_choice("✦ %s" % label)
		elif kind == "upgrade":
			hud.flash_level_up_choice("↑ %s Lv%d" % [label, int(choice.get("to_level", 1))])
		else:
			hud.flash_level_up_choice("+ %s" % label)
	_resume_after_level_up()


func _resume_after_level_up() -> void:
	if _ended:
		return
	if _pending_level_ups > 0:
		_begin_level_up_choice()
		return
	if RunState.phase == RunState.Phase.LEVEL_UP:
		if _phase_before_level_up == RunState.Phase.BOSS:
			RunState.phase = RunState.Phase.BOSS
		else:
			RunState.phase = RunState.Phase.PLAYING


func _on_special_activated(_id: String, transform_name: String) -> void:
	if hud and hud.has_method("flash_special"):
		hud.flash_special(transform_name)


func _on_player_died() -> void:
	if _ended:
		return
	_ended = true
	RunState.phase = RunState.Phase.DEFEAT
	if hud:
		hud.show_defeat()
	await get_tree().create_timer(2.0).timeout
	Game.end_run_to_menu()


func _on_victory() -> void:
	if _ended:
		return
	_ended = true
	RunState.phase = RunState.Phase.VICTORY
	if hud:
		hud.show_victory()
	await get_tree().create_timer(2.5).timeout
	Game.end_run_to_menu()


func _draw_arena() -> void:
	_arena = Node2D.new()
	_arena.name = "Arena"
	_world.add_child(_arena)
	# Soft ground grid so motion is readable without art assets.
	var bg := Polygon2D.new()
	var half := 2000.0
	bg.polygon = PackedVector2Array([
		Vector2(-half, -half),
		Vector2(half, -half),
		Vector2(half, half),
		Vector2(-half, half),
	])
	bg.color = Color(0.09, 0.12, 0.14, 1.0)
	_arena.add_child(bg)
	for i in range(-8, 9):
		var h := Line2D.new()
		h.width = 1.0
		h.default_color = Color(0.15, 0.2, 0.22, 0.7)
		h.points = PackedVector2Array([Vector2(-half, i * 240.0), Vector2(half, i * 240.0)])
		_arena.add_child(h)
		var v := Line2D.new()
		v.width = 1.0
		v.default_color = Color(0.15, 0.2, 0.22, 0.7)
		v.points = PackedVector2Array([Vector2(i * 240.0, -half), Vector2(i * 240.0, half)])
		_arena.add_child(v)
