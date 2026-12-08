extends Node
## Autoload: load/validate JSON from data/; expose configs. Combat logic stays elsewhere.

const JUTSUS_PATH := "res://data/jutsus_config.json"
const ENEMIES_PATH := "res://data/enemies_config.json"
const PHASES_PATH := "res://data/phases_config.json"

const SUPPORTED_JUTSUS_VERSION := "0.2-balance"
const SUPPORTED_ENEMIES_VERSION := "0.2-balance"
const SUPPORTED_PHASES_VERSION := "0.2-balance"

var jutsus: Dictionary = {}
var enemies: Dictionary = {}
var phases: Dictionary = {}
var loaded: bool = false
var _jutsu_index: Dictionary = {}


func load_all() -> bool:
	jutsus = _load_json(JUTSUS_PATH)
	enemies = _load_json(ENEMIES_PATH)
	phases = _load_json(PHASES_PATH)
	if jutsus.is_empty() or enemies.is_empty() or phases.is_empty():
		loaded = false
		return false
	if not _check_version(jutsus, SUPPORTED_JUTSUS_VERSION, JUTSUS_PATH):
		loaded = false
		return false
	if not _check_version(enemies, SUPPORTED_ENEMIES_VERSION, ENEMIES_PATH):
		loaded = false
		return false
	if not _check_version(phases, SUPPORTED_PHASES_VERSION, PHASES_PATH):
		loaded = false
		return false
	_rebuild_jutsu_index()
	loaded = true
	return true


func mvp_enemies() -> Array:
	var out: Array = []
	for entry in enemies.get("enemies", []):
		if entry is Dictionary and entry.get("mvp_playable", false):
			out.append(entry)
	return out


func mvp_phases() -> Array:
	var out: Array = []
	for entry in phases.get("phases", []):
		if entry is Dictionary and entry.get("mvp_playable", false):
			out.append(entry)
	return out


func enemy_by_id(id: String) -> Dictionary:
	for entry in enemies.get("enemies", []):
		if entry is Dictionary and str(entry.get("id", "")) == id:
			return entry
	return {}


func mvp_enemy_by_id(id: String) -> Dictionary:
	var entry := enemy_by_id(id)
	if entry.is_empty():
		return {}
	if not bool(entry.get("mvp_playable", false)):
		return {}
	return entry


func jutsu_by_id(id: String) -> Dictionary:
	if _jutsu_index.has(id):
		return _jutsu_index[id]
	return {}


func jutsu_by_name(name: String) -> Dictionary:
	## Case-insensitive name lookup (evolution `result` may be a display name).
	var needle := name.strip_edges().to_lower()
	if needle.is_empty():
		return {}
	for entry in jutsus.get("jutsus", []):
		if entry is Dictionary and str(entry.get("name", "")).strip_edges().to_lower() == needle:
			return entry
	return {}


func resolve_jutsu_ref(ref: String) -> Dictionary:
	## Resolve by id first, then by display name.
	var by_id := jutsu_by_id(ref)
	if not by_id.is_empty():
		return by_id
	return jutsu_by_name(ref)


func evolutions() -> Array:
	var out: Array = []
	for entry in jutsus.get("evolutions", []):
		if entry is Dictionary:
			out.append(entry)
	return out


func parse_evolution_require(spec: String) -> Dictionary:
	## Parse `id:level` (e.g. rasengan:9). Empty dict if invalid.
	var parts := spec.split(":", false, 1)
	if parts.size() != 2:
		return {}
	var id := str(parts[0]).strip_edges()
	if id.is_empty():
		return {}
	if not str(parts[1]).is_valid_int():
		return {}
	return {"id": id, "level": int(parts[1])}


func is_projectile_type(type_name: String) -> bool:
	return type_name.begins_with("projétil") or type_name.begins_with("projetil")


func is_aura_type(type_name: String) -> bool:
	return type_name == "aura" or type_name.begins_with("aura ")


func is_area_type(type_name: String) -> bool:
	return type_name.begins_with("área") or type_name.begins_with("area")


func is_line_type(type_name: String) -> bool:
	## `linha` and close aliases already used / expected in jutsus_config.
	var t := type_name.strip_edges().to_lower()
	return t == "linha" or t.begins_with("linha ") or t == "line" or t.begins_with("line ")


func is_barrier_type(type_name: String) -> bool:
	var t := type_name.strip_edges().to_lower()
	return t == "barreira" or t.begins_with("barreira ") or t == "barrier" or t.begins_with("barrier ")


