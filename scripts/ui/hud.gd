extends CanvasLayer
## Minimal HUD: HP, XP, dash, especial, wave, enemy count, controls.

var player: Node2D
var swarm: Node
var damage: Node
var wave_director: Node
var special: Node

var _root: Control
var _hp: ProgressBar
var _xp: ProgressBar
var _dash: ProgressBar
var _special: ProgressBar
var _info: Label
var _toast: Label
var _defeat: Label
var _victory: Label


func _ready() -> void:
	layer = 20
	_build()


func bind(p_player: Node2D, p_swarm: Node, p_damage: Node, p_wave: Node, p_special: Node = null) -> void:
	player = p_player
	swarm = p_swarm
	damage = p_damage
	wave_director = p_wave
	special = p_special
	refresh()


func refresh() -> void:
	if _hp == null:
		return
	_hp.max_value = maxf(1.0, RunState.max_hp)
	_hp.value = RunState.hp
	_xp.max_value = 1.0
	_xp.value = damage.xp_progress() if damage else 0.0
	if player and player.has_method("dash_cooldown_ratio"):
		_dash.value = player.dash_cooldown_ratio()
	_special.max_value = 1.0
	_special.value = RunState.special_charge
	var jutsu_bits: PackedStringArray = PackedStringArray()
	for slot in RunState.active_jutsus:
		jutsu_bits.append("%s Lv%d" % [slot.get("name", slot.get("id")), int(slot.get("level", 1))])
	var phase_name := RunState.current_phase_id
	if wave_director and wave_director.has_method("current_phase_name"):
		phase_name = wave_director.current_phase_name()
	var special_hint := "Especial pronto (E/F)" if RunState.special_charge >= 1.0 else "Especial charging"
	if special and special.has_method("is_active") and special.is_active():
		special_hint = "Transform: %s" % special.active_transform_id()
	_info.text = "Lv %d  |  %s  |  Wave %d  |  Enemies %d  |  %s\nWASD/Arrows/stick move · Space/Shift/A Dash · E/F/B Especial · Esc menu\n%s" % [
		RunState.level,
		phase_name,
		RunState.current_wave,
		swarm.alive_count() if swarm else 0,
		", ".join(jutsu_bits),
		special_hint,
	]


func flash_level_up(new_level: int) -> void:
	_flash_toast("Level up! → %d — escolha um jutsu" % new_level, 1.2)


func flash_level_up_choice(summary: String) -> void:
	_flash_toast(summary, 1.6)


func flash_special(transform_name: String) -> void:
	_flash_toast("Especial: %s" % transform_name, 1.8)


func _flash_toast(text: String, seconds: float) -> void:
	_toast.text = text
	_toast.visible = true
	var t := get_tree().create_timer(seconds)
	t.timeout.connect(func() -> void:
		if is_instance_valid(_toast):
			_toast.visible = false
	)


func show_defeat() -> void:
	_defeat.visible = true


func show_victory() -> void:
	if _victory:
		_victory.visible = true


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var panel := VBoxContainer.new()
	panel.position = Vector2(16, 12)
	panel.custom_minimum_size = Vector2(360, 0)
	panel.add_theme_constant_override("separation", 6)
	_root.add_child(panel)

	_hp = _make_bar(Color(0.85, 0.25, 0.28), "HP")
	panel.add_child(_hp)
	_xp = _make_bar(Color(0.25, 0.75, 0.95), "XP")
	panel.add_child(_xp)
	_dash = _make_bar(Color(0.95, 0.8, 0.25), "Dash")
	_dash.max_value = 1.0
	panel.add_child(_dash)
	_special = _make_bar(Color(0.95, 0.55, 0.2), "Especial")
	_special.max_value = 1.0
	panel.add_child(_special)

	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 14)
	panel.add_child(_info)

	_toast = Label.new()
	_toast.visible = false
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 64
	_toast.add_theme_font_size_override("font_size", 22)
	_toast.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	_root.add_child(_toast)

	_defeat = Label.new()
	_defeat.visible = false
	_defeat.text = "Defeat — returning to menu…"
	_defeat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_defeat.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_defeat.set_anchors_preset(Control.PRESET_FULL_RECT)
	_defeat.add_theme_font_size_override("font_size", 32)
	_defeat.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
	_root.add_child(_defeat)

	_victory = Label.new()
	_victory.visible = false
	_victory.text = "Victory — Madara fallen. Returning to menu…"
	_victory.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_victory.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory.add_theme_font_size_override("font_size", 32)
	_victory.add_theme_color_override("font_color", Color(0.55, 0.9, 0.65))
	_root.add_child(_victory)


func _make_bar(fill: Color, tooltip: String) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(320, 16)
	bar.show_percentage = false
	bar.tooltip_text = tooltip
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.corner_radius_top_left = 3
	sb.corner_radius_top_right = 3
	sb.corner_radius_bottom_left = 3
	sb.corner_radius_bottom_right = 3
	bar.add_theme_stylebox_override("fill", sb)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.14, 0.16, 0.85)
	bg.corner_radius_top_left = 3
	bg.corner_radius_top_right = 3
	bg.corner_radius_bottom_left = 3
	bg.corner_radius_bottom_right = 3
	bar.add_theme_stylebox_override("background", bg)
	return bar
