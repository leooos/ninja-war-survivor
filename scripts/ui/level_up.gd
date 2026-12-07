extends CanvasLayer
## Level-up choice UI: pause overlay, 3 Vampire Survivors-style jutsu offers.

signal opened(offers: Array)
signal choice_applied(choice: Dictionary)
signal closed

const OFFER_COUNT := 3

var _root: Control
var _dim: ColorRect
var _title: Label
var _hint: Label
var _row: HBoxContainer
var _buttons: Array = []
var _offers: Array = []
var _open: bool = false


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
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
	_dim.color = Color(0.02, 0.04, 0.06, 0.72)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_dim)

	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	center.grow_vertical = Control.GROW_DIRECTION_BOTH
	center.offset_left = -420
	center.offset_right = 420
	center.offset_top = -160
	center.offset_bottom = 160
	center.add_theme_constant_override("separation", 18)
	_root.add_child(center)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 28)
	_title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
	center.add_child(_title)

	_hint = Label.new()
	_hint.text = "1 / 2 / 3 ou clique · evoluções > upgrades > unlocks (MVP cânone)"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 14)
	_hint.add_theme_color_override("font_color", Color(0.75, 0.82, 0.88))
	center.add_child(_hint)

	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 14)
	center.add_child(_row)


func _rebuild_buttons() -> void:
	for child in _row.get_children():
		child.queue_free()
	_buttons.clear()
	for i in _offers.size():
		var offer: Dictionary = _offers[i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(250, 180)
		btn.text = _format_offer(offer, i)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var idx := i
		btn.pressed.connect(func() -> void:
			pick(idx)
		)
		_row.add_child(btn)
		_buttons.append(btn)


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
