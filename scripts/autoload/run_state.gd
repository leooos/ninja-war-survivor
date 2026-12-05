extends Node
## Autoload: state for the active run (HP, chakra/XP, jutsus, phase, flags).

enum Phase { NONE, LOADING, PLAYING, LEVEL_UP, SPECIAL, BOSS, VICTORY, DEFEAT }

const DEFAULT_MAX_HP := 100.0
## MVP start loadout: one of each family (projétil / aura / área). Canon only (arch C).
const MVP_START_JUTSU_IDS := ["kunai_barrage", "raiton_chidori_nagashi", "katon_goukakyuu"]
## Extra runtime-supported MVP ids — canon only (arch decision C: avoid ⚠️ playable).
const MVP_SUPPORTED_JUTSU_IDS := [
	"kunai_barrage",
	"shuriken_kage_bunshin",
	"raiton_chidori_nagashi",
	"katon_goukakyuu",
]

var phase: Phase = Phase.NONE
var hp: float = 0.0
var max_hp: float = 0.0
var chakra_xp: float = 0.0
var level: int = 1
var special_charge: float = 0.0
## Multiplier applied to AutoCast / special stub damage while transform is active.
var damage_multiplier: float = 1.0
var active_jutsus: Array = []
var current_phase_id: String = ""
var current_wave: int = 0


func reset() -> void:
	phase = Phase.LOADING
	hp = 0.0
	max_hp = 0.0
	chakra_xp = 0.0
	level = 1
	special_charge = 0.0
	damage_multiplier = 1.0
	active_jutsus.clear()
	current_phase_id = ""
	current_wave = 0


func begin_run() -> void:
	reset()
	max_hp = DEFAULT_MAX_HP
	hp = max_hp
	phase = Phase.PLAYING
	active_jutsus = _mvp_starting_jutsus()


func _mvp_starting_jutsus() -> Array:
	var out: Array = []
	for id in MVP_START_JUTSU_IDS:
		var def := ConfigLoader.jutsu_by_id(id)
		if def.is_empty():
			push_warning("RunState: missing jutsu %s" % id)
			continue
		if not bool(def.get("auto_cast", false)):
			continue
		if bool(def.get("canon", true)) == false:
			push_warning("RunState: skipping non-canon start jutsu %s (arch C)" % id)
			continue
		var type_name := str(def.get("type", ""))
		if not ConfigLoader.is_mvp_jutsu_type(type_name):
			push_warning("RunState: jutsu %s type '%s' not in MVP subset" % [id, type_name])
			continue
		out.append({"id": id, "level": 1, "name": str(def.get("name", id))})
	return out


func equip_jutsu(id: String, level: int = 1) -> bool:
	## Add or replace a slot so smoke / debug can exercise supported types.
	## MVP playable rejects non-canon (arch C).
	var def := ConfigLoader.jutsu_by_id(id)
	if def.is_empty():
		return false
	if bool(def.get("canon", true)) == false:
		push_warning("RunState: refusing non-canon jutsu %s for MVP playable" % id)
		return false
	var type_name := str(def.get("type", ""))
	if not ConfigLoader.is_mvp_jutsu_type(type_name):
		push_warning("RunState: jutsu %s type '%s' not in MVP subset" % [id, type_name])
		return false
	if not MVP_SUPPORTED_JUTSU_IDS.has(id):
		push_warning("RunState: jutsu %s not in MVP runtime-supported pool" % id)
		return false
	for i in active_jutsus.size():
		var slot: Dictionary = active_jutsus[i]
		if str(slot.get("id", "")) == id:
			slot["level"] = level
			active_jutsus[i] = slot
			return true
	active_jutsus.append({"id": id, "level": level, "name": str(def.get("name", id))})
	return true


func owned_jutsu_level(id: String) -> int:
	## 0 if not equipped.
	for slot in active_jutsus:
		if str(slot.get("id", "")) == id:
			return int(slot.get("level", 1))
	return 0


func build_level_up_offers(count: int = 3) -> Array:
	## Vampire Survivors-style offers from MVP runtime pool (canon + type subset).
	## Upgrade owned (below max) or unlock missing supported ids.
	var max_level := int(ConfigLoader.jutsus.get("max_level", 9))
	var pool: Array = []
	for id in MVP_SUPPORTED_JUTSU_IDS:
		var def := ConfigLoader.jutsu_by_id(id)
		if def.is_empty():
			continue
		if bool(def.get("canon", true)) == false:
			continue
		if not bool(def.get("auto_cast", false)):
			continue
		var type_name := str(def.get("type", ""))
		if not ConfigLoader.is_mvp_jutsu_type(type_name):
			continue
		var current := owned_jutsu_level(id)
		var name := str(def.get("name", id))
		var description := str(def.get("description", ""))
		if current <= 0:
			pool.append({
				"kind": "unlock",
				"id": id,
				"name": name,
				"type": type_name,
				"description": description,
				"from_level": 0,
				"to_level": 1,
			})
		elif current < max_level:
			pool.append({
				"kind": "upgrade",
				"id": id,
				"name": name,
				"type": type_name,
				"description": description,
				"from_level": current,
				"to_level": current + 1,
			})
	pool.shuffle()
	if pool.is_empty():
		return []
	return pool.slice(0, mini(count, pool.size()))


func apply_level_up_choice(choice: Dictionary) -> bool:
	## Apply one level-up offer (unlock or upgrade). Returns false if invalid.
	var id := str(choice.get("id", ""))
	if id.is_empty():
		return false
	var kind := str(choice.get("kind", ""))
	var max_level := int(ConfigLoader.jutsus.get("max_level", 9))
	if kind == "unlock":
		if owned_jutsu_level(id) > 0:
			return false
		return equip_jutsu(id, 1)
	if kind == "upgrade":
		var current := owned_jutsu_level(id)
		if current <= 0:
			return false
		if current >= max_level:
			return false
		return equip_jutsu(id, current + 1)
	# Fallback: treat bare id as unlock-or-upgrade.
	var owned := owned_jutsu_level(id)
	if owned <= 0:
		return equip_jutsu(id, 1)
	if owned >= max_level:
		return false
	return equip_jutsu(id, owned + 1)
