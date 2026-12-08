extends CanvasLayer
## Level-up choice UI: pause overlay, 3 Vampire Survivors-style jutsu offers.
## Narrow viewports stack offers vertically; kind colors + outlines for touch.

signal opened(offers: Array)
signal choice_applied(choice: Dictionary)
signal closed

const OFFER_COUNT := 3
const NARROW_VIEWPORT_WIDTH := 900.0
const STACK_VIEWPORT_WIDTH := 700.0

var _root: Control
var _dim: ColorRect
var _center: VBoxContainer
var _title: Label
var _hint: Label
var _row: BoxContainer
var _buttons: Array = []
var _offers: Array = []
var _open: bool = false


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	get_viewport().size_changed.connect(_relayout)
	visible = false


func is_open() -> bool:
	return _open


func current_offers() -> Array:
	return _offers.duplicate(true)


func open_with_offers(offers: Array) -> void:
	_offers = offers.duplicate(true)
	_open = true
	visible = true
	_title.text = "Level %d — escolha um jutsu" % RunState.level
	_rebuild_buttons()
	_relayout()
	opened.emit(_offers)


func pick(index: int) -> bool:
	if not _open:
		return false
	if index < 0 or index >= _offers.size():
		return false
	var choice: Dictionary = _offers[index]
	if not RunState.apply_level_up_choice(choice):
		return false
	_close()
	choice_applied.emit(choice)
	return true


func pick_first() -> bool:
	## Headless / smoke helper: take the first offer.
	return pick(0)


func _close() -> void:
	_open = false
	visible = false
	_offers.clear()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		match key.keycode:
			KEY_1, KEY_KP_1:
				if pick(0):
					get_viewport().set_input_as_handled()
			KEY_2, KEY_KP_2:
				if pick(1):
					get_viewport().set_input_as_handled()
			KEY_3, KEY_KP_3:
				if pick(2):
					get_viewport().set_input_as_handled()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.02, 0.04, 0.06, 0.78)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_dim)

	_center = VBoxContainer.new()
	_center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_center.grow_vertical = Control.GROW_DIRECTION_BOTH
	_center.add_theme_constant_override("separation", 14)
	_root.add_child(_center)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
	_title.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.02, 0.9))
	_title.add_theme_constant_override("outline_size", 6)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_center.add_child(_title)

	_hint = Label.new()
	_hint.text = "1 / 2 / 3 ou toque · evoluções > upgrades > unlocks"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 13)
	_hint.add_theme_color_override("font_color", Color(0.78, 0.86, 0.92))
	_hint.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.85))
	_hint.add_theme_constant_override("outline_size", 3)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_center.add_child(_hint)

	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 12)
	_center.add_child(_row)


func _rebuild_buttons() -> void:
	for child in _row.get_children():
		child.queue_free()
	_buttons.clear()
	for i in _offers.size():
		var offer: Dictionary = _offers[i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(230, 170)
		btn.text = _format_offer(offer, i)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_offer_button(btn, str(offer.get("kind", "")))
		var idx := i
		btn.pressed.connect(func() -> void:
			pick(idx)
		)
		_row.add_child(btn)
		_buttons.append(btn)


func _style_offer_button(btn: Button, kind: String) -> void:
	var accent := Color(0.35, 0.55, 0.75)
	match kind:
		"evolution":
			accent = Color(0.95, 0.72, 0.22)
		"upgrade":
			accent = Color(0.35, 0.78, 0.95)
		_:
			accent = Color(0.45, 0.82, 0.55)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.11, 0.14, 0.94)
	normal.border_color = accent
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10
	var hover := normal.duplicate()
	hover.bg_color = Color(0.12, 0.16, 0.2, 0.96)
	hover.border_color = accent.lightened(0.15)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.16, 0.2, 0.24, 1.0)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	btn.add_theme_color_override("font_pressed_color", Color(1, 0.95, 0.8))
	btn.add_theme_font_size_override("font_size", 14)


