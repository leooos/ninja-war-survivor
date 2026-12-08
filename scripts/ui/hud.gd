extends CanvasLayer
## Minimal HUD: HP, XP, dash, especial, wave, enemy count, controls.
## Narrow/mobile: safe-area insets, labeled bars, compact info (no keyboard essay).

const NARROW_VIEWPORT_WIDTH := 900.0
const COMPACT_VIEWPORT_WIDTH := 640.0

var player: Node2D
var swarm: Node
var damage: Node
var wave_director: Node
var special: Node

var _root: Control
var _panel: VBoxContainer
var _hp: ProgressBar
var _xp: ProgressBar
var _dash: ProgressBar
var _special: ProgressBar
var _hp_label: Label
var _xp_label: Label
var _dash_label: Label
var _special_label: Label
var _info: Label
var _toast: Label
var _defeat: Label
var _victory: Label
var _bar_width: float = 320.0
var _compact: bool = false


func _ready() -> void:
	layer = 20
	_build()
	get_viewport().size_changed.connect(_relayout)
	_relayout()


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

	_hp_label.text = "HP  %d/%d" % [int(ceil(RunState.hp)), int(ceil(RunState.max_hp))]
	_xp_label.text = "XP  Lv%d  %d%%" % [RunState.level, int(round(_xp.value * 100.0))]
	var dash_ready := _dash.value >= 0.999
	_dash_label.text = "Dash  ready" if dash_ready else "Dash  %d%%" % int(round(_dash.value * 100.0))
	var special_ready := RunState.special_charge >= 1.0
	if special and special.has_method("is_active") and special.is_active():
		_special_label.text = "Esp  %s" % special.active_transform_id()
	elif special_ready:
		_special_label.text = "Esp  READY"
	else:
		_special_label.text = "Esp  %d%%" % int(round(RunState.special_charge * 100.0))

	var jutsu_bits: PackedStringArray = PackedStringArray()
	for slot in RunState.active_jutsus:
		jutsu_bits.append("%s Lv%d" % [slot.get("name", slot.get("id")), int(slot.get("level", 1))])
	var phase_name := RunState.current_phase_id
	if wave_director and wave_director.has_method("current_phase_name"):
		phase_name = wave_director.current_phase_name()
	var special_hint := "Especial pronto" if special_ready else "Especial carregando"
	if special and special.has_method("is_active") and special.is_active():
		special_hint = "Transform: %s" % special.active_transform_id()

	var line1 := "Wave %d  ·  %s  ·  Enemies %d" % [
		RunState.current_wave,
		phase_name,
		swarm.alive_count() if swarm else 0,
	]
	var line2 := ", ".join(jutsu_bits)
	if _compact:
		_info.text = "%s\n%s\n%s" % [line1, line2, special_hint]
	else:
		_info.text = "%s\n%s\nWASD/stick move · Space/A Dash · E/B Especial · Esc menu\n%s" % [
			line1,
			line2,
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
	_place_toast()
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

	_panel = VBoxContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_constant_override("separation", 5)
	_root.add_child(_panel)

	var hp_row := _make_labeled_bar(Color(0.88, 0.22, 0.26), "HP")
	_hp = hp_row["bar"]
	_hp_label = hp_row["label"]
	_panel.add_child(hp_row["row"])

	var xp_row := _make_labeled_bar(Color(0.22, 0.72, 0.95), "XP")
	_xp = xp_row["bar"]
	_xp_label = xp_row["label"]
	_panel.add_child(xp_row["row"])

	var dash_row := _make_labeled_bar(Color(0.95, 0.82, 0.28), "Dash")
	_dash = dash_row["bar"]
	_dash.max_value = 1.0
	_dash_label = dash_row["label"]
	_panel.add_child(dash_row["row"])

	var esp_row := _make_labeled_bar(Color(0.96, 0.52, 0.18), "Especial")
	_special = esp_row["bar"]
	_special.max_value = 1.0
	_special_label = esp_row["label"]
	_panel.add_child(esp_row["row"])

	_info = Label.new()
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.add_theme_font_size_override("font_size", 13)
	_info.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98, 0.95))
	_info.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.85))
	_info.add_theme_constant_override("outline_size", 4)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(_info)

	_toast = Label.new()
	_toast.visible = false
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_theme_font_size_override("font_size", 20)
	_toast.add_theme_color_override("font_color", Color(1.0, 0.93, 0.42))
	_toast.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 0.9))
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_root.add_child(_toast)

	_defeat = Label.new()
	_defeat.visible = false
	_defeat.text = "Defeat — returning to menu…"
	_defeat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_defeat.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_defeat.set_anchors_preset(Control.PRESET_FULL_RECT)
	_defeat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_defeat.add_theme_font_size_override("font_size", 30)
	_defeat.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
	_defeat.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02, 0.9))
	_defeat.add_theme_constant_override("outline_size", 8)
	_root.add_child(_defeat)

	_victory = Label.new()
	_victory.visible = false
	_victory.text = "Victory — Madara fallen. Returning to menu…"
	_victory.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_victory.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_victory.add_theme_font_size_override("font_size", 30)
	_victory.add_theme_color_override("font_color", Color(0.55, 0.9, 0.65))
	_victory.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.03, 0.9))
	_victory.add_theme_constant_override("outline_size", 8)
	_root.add_child(_victory)


