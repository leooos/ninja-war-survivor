extends CanvasLayer
## Virtual stick + Dash (A) + Especial (B) for web/mobile touch.
## Feeds the same InputMap actions as keyboard (dash/special) and a move vector
## merged in Player._read_move_input (avoids action_release clobbering WASD).
##
## Show/hide rule (see docs/decisoes.md):
##   SHOW when DisplayServer.is_touchscreen_available() OR OS.has_feature("mobile")
##   OR viewport width <= NARROW_VIEWPORT_WIDTH (mobile / narrow browser).
##   HIDE on wide desktop mouse (non-touch) so controls stay non-blocking.
## Level-up overlay (layer 40) sits above this layer (30) and owns clicks while open;
## we also ignore stick/buttons during Phase.LEVEL_UP.

const GROUP_NAME := &"virtual_controls"
const NARROW_VIEWPORT_WIDTH := 900.0
const STICK_RADIUS := 64.0
const STICK_DEADZONE := 0.18
const BTN_RADIUS := 42.0

var _root: Control
var _stick_base: Control
var _stick_knob: Control
var _btn_a: Control
var _btn_b: Control
var _label_a: Label
var _label_b: Label

## Current stick direction in [-1, 1] (zero when released / hidden).
var _move_vector: Vector2 = Vector2.ZERO
var _stick_active: bool = false
var _stick_pointer_id: int = -1  ## -1 none; -2 mouse; >=0 screen touch index
var _btn_a_pointer_id: int = -1
var _btn_b_pointer_id: int = -1
var _force_show: bool = false
var _want_visible: bool = false


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP_NAME)
	_build()
	get_viewport().size_changed.connect(_recompute_visibility)
	_recompute_visibility()


func get_move_vector() -> Vector2:
	## Analog move from the virtual stick (ZERO when inactive).
	if not _controls_interactive():
		return Vector2.ZERO
	return _move_vector


func is_showing() -> bool:
	return _want_visible and visible


func force_show_for_test(enabled: bool = true) -> void:
	## Headless / smoke: force the overlay visible without a touchscreen.
	_force_show = enabled
	_recompute_visibility()


func set_stick_vector(dir: Vector2) -> void:
	## Headless inject: same path Player reads via get_move_vector().
	if dir.length_squared() <= 0.0001:
		_move_vector = Vector2.ZERO
		_update_knob(Vector2.ZERO)
		return
	_move_vector = dir.limit_length(1.0)
	_update_knob(_move_vector * STICK_RADIUS)


func clear_stick() -> void:
	_stick_active = false
	_stick_pointer_id = -1
	_move_vector = Vector2.ZERO
	_update_knob(Vector2.ZERO)


func tap_dash() -> void:
	## Headless / UI: fire the same "dash" action as Space/Shift.
	## parse_input_event delivers press to Player._unhandled_input synchronously.
	_emit_action_press(&"dash")
	_emit_action_release(&"dash")


func tap_special() -> void:
	## Headless / UI: fire the same "special" action as E/F.
	_emit_action_press(&"special")
	_emit_action_release(&"special")


func should_show_virtual_controls() -> bool:
	if _force_show:
		return true
	if DisplayServer.is_touchscreen_available():
		return true
	if OS.has_feature("mobile"):
		return true
	var width := get_viewport().get_visible_rect().size.x
	if width <= NARROW_VIEWPORT_WIDTH:
		return true
	return false


func _process(_delta: float) -> void:
	# Hide interaction during level-up / end states even if the overlay stays drawn.
	if not _controls_interactive():
		if _move_vector != Vector2.ZERO or _stick_active:
			clear_stick()
		_set_hit_targets_enabled(false)
	else:
		_set_hit_targets_enabled(_want_visible)


func _recompute_visibility() -> void:
	_want_visible = should_show_virtual_controls()
	visible = _want_visible
	if not _want_visible:
		clear_stick()
		_release_button_a()
		_release_button_b()
	_layout()
	_set_hit_targets_enabled(_want_visible and _controls_interactive())


func _controls_interactive() -> bool:
	if RunState.phase == RunState.Phase.LEVEL_UP:
		return false
	if RunState.phase == RunState.Phase.DEFEAT or RunState.phase == RunState.Phase.VICTORY:
		return false
	if RunState.phase == RunState.Phase.NONE or RunState.phase == RunState.Phase.LOADING:
		return false
	return true


