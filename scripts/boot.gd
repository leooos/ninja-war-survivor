extends Node
## Boot stub: load versioned configs, then go to Menu.
## Full asset/config validation lands with the combat spike.

const JUTSUS_PATH := "res://data/jutsus_config.json"
const ENEMIES_PATH := "res://data/enemies_config.json"
const PHASES_PATH := "res://data/phases_config.json"
const MENU_SCENE := "res://scenes/menu.tscn"

## Declared supported config tag; mismatch should fail loudly once Boot is real.
const SUPPORTED_JUTSUS_VERSION := "0.1-sugestao"


func _ready() -> void:
	var jutsus := _load_json(JUTSUS_PATH)
	if jutsus.is_empty():
		push_error("Boot: failed to load %s" % JUTSUS_PATH)
		return
	var version: String = str(jutsus.get("version", ""))
	if version != SUPPORTED_JUTSUS_VERSION:
		push_error("Boot: unsupported jutsus_config version '%s' (expected %s)" % [version, SUPPORTED_JUTSUS_VERSION])
		return

	# Touch companion schemas so Boot owns the load path early.
	_load_json(ENEMIES_PATH)
	_load_json(PHASES_PATH)

	print("Boot: configs OK (jutsus %s) → Menu" % version)
	get_tree().change_scene_to_file(MENU_SCENE)


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Boot: missing file %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Boot: cannot open %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Boot: invalid JSON object at %s" % path)
		return {}
	return parsed