func _make_labeled_bar(fill: Color, tooltip: String) -> Dictionary:
	var row := VBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 1)

	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 0.95))
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.9))
	label.add_theme_constant_override("outline_size", 3)
	label.text = tooltip
	row.add_child(label)

	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(320, 18)
	bar.show_percentage = false
	bar.tooltip_text = tooltip
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	bar.add_theme_stylebox_override("fill", sb)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.1, 0.12, 0.82)
	bg.border_color = Color(1, 1, 1, 0.14)
	bg.border_width_left = 1
	bg.border_width_top = 1
	bg.border_width_right = 1
	bg.border_width_bottom = 1
	bg.corner_radius_top_left = 4
	bg.corner_radius_top_right = 4
	bg.corner_radius_bottom_left = 4
	bg.corner_radius_bottom_right = 4
	bar.add_theme_stylebox_override("background", bg)
	row.add_child(bar)
	return {"row": row, "bar": bar, "label": label}


func _relayout() -> void:
	if _panel == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var inset := _safe_insets()
	_compact = vp.x <= NARROW_VIEWPORT_WIDTH
	var max_w := vp.x - inset.x - inset.z - 16.0
	if _compact:
		_bar_width = clampf(max_w, 180.0, 300.0)
	else:
		_bar_width = clampf(minf(360.0, max_w), 240.0, 360.0)

	_panel.position = Vector2(inset.x + 10.0, inset.y + 8.0)
	_panel.custom_minimum_size = Vector2(_bar_width, 0)
	_panel.size = Vector2(_bar_width, 0)

	for bar in [_hp, _xp, _dash, _special]:
		if bar:
			bar.custom_minimum_size = Vector2(_bar_width, 18.0 if not _compact else 16.0)

	var info_size := 12 if vp.x <= COMPACT_VIEWPORT_WIDTH else (13 if _compact else 14)
	_info.add_theme_font_size_override("font_size", info_size)
	_info.custom_minimum_size = Vector2(_bar_width, 0)

	_place_toast()
	refresh()


func _place_toast() -> void:
	if _toast == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var inset := _safe_insets()
	# Sit below the HUD stack so toasts stay readable above virtual controls.
	var top := inset.y + (118.0 if _compact else 132.0)
	_toast.anchor_left = 0.0
	_toast.anchor_right = 1.0
	_toast.anchor_top = 0.0
	_toast.anchor_bottom = 0.0
	_toast.offset_left = inset.x + 12.0
	_toast.offset_right = -(inset.z + 12.0)
	_toast.offset_top = top
	_toast.offset_bottom = top + 48.0
	var toast_size := 16 if vp.x <= COMPACT_VIEWPORT_WIDTH else (18 if _compact else 22)
	_toast.add_theme_font_size_override("font_size", toast_size)


func _safe_insets() -> Vector4:
	## Returns Vector4(left, top, right, bottom) in viewport pixels.
	var vp := get_viewport().get_visible_rect().size
	var left := 8.0
	var top := 6.0
	var right := 8.0
	var bottom := 8.0
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win.x > 0 and win.y > 0 and safe.size.x > 0 and safe.size.y > 0:
		var sx := float(vp.x) / float(win.x)
		var sy := float(vp.y) / float(win.y)
		left = maxf(left, float(safe.position.x) * sx)
		top = maxf(top, float(safe.position.y) * sy)
		right = maxf(right, float(win.x - safe.end.x) * sx)
		bottom = maxf(bottom, float(win.y - safe.end.y) * sy)
	# Extra top cushion on narrow/touch so status bars + VC don't crowd HUD text.
	if vp.x <= NARROW_VIEWPORT_WIDTH or DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
		top = maxf(top, 10.0)
		left = maxf(left, 10.0)
		right = maxf(right, 10.0)
	return Vector4(left, top, right, bottom)