func _set_hit_targets_enabled(enabled: bool) -> void:
	var filter := Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
	if _stick_base:
		_stick_base.mouse_filter = filter
	if _btn_a:
		_btn_a.mouse_filter = filter
	if _btn_b:
		_btn_b.mouse_filter = filter


func _emit_action_press(action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	press.strength = 1.0
	Input.parse_input_event(press)


func _emit_action_release(action: StringName) -> void:
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event(release)


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_stick_base = _make_circle(STICK_RADIUS, Color(0.12, 0.16, 0.2, 0.45), Color(0.75, 0.85, 0.9, 0.35))
	_stick_base.name = "StickBase"
	_stick_base.gui_input.connect(_on_stick_gui_input)
	_root.add_child(_stick_base)

	_stick_knob = _make_circle(STICK_RADIUS * 0.42, Color(0.55, 0.78, 0.95, 0.7), Color(0.9, 0.95, 1.0, 0.55))
	_stick_knob.name = "StickKnob"
	_stick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick_base.add_child(_stick_knob)
	_update_knob(Vector2.ZERO)

	_btn_a = _make_circle(BTN_RADIUS, Color(0.95, 0.78, 0.25, 0.55), Color(1.0, 0.92, 0.55, 0.65))
	_btn_a.name = "ButtonA"
	_btn_a.gui_input.connect(_on_btn_a_gui_input)
	_root.add_child(_btn_a)
	_label_a = _make_btn_label("A\nDash")
	_btn_a.add_child(_label_a)

	_btn_b = _make_circle(BTN_RADIUS, Color(0.95, 0.5, 0.22, 0.55), Color(1.0, 0.75, 0.45, 0.65))
	_btn_b.name = "ButtonB"
	_btn_b.gui_input.connect(_on_btn_b_gui_input)
	_root.add_child(_btn_b)
	_label_b = _make_btn_label("B\nEsp")
	_btn_b.add_child(_label_b)

	_layout()


func _make_circle(radius: float, fill: Color, border: Color) -> Control:
	var panel := Panel.new()
	panel.custom_minimum_size = Vector2(radius * 2.0, radius * 2.0)
	panel.size = panel.custom_minimum_size
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.corner_radius_top_left = int(radius)
	sb.corner_radius_top_right = int(radius)
	sb.corner_radius_bottom_left = int(radius)
	sb.corner_radius_bottom_right = int(radius)
	panel.add_theme_stylebox_override("panel", sb)
	return panel


func _make_btn_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
	return label


func _layout() -> void:
	if _root == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var inset := _safe_insets()
	# Keep stick/A/B clear of notches + home indicator; slightly larger on narrow.
	var margin := 28.0 if vp.x > NARROW_VIEWPORT_WIDTH else 22.0
	var left := maxf(margin, inset.x + 8.0)
	var right := maxf(margin, inset.z + 8.0)
	var bottom := maxf(margin + 8.0, inset.w + 14.0)

	var stick_size := STICK_RADIUS * 2.0
	_stick_base.position = Vector2(left, vp.y - stick_size - bottom)
	_stick_base.size = Vector2(stick_size, stick_size)

	var btn_size := BTN_RADIUS * 2.0
	var right_x := vp.x - right - btn_size
	_btn_a.position = Vector2(right_x, vp.y - btn_size * 2.35 - bottom)
	_btn_a.size = Vector2(btn_size, btn_size)
	_btn_b.position = Vector2(right_x - btn_size * 1.15, vp.y - btn_size - bottom)
	_btn_b.size = Vector2(btn_size, btn_size)


func _safe_insets() -> Vector4:
	## Returns Vector4(left, top, right, bottom) in viewport pixels.
	var vp := get_viewport().get_visible_rect().size
	var left := 0.0
	var top := 0.0
	var right := 0.0
	var bottom := 0.0
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win.x > 0 and win.y > 0 and safe.size.x > 0 and safe.size.y > 0:
		var sx := float(vp.x) / float(win.x)
		var sy := float(vp.y) / float(win.y)
		left = float(safe.position.x) * sx
		top = float(safe.position.y) * sy
		right = float(win.x - safe.end.x) * sx
		bottom = float(win.y - safe.end.y) * sy
	return Vector4(left, top, right, bottom)


func _update_knob(offset: Vector2) -> void:
	if _stick_knob == null:
		return
	var knob_r := STICK_RADIUS * 0.42
	var center := Vector2(STICK_RADIUS, STICK_RADIUS)
	_stick_knob.position = center + offset - Vector2(knob_r, knob_r)


func _on_stick_gui_input(event: InputEvent) -> void:
	if not _controls_interactive():
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _stick_pointer_id < 0:
			_stick_pointer_id = st.index
			_stick_active = true
			_update_stick_from_local(st.position)
			_stick_base.accept_event()
		elif not st.pressed and st.index == _stick_pointer_id:
			clear_stick()
			_stick_base.accept_event()
		return
	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _stick_pointer_id and _stick_active:
			_update_stick_from_local(sd.position)
			_stick_base.accept_event()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed and _stick_pointer_id < 0:
			_stick_pointer_id = -2
			_stick_active = true
			_update_stick_from_local(mb.position)
			_stick_base.accept_event()
		elif not mb.pressed and _stick_pointer_id == -2:
			clear_stick()
			_stick_base.accept_event()
		return
	if event is InputEventMouseMotion and _stick_active and _stick_pointer_id == -2:
		var mm := event as InputEventMouseMotion
		_update_stick_from_local(mm.position)
		_stick_base.accept_event()


func _update_stick_from_local(local_pos: Vector2) -> void:
	var center := Vector2(STICK_RADIUS, STICK_RADIUS)
	var delta := local_pos - center
	var max_len := STICK_RADIUS
	if delta.length() > max_len:
		delta = delta.limit_length(max_len)
	var norm := delta / max_len
	if norm.length() < STICK_DEADZONE:
		_move_vector = Vector2.ZERO
		_update_knob(Vector2.ZERO)
		return
	# Remap deadzone → full strength.
	var adj := (norm.length() - STICK_DEADZONE) / (1.0 - STICK_DEADZONE)
	_move_vector = norm.normalized() * clampf(adj, 0.0, 1.0)
	_update_knob(delta)


func _on_btn_a_gui_input(event: InputEvent) -> void:
	if not _controls_interactive():
		return
	if _is_press_start(event, _btn_a_pointer_id):
		_btn_a_pointer_id = _pointer_id_of(event)
		_emit_action_press(&"dash")
		_flash_button(_btn_a)
		_btn_a.accept_event()
	elif _is_press_end(event, _btn_a_pointer_id):
		_emit_action_release(&"dash")
		_release_button_a()
		_btn_a.accept_event()


func _on_btn_b_gui_input(event: InputEvent) -> void:
	if not _controls_interactive():
		return
	if _is_press_start(event, _btn_b_pointer_id):
		_btn_b_pointer_id = _pointer_id_of(event)
		_emit_action_press(&"special")
		_flash_button(_btn_b)
		_btn_b.accept_event()
	elif _is_press_end(event, _btn_b_pointer_id):
		_emit_action_release(&"special")
		_release_button_b()
		_btn_b.accept_event()


func _release_button_a() -> void:
	if _btn_a_pointer_id != -1:
		_btn_a_pointer_id = -1


func _release_button_b() -> void:
	if _btn_b_pointer_id != -1:
		_btn_b_pointer_id = -1


func _pointer_id_of(event: InputEvent) -> int:
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).index
	if event is InputEventMouseButton:
		return -2
	return -1


func _is_press_start(event: InputEvent, current_id: int) -> bool:
	if current_id >= 0 or current_id == -2:
		return false
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	return false


func _is_press_end(event: InputEvent, current_id: int) -> bool:
	if current_id < 0 and current_id != -2:
		return false
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		return (not st.pressed) and st.index == current_id
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return (not mb.pressed) and mb.button_index == MOUSE_BUTTON_LEFT and current_id == -2
	return false


func _flash_button(btn: Control) -> void:
	if btn == null:
		return
	btn.modulate = Color(1.35, 1.35, 1.35, 1.0)
	var t := get_tree().create_timer(0.12)
	t.timeout.connect(func() -> void:
		if is_instance_valid(btn):
			btn.modulate = Color(1, 1, 1, 1)
	)