func is_heal_type(type_name: String) -> bool:
	var t := type_name.strip_edges().to_lower()
	return t == "cura" or t.begins_with("cura ") or t == "heal" or t.begins_with("heal ")


func is_summon_type(type_name: String) -> bool:
	## `invocação` and ASCII/alias forms used in jutsus_config.
	var t := type_name.strip_edges().to_lower()
	return (
		t == "invocação"
		or t == "invocacao"
		or t.begins_with("invocação ")
		or t.begins_with("invocacao ")
		or t == "summon"
		or t.begins_with("summon ")
	)


func is_orbital_type(type_name: String) -> bool:
	## `orbital/impacto` and loose aliases.
	var t := type_name.strip_edges().to_lower()
	return (
		t == "orbital/impacto"
		or t == "orbital"
		or t.begins_with("orbital ")
		or t.begins_with("orbital/")
	)


func is_random_target_type(type_name: String) -> bool:
	var t := type_name.strip_edges().to_lower()
	return (
		t == "alvo aleatório"
		or t == "alvo aleatorio"
		or t.begins_with("alvo aleat")
		or t == "random target"
	)


func is_multi_projectile_type(type_name: String) -> bool:
	var t := type_name.strip_edges().to_lower()
	return t.find("múltiplo") >= 0 or t.find("multiplo") >= 0 or t.find("multiple") >= 0


func is_large_projectile_type(type_name: String) -> bool:
	var t := type_name.strip_edges().to_lower()
	return t.find("grande") >= 0 or t.find("large") >= 0


func is_mvp_jutsu_type(type_name: String) -> bool:
	## Runtime-supported AutoCast types (MVP + post-MVP expansions).
	return (
		is_projectile_type(type_name)
		or is_aura_type(type_name)
		or is_area_type(type_name)
		or is_line_type(type_name)
		or is_barrier_type(type_name)
		or is_heal_type(type_name)
		or is_summon_type(type_name)
		or is_orbital_type(type_name)
		or is_random_target_type(type_name)
	)


func is_mvp_runtime_jutsu(def: Dictionary, prefer_canon: bool = true) -> bool:
	## Runtime-ready for level-up / evolution offers: auto_cast + supported type + optional canon.
	if def.is_empty():
		return false
	if not bool(def.get("auto_cast", false)):
		return false
	if not is_mvp_jutsu_type(str(def.get("type", ""))):
		return false
	if prefer_canon and bool(def.get("canon", true)) == false:
		return false
	return true


func mvp_jutsus(prefer_canon: bool = true) -> Array:
	## Runtime-ready jutsu defs for supported AutoCast types.
	var out: Array = []
	for entry in jutsus.get("jutsus", []):
		if not entry is Dictionary:
			continue
		if not bool(entry.get("auto_cast", false)):
			continue
		var type_name := str(entry.get("type", ""))
		if not is_mvp_jutsu_type(type_name):
			continue
		if prefer_canon and bool(entry.get("canon", true)) == false:
			continue
		out.append(entry)
	return out


func special_config() -> Dictionary:
	var special: Variant = jutsus.get("special", {})
	return special if special is Dictionary else {}


func mvp_transformations(prefer_canon: bool = true) -> Array:
	## Especial pool from jutsus_config.special.transformations (arch C: canon for MVP).
	var out: Array = []
	var special := special_config()
	for entry in special.get("transformations", []):
		if not entry is Dictionary:
			continue
		if prefer_canon and bool(entry.get("canon", true)) == false:
			continue
		out.append(entry)
	return out


func jutsu_level_stats(def: Dictionary, level: int) -> Dictionary:
	var levels: Array = def.get("levels", [])
	if levels.is_empty():
		return {}
	var best: Dictionary = levels[0]
	for entry in levels:
		if entry is Dictionary and int(entry.get("level", 1)) == level:
			return entry
		if entry is Dictionary and int(entry.get("level", 1)) <= level:
			best = entry
	return best


func _rebuild_jutsu_index() -> void:
	_jutsu_index.clear()
	for entry in jutsus.get("jutsus", []):
		if entry is Dictionary and entry.has("id"):
			_jutsu_index[str(entry["id"])] = entry


func _check_version(doc: Dictionary, expected: String, path: String) -> bool:
	var version := str(doc.get("version", ""))
	if version != expected:
		push_error("ConfigLoader: unsupported version '%s' at %s (expected %s)" % [version, path, expected])
		return false
	return true


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("ConfigLoader: missing %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("ConfigLoader: cannot open %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("ConfigLoader: invalid JSON object at %s" % path)
		return {}
	return parsed