func _format_offer(offer: Dictionary, index: int) -> String:
	var kind := str(offer.get("kind", ""))
	var name := str(offer.get("name", offer.get("id", "?")))
	var type_name := str(offer.get("type", ""))
	var desc := str(offer.get("description", ""))
	var header := "[%d] %s" % [index + 1, name]
	var detail := ""
	if kind == "evolution":
		var reqs: Array = offer.get("requires", [])
		var req_txt := ", ".join(PackedStringArray(reqs)) if not reqs.is_empty() else "?"
		detail = "EVOLUÇÃO  Lv 1\nreq: %s" % req_txt
	elif kind == "upgrade":
		detail = "UPGRADE  Lv %d → %d" % [int(offer.get("from_level", 1)), int(offer.get("to_level", 2))]
	else:
		detail = "NOVO  Lv 1"
	return "%s\n%s\n(%s)\n\n%s" % [header, detail, type_name, desc]


func _relayout() -> void:
	if _center == null or _row == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var inset := _safe_insets()
	var stack := vp.x <= STACK_VIEWPORT_WIDTH
	var narrow := vp.x <= NARROW_VIEWPORT_WIDTH

	# Rebuild row orientation when crossing the stack breakpoint.
	var want_v := stack
	var is_v := _row is VBoxContainer
	if want_v != is_v:
		var kids: Array = []
		for child in _row.get_children():
			kids.append(child)
			_row.remove_child(child)
		var old := _row
		_row = VBoxContainer.new() if want_v else HBoxContainer.new()
		_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_row.add_theme_constant_override("separation", 10 if want_v else 12)
		_center.add_child(_row)
		_center.move_child(_row, old.get_index())
		old.queue_free()
		for child in kids:
			_row.add_child(child)

	var usable_w := vp.x - inset.x - inset.z - 24.0
	var usable_h := vp.y - inset.y - inset.w - 24.0
	var half_w := usable_w * 0.5
	var half_h := minf(usable_h * 0.5, 280.0)
	_center.set_anchors_preset(Control.PRESET_CENTER)
	_center.offset_left = -half_w
	_center.offset_right = half_w
	_center.offset_top = -half_h + (inset.y - inset.w) * 0.25
	_center.offset_bottom = half_h + (inset.y - inset.w) * 0.25

	_title.add_theme_font_size_override("font_size", 22 if narrow else 26)
	_hint.add_theme_font_size_override("font_size", 12 if narrow else 13)

	var count := maxi(_buttons.size(), 1)
	if stack:
		var btn_w := clampf(usable_w - 8.0, 200.0, 420.0)
		var btn_h := clampf((usable_h - 110.0) / float(count) - 10.0, 96.0, 150.0)
		for btn in _buttons:
			if is_instance_valid(btn):
				btn.custom_minimum_size = Vector2(btn_w, btn_h)
				btn.add_theme_font_size_override("font_size", 13)
	else:
		var btn_w := clampf((usable_w - 28.0) / float(count), 160.0, 260.0)
		var btn_h := 160.0 if narrow else 180.0
		for btn in _buttons:
			if is_instance_valid(btn):
				btn.custom_minimum_size = Vector2(btn_w, btn_h)
				btn.add_theme_font_size_override("font_size", 13 if narrow else 14)


func _safe_insets() -> Vector4:
	var vp := get_viewport().get_visible_rect().size
	var left := 10.0
	var top := 10.0
	var right := 10.0
	var bottom := 10.0
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win.x > 0 and win.y > 0 and safe.size.x > 0 and safe.size.y > 0:
		var sx := float(vp.x) / float(win.x)
		var sy := float(vp.y) / float(win.y)
		left = maxf(left, float(safe.position.x) * sx)
		top = maxf(top, float(safe.position.y) * sy)
		right = maxf(right, float(win.x - safe.end.x) * sx)
		bottom = maxf(bottom, float(win.y - safe.end.y) * sy)
	# Leave room above virtual-control hit zones when they may be present underneath.
	if vp.x <= NARROW_VIEWPORT_WIDTH or DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
		bottom = maxf(bottom, 28.0)
	return Vector4(left, top, right, bottom)
